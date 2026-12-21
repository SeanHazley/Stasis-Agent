class_name WeaponPickup
extends Node3D

## Ground weapon pickup for Story Mode. Nothing on the HUD points at it from afar: walk up
## to it and the gun lights up with an outline, with a small [E] PICK UP prompt drawn at the
## gun itself by the HUD. A gun you already carry is stripped for its ammo automatically.

const PICK_RANGE := 1.9
const _OUTLINE_SHADER_CODE := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled, fog_disabled;
uniform vec4 outline_color : source_color = vec4(1.0, 0.82, 0.46, 1.0);
uniform float width = 0.0075;
void vertex() {
	VERTEX += NORMAL * width;
}
void fragment() {
	ALBEDO = outline_color.rgb;
}
"""
static var _outline_shader: Shader = null

const _PropUtil := preload("res://scripts/prop_util.gd")

var weapon_id := "pistol"
var display_name := "92FS PISTOL"
var collected := false
var dropped_mag := -1
var dropped_res := -1
var _armed := true
var highlighted := false
var _outline_mat: ShaderMaterial = null
var _ring_mat: StandardMaterial3D = null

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
		# A gun Nocturne just dropped: wait until he steps away before offering it again.
		_armed = dist > 2.8
		return
	var carried := (player.get("owned_weapons") as Array).has(weapon_id) if player.get("owned_weapons") != null else false
	if dist <= PICK_RANGE and absf(player.global_position.y - global_position.y) < 1.6:
		if carried:
			# Same gun already in hand: just take its ammo.
			_collect(player)
			return
		var cur: Variant = player.get("near_swap_pickup")
		var cur_ok: bool = cur != null and is_instance_valid(cur) and cur != self
		if not cur_ok or (cur as Node3D).global_position.distance_to(player.global_position) > dist:
			player.set("near_swap_pickup", self)
		_set_highlight(player.get("near_swap_pickup") == self)
	else:
		if player.get("near_swap_pickup") == self:
			player.set("near_swap_pickup", null)
		_set_highlight(false)
	if highlighted and _outline_mat:
		var k := 0.75 + 0.25 * sin(_age * 5.0)
		_outline_mat.set_shader_parameter("outline_color", Color(1.0, 0.82, 0.46).lerp(Color(1.0, 0.95, 0.82), k - 0.5))


## True when picking this up would swap out the gun in hand (both slots full).
func would_swap() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	return player != null and player.has_method("gun_slots_full_for") and bool(player.call("gun_slots_full_for", weapon_id))


func _set_highlight(on: bool) -> void:
	if on == highlighted:
		return
	highlighted = on
	if _outline_mat == null:
		if _outline_shader == null:
			_outline_shader = Shader.new()
			_outline_shader.code = _OUTLINE_SHADER_CODE
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = _outline_shader
	_apply_overlay(_visual, _outline_mat if on else null)
	if _ring_mat:
		_ring_mat.emission_energy_multiplier = 4.2 if on else 1.4
		_ring_mat.albedo_color.a = 0.75 if on else 0.32


func _apply_overlay(n: Node, mat: Material) -> void:
	if n == null:
		return
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).material_overlay = mat
		_apply_overlay(c, mat)


## Called on a gun the player swapped out so it keeps its ammo and doesn't bounce straight back.
func mark_dropped(mag: int, res: int) -> void:
	dropped_mag = mag
	dropped_res = res
	_armed = false


func _collect(player: Node3D) -> void:
	if collected:
		return
	collected = true
	if player.get("near_swap_pickup") == self:
		player.set("near_swap_pickup", null)
	if player.has_method("collect_story_weapon"):
		player.call("collect_story_weapon", weapon_id, dropped_mag, dropped_res)
	Fx.pickup_burst(self, global_position + Vector3(0.0, 0.65, 0.0))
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
	rmat.emission_energy_multiplier = 1.4
	rmat.albedo_color.a = 0.32
	_ring_mat = rmat
	ring_mesh.material = rmat
	_ring = MeshInstance3D.new()
	_ring.name = "PickupRing"
	_ring.mesh = ring_mesh
	_ring.position = Vector3(0.0, 0.04, 0.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.72, 0.34)
	glow.light_energy = 1.6
	glow.omni_range = 4.2
	glow.shadow_enabled = false
	glow.position = Vector3(0.0, 0.62, 0.0)
	add_child(glow)
