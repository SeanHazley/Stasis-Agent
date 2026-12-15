extends Node3D

## Ammo dropped by dead enemies. Walk over it to collect: one magazine for the gun in
## hand and half a magazine for every other owned gun. It stays put when you're full.

const BOX_COL := Color(0.12, 0.14, 0.10)
const BAND_COL := Color(0.62, 0.46, 0.20)

var mags := 1.0
var _age := 0.0
var _phase := 0.0
var _visual: Node3D
var _collected := false


static func spawn(host: Node, at: Vector3, mag_count: float = 1.0) -> Node3D:
	if host == null or host.get_tree() == null:
		return null
	var world: Node = host.get_tree().get_first_node_in_group("match")
	if world == null:
		world = host.get_tree().current_scene
	if world == null:
		return null
	var script: GDScript = load("res://scripts/ammo_pickup.gd")
	var p: Node3D = script.new()
	p.set("mags", mag_count)
	p.position = Vector3(at.x, maxf(at.y, 0.05), at.z)
	world.add_child(p)
	return p


func _ready() -> void:
	add_to_group("ammo_pickup")
	add_to_group("gel_pickup") # cleared with the other drops between runs
	_phase = randf() * TAU
	_build_mesh()


func _process(delta: float) -> void:
	if _collected:
		return
	var real_dt := delta / maxf(Engine.time_scale, 0.001)
	_age += real_dt
	if _visual:
		_visual.rotation.y += real_dt * 1.6
		_visual.position.y = 0.16 + sin(_age * 3.0 + _phase) * 0.03
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or bool(player.get("dead")):
		return
	if not player.has_method("needs_ammo") or not bool(player.call("needs_ammo")):
		return
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	if dist < 1.5:
		_collected = true
		player.call("collect_ammo_drop", mags)
		Fx.gel_burst(self, global_position + Vector3(0.0, 0.4, 0.0))
		queue_free()
	elif dist < 3.6 and dist > 0.01:
		global_position += to_player.normalized() * lerpf(10.0, 3.0, dist / 3.6) * real_dt


func _build_mesh() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var box_mat := StandardMaterial3D.new()
	box_mat.albedo_color = BOX_COL
	box_mat.roughness = 0.78
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = BAND_COL
	band_mat.roughness = 0.72
	band_mat.emission_enabled = true
	band_mat.emission = BAND_COL
	band_mat.emission_energy_multiplier = 0.25
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.32, 0.17, 0.19)
	bm.material = box_mat
	box.mesh = bm
	_visual.add_child(box)
	var band := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.33, 0.035, 0.2)
	bb.material = band_mat
	band.mesh = bb
	band.position.y = 0.03
	_visual.add_child(band)
	for i in 3:
		var round_mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.014
		cm.bottom_radius = 0.02
		cm.height = 0.09
		cm.radial_segments = 12
		cm.material = band_mat
		round_mi.mesh = cm
		round_mi.position = Vector3(-0.07 + float(i) * 0.07, 0.13, 0.0)
		_visual.add_child(round_mi)
