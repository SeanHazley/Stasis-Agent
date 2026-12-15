class_name WeaponPickup
extends Node3D

## Ground weapon pickup for Story Mode (e.g., VX-9 SMG and .50 Magnum in The Penthouse Job).

const _PropUtil := preload("res://scripts/prop_util.gd")

var weapon_id := "pistol"
var display_name := "92FS PISTOL"
var collected := false
var dropped_mag := -1
var dropped_res := -1
var _armed := true
var _prompt: Label3D = null

var _bob_phase := 0.0
var _age := 0.0
var _visual: Node3D = null
var _ring: MeshInstance3D = null


static func spawn(host: Node, at: Vector3, wid: String = "pistol", lbl: String = "92FS PISTOL") -> WeaponPickup:
	if host == null:
		return null
	var world: Node = host
	if host.is_inside_tree() and host.get_tree() != null:
		var m := host.get_tree().get_first_node_in_group("match")
		if m != null:
			world = m
		elif host.get_tree().current_scene != null:
			world = host.get_tree().current_scene
	var pickup := WeaponPickup.new()
	pickup.weapon_id = wid
	pickup.display_name = lbl
	pickup.position = Vector3(at.x, at.y, at.z)
	world.add_child(pickup)
	return pickup


func _ready() -> void:
	add_to_group("story_pickup")
	_bob_phase = randf() * TAU
	_build_mesh()


func _process(delta: float) -> void:
	if collected:
		return
	var real_dt := delta / maxf(Engine.time_scale, 0.001)
	_age += real_dt
	if _visual:
		_visual.rotation.y += real_dt * 1.6
		_visual.position.y = 0.68 + sin(_age * 3.0 + _bob_phase) * 0.09
	if _ring:
		_ring.rotation.y -= real_dt * 1.4
		var pulse := 0.92 + sin(_age * 4.2 + _bob_phase) * 0.10
		_ring.scale = Vector3(pulse, 1.0, pulse)

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or bool(player.get("dead")) or bool(player.get("in_main_menu")):
		return
	var off := player.global_position - global_position
	off.y = 0.0
	var dist := off.length()
	if not _armed:
		# A gun Nocturne just dropped: wait until she steps away before offering it again.
		_armed = dist > 2.8
		return
	var full := player.has_method("gun_slots_full_for") and bool(player.call("gun_slots_full_for", weapon_id))
	if dist <= 2.25:
		if full:
			player.set("near_swap_pickup", self)
			if _prompt:
				_prompt.visible = true
		else:
			_collect(player)
	else:
		if player.get("near_swap_pickup") == self:
			player.set("near_swap_pickup", null)
		if _prompt:
			_prompt.visible = false


## Called on a gun the player swapped out so it keeps its ammo and doesn't bounce straight back.
func mark_dropped(mag: int, res: int) -> void:
	dropped_mag = mag
	dropped_res = res
	_armed = false


func _collect(player: Node3D) -> void:
	if collected:
		return
	collected = true
	if player.has_method("collect_story_weapon"):
		player.call("collect_story_weapon", weapon_id, dropped_mag, dropped_res)
	Fx.gel_burst(self, global_position + Vector3(0.0, 0.65, 0.0))
	queue_free()


func _build_mesh() -> void:
	_visual = Node3D.new()
	_visual.name = "WeaponVisual"
	_visual.position = Vector3(0.0, 0.68, 0.0)
	add_child(_visual)

	var gun_node := _PropUtil.build_weapon(_visual, weapon_id)
	if gun_node:
		gun_node.scale = Vector3.ONE * 1.65
		gun_node.rotation_degrees = Vector3(-14.0, 0.0, 12.0)

	# Glowing amber ground ring so the scavenged pistol reads clearly in dusk cornfields.
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 0.48
	ring_mesh.bottom_radius = 0.52
	ring_mesh.height = 0.03
	ring_mesh.radial_segments = 24
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.96, 0.66, 0.26, 0.55)
	rmat.roughness = 0.78
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.emission_enabled = true
	rmat.emission = Color(0.98, 0.68, 0.28)
	rmat.emission_energy_multiplier = 2.6
	ring_mesh.material = rmat
	_ring = MeshInstance3D.new()
	_ring.name = "PickupRing"
	_ring.mesh = ring_mesh
	_ring.position = Vector3(0.0, 0.04, 0.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	_prompt = Label3D.new()
	_prompt.text = "[E]  SWAP FOR %s" % display_name
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.fixed_size = true
	_prompt.pixel_size = 0.0011
	_prompt.font_size = 22
	_prompt.outline_size = 8
	_prompt.modulate = Color(1.0, 0.86, 0.6)
	_prompt.position = Vector3(0.0, 1.45, 0.0)
	_prompt.visible = false
	add_child(_prompt)

	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.72, 0.34)
	glow.light_energy = 1.6
	glow.omni_range = 4.2
	glow.shadow_enabled = false
	glow.position = Vector3(0.0, 0.62, 0.0)
	add_child(glow)
