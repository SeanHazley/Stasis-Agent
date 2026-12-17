extends RefCounted

## MISSION 02 // ASHEN CITADEL — a quiet infiltration at dusk.
## Laid out south (+z) to north (-z) like Mission 01 so the story director's portal
## routing works unchanged:
##   Ash Road (start, outside the walls) -> Outer Courtyard (arcades, bell tower)
##   -> Chapel Nave (+ hidden west passage) -> Scriptorium (bookshelf maze) -> Archive Vault.
## Every threshold has a main way through and a quieter side route. The side routes are
## barred by portcullises the moment the bells ring.

const _TexGen := preload("res://scripts/tex_gen.gd")
const _PropUtil := preload("res://scripts/prop_util.gd")
const _SP := preload("res://scripts/story_penthouse_level.gd")

const LAYOUT_VERSION := 1
const WALL_H := 9.0
const GATE_RAISE := 3.4


static func build(root: Node3D) -> Dictionary:
	var level := Node3D.new()
	level.name = "AshenCitadelLevel"
	root.add_child(level)

	_build_dusk(level)
	var mats := _make_palette()
	var lamps: Array[Dictionary] = []
	var gates: Array[StaticBody3D] = []

	# One ground slab under everything; rooms lay their own floor finish on top.
	_SP._solid_box(level, Vector3(46.0, 1.0, 216.0), Vector3(0.0, -0.5, 9.0), mats["ash"])

	_build_ash_road(level, mats, lamps, gates)
	var bell := _build_courtyard(level, mats, lamps, gates)
	_build_nave(level, mats, lamps, gates)
	_build_scriptorium(level, mats, lamps, gates)
	var vault := _build_vault(level, mats, lamps, gates)

	var cipher_pos: Vector3 = vault["cipher_pos"] as Vector3

	var encounters: Array[Dictionary] = [
		{
			"id": "road",
			"prime_z": 999.0,
			"room_z": 999.0,
			"diff": 2,
			"posted": [
				{"pos": Vector3(-5.4, 0.1, 76.6), "kind": "rifleman", "look": Vector3(-4.0, 0.1, 100.0)},
				{"pos": Vector3(5.4, 0.1, 76.6), "kind": "rifleman", "look": Vector3(4.0, 0.1, 100.0)},
				{"pos": Vector3(2.0, 0.1, 89.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, 76.0),
					"patrol": [Vector3(2.0, 0.1, 89.0), Vector3(-5.0, 0.1, 87.0), Vector3(-2.0, 0.1, 81.0), Vector3(6.0, 0.1, 84.0)]},
				{"pos": Vector3(-15.0, 0.1, 90.0), "kind": "rifleman", "look": Vector3(-10.0, 0.1, 76.0),
					"patrol": [Vector3(-15.0, 0.1, 90.0), Vector3(-15.0, 0.1, 79.0), Vector3(-9.5, 0.1, 77.5)]},
			],
			"entries": [Vector3(-10.0, 0.1, 74.7), Vector3(10.0, 0.1, 74.7)],
			"waves": [
				{"after": 3.0, "max_alive": 4, "units": ["rifleman", "rifleman"]},
				{"after": 12.0, "max_alive": 3, "units": ["breacher", "rifleman"]},
			],
		},
		{
			"id": "courtyard",
			"prime_z": 92.0,
			"room_z": 72.0,
			"diff": 2,
			"posted": [
				{"pos": Vector3(3.0, 0.1, 56.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, 70.0),
					"patrol": [Vector3(3.0, 0.1, 56.0), Vector3(3.5, 0.1, 64.5), Vector3(-4.0, 0.1, 64.5), Vector3(-4.0, 0.1, 47.5), Vector3(3.0, 0.1, 47.5)]},
				{"pos": Vector3(-16.8, 0.1, 66.0), "kind": "rifleman", "look": Vector3(-16.8, 0.1, 40.0),
					"patrol": [Vector3(-16.8, 0.1, 66.0), Vector3(-16.8, 0.1, 41.0)]},
				{"pos": Vector3(16.8, 0.1, 54.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, 54.0)},
				{"pos": Vector3(10.5, 0.1, 41.0), "kind": "marksman", "look": Vector3(-2.0, 0.1, 70.0)},
				{"pos": Vector3(3.8, 0.1, 35.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, 60.0)},
				{"pos": Vector3(9.0, 0.1, 60.5), "kind": "breacher", "look": Vector3(-8.0, 0.1, 60.0)},
			],
			"entries": [Vector3(-19.3, 0.1, 48.0), Vector3(19.3, 0.1, 62.0), Vector3(-6.0, 0.1, 33.2)],
			"waves": [
				{"after": 4.0, "max_alive": 5, "units": ["rifleman", "breacher"]},
				{"after": 13.0, "max_alive": 4, "units": ["marksman", "rifleman"]},
				{"after": 24.0, "max_alive": 3, "units": ["grenadier", "rifleman"]},
			],
		},
		{
			"id": "nave",
			"prime_z": 52.0,
			"room_z": 32.0,
			"diff": 3,
			"posted": [
				{"pos": Vector3(-2.6, 0.1, -3.6), "kind": "rifleman", "look": Vector3(0.0, 0.1, 26.0)},
				{"pos": Vector3(2.6, 0.1, -4.6), "kind": "rifleman", "look": Vector3(0.0, 0.1, 26.0),
					"patrol": [Vector3(2.6, 0.1, -4.6), Vector3(10.0, 0.1, -4.6), Vector3(10.0, 0.1, 25.0), Vector3(2.6, 0.1, 27.0)]},
				{"pos": Vector3(-10.0, 0.1, 24.0), "kind": "rifleman", "look": Vector3(-10.0, 0.1, -6.0),
					"patrol": [Vector3(-10.0, 0.1, 24.0), Vector3(-10.0, 0.1, -6.0)]},
				{"pos": Vector3(-16.8, 0.1, 22.0), "kind": "rifleman", "look": Vector3(-16.8, 0.1, -10.0),
					"patrol": [Vector3(-16.8, 0.1, 22.0), Vector3(-16.8, 0.1, -9.0)]},
				{"pos": Vector3(0.0, 0.1, -11.4), "kind": "marksman", "look": Vector3(0.0, 0.1, 28.0)},
			],
			"entries": [Vector3(12.4, 0.1, 18.0), Vector3(12.4, 0.1, -2.0), Vector3(6.0, 0.1, -12.6)],
			"waves": [
				{"after": 4.0, "max_alive": 5, "units": ["rifleman", "breacher"]},
				{"after": 14.0, "max_alive": 4, "units": ["grenadier", "rifleman"]},
			],
		},
		{
			"id": "scriptorium",
			"prime_z": 12.0,
			"room_z": -14.0,
			"diff": 3,
			"posted": [
				{"pos": Vector3(0.5, 0.1, -23.6), "kind": "rifleman", "look": Vector3(-8.0, 0.1, -23.6),
					"patrol": [Vector3(0.5, 0.1, -23.6), Vector3(-13.0, 0.1, -23.6), Vector3(-13.0, 0.1, -30.6), Vector3(0.5, 0.1, -30.6)]},
				{"pos": Vector3(6.0, 0.1, -37.6), "kind": "rifleman", "look": Vector3(13.0, 0.1, -37.6),
					"patrol": [Vector3(6.0, 0.1, -37.6), Vector3(13.5, 0.1, -37.6), Vector3(13.5, 0.1, -44.6), Vector3(6.0, 0.1, -44.6)]},
				{"pos": Vector3(-9.0, 0.1, -44.6), "kind": "rifleman", "look": Vector3(-2.0, 0.1, -30.0)},
				{"pos": Vector3(-2.8, 0.1, -51.6), "kind": "breacher", "look": Vector3(0.0, 0.1, -20.0)},
				{"pos": Vector3(16.2, 0.1, -28.0), "kind": "rifleman", "look": Vector3(16.2, 0.1, -52.0),
					"patrol": [Vector3(16.2, 0.1, -28.0), Vector3(16.2, 0.1, -51.0)]},
			],
			"entries": [Vector3(-17.4, 0.1, -30.0), Vector3(17.4, 0.1, -40.0), Vector3(-17.4, 0.1, -47.0)],
			"waves": [
				{"after": 5.0, "max_alive": 5, "units": ["rifleman", "breacher"]},
				{"after": 15.0, "max_alive": 4, "units": ["marksman", "rifleman"]},
			],
		},
		{
			"id": "vault",
			"prime_z": -28.0,
			"room_z": -54.0,
			"diff": 4,
			"posted": [
				{"pos": Vector3(-6.0, 0.1, -66.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, -56.0),
					"patrol": [Vector3(-6.0, 0.1, -66.0), Vector3(-6.0, 0.1, -81.0), Vector3(6.0, 0.1, -81.0), Vector3(6.0, 0.1, -66.0)]},
				{"pos": Vector3(9.5, 0.1, -86.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, -60.0)},
				{"pos": Vector3(-10.5, 0.1, -59.5), "kind": "breacher", "look": Vector3(2.0, 0.1, -74.0)},
				{"pos": Vector3(11.0, 0.1, -66.0), "kind": "marksman", "look": Vector3(-4.0, 0.1, -76.0)},
			],
			"entries": [Vector3(-13.4, 0.1, -68.0), Vector3(13.4, 0.1, -80.0)],
			"waves": [
				{"after": 4.0, "max_alive": 5, "units": ["breacher", "rifleman"]},
				{"after": 14.0, "max_alive": 3, "units": ["juggernaut", "rifleman"]},
			],
		},
	]

	var portals: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.1, 72.0), "width": 6.0},
		{"pos": Vector3(0.0, 0.1, 32.0), "width": 5.0},
		{"pos": Vector3(0.0, 0.1, -14.0), "width": 4.0},
		{"pos": Vector3(0.0, 0.1, -54.0), "width": 4.4},
	]

	var pickups: Array[Dictionary] = [
		{"pos": Vector3(-17.6, 0.0, 52.0), "weapon_id": "smg", "label": "VX-9 SMG"},
		{"pos": Vector3(-16.6, 0.0, 4.0), "weapon_id": "magnum", "label": "BLACKHAWK .50 MAGNUM"},
		{"pos": Vector3(-15.6, 0.0, -37.5), "weapon_id": "shotgun", "label": "GALA-12 PUMP SHOTGUN"},
	]

	var gel_caches: Array[Vector3] = [
		Vector3(-12.0, 0.05, 102.0),
		Vector3(17.6, 0.05, 66.0),
		Vector3(-17.2, 0.05, 10.0),
		Vector3(10.6, 0.05, -16.8),
		Vector3(-12.0, 0.05, -86.0),
	]

	return {
		"layout_version": LAYOUT_VERSION,
		"level_root": level,
		"spawn_pos": Vector3(0.0, 0.1, 111.0),
		"ballroom_entry_pos": Vector3(0.0, 0.1, 72.0),
		"ledger_pos": cipher_pos,
		"ledger_node": vault["cipher_node"],
		"ledger_beacon_mat": vault["beacon_mat"],
		"exfil_gate": vault["vault_door"],
		"goal_pos": cipher_pos,
		"encounters": encounters,
		"portals": portals,
		"door_lamps": lamps,
		"pickups": pickups,
		"gel_caches": gel_caches,
		"bounds": Rect2(-21.0, -98.0, 42.0, 214.0),
		# Mission 02 rules
		"global_alarm": true,
		"sight_range": 17.0,
		"alarm_gates": gates,
		"bell_node": bell,
		"ending": "vault_gas",
		"gas_center": Vector3(0.0, 0.0, -72.5),
		"gas_size": Vector2(27.6, 36.0),
		"vents": vault["vents"],
		"rival_spawn": Vector3(0.0, 0.1, -95.0),
	}


# ---------------------------------------------------------------- look & light

static func _make_palette() -> Dictionary:
	var ash := _TexGen.gothic_stone(Color(0.25, 0.23, 0.22))
	ash.roughness = 0.95
	var stone := _TexGen.gothic_stone(Color(0.56, 0.50, 0.44))
	stone.roughness = 0.9
	var dark_stone := _TexGen.gothic_stone(Color(0.30, 0.27, 0.25))
	dark_stone.roughness = 0.92
	var flag := _TexGen.concrete_floor(Color(0.42, 0.38, 0.34))
	flag.roughness = 0.9
	var nave_floor := _TexGen.concrete_floor(Color(0.30, 0.26, 0.24))
	var vault_floor := _TexGen.concrete_floor(Color(0.16, 0.17, 0.19))
	vault_floor.roughness = 0.6
	vault_floor.metallic = 0.1
	var rock := _TexGen.gothic_stone(Color(0.20, 0.19, 0.20))
	var wood := _TexGen.weathered_wood(Color(0.32, 0.22, 0.15))
	var dark_wood := _TexGen.weathered_wood(Color(0.18, 0.12, 0.09))
	var iron := _TexGen.gunmetal(Color(0.12, 0.12, 0.13), 0.8, 0.5)
	var brass := _TexGen.gunmetal(Color(0.62, 0.48, 0.24), 0.62, 0.6)
	var velvet := _TexGen.fabric(Color(0.20, 0.05, 0.06), 0.95)
	var ash_leaf := _TexGen.fabric(Color(0.42, 0.40, 0.38), 0.95)
	var dead_bark := _TexGen.weathered_wood(Color(0.14, 0.12, 0.11))
	var candle := _glow(Color(1.0, 0.72, 0.38), 2.4)
	var lantern := _glow(Color(1.0, 0.62, 0.30), 2.0)
	var cyan := _glow(Color(0.36, 0.88, 1.0), 2.6)
	var glass_amber := _glow(Color(0.95, 0.55, 0.22), 1.1)
	var glass_red := _glow(Color(0.80, 0.16, 0.14), 1.0)
	var glass_blue := _glow(Color(0.22, 0.36, 0.85), 1.0)
	var books: Array[StandardMaterial3D] = []
	for c in [Color(0.36, 0.10, 0.08), Color(0.14, 0.20, 0.28), Color(0.30, 0.24, 0.12), Color(0.12, 0.20, 0.14), Color(0.40, 0.34, 0.26)]:
		books.append(_TexGen.leather(c, 0.85))
	return {
		"ash": ash, "stone": stone, "dark_stone": dark_stone, "flag": flag, "nave_floor": nave_floor,
		"vault_floor": vault_floor, "rock": rock, "wood": wood, "dark_wood": dark_wood, "iron": iron,
		"brass": brass, "velvet": velvet, "ash_leaf": ash_leaf, "dead_bark": dead_bark, "candle": candle,
		"lantern": lantern, "cyan": cyan, "glass_amber": glass_amber, "glass_red": glass_red,
		"glass_blue": glass_blue, "books": books,
	}


static func _glow(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.7
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


static func _build_dusk(parent: Node3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.13, 0.11, 0.24)
	sky_mat.sky_horizon_color = Color(0.92, 0.46, 0.26)
	sky_mat.ground_bottom_color = Color(0.05, 0.04, 0.05)
	sky_mat.ground_horizon_color = Color(0.46, 0.24, 0.18)
	sky_mat.sky_curve = 0.16
	sky_mat.sun_angle_max = 4.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Brighter twilight ambient so the shaded half of each courtyard still reads.
	env.ambient_light_color = Color(0.38, 0.31, 0.37)
	env.ambient_light_energy = 1.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.44, 0.30, 0.30)
	env.fog_density = 0.0036
	env.fog_sky_affect = 0.35
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.tonemap_white = 5.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.03
	env.adjustment_saturation = 1.06
	var we := WorldEnvironment.new()
	we.name = "CitadelDusk"
	we.environment = env
	parent.add_child(we)

	# Low sun sinking in the west, throwing long amber shadows down the courtyard.
	var sun := DirectionalLight3D.new()
	sun.name = "DuskSun"
	sun.light_color = Color(1.0, 0.62, 0.38)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 0.9
	sun.shadow_blur = 0.75
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.42
	sun.directional_shadow_blend_splits = true
	sun.rotation_degrees = Vector3(-17.0, -62.0, 0.0)
	parent.add_child(sun)
	var sky_fill := DirectionalLight3D.new()
	sky_fill.name = "TwilightFill"
	sky_fill.light_color = Color(0.48, 0.52, 0.86)
	sky_fill.light_energy = 0.28
	sky_fill.rotation_degrees = Vector3(-60.0, 120.0, 0.0)
	parent.add_child(sky_fill)


# ---------------------------------------------------------------- shared pieces

## A wall running along x at depth z, with doorway openings [x0, x1, height].
static func _wall_x(parent: Node3D, z: float, x0: float, x1: float, h: float, thick: float, mat: Material, openings: Array = []) -> void:
	var cuts: Array = openings.duplicate()
	cuts.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var cur := x0
	for o in cuts:
		var oa := float(o[0])
		var ob := float(o[1])
		var oh := float(o[2])
		if oa > cur + 0.01:
			_SP._solid_box(parent, Vector3(oa - cur, h, thick), Vector3((cur + oa) * 0.5, h * 0.5, z), mat)
		_SP._solid_box(parent, Vector3(ob - oa, h - oh, thick), Vector3((oa + ob) * 0.5, oh + (h - oh) * 0.5, z), mat)
		cur = ob
	if x1 > cur + 0.01:
		_SP._solid_box(parent, Vector3(x1 - cur, h, thick), Vector3((cur + x1) * 0.5, h * 0.5, z), mat)


static func _wall_z(parent: Node3D, x: float, z0: float, z1: float, h: float, thick: float, mat: Material) -> void:
	_SP._solid_box(parent, Vector3(thick, h, absf(z1 - z0)), Vector3(x, h * 0.5, (z0 + z1) * 0.5), mat)


## An iron portcullis over a doorway. Starts raised (passable); the alarm drops it.
static func _portcullis(parent: Node3D, cx: float, z: float, width: float, height: float, mats: Dictionary, gates: Array[StaticBody3D]) -> void:
	var sb := StaticBody3D.new()
	sb.name = "AlarmPortcullis"
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = Vector3(cx, GATE_RAISE, z)
	parent.add_child(sb)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, 0.3)
	col.shape = shape
	col.position.y = height * 0.5
	sb.add_child(col)
	var bars := int(round(width / 0.32))
	for i in bars + 1:
		var bx := -width * 0.5 + float(i) * width / float(bars)
		_SP._vis_box(sb, Vector3(0.07, height, 0.07), Vector3(bx, height * 0.5, 0.0), mats["iron"])
	for k in 4:
		_SP._vis_box(sb, Vector3(width, 0.08, 0.09), Vector3(0.0, 0.25 + float(k) * (height - 0.4) / 3.0, 0.0), mats["iron"])
	for i in bars + 1:
		var bx2 := -width * 0.5 + float(i) * width / float(bars)
		_SP._vis_box(sb, Vector3(0.05, 0.22, 0.05), Vector3(bx2, -0.1, 0.0), mats["iron"])
	gates.append(sb)


## A studded oak door set into a wall, with a small lantern reinforcements light up.
static func _oak_door(parent: Node3D, pos: Vector3, facing: Vector3, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var door := Node3D.new()
	door.name = "OakDoor"
	door.position = pos
	door.rotation.y = atan2(facing.x, facing.z)
	parent.add_child(door)
	_SP._vis_box(door, Vector3(1.6, 2.6, 0.12), Vector3(0.0, 1.3, 0.06), mats["dark_wood"])
	for by in [0.5, 1.3, 2.1]:
		_SP._vis_box(door, Vector3(1.64, 0.08, 0.05), Vector3(0.0, by, 0.14), mats["iron"])
	_SP._vis_box(door, Vector3(2.0, 0.3, 0.3), Vector3(0.0, 2.78, 0.12), mats["stone"])
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(0.4, 0.22, 0.10)
	lamp.roughness = 0.7
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.56, 0.24)
	lamp.emission_energy_multiplier = 0.4
	_SP._vis_box(door, Vector3(0.18, 0.26, 0.18), Vector3(0.95, 2.2, 0.22), lamp)
	lamps.append({"pos": pos + facing * 1.2, "mat": lamp})


static func _torch(parent: Node3D, pos: Vector3, mats: Dictionary, light_energy: float = 1.6) -> void:
	_SP._vis_cyl(parent, 0.05, 0.04, 0.6, pos, mats["dark_wood"])
	_SP._vis_sphere(parent, 0.12, pos + Vector3(0.0, 0.38, 0.0), mats["lantern"])
	if light_energy > 0.0:
		_SP._add_omni(parent, pos + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.6, 0.3), light_energy, 9.0)


static func _lamp_post(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	_SP._solid_cyl(parent, 0.09, 0.12, 2.6, pos + Vector3(0.0, 1.3, 0.0), mats["iron"])
	_SP._vis_box(parent, Vector3(0.34, 0.42, 0.34), pos + Vector3(0.0, 2.8, 0.0), mats["lantern"])
	_SP._add_omni(parent, pos + Vector3(0.0, 2.9, 0.0), Color(1.0, 0.62, 0.32), 1.4, 10.0)


static func _dead_tree(parent: Node3D, pos: Vector3, mats: Dictionary, h: float = 5.0) -> void:
	_SP._solid_cyl(parent, 0.22, 0.38, h, pos + Vector3(0.0, h * 0.5, 0.0), mats["dead_bark"])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 31.0 + pos.z * 7.0)
	for i in 5:
		var br := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.03
		m.bottom_radius = 0.1
		m.height = rng.randf_range(1.4, 2.4)
		m.material = mats["dead_bark"]
		br.mesh = m
		var ang := rng.randf_range(0.0, TAU)
		br.position = pos + Vector3(cos(ang) * 0.5, h * rng.randf_range(0.6, 0.95), sin(ang) * 0.5)
		br.rotation = Vector3(sin(ang) * 0.9, 0.0, -cos(ang) * 0.9)
		parent.add_child(br)


static func _crate_stack(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	_SP._solid_box(parent, Vector3(1.2, 1.2, 1.2), pos + Vector3(0.0, 0.6, 0.0), mats["wood"])
	_SP._solid_box(parent, Vector3(1.0, 1.0, 1.0), pos + Vector3(1.1, 0.5, 0.2), mats["wood"])
	_SP._vis_box(parent, Vector3(0.9, 0.9, 0.9), pos + Vector3(0.1, 1.65, -0.05), mats["wood"])


static func _cart(parent: Node3D, pos: Vector3, rot_y: float, mats: Dictionary) -> void:
	var c := Node3D.new()
	c.position = pos
	c.rotation.y = rot_y
	parent.add_child(c)
	_SP._solid_box(c, Vector3(1.8, 1.0, 3.2), Vector3(0.0, 0.85, 0.0), mats["wood"])
	_SP._vis_box(c, Vector3(1.6, 0.5, 3.0), Vector3(0.0, 1.55, 0.0), mats["ash_leaf"])
	for sx in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.55
		wm.bottom_radius = 0.55
		wm.height = 0.12
		wm.material = mats["dark_wood"]
		w.mesh = wm
		w.position = Vector3(sx * 0.98, 0.55, 0.6)
		w.rotation.z = PI * 0.5
		c.add_child(w)


# ---------------------------------------------------------------- 1. Ash Road

static func _build_ash_road(level: Node3D, mats: Dictionary, lamps: Array[Dictionary], gates: Array[StaticBody3D]) -> void:
	var road := Node3D.new()
	road.name = "AshRoad"
	level.add_child(road)
	# Rock cliffs pin the road in.
	for sx in [-1.0, 1.0]:
		_SP._solid_box(road, Vector3(3.0, 9.0, 44.0), Vector3(sx * 21.0, 4.5, 94.0), mats["rock"])
		for i in 6:
			_SP._vis_sphere(road, 2.2 + float(i % 3) * 0.6, Vector3(sx * (19.2 - float(i % 2) * 0.6), 1.2 + float(i % 3) * 1.6, 78.0 + float(i) * 6.4), mats["rock"])
	_SP._solid_box(road, Vector3(46.0, 9.0, 3.0), Vector3(0.0, 4.5, 116.0), mats["rock"])
	# Worn track up to the gate.
	_SP._vis_box(road, Vector3(5.5, 0.02, 40.0), Vector3(0.0, 0.01, 94.0), mats["flag"])
	for t in [Vector3(-12.0, 0.0, 100.0), Vector3(13.5, 0.0, 91.0), Vector3(-8.5, 0.0, 84.5), Vector3(15.0, 0.0, 106.0), Vector3(-16.5, 0.0, 109.0)]:
		_dead_tree(road, t, mats, 5.5)
	# Cover on the approach.
	_cart(road, Vector3(6.2, 0.0, 98.0), 0.35, mats)
	for b in [Vector3(-5.8, 0.0, 92.0), Vector3(10.4, 0.0, 82.0), Vector3(-13.2, 0.0, 84.0), Vector3(3.2, 0.0, 86.5)]:
		_SP._solid_cyl(road, 0.9, 1.2, 1.3, b + Vector3(0.0, 0.65, 0.0), mats["rock"])
	# Old graveyard by the west wall: low stones to creep between.
	for gi in 9:
		var gp := Vector3(-16.0 + float(gi % 3) * 2.0, 0.0, 104.0 - floorf(float(gi) / 3.0) * 3.0)
		_SP._solid_box(road, Vector3(0.7, 1.0, 0.25), gp + Vector3(0.0, 0.5, 0.0), mats["dark_stone"])
	for lp in [Vector3(-4.0, 0.0, 101.0), Vector3(4.0, 0.0, 101.0), Vector3(-4.0, 0.0, 79.5), Vector3(4.0, 0.0, 79.5)]:
		_lamp_post(road, lp, mats)

	# Outer curtain wall: main gate (guarded) and the west postern (the quiet way in).
	_wall_x(level, 72.0, -22.0, 22.0, WALL_H, 2.4, mats["stone"], [[-3.0, 3.0, 5.2], [-16.6, -14.4, 2.7]])
	for i in 22:
		var cx := -21.0 + float(i) * 2.0
		_SP._vis_box(level, Vector3(1.1, 1.0, 2.6), Vector3(cx, WALL_H + 0.5, 72.0), mats["stone"])
	for sx in [-1.0, 1.0]:
		_SP._solid_box(level, Vector3(3.4, 13.0, 3.6), Vector3(sx * 4.9, 6.5, 72.4), mats["stone"])
		_SP._vis_box(level, Vector3(3.8, 0.5, 4.0), Vector3(sx * 4.9, 13.2, 72.4), mats["dark_stone"])
		_torch(level, Vector3(sx * 3.3, 3.1, 74.4), mats)
	# The main portcullis is up (it's an open gate at dusk) — purely visual.
	for i in 18:
		_SP._vis_box(level, Vector3(0.07, 2.2, 0.07), Vector3(-2.8 + float(i) * 0.33, 6.3, 72.0), mats["iron"])
	_portcullis(level, -15.5, 72.0, 2.2, 2.7, mats, gates)
	_torch(level, Vector3(-17.2, 2.4, 73.4), mats, 0.6)
	for ex in [-10.0, 10.0]:
		_oak_door(level, Vector3(ex, 0.0, 73.25), Vector3(0.0, 0.0, 1.0), mats, lamps)


# ---------------------------------------------------------------- 2. Courtyard

static func _build_courtyard(level: Node3D, mats: Dictionary, lamps: Array[Dictionary], gates: Array[StaticBody3D]) -> Node3D:
	var yard := Node3D.new()
	yard.name = "OuterCourtyard"
	level.add_child(yard)
	_SP._vis_box(yard, Vector3(40.0, 0.02, 40.0), Vector3(0.0, 0.01, 52.0), mats["flag"])
	# Outer side walls.
	for sx in [-1.0, 1.0]:
		_wall_z(yard, sx * 20.6, 31.0, 71.0, WALL_H, 1.2, mats["stone"])
	# Arcades: columns along both sides with a roof walk; deep shadow underneath.
	for sx in [-1.0, 1.0]:
		var z := 68.0
		while z > 37.0:
			if not (sx > 0.0 and z < 41.0):
				_SP._solid_cyl(yard, 0.34, 0.4, 4.8, Vector3(sx * 14.5, 2.4, z), mats["stone"])
				_SP._vis_box(yard, Vector3(0.9, 0.3, 0.9), Vector3(sx * 14.5, 4.85, z), mats["stone"])
			z -= 4.6
		var roof_len := 38.0 if sx < 0.0 else 30.0
		var roof_z := 51.0 if sx < 0.0 else 55.0
		_SP._vis_box(yard, Vector3(6.6, 0.5, roof_len), Vector3(sx * 17.6, 5.2, roof_z), mats["dark_stone"])
		_SP._vis_box(yard, Vector3(0.5, 1.3, roof_len), Vector3(sx * 14.4, 4.4, roof_z), mats["stone"])
	# Well at the centre.
	_SP._solid_cyl(yard, 1.4, 1.5, 1.0, Vector3(0.0, 0.5, 54.0), mats["stone"], 28)
	_SP._vis_cyl(yard, 1.2, 1.2, 0.05, Vector3(0.0, 0.96, 54.0), mats["iron"], 28)
	for wx in [-1.2, 1.2]:
		_SP._vis_box(yard, Vector3(0.18, 2.6, 0.18), Vector3(wx, 2.2, 54.0), mats["dark_wood"])
	_SP._vis_box(yard, Vector3(3.2, 0.14, 1.8), Vector3(0.0, 3.5, 54.0), mats["dark_wood"])
	# The ash tree the citadel is named for.
	_dead_tree(yard, Vector3(-6.5, 0.0, 60.0), mats, 7.0)
	_dead_tree(yard, Vector3(-6.1, 0.0, 60.4), mats, 5.2)
	_SP._vis_cyl(yard, 2.4, 2.6, 0.3, Vector3(-6.5, 0.15, 60.0), mats["dark_stone"], 28)
	# Cover clutter.
	_cart(yard, Vector3(8.0, 0.0, 64.0), 1.2, mats)
	_crate_stack(yard, Vector3(-10.0, 0.0, 44.0), mats)
	_crate_stack(yard, Vector3(7.5, 0.0, 45.0), mats)
	for bp in [Vector3(4.6, 0.0, 49.0), Vector3(5.4, 0.0, 49.8), Vector3(-3.4, 0.0, 67.0)]:
		_SP._solid_cyl(yard, 0.42, 0.42, 1.0, bp + Vector3(0.0, 0.5, 0.0), mats["wood"])
	for tp in [Vector3(-14.1, 3.0, 58.0), Vector3(14.1, 3.0, 47.0), Vector3(-14.1, 3.0, 40.0), Vector3(14.1, 3.0, 64.0)]:
		_torch(yard, tp, mats, 1.1)
	for d in [[Vector3(-20.0, 0.0, 48.0), Vector3(1.0, 0.0, 0.0)], [Vector3(20.0, 0.0, 62.0), Vector3(-1.0, 0.0, 0.0)], [Vector3(-6.0, 0.0, 33.0), Vector3(0.0, 0.0, 1.0)]]:
		_oak_door(yard, d[0] as Vector3, d[1] as Vector3, mats, lamps)

	# Bell tower in the north-east corner.
	_SP._solid_box(yard, Vector3(6.4, 18.0, 6.4), Vector3(17.2, 9.0, 35.8), mats["stone"])
	_SP._vis_box(yard, Vector3(7.0, 0.6, 7.0), Vector3(17.2, 18.3, 35.8), mats["dark_stone"])
	for cx in [-2.8, 2.8]:
		for cz in [-2.8, 2.8]:
			_SP._vis_box(yard, Vector3(0.7, 5.0, 0.7), Vector3(17.2 + cx, 21.1, 35.8 + cz), mats["stone"])
	_SP._vis_box(yard, Vector3(7.0, 0.5, 7.0), Vector3(17.2, 23.8, 35.8), mats["dark_stone"])
	var spire := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.0
	sm.bottom_radius = 4.6
	sm.height = 6.0
	sm.radial_segments = 4
	sm.material = mats["dark_stone"]
	spire.mesh = sm
	spire.position = Vector3(17.2, 27.0, 35.8)
	spire.rotation.y = PI * 0.25
	yard.add_child(spire)
	var bell := Node3D.new()
	bell.name = "AlarmBell"
	bell.position = Vector3(17.2, 23.2, 35.8)
	yard.add_child(bell)
	_SP._vis_box(bell, Vector3(0.2, 0.5, 0.2), Vector3(0.0, -0.25, 0.0), mats["iron"])
	_SP._vis_cyl(bell, 0.5, 1.15, 1.7, Vector3(0.0, -1.3, 0.0), mats["brass"], 28)
	_SP._vis_sphere(bell, 0.22, Vector3(0.0, -2.1, 0.0), mats["iron"])
	_SP._add_omni(yard, Vector3(17.2, 21.0, 35.8), Color(1.0, 0.6, 0.3), 1.0, 10.0)

	# Chapel facade at z 32: great doors (centre) and the west cloister arch (side route).
	_wall_x(level, 32.0, -21.0, 21.0, 12.0, 2.0, mats["stone"], [[-2.5, 2.5, 4.6], [-18.8, -16.4, 2.7]])
	_SP._vis_cyl(level, 2.2, 2.2, 0.2, Vector3(0.0, 8.0, 33.05), mats["glass_amber"], 32).rotation.x = PI * 0.5
	_SP._vis_cyl(level, 2.5, 2.5, 0.16, Vector3(0.0, 8.0, 33.0), mats["stone"], 32).rotation.x = PI * 0.5
	for sx in [-1.0, 1.0]:
		_SP._vis_box(level, Vector3(0.24, 4.6, 0.14), Vector3(sx * 1.35, 2.3, 33.15), mats["dark_wood"])
		_torch(level, Vector3(sx * 3.4, 3.0, 33.2), mats, 1.2)
	_portcullis(level, -17.6, 32.0, 2.4, 2.7, mats, gates)
	return bell


# ---------------------------------------------------------------- 3. Chapel nave

static func _build_nave(level: Node3D, mats: Dictionary, lamps: Array[Dictionary], gates: Array[StaticBody3D]) -> void:
	var nave := Node3D.new()
	nave.name = "ChapelNave"
	level.add_child(nave)
	_SP._vis_box(nave, Vector3(26.0, 0.02, 46.0), Vector3(0.0, 0.01, 9.0), mats["nave_floor"])
	_SP._vis_box(nave, Vector3(3.0, 0.025, 38.0), Vector3(0.0, 0.015, 11.0), mats["velvet"])
	# East wall is solid masonry out to the boundary; west wall has a doorway onto the
	# hidden cloister passage.
	_SP._solid_box(nave, Vector3(8.0, 12.0, 46.0), Vector3(17.0, 6.0, 9.0), mats["stone"])
	_SP._solid_box(nave, Vector3(1.2, 12.0, 19.0), Vector3(-13.0, 6.0, 21.5), mats["stone"])
	_SP._solid_box(nave, Vector3(1.2, 12.0, 22.0), Vector3(-13.0, 6.0, -2.0), mats["stone"])
	_SP._solid_box(nave, Vector3(1.2, 9.0, 3.0), Vector3(-13.0, 7.5, 10.5), mats["stone"])
	# Roofs.
	_SP._vis_box(nave, Vector3(26.0, 0.6, 46.0), Vector3(0.0, 12.0, 9.0), mats["dark_stone"])
	_SP._vis_box(nave, Vector3(7.4, 0.4, 46.0), Vector3(-16.8, 6.2, 9.0), mats["dark_stone"])
	_SP._solid_box(nave, Vector3(1.0, 6.4, 46.0), Vector3(-20.6, 3.2, 9.0), mats["stone"])
	# Pillars.
	var pz := 26.0
	while pz > -8.0:
		for sx in [-1.0, 1.0]:
			_SP._solid_cyl(nave, 0.55, 0.62, 11.6, Vector3(sx * 7.0, 5.8, pz), mats["stone"], 28)
		pz -= 6.0
	# Pews (low cover).
	var rz := 25.0
	while rz > 3.0:
		for sx in [-1.0, 1.0]:
			_SP._solid_box(nave, Vector3(4.4, 0.9, 0.55), Vector3(sx * 3.7, 0.45, rz), mats["dark_wood"])
			_SP._vis_box(nave, Vector3(4.4, 0.5, 0.1), Vector3(sx * 3.7, 1.1, rz + 0.25), mats["dark_wood"])
		rz -= 3.0
	# Altar and candles.
	_SP._solid_box(nave, Vector3(3.6, 1.15, 1.3), Vector3(0.0, 0.575, -7.0), mats["stone"])
	_SP._vis_box(nave, Vector3(3.8, 0.05, 1.5), Vector3(0.0, 1.18, -7.0), mats["velvet"])
	for cx in [-1.4, -0.7, 0.7, 1.4]:
		_SP._vis_cyl(nave, 0.05, 0.05, 0.36, Vector3(cx, 1.38, -7.0), mats["candle"])
	for cs in [-1.0, 1.0]:
		var cb := Vector3(cs * 4.2, 0.0, -6.0)
		_SP._vis_cyl(nave, 0.06, 0.18, 1.8, cb + Vector3(0.0, 0.9, 0.0), mats["brass"])
		for k in 3:
			_SP._vis_cyl(nave, 0.04, 0.04, 0.3, cb + Vector3(-0.3 + float(k) * 0.3, 1.95, 0.0), mats["candle"])
		_SP._add_omni(nave, cb + Vector3(0.0, 2.4, 0.0), Color(1.0, 0.68, 0.36), 2.2, 11.0)
	# Stained glass along both walls and behind the altar.
	var glasses := ["glass_amber", "glass_red", "glass_blue"]
	var wi := 0
	var wz := 23.0
	while wz > -8.0:
		_SP._vis_box(nave, Vector3(0.08, 3.4, 1.4), Vector3(12.95, 6.6, wz), mats[glasses[wi % 3]])
		_SP._vis_box(nave, Vector3(0.08, 3.4, 1.4), Vector3(-12.35, 6.6, wz), mats[glasses[(wi + 1) % 3]])
		wi += 1
		wz -= 6.0
	_SP._vis_box(nave, Vector3(3.0, 5.0, 0.08), Vector3(0.0, 6.6, -12.9), mats["glass_amber"])
	_SP._add_omni(nave, Vector3(0.0, 6.0, -10.0), Color(1.0, 0.62, 0.34), 1.6, 14.0)
	_SP._add_omni(nave, Vector3(0.0, 7.0, 16.0), Color(0.9, 0.55, 0.40), 1.4, 18.0)
	_SP._add_omni(nave, Vector3(0.0, 7.0, 4.0), Color(0.9, 0.55, 0.40), 1.0, 14.0)
	# Hidden west passage: dim, a couple of torches.
	_torch(nave, Vector3(-19.9, 2.6, 18.0), mats, 0.7)
	_torch(nave, Vector3(-19.9, 2.6, -4.0), mats, 0.7)
	for cr in [Vector3(-18.4, 0.0, 6.0), Vector3(-15.6, 0.0, -9.5)]:
		_SP._solid_box(nave, Vector3(1.1, 1.0, 1.1), cr + Vector3(0.0, 0.5, 0.0), mats["wood"])
	for d in [[Vector3(12.95, 0.0, 18.0), Vector3(-1.0, 0.0, 0.0)], [Vector3(12.95, 0.0, -2.0), Vector3(-1.0, 0.0, 0.0)], [Vector3(6.0, 0.0, -13.0), Vector3(0.0, 0.0, 1.0)]]:
		_oak_door(nave, d[0] as Vector3, d[1] as Vector3, mats, lamps)
	# North wall: door behind the altar, and the passage's portcullis.
	_wall_x(level, -14.0, -21.0, 21.0, 12.0, 2.0, mats["stone"], [[-2.0, 2.0, 3.6], [-18.8, -16.4, 2.7]])
	_portcullis(level, -17.6, -14.0, 2.4, 2.7, mats, gates)


# ---------------------------------------------------------------- 4. Scriptorium

static func _build_scriptorium(level: Node3D, mats: Dictionary, lamps: Array[Dictionary], gates: Array[StaticBody3D]) -> void:
	var lib := Node3D.new()
	lib.name = "Scriptorium"
	level.add_child(lib)
	_SP._vis_box(lib, Vector3(36.0, 0.02, 40.0), Vector3(0.0, 0.01, -34.0), mats["dark_wood"])
	for sx in [-1.0, 1.0]:
		_wall_z(lib, sx * 18.6, -13.0, -55.0, 9.0, 1.2, mats["stone"])
		_SP._solid_box(lib, Vector3(2.6, 9.0, 42.0), Vector3(sx * 20.6, 4.5, -34.0), mats["stone"])
	_SP._vis_box(lib, Vector3(38.0, 0.6, 42.0), Vector3(0.0, 9.0, -34.0), mats["dark_stone"])
	# Bookshelf maze: tall shelves break sight lines across the hall.
	var rows := [
		[-20.0, [[-15.0, -7.0], [-3.0, 5.0], [9.0, 15.5]]],
		[-27.0, [[-12.5, -3.0], [3.0, 12.5]]],
		[-34.0, [[-15.5, -8.0], [-4.0, 4.0], [8.0, 15.5]]],
		[-41.0, [[-12.5, -2.0], [2.0, 12.5]]],
		[-48.0, [[-15.5, -6.0], [6.0, 15.5]]],
	]
	var bi := 0
	for row in rows:
		var rzv := float(row[0])
		for seg in (row[1] as Array):
			var a := float(seg[0])
			var b := float(seg[1])
			_shelf(lib, Vector3((a + b) * 0.5, 0.0, rzv), b - a, mats, bi)
			bi += 1
	# Reading desks with candles in the aisles.
	for dp in [Vector3(-9.0, 0.0, -23.6), Vector3(9.5, 0.0, -30.5), Vector3(-6.5, 0.0, -37.5), Vector3(0.0, 0.0, -44.6), Vector3(10.5, 0.0, -51.0)]:
		_SP._solid_box(lib, Vector3(2.0, 0.8, 0.9), dp + Vector3(0.0, 0.4, 0.0), mats["wood"])
		_SP._vis_box(lib, Vector3(0.5, 0.06, 0.4), dp + Vector3(-0.3, 0.83, 0.0), mats["books"][1])
		_SP._vis_cyl(lib, 0.04, 0.04, 0.24, dp + Vector3(0.6, 0.92, 0.0), mats["candle"])
		_SP._add_omni(lib, dp + Vector3(0.0, 1.4, 0.0), Color(1.0, 0.66, 0.34), 0.9, 5.5)
	# A few hanging lanterns; the stacks stay dark.
	for lp in [Vector3(0.0, 6.2, -17.5), Vector3(-10.0, 6.2, -31.0), Vector3(10.0, 6.2, -38.0), Vector3(0.0, 6.2, -51.0)]:
		_SP._vis_cyl(lib, 0.02, 0.02, 2.8, lp + Vector3(0.0, 1.6, 0.0), mats["iron"])
		_SP._vis_box(lib, Vector3(0.36, 0.48, 0.36), lp, mats["lantern"])
		_SP._add_omni(lib, lp + Vector3(0.0, -0.5, 0.0), Color(1.0, 0.62, 0.32), 1.1, 9.0)
	for d in [[Vector3(-18.0, 0.0, -30.0), Vector3(1.0, 0.0, 0.0)], [Vector3(18.0, 0.0, -40.0), Vector3(-1.0, 0.0, 0.0)], [Vector3(-18.0, 0.0, -47.0), Vector3(1.0, 0.0, 0.0)]]:
		_oak_door(lib, d[0] as Vector3, d[1] as Vector3, mats, lamps)
	# North wall: the iron vault door (centre) and a clerk's hatch (side route).
	_wall_x(level, -54.0, -21.0, 21.0, 9.0, 2.0, mats["dark_stone"], [[-2.2, 2.2, 3.4], [10.6, 13.0, 2.6]])
	for sx in [-1.0, 1.0]:
		_SP._vis_box(level, Vector3(0.3, 3.6, 0.3), Vector3(sx * 2.35, 1.8, -52.9), mats["iron"])
	_SP._vis_box(level, Vector3(5.0, 0.3, 0.3), Vector3(0.0, 3.55, -52.9), mats["iron"])
	_portcullis(level, 11.8, -54.0, 2.4, 2.6, mats, gates)


static func _shelf(parent: Node3D, center: Vector3, length: float, mats: Dictionary, seed_i: int) -> void:
	_SP._solid_box(parent, Vector3(length, 3.8, 0.8), center + Vector3(0.0, 1.9, 0.0), mats["dark_wood"])
	var books: Array = mats["books"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + seed_i
	for side in [-1.0, 1.0]:
		for shelf_i in 4:
			var y := 0.45 + float(shelf_i) * 0.85
			var x := -length * 0.5 + 0.15
			while x < length * 0.5 - 0.3:
				var w := rng.randf_range(0.5, 1.4)
				w = minf(w, length * 0.5 - 0.15 - x)
				var hgt := rng.randf_range(0.42, 0.62)
				_SP._vis_box(parent, Vector3(w - 0.04, hgt, 0.1), center + Vector3(x + w * 0.5, y + hgt * 0.5, side * 0.42), books[rng.randi() % books.size()])
				x += w + rng.randf_range(0.0, 0.25)


# ---------------------------------------------------------------- 5. Archive vault

static func _build_vault(level: Node3D, mats: Dictionary, lamps: Array[Dictionary], gates: Array[StaticBody3D]) -> Dictionary:
	var vault := Node3D.new()
	vault.name = "ArchiveVault"
	level.add_child(vault)
	_SP._vis_box(vault, Vector3(28.0, 0.02, 38.0), Vector3(0.0, 0.01, -73.0), mats["vault_floor"])
	for sx in [-1.0, 1.0]:
		_wall_z(vault, sx * 14.6, -55.0, -92.0, 8.0, 1.2, mats["dark_stone"])
		_SP._solid_box(vault, Vector3(6.4, 8.0, 38.0), Vector3(sx * 18.4, 4.0, -73.0), mats["dark_stone"])
	_SP._vis_box(vault, Vector3(30.0, 0.6, 38.0), Vector3(0.0, 8.0, -73.0), mats["dark_stone"])
	# Walls of brass deposit boxes.
	for sx in [-1.0, 1.0]:
		var bz := -57.5
		while bz > -89.5:
			for by in 5:
				_SP._vis_box(vault, Vector3(0.06, 0.62, 0.9), Vector3(sx * 13.95, 0.8 + float(by) * 0.72, bz), mats["brass"])
			bz -= 1.0
	# Pillars and counting tables (cover).
	for pp in [Vector3(-8.0, 0.0, -63.0), Vector3(8.0, 0.0, -63.0), Vector3(-8.0, 0.0, -83.0), Vector3(8.0, 0.0, -83.0)]:
		_SP._solid_cyl(vault, 0.6, 0.7, 7.6, pp + Vector3(0.0, 3.8, 0.0), mats["stone"], 28)
	for tp in [Vector3(-4.5, 0.0, -61.5), Vector3(4.8, 0.0, -85.0), Vector3(-10.4, 0.0, -75.0), Vector3(10.2, 0.0, -71.0)]:
		_SP._solid_box(vault, Vector3(2.4, 0.9, 1.2), tp + Vector3(0.0, 0.45, 0.0), mats["wood"])
		_SP._vis_box(vault, Vector3(0.6, 0.3, 0.4), tp + Vector3(0.4, 1.05, 0.0), mats["brass"])
	# Cipher pedestal.
	var cipher_pos := Vector3(0.0, 0.45, -73.0)
	_SP._solid_cyl(vault, 0.75, 0.9, 1.1, Vector3(0.0, 0.55, -73.0), mats["stone"], 28)
	_SP._vis_cyl(vault, 1.6, 1.6, 0.03, Vector3(0.0, 0.03, -73.0), mats["brass"], 32)
	var cipher := Node3D.new()
	cipher.name = "Cipher"
	cipher.position = Vector3(0.0, 1.3, -73.0)
	vault.add_child(cipher)
	_SP._vis_box(cipher, Vector3(0.42, 0.14, 0.32), Vector3.ZERO, mats["brass"])
	_SP._vis_cyl(cipher, 0.12, 0.12, 0.05, Vector3(0.0, 0.1, 0.0), mats["cyan"], 24)
	var beacon := StandardMaterial3D.new()
	beacon.albedo_color = Color(0.3, 0.85, 1.0, 0.5)
	beacon.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beacon.emission_enabled = true
	beacon.emission = Color(0.3, 0.85, 1.0)
	beacon.emission_energy_multiplier = 2.0
	beacon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_SP._vis_cyl(vault, 0.95, 0.95, 0.04, Vector3(0.0, 1.13, -73.0), beacon, 32)
	_SP._add_omni(vault, Vector3(0.0, 2.6, -73.0), Color(0.4, 0.85, 1.0), 1.6, 8.0)
	for lp in [Vector3(-6.0, 5.8, -60.0), Vector3(6.0, 5.8, -60.0), Vector3(-6.0, 5.8, -86.0), Vector3(6.0, 5.8, -86.0)]:
		_SP._vis_box(vault, Vector3(0.4, 0.4, 0.4), lp, mats["lantern"])
		_SP._add_omni(vault, lp + Vector3(0.0, -0.4, 0.0), Color(1.0, 0.62, 0.34), 1.8, 13.0)
	# Gas vents low on the walls.
	var vents: Array[Vector3] = []
	for vz in [-60.0, -73.0, -86.0]:
		for sx in [-1.0, 1.0]:
			var vp := Vector3(sx * 13.9, 0.5, vz)
			_SP._vis_box(vault, Vector3(0.1, 0.7, 1.4), vp, mats["iron"])
			for k in 4:
				_SP._vis_box(vault, Vector3(0.12, 0.06, 1.3), vp + Vector3(0.0, -0.25 + float(k) * 0.17, 0.0), mats["dark_stone"])
			vents.append(vp)
	for d in [[Vector3(-14.0, 0.0, -68.0), Vector3(1.0, 0.0, 0.0)], [Vector3(14.0, 0.0, -80.0), Vector3(-1.0, 0.0, 0.0)]]:
		_oak_door(vault, d[0] as Vector3, d[1] as Vector3, mats, lamps)
	# Far wall: the great round vault door the rival comes through.
	_wall_x(level, -91.0, -15.2, 15.2, 8.0, 1.6, mats["dark_stone"], [[-2.4, 2.4, 3.8]])
	_SP._solid_box(level, Vector3(7.0, 8.0, 1.0), Vector3(0.0, 4.0, -98.5), mats["dark_stone"])
	for sx in [-1.0, 1.0]:
		_SP._solid_box(level, Vector3(1.0, 8.0, 7.0), Vector3(sx * 3.0, 4.0, -95.0), mats["dark_stone"])
	_SP._vis_box(level, Vector3(5.0, 0.4, 7.0), Vector3(0.0, 4.0, -95.0), mats["dark_stone"])
	var door := StaticBody3D.new()
	door.name = "VaultDoor"
	door.collision_layer = 1
	door.collision_mask = 0
	door.position = Vector3(0.0, 0.0, -90.0)
	level.add_child(door)
	var dcol := CollisionShape3D.new()
	var dshape := BoxShape3D.new()
	dshape.size = Vector3(4.8, 3.8, 0.6)
	dcol.shape = dshape
	dcol.position.y = 1.9
	door.add_child(dcol)
	var disc := _SP._vis_cyl(door, 2.1, 2.1, 0.5, Vector3(0.0, 1.9, 0.0), mats["brass"], 40)
	disc.rotation.x = PI * 0.5
	var hub := _SP._vis_cyl(door, 0.5, 0.5, 0.3, Vector3(0.0, 1.9, 0.4), mats["iron"], 32)
	hub.rotation.x = PI * 0.5
	for k in 6:
		var spoke := _SP._vis_box(door, Vector3(0.12, 1.7, 0.12), Vector3(0.0, 1.9, 0.5), mats["iron"])
		spoke.rotation.z = float(k) * PI / 6.0
	return {"cipher_pos": cipher_pos, "cipher_node": cipher, "beacon_mat": beacon, "vault_door": door, "vents": vents}


# ---------------------------------------------------------------- the rival

## The other stasis agent: Nocturne's build, but in white with an ice-blue trim.
static func build_rival(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "Rival"
	parent.add_child(root)
	var body := Node3D.new()
	root.add_child(body)
	var parts := _PropUtil.build_player_body(body, "pistol", {
		"coat_color": Color(0.80, 0.82, 0.86),
		"trim_color": Color(0.30, 0.78, 0.95),
		"skin_color": Color(0.86, 0.80, 0.76),
		"hair_style": "swept",
		"hair_color": Color(0.82, 0.84, 0.88),
		"headgear": "none",
		"outfit_style": "trenchcoat",
	})
	parts["root"] = root
	parts["body"] = body
	return parts
