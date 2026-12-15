@tool
extends Node3D

## In-engine Godot 3D portrait studio for capturing crisp, consistent 3D character portraits
## directly from our actual in-game PropUtil models (Director Sand & Agent Nocturne).

const _TexGen := preload("res://scripts/tex_gen.gd")

@export_enum("director_sand", "nocturne") var subject: String = "director_sand":
	set(v):
		subject = v
		if is_inside_tree():
			_rebuild()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()

	# Atmospheric noir command room environment
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.045, 0.055, 0.080)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.28, 0.38)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.name = "StudioEnv"
	we.environment = env
	add_child(we)

	# Stylized architectural command-room backdrop matching in-game concrete/steel walls
	var bg_root := Node3D.new()
	bg_root.name = "Backdrop"
	add_child(bg_root)
	var wall_mat := _TexGen.concrete_wall(Color(0.11, 0.13, 0.18))
	wall_mat.roughness = 0.86
	var trim_mat := _TexGen.gunmetal(Color(0.16, 0.19, 0.24), 0.80, 0.42)
	var glow_col := Color(0.92, 0.68, 0.28) if subject == "director_sand" else Color(0.38, 0.84, 0.96)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = glow_col
	glow_mat.roughness = 0.72
	glow_mat.emission_enabled = true
	glow_mat.emission = glow_col
	glow_mat.emission_energy_multiplier = 1.15

	_add_box(bg_root, Vector3(6.0, 4.5, 0.2), Vector3(0.0, 1.6, 1.95), wall_mat)
	for px in [-1.15, 0.0, 1.15]:
		_add_box(bg_root, Vector3(0.16, 4.5, 0.28), Vector3(px, 1.6, 1.82), trim_mat)
	_add_box(bg_root, Vector3(5.6, 0.12, 0.28), Vector3(0.0, 1.48, 1.82), trim_mat)
	_add_box(bg_root, Vector3(5.6, 0.12, 0.28), Vector3(0.0, 2.18, 1.82), trim_mat)
	# Subtle tactical status light bar behind shoulder height
	_add_box(bg_root, Vector3(1.4, 0.028, 0.08), Vector3(0.45 if subject == "director_sand" else -0.45, 1.44, 1.78), glow_mat)

	# Subject 3D Character Model (actual in-game PropUtil mesh!)
	var actor := Node3D.new()
	actor.name = "Subject"
	add_child(actor)
	if subject == "director_sand":
		PropUtil.build_director_sand_body(actor)
		# Turn character slightly to face left in portrait (towards Agent Nocturne on the left)
		actor.rotation_degrees = Vector3(0.0, -20.0, 0.0)
	else:
		var noc_custom := {
			"coat_color": Color(0.19, 0.21, 0.25),
			"trim_color": Color(0.48, 0.14, 0.14),
			"skin_color": Color(0.84, 0.70, 0.62),
			"hair_style": "swept",
			"hair_color": Color(0.10, 0.11, 0.14),
			"headgear": "shades",
			"outfit_style": "trenchcoat",
		}
		var pdict := PropUtil.build_player_body(actor, "pistol", noc_custom)
		var gnode: Variant = pdict.get("gun", null)
		if gnode is Node3D:
			(gnode as Node3D).visible = false
		actor.rotation_degrees = Vector3(0.0, 20.0, 0.0)

	# Balanced three-point noir studio lighting (no blown-out highlights on skin)
	var key := DirectionalLight3D.new()
	key.name = "KeyLight"
	key.light_color = Color(1.0, 0.92, 0.82) if subject == "director_sand" else Color(0.92, 0.96, 1.0)
	key.light_energy = 0.92
	key.shadow_enabled = true
	key.rotation_degrees = Vector3(-26.0, 146.0 if subject == "director_sand" else -146.0, 0.0)
	add_child(key)

	var fill := OmniLight3D.new()
	fill.name = "FillLight"
	fill.position = Vector3(1.2 if subject == "director_sand" else -1.2, 1.60, -1.35)
	fill.light_color = Color(0.55, 0.70, 0.88)
	fill.light_energy = 0.36
	fill.omni_range = 6.0
	add_child(fill)

	var rim := SpotLight3D.new()
	rim.name = "RimLight"
	rim.position = Vector3(-0.95 if subject == "director_sand" else 0.95, 1.88, 0.92)
	rim.light_color = Color(1.0, 0.74, 0.32) if subject == "director_sand" else Color(0.42, 0.90, 1.0)
	rim.light_energy = 2.6
	rim.spot_range = 6.0
	rim.spot_angle = 40.0
	add_child(rim)
	rim.look_at(Vector3(0.0, 1.56, 0.0), Vector3.UP)

	# Telephoto chest-up portrait Camera3D with clean headroom
	var cam := Camera3D.new()
	cam.name = "PortraitCamera"
	cam.fov = 25.0
	cam.position = Vector3(0.0, 1.54, -1.78)
	cam.current = true
	add_child(cam)
	cam.look_at(Vector3(0.0, 1.46, 0.0), Vector3.UP)


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = sz
	m.material = mat
	mi.mesh = m
	mi.position = pos
	parent.add_child(mi)
