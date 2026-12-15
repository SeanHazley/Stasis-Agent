class_name GelPickup
extends Node3D

const GEL_CYAN := Color(0.18, 0.92, 0.78, 1.0)
const GEL_CORE := Color(0.45, 1.0, 0.88, 1.0)
const BRASS := Color(0.48, 0.40, 0.24, 1.0)

var amount := 1
var force_vacuum := false
var _bob_phase := 0.0
var _visual: Node3D
var _ring: MeshInstance3D
var _collected := false
var _age := 0.0


static func spawn(host: Node, at: Vector3, gel_amount: int = 1) -> GelPickup:
	if host == null or host.get_tree() == null:
		return null
	var world: Node = host.get_tree().get_first_node_in_group("match")
	if world == null:
		world = host.get_tree().current_scene
	if world == null:
		world = host
	var pickup := GelPickup.new()
	pickup.amount = maxi(gel_amount, 1)
	pickup.position = Vector3(at.x, maxf(at.y, 0.05), at.z)
	world.add_child(pickup)
	return pickup


func _ready() -> void:
	add_to_group("gel_pickup")
	_bob_phase = randf() * TAU
	_build_mesh()


func _process(delta: float) -> void:
	if _collected:
		return
	var real_dt := delta / maxf(Engine.time_scale, 0.001)
	_age += real_dt
	if _visual:
		_visual.rotation.y += real_dt * 2.1
		_visual.position.y = 0.42 + sin(_age * 3.4 + _bob_phase) * 0.08
	if _ring:
		_ring.rotation.z -= real_dt * 1.6
		var pulse := 0.9 + sin(_age * 4.5 + _bob_phase) * 0.14
		_ring.scale = Vector3.ONE * pulse

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or bool(player.get("dead")):
		return
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	var magnet_range := 5.2
	if player.has_method("get_gel_magnet_range"):
		magnet_range = float(player.call("get_gel_magnet_range"))
	if dist < 1.65:
		_collect(player)
	elif force_vacuum and dist > 0.01:
		global_position += to_player.normalized() * 24.0 * real_dt
	elif dist < magnet_range and dist > 0.01:
		var pull_speed := lerpf(14.0, 4.5, clampf(dist / magnet_range, 0.0, 1.0))
		global_position += to_player.normalized() * pull_speed * real_dt


func _collect(player: Node3D) -> void:
	if _collected:
		return
	_collected = true
	if player.has_method("collect_gel"):
		player.call("collect_gel", amount)
	Fx.gel_burst(self, global_position + Vector3(0, 0.45, 0))
	queue_free()


func _build_mesh() -> void:
	_visual = Node3D.new()
	_visual.name = "Vial"
	_visual.position = Vector3(0, 0.42, 0)
	add_child(_visual)

	var scale_mult := 1.0 if amount <= 1 else 1.25
	_visual.scale = Vector3.ONE * scale_mult

	# Glowing inner bio-gel core cylinder
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 0.11
	core_mesh.bottom_radius = 0.11
	core_mesh.height = 0.34
	core_mesh.radial_segments = 24
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = GEL_CORE
	core_mat.roughness = 0.25
	core_mat.metallic = 0.1
	core_mat.emission_enabled = true
	core_mat.emission = GEL_CYAN
	core_mat.emission_energy_multiplier = 2.4
	core_mesh.material = core_mat
	var core_mi := MeshInstance3D.new()
	core_mi.mesh = core_mesh
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(core_mi)

	# Top and bottom containment caps
	for s in [-1.0, 1.0]:
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius = 0.135
		cap_mesh.bottom_radius = 0.135
		cap_mesh.height = 0.06
		cap_mesh.radial_segments = 24
		cap_mesh.material = PropUtil.finish(BRASS, 0.76, 0.45)
		var cap_mi := MeshInstance3D.new()
		cap_mi.mesh = cap_mesh
		cap_mi.position = Vector3(0, s * 0.18, 0)
		_visual.add_child(cap_mi)

	# Vertical containment ribs
	for i in 3:
		var ang := float(i) * TAU / 3.0
		var rib := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(0.025, 0.38, 0.025)
		rbox.material = PropUtil.finish(PropUtil.STEEL, 0.76, 0.45)
		rib.mesh = rbox
		rib.position = Vector3(cos(ang) * 0.125, 0.0, sin(ang) * 0.125)
		_visual.add_child(rib)

	# Orbiting temporal halo ring
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.22
	torus.outer_radius = 0.255
	torus.rings = 16
	torus.ring_segments = 24
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(0.35, 0.98, 0.85, 0.75)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	torus.material = rmat
	_ring.mesh = torus
	_ring.rotation_degrees = Vector3(68, 0, 0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(_ring)

	# Ground beacon light
	var light := OmniLight3D.new()
	light.light_color = GEL_CYAN
	light.light_energy = 1.65
	light.omni_range = 3.2
	light.shadow_enabled = false
	light.position = Vector3(0, 0.45, 0)
	add_child(light)
