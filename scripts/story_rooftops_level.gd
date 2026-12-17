extends RefCounted

## MISSION 03 // MERIDIAN SKYLINE — a run across the rooftops at dawn.
## Laid out south (+z) to north (-z). A main line of six roofs climbs and drops toward the
## helipad, joined by boards and fire-escape stairs that guards can use too. Side buildings
## either touch the main roof at a different height (joined by a ladder) or sit across a
## gap: 5-7 m gaps are made for a time leap, never for a normal jump.
## The street is far below; falling triggers a stasis recall to the last solid roof.

const _TexGen := preload("res://scripts/tex_gen.gd")
const _SP := preload("res://scripts/story_penthouse_level.gd")

const LAYOUT_VERSION := 1
const STREET_Y := -32.0
const CURB_H := 0.45

## [name, x0, x1, z0, z1, roof y, wall material]
const BUILDINGS := [
	["B1", -14.0, 10.0, 96.0, 122.0, 0.0, "brick"],
	["B1E", 10.0, 22.0, 98.0, 120.0, 3.5, "concrete"],
	["B2", -16.0, 12.0, 64.0, 91.0, -2.0, "concrete"],
	["B2E", 12.0, 24.0, 68.0, 90.0, 1.0, "brick"],
	["B3", -12.0, 16.0, 32.0, 58.0, 3.0, "brick"],
	["B3W", -28.0, -12.0, 34.0, 56.0, -1.0, "concrete"],
	["B4", -18.0, 8.0, 0.0, 27.0, 3.0, "concrete"],
	["B4W", -30.0, -18.0, 4.0, 24.0, 6.0, "brick"],
	["B5", -10.0, 14.0, -34.0, -6.0, 7.0, "glass"],
	["B5E", 14.0, 28.0, -30.0, -8.0, 2.0, "concrete"],
	["B6", -14.0, 12.0, -70.0, -41.0, 4.0, "concrete"],
]


static func build(root: Node3D) -> Dictionary:
	var level := Node3D.new()
	level.name = "MeridianRooftops"
	root.add_child(level)
	_build_dawn(level)
	var mats := _make_palette()
	var lamps: Array[Dictionary] = []

	for b in BUILDINGS:
		_building(level, b, mats)
	_build_curbs(level, mats)
	_build_street_and_skyline(level, mats)

	# --- Crossings on the main line (walkable for everyone) -------------------------
	_span(level, -8.0, 96.4, 0.0, 90.6, -2.0, 2.0, mats, "board")
	_span(level, -9.5, 66.0, -2.0, 57.6, 3.0, 2.6, mats, "stairs")
	_span(level, 3.0, 32.4, 3.0, 26.6, 3.0, 2.0, mats, "board")
	_span(level, 5.3, 2.0, 3.0, -6.4, 7.0, 2.6, mats, "stairs")
	_span(level, -2.0, -33.6, 7.0, -41.4, 4.0, 2.2, mats, "board")

	# --- Ladders where buildings touch at different heights -------------------------
	var ladders: Array[Dictionary] = [
		{"pos": Vector3(10.0, 0.0, 110.0), "normal": Vector3(-1.0, 0.0, 0.0), "top": 3.5},
		{"pos": Vector3(12.0, -2.0, 82.0), "normal": Vector3(-1.0, 0.0, 0.0), "top": 1.0},
		{"pos": Vector3(-12.0, -1.0, 46.0), "normal": Vector3(-1.0, 0.0, 0.0), "top": 3.0},
		{"pos": Vector3(-18.0, 3.0, 16.0), "normal": Vector3(1.0, 0.0, 0.0), "top": 6.0},
		{"pos": Vector3(14.0, 2.0, -20.0), "normal": Vector3(1.0, 0.0, 0.0), "top": 7.0},
	]
	for l in ladders:
		_ladder(level, l, mats)

	# --- Roof furniture: cover, perches, access huts --------------------------------
	_dress_b1(level, mats, lamps)
	_dress_b2(level, mats, lamps)
	_dress_b3(level, mats, lamps)
	_dress_b4(level, mats, lamps)
	_dress_b5(level, mats, lamps)
	_dress_b6(level, mats, lamps)
	_facade_fire_escapes(level, mats)

	var encounters: Array[Dictionary] = [
		{
			"id": "landing", "prime_z": 999.0, "room_z": 999.0, "diff": 2,
			"posted": [
				{"pos": Vector3(-6.0, 0.1, 101.0), "kind": "rifleman", "look": Vector3(-6.0, 0.1, 88.0),
					"patrol": [Vector3(-6.0, 0.1, 101.0), Vector3(4.0, 0.1, 101.0), Vector3(4.0, 0.1, 106.0)]},
				{"pos": Vector3(5.0, 0.1, 99.0), "kind": "rifleman", "look": Vector3(-8.0, 0.1, 97.0)},
				{"pos": Vector3(16.0, 3.6, 103.0), "kind": "marksman", "look": Vector3(0.0, 0.1, 103.0)},
				{"pos": Vector3(-10.5, 0.1, 106.0), "kind": "rifleman", "look": Vector3(-10.5, 0.1, 97.0)},
			],
			"entries": [Vector3(-9.0, 0.1, 100.5), Vector3(17.2, 3.6, 115.0)],
			"waves": [
				{"after": 3.0, "max_alive": 4, "units": ["rifleman", "breacher"]},
				{"after": 12.0, "max_alive": 4, "units": ["rifleman", "grenadier"]},
			],
		},
		{
			"id": "billboard", "prime_z": 104.0, "room_z": 92.0, "diff": 2,
			"posted": [
				{"pos": Vector3(-4.0, -1.9, 84.0), "kind": "rifleman", "look": Vector3(-6.0, -1.9, 96.0),
					"patrol": [Vector3(-4.0, -1.9, 84.0), Vector3(6.0, -1.9, 84.0), Vector3(6.0, -1.9, 74.0), Vector3(-4.0, -1.9, 74.0)]},
				{"pos": Vector3(8.0, -1.9, 70.0), "kind": "rifleman", "look": Vector3(0.0, -1.9, 90.0)},
				{"pos": Vector3(-13.0, -1.9, 79.0), "kind": "breacher", "look": Vector3(-6.0, -1.9, 92.0)},
				{"pos": Vector3(19.0, 1.1, 80.0), "kind": "marksman", "look": Vector3(0.0, -1.9, 90.0)},
			],
			"entries": [Vector3(-10.0, -1.9, 68.5), Vector3(20.2, 1.1, 72.5)],
			"waves": [
				{"after": 4.0, "max_alive": 5, "units": ["rifleman", "breacher"]},
				{"after": 13.0, "max_alive": 4, "units": ["marksman", "rifleman"]},
				{"after": 22.0, "max_alive": 3, "units": ["grenadier"]},
			],
		},
		{
			"id": "gardens", "prime_z": 72.0, "room_z": 58.0, "diff": 3,
			"posted": [
				{"pos": Vector3(4.0, 3.1, 50.0), "kind": "rifleman", "look": Vector3(-9.0, 3.1, 60.0),
					"patrol": [Vector3(4.0, 3.1, 50.0), Vector3(12.0, 3.1, 50.0), Vector3(12.0, 3.1, 41.0), Vector3(4.0, 3.1, 41.0)]},
				{"pos": Vector3(-6.0, 3.1, 44.0), "kind": "rifleman", "look": Vector3(-9.0, 3.1, 58.0)},
				{"pos": Vector3(9.0, 3.1, 35.5), "kind": "marksman", "look": Vector3(0.0, 3.1, 58.0)},
				{"pos": Vector3(-22.0, -0.9, 48.0), "kind": "rifleman", "look": Vector3(-14.0, -0.9, 50.0)},
			],
			"entries": [Vector3(12.2, 3.1, 34.5), Vector3(-23.2, -0.9, 38.5)],
			"waves": [
				{"after": 4.0, "max_alive": 5, "units": ["rifleman", "breacher"]},
				{"after": 14.0, "max_alive": 4, "units": ["grenadier", "rifleman"]},
			],
		},
		{
			"id": "tanks", "prime_z": 40.0, "room_z": 30.0, "diff": 3,
			"posted": [
				{"pos": Vector3(-4.0, 3.1, 20.0), "kind": "rifleman", "look": Vector3(3.0, 3.1, 30.0),
					"patrol": [Vector3(-4.0, 3.1, 20.0), Vector3(-12.0, 3.1, 20.0), Vector3(-12.0, 3.1, 9.0), Vector3(-4.0, 3.1, 9.0)]},
				{"pos": Vector3(4.5, 3.1, 14.0), "kind": "rifleman", "look": Vector3(3.0, 3.1, 30.0)},
				{"pos": Vector3(-23.0, 6.1, 12.0), "kind": "marksman", "look": Vector3(0.0, 3.1, 24.0)},
				{"pos": Vector3(-1.0, 3.1, 4.0), "kind": "breacher", "look": Vector3(2.0, 3.1, 25.0)},
			],
			"entries": [Vector3(-12.2, 3.1, 4.5), Vector3(-25.2, 6.1, 20.5)],
			"waves": [
				{"after": 4.0, "max_alive": 5, "units": ["rifleman", "breacher"]},
				{"after": 13.0, "max_alive": 4, "units": ["marksman", "rifleman"]},
				{"after": 24.0, "max_alive": 3, "units": ["grenadier", "breacher"]},
			],
		},
		{
			"id": "tower", "prime_z": 8.0, "room_z": -6.0, "diff": 4,
			"posted": [
				{"pos": Vector3(1.0, 7.1, -14.0), "kind": "rifleman", "look": Vector3(5.0, 7.1, -4.0),
					"patrol": [Vector3(1.0, 7.1, -14.0), Vector3(-6.0, 7.1, -14.0), Vector3(-6.0, 7.1, -25.0), Vector3(1.0, 7.1, -25.0)]},
				{"pos": Vector3(-7.0, 7.1, -9.0), "kind": "rifleman", "look": Vector3(5.0, 7.1, -2.0)},
				{"pos": Vector3(9.0, 7.1, -29.0), "kind": "marksman", "look": Vector3(0.0, 7.1, -8.0)},
				{"pos": Vector3(22.0, 2.1, -16.0), "kind": "rifleman", "look": Vector3(14.0, 2.1, -18.0)},
			],
			"entries": [Vector3(-6.2, 7.1, -29.5), Vector3(23.2, 2.1, -25.5)],
			"waves": [
				{"after": 4.0, "max_alive": 5, "units": ["rifleman", "breacher"]},
				{"after": 14.0, "max_alive": 4, "units": ["marksman", "grenadier"]},
			],
		},
		{
			"id": "helipad", "prime_z": -24.0, "room_z": -41.0, "diff": 4,
			"posted": [
				{"pos": Vector3(-7.0, 4.1, -47.0), "kind": "rifleman", "look": Vector3(-2.0, 4.1, -38.0)},
				{"pos": Vector3(6.0, 4.1, -50.0), "kind": "rifleman", "look": Vector3(-2.0, 4.1, -38.0),
					"patrol": [Vector3(6.0, 4.1, -50.0), Vector3(8.0, 4.1, -64.0), Vector3(-3.5, 4.1, -63.5), Vector3(-6.0, 4.1, -54.0)]},
				{"pos": Vector3(0.0, 4.1, -67.0), "kind": "juggernaut", "look": Vector3(0.0, 4.1, -45.0)},
				{"pos": Vector3(-10.5, 4.1, -62.0), "kind": "marksman", "look": Vector3(-2.0, 4.1, -42.0)},
			],
			"entries": [Vector3(-9.2, 4.1, -44.5), Vector3(8.2, 4.1, -66.5)],
			"waves": [
				{"after": 3.0, "max_alive": 5, "units": ["breacher", "rifleman"]},
				{"after": 12.0, "max_alive": 4, "units": ["rifleman", "marksman"]},
				{"after": 22.0, "max_alive": 3, "units": ["juggernaut", "rifleman"]},
			],
		},
	]

	var portals: Array[Dictionary] = [
		{"pos": Vector3(-8.0, 0.0, 93.5), "width": 2.0},
		{"pos": Vector3(-9.5, 0.0, 61.0), "width": 2.4},
		{"pos": Vector3(3.0, 3.1, 29.5), "width": 2.0},
		{"pos": Vector3(5.3, 3.1, -2.0), "width": 2.4},
		{"pos": Vector3(-2.0, 7.1, -37.5), "width": 2.0},
	]

	var pickups: Array[Dictionary] = [
		{"pos": Vector3(14.0, 3.5, 116.5), "weapon_id": "smg", "label": "VX-9 SMG"},
		{"pos": Vector3(-24.0, -1.0, 52.0), "weapon_id": "shotgun", "label": "GALA-12 PUMP SHOTGUN"},
		{"pos": Vector3(-26.0, 6.0, 8.0), "weapon_id": "rifle", "label": "MERIDIAN DMR"},
		{"pos": Vector3(24.0, 2.0, -12.0), "weapon_id": "magnum", "label": "BLACKHAWK .50 MAGNUM"},
	]

	var gel_caches: Array[Vector3] = [
		Vector3(20.0, 3.55, 101.0),
		Vector3(21.0, 1.05, 87.0),
		Vector3(-25.0, -0.95, 44.0),
		Vector3(-27.0, 6.05, 22.0),
		Vector3(25.0, 2.05, -28.0),
		Vector3(9.0, 4.05, -45.0),
	]

	return {
		"layout_version": LAYOUT_VERSION,
		"level_root": level,
		"spawn_pos": Vector3(-2.0, 0.1, 117.0),
		"ballroom_entry_pos": Vector3(-8.0, 0.0, 93.5),
		"ledger_pos": Vector3(0.0, 4.1, -58.0),
		"goal_pos": Vector3(0.0, 4.1, -58.0),
		"goal_only": true,
		"edge_guard": true,
		"ladders": ladders,
		"encounters": encounters,
		"portals": portals,
		"door_lamps": lamps,
		"pickups": pickups,
		"gel_caches": gel_caches,
		"bounds": Rect2(-31.0, -72.0, 60.0, 196.0),
	}


# ---------------------------------------------------------------- look & light

static func _make_palette() -> Dictionary:
	var tar := _TexGen.concrete_floor(Color(0.24, 0.25, 0.27))
	tar.roughness = 0.95
	var gravel := _TexGen.concrete_floor(Color(0.36, 0.35, 0.33))
	var brick := _TexGen.gothic_stone(Color(0.50, 0.30, 0.24))
	var concrete := _TexGen.concrete_wall(Color(0.52, 0.53, 0.55))
	var glass_wall := _TexGen.gunmetal(Color(0.26, 0.34, 0.44), 0.35, 0.6)
	var metal := _TexGen.gunmetal(Color(0.36, 0.38, 0.40), 0.6, 0.6)
	var rust := _TexGen.gunmetal(Color(0.32, 0.20, 0.14), 0.8, 0.4)
	var dark_metal := _TexGen.gunmetal(Color(0.14, 0.15, 0.17), 0.7, 0.5)
	var board := _TexGen.weathered_wood(Color(0.46, 0.36, 0.25))
	var crate := _TexGen.wood_crate()
	var plant := _TexGen.fabric(Color(0.20, 0.34, 0.18), 0.95)
	var tank := _TexGen.weathered_wood(Color(0.30, 0.22, 0.16))
	var window := _glow(Color(0.98, 0.80, 0.52), 0.55)
	var window_cool := _glow(Color(0.55, 0.72, 0.95), 0.45)
	var neon_pink := _glow(Color(1.0, 0.26, 0.56), 2.6)
	var neon_cyan := _glow(Color(0.26, 0.92, 1.0), 2.4)
	var red_light := _glow(Color(1.0, 0.2, 0.15), 3.0)
	var pad_mark := _glow(Color(0.95, 0.90, 0.70), 0.9)
	var solar := _TexGen.gunmetal(Color(0.10, 0.14, 0.26), 0.25, 0.7)
	return {
		"tar": tar, "gravel": gravel, "brick": brick, "concrete": concrete, "glass": glass_wall,
		"metal": metal, "rust": rust, "dark_metal": dark_metal, "board": board, "crate": crate,
		"plant": plant, "tank": tank, "window": window, "window_cool": window_cool,
		"neon_pink": neon_pink, "neon_cyan": neon_cyan, "red_light": red_light, "pad_mark": pad_mark,
		"solar": solar,
	}


static func _glow(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.6
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


static func _build_dawn(parent: Node3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.26, 0.38, 0.62)
	sky_mat.sky_horizon_color = Color(0.98, 0.70, 0.56)
	sky_mat.ground_bottom_color = Color(0.10, 0.10, 0.13)
	sky_mat.ground_horizon_color = Color(0.70, 0.56, 0.52)
	sky_mat.sky_curve = 0.18
	sky_mat.sun_angle_max = 4.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.48, 0.52, 0.64)
	env.ambient_light_energy = 0.58
	# Light dawn haze only: the old peach wall of fog washed the whole skyline flat.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.60, 0.56, 0.62)
	env.fog_density = 0.0024
	env.fog_sky_affect = 0.25
	env.glow_enabled = true
	env.glow_intensity = 0.36
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 5.5
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.name = "SkylineDawn"
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "DawnSun"
	sun.light_color = Color(1.0, 0.76, 0.58)
	sun.light_energy = 1.55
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
	sun.rotation_degrees = Vector3(-20.0, 68.0, 0.0)
	parent.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "SkyFill"
	fill.light_color = Color(0.58, 0.68, 0.95)
	fill.light_energy = 0.3
	fill.rotation_degrees = Vector3(-55.0, -110.0, 0.0)
	parent.add_child(fill)


# ---------------------------------------------------------------- buildings

static func _building(level: Node3D, b: Array, mats: Dictionary) -> void:
	var x0 := float(b[1])
	var x1 := float(b[2])
	var z0 := float(b[3])
	var z1 := float(b[4])
	var top := float(b[5])
	var wall_mat: Material = mats[str(b[6])]
	var w := x1 - x0
	var d := z1 - z0
	var h := top - STREET_Y
	var c := Vector3((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5)
	var body := _SP._solid_box(level, Vector3(w, h, d), Vector3(c.x, STREET_Y + h * 0.5, c.z), wall_mat)
	body.name = str(b[0])
	# Roof finish and a slim cornice.
	_SP._vis_box(level, Vector3(w - 0.02, 0.03, d - 0.02), Vector3(c.x, top + 0.015, c.z), mats["tar"])
	_SP._vis_box(level, Vector3(w + 0.3, 0.35, d + 0.3), Vector3(c.x, top - 0.45, c.z), mats["concrete"])
	# Window bands down the facades (fog swallows the lower floors).
	var win: Material = mats["window_cool"] if str(b[6]) == "glass" else mats["window"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x0 * 13.0 + z0 * 7.0)
	var fy := top - 2.4
	while fy > top - 22.0:
		for side in 4:
			var along := w if side < 2 else d
			var n := int(along / 3.2)
			for i in n:
				if rng.randf() < 0.45:
					continue
				var t := -along * 0.5 + (float(i) + 0.5) * along / float(n)
				var wp := Vector3.ZERO
				var ws := Vector3.ZERO
				match side:
					0:
						wp = Vector3(c.x + t, fy, z1 + 0.03)
						ws = Vector3(1.6, 1.3, 0.04)
					1:
						wp = Vector3(c.x + t, fy, z0 - 0.03)
						ws = Vector3(1.6, 1.3, 0.04)
					2:
						wp = Vector3(x0 - 0.03, fy, c.z + t)
						ws = Vector3(0.04, 1.3, 1.6)
					_:
						wp = Vector3(x1 + 0.03, fy, c.z + t)
						ws = Vector3(0.04, 1.3, 1.6)
				_SP._vis_box(level, ws, wp, win)
		fy -= 3.4


## Low curbs along roof edges that face open air (keeps guards up top). Openings are left
## where boards and stairs land.
static func _build_curbs(level: Node3D, mats: Dictionary) -> void:
	# [x0, z0, x1, z1, y, openings along the run as [a, b] in x or z]
	var runs := [
		# B1
		[-14.0, 122.0, 10.0, 122.0, 0.0, []],
		[-14.0, 96.0, -14.0, 122.0, 0.0, []],
		[-14.0, 96.0, 10.0, 96.0, 0.0, [[-9.2, -6.8]]],
		[10.0, 96.0, 10.0, 98.0, 0.0, []],
		# B1E
		[10.0, 120.0, 22.0, 120.0, 3.5, []],
		[22.0, 98.0, 22.0, 120.0, 3.5, []],
		[10.0, 98.0, 22.0, 98.0, 3.5, []],
		# B2
		[-16.0, 91.0, 12.0, 91.0, -2.0, [[-9.2, -6.8]]],
		[-16.0, 64.0, -16.0, 91.0, -2.0, []],
		[-16.0, 64.0, 12.0, 64.0, -2.0, [[-10.9, -8.1]]],
		[12.0, 64.0, 12.0, 68.0, -2.0, []],
		[12.0, 90.0, 12.0, 91.0, -2.0, []],
		# B2E
		[12.0, 90.0, 24.0, 90.0, 1.0, []],
		[24.0, 68.0, 24.0, 90.0, 1.0, []],
		[12.0, 68.0, 24.0, 68.0, 1.0, []],
		# B3
		[-12.0, 58.0, 16.0, 58.0, 3.0, [[-10.9, -8.1]]],
		[16.0, 32.0, 16.0, 58.0, 3.0, []],
		[-12.0, 32.0, 16.0, 32.0, 3.0, [[1.8, 4.2]]],
		[-12.0, 56.0, -12.0, 58.0, 3.0, []],
		[-12.0, 32.0, -12.0, 34.0, 3.0, []],
		# B3W
		[-28.0, 56.0, -12.0, 56.0, -1.0, []],
		[-28.0, 34.0, -28.0, 56.0, -1.0, []],
		[-28.0, 34.0, -12.0, 34.0, -1.0, []],
		# B4
		[-18.0, 27.0, 8.0, 27.0, 3.0, [[1.8, 4.2]]],
		[8.0, 0.0, 8.0, 27.0, 3.0, []],
		[-18.0, 0.0, 8.0, 0.0, 3.0, [[3.9, 6.7]]],
		[-18.0, 24.0, -18.0, 27.0, 3.0, []],
		[-18.0, 0.0, -18.0, 4.0, 3.0, []],
		# B4W
		[-30.0, 24.0, -18.0, 24.0, 6.0, []],
		[-30.0, 4.0, -30.0, 24.0, 6.0, []],
		[-30.0, 4.0, -18.0, 4.0, 6.0, []],
		# B5
		[-10.0, -6.0, 14.0, -6.0, 7.0, [[3.9, 6.7]]],
		[-10.0, -34.0, -10.0, -6.0, 7.0, []],
		[-10.0, -34.0, 14.0, -34.0, 7.0, [[-3.2, -0.8]]],
		[14.0, -8.0, 14.0, -6.0, 7.0, []],
		[14.0, -34.0, 14.0, -30.0, 7.0, []],
		# B5E
		[14.0, -8.0, 28.0, -8.0, 2.0, []],
		[28.0, -30.0, 28.0, -8.0, 2.0, []],
		[14.0, -30.0, 28.0, -30.0, 2.0, []],
		# B6
		[-14.0, -41.0, 12.0, -41.0, 4.0, [[-3.2, -0.8]]],
		[-14.0, -70.0, -14.0, -41.0, 4.0, []],
		[12.0, -70.0, 12.0, -41.0, 4.0, []],
		[-14.0, -70.0, 12.0, -70.0, 4.0, []],
	]
	for r in runs:
		var a := Vector2(float(r[0]), float(r[1]))
		var b := Vector2(float(r[2]), float(r[3]))
		var y := float(r[4])
		var along_x := absf(b.x - a.x) > absf(b.y - a.y)
		var lo := minf(a.x, b.x) if along_x else minf(a.y, b.y)
		var hi := maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
		var cuts: Array = (r[5] as Array).duplicate()
		cuts.append([hi, hi])
		var cur := lo
		for cut in cuts:
			var ca := float(cut[0])
			var cb := float(cut[1])
			if ca > cur + 0.05:
				var mid := (cur + ca) * 0.5
				var length := ca - cur
				# Sit the curb just inside the roof edge.
				if along_x:
					var inward := 0.15 if a.y >= _roof_center_z(a, y) else -0.15
					_SP._solid_box(level, Vector3(length, CURB_H, 0.3), Vector3(mid, y + CURB_H * 0.5, a.y - inward), mats["concrete"])
				else:
					var inward_x := 0.15 if a.x >= _roof_center_x(a, y) else -0.15
					_SP._solid_box(level, Vector3(0.3, CURB_H, length), Vector3(a.x - inward_x, y + CURB_H * 0.5, mid), mats["concrete"])
			cur = cb


## Centre of the building whose roof edge runs through point p at height y.
static func _roof_center_z(p: Vector2, y: float) -> float:
	for b in BUILDINGS:
		if is_equal_approx(float(b[5]), y) and p.x >= float(b[1]) - 0.01 and p.x <= float(b[2]) + 0.01 and p.y >= float(b[3]) - 0.01 and p.y <= float(b[4]) + 0.01:
			return (float(b[3]) + float(b[4])) * 0.5
	return p.y


static func _roof_center_x(p: Vector2, y: float) -> float:
	for b in BUILDINGS:
		if is_equal_approx(float(b[5]), y) and p.x >= float(b[1]) - 0.01 and p.x <= float(b[2]) + 0.01 and p.y >= float(b[3]) - 0.01 and p.y <= float(b[4]) + 0.01:
			return (float(b[1]) + float(b[2])) * 0.5
	return p.x


static func _build_street_and_skyline(level: Node3D, mats: Dictionary) -> void:
	_SP._vis_box(level, Vector3(140.0, 0.2, 260.0), Vector3(0.0, STREET_Y, 25.0), mats["tar"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 4410
	# Car lights crawling along the avenues far below (static streaks; fog does the rest).
	for i in 40:
		var p := Vector3(rng.randf_range(-40.0, 40.0), STREET_Y + 0.4, rng.randf_range(-90.0, 140.0))
		_SP._vis_box(level, Vector3(0.3, 0.2, 1.6), p, mats["red_light"] if rng.randf() < 0.5 else mats["window"])
	# Distant towers ring the run.
	for i in 46:
		var ang := float(i) / 46.0 * TAU + rng.randf_range(-0.05, 0.05)
		var dist := rng.randf_range(80.0, 150.0)
		var cx := cos(ang) * dist
		var cz := 25.0 + sin(ang) * dist * 1.3
		var hgt := rng.randf_range(30.0, 110.0)
		var wdt := rng.randf_range(10.0, 24.0)
		var mat: Material = mats["glass"] if rng.randf() < 0.4 else mats["concrete"]
		_SP._vis_box(level, Vector3(wdt, hgt, wdt), Vector3(cx, STREET_Y + hgt * 0.5, cz), mat)
		var bands := int(hgt / 9.0)
		for k in bands:
			if rng.randf() < 0.5:
				_SP._vis_box(level, Vector3(wdt + 0.1, 0.5, wdt + 0.1), Vector3(cx, STREET_Y + 6.0 + float(k) * 9.0, cz), mats["window"] if rng.randf() < 0.6 else mats["window_cool"])
		if rng.randf() < 0.3:
			_SP._vis_sphere(level, 0.6, Vector3(cx, STREET_Y + hgt + 1.0, cz), mats["red_light"])


# ---------------------------------------------------------------- crossings & ladders

## A board or a fire-escape stair spanning a gap along z (from the south end to the north end).
static func _span(level: Node3D, x: float, z_from: float, y_from: float, z_to: float, y_to: float, width: float, mats: Dictionary, kind: String) -> void:
	var run := z_from - z_to
	var rise := y_to - y_from
	var length := sqrt(run * run + rise * rise)
	var ang := atan2(rise, run)
	var thick := 0.14 if kind == "board" else 0.22
	var mat: Material = mats["board"] if kind == "board" else mats["dark_metal"]
	var body := _SP._solid_box(level, Vector3(width, thick, length), Vector3(x, (y_from + y_to) * 0.5 - thick * 0.5, (z_from + z_to) * 0.5), mat)
	body.rotation.x = ang
	body.name = "Board" if kind == "board" else "FireStair"
	if kind == "board":
		# Two scaffold planks with a seam and a couple of cross battens.
		_SP._vis_box(body, Vector3(0.04, 0.02, length), Vector3(0.0, thick * 0.5 + 0.005, 0.0), mats["dark_metal"])
		for k in [-0.35, 0.35]:
			_SP._vis_box(body, Vector3(width + 0.2, 0.06, 0.12), Vector3(0.0, -thick * 0.5 - 0.03, length * k), mats["board"])
	else:
		# Treads and handrails.
		var n := int(length / 0.34)
		for i in n:
			var tz := -length * 0.5 + (float(i) + 0.5) * length / float(n)
			_SP._vis_box(body, Vector3(width - 0.1, 0.05, 0.06), Vector3(0.0, thick * 0.5 + 0.03, tz), mats["metal"])
		for sx in [-1.0, 1.0]:
			_SP._solid_box(body, Vector3(0.07, 1.0, length), Vector3(sx * width * 0.5, 0.55, 0.0), mats["rust"])
			var posts := int(length / 1.4) + 1
			for i in posts:
				var pz := -length * 0.5 + float(i) * length / float(posts - 1)
				_SP._vis_box(body, Vector3(0.06, 1.0, 0.06), Vector3(sx * width * 0.5, 0.5, pz), mats["rust"])


static func _ladder(level: Node3D, l: Dictionary, mats: Dictionary) -> void:
	var base: Vector3 = l["pos"] as Vector3
	var n: Vector3 = l["normal"] as Vector3
	var top := float(l["top"])
	var h := top - base.y + 1.0
	var side := Vector3(-n.z, 0.0, n.x)
	var root := Node3D.new()
	root.name = "Ladder"
	level.add_child(root)
	var face := base + n * 0.12
	for s in [-0.28, 0.28]:
		var rail := _SP._vis_box(root, Vector3(0.06, h, 0.06), face + side * s + Vector3(0.0, h * 0.5, 0.0), mats["metal"])
		rail.rotation.y = atan2(n.x, n.z)
	var rungs := int(h / 0.3)
	for i in rungs:
		var r := _SP._vis_box(root, Vector3(0.56, 0.04, 0.04), face + Vector3(0.0, 0.25 + float(i) * 0.3, 0.0), mats["metal"])
		r.rotation.y = atan2(side.x, side.z) + PI * 0.5
	# Hoops at the top so the head of the ladder reads from a distance.
	for k in 2:
		var hoop := _SP._vis_box(root, Vector3(0.62, 0.05, 0.05), face + n * 0.18 + Vector3(0.0, top - base.y + 0.5 + float(k) * 0.4, 0.0) + base * 0.0, mats["metal"])
		hoop.position = face + n * 0.18 + Vector3(0.0, top - base.y + 0.5 + float(k) * 0.4, 0.0)
		hoop.rotation.y = atan2(side.x, side.z) + PI * 0.5


# ---------------------------------------------------------------- roof furniture

static func _hut(level: Node3D, pos: Vector3, door_dir: Vector3, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	# Stairwell bulkhead: the guards' way up onto the roof.
	_SP._solid_box(level, Vector3(3.0, 2.8, 3.0), pos + Vector3(0.0, 1.4, 0.0), mats["concrete"])
	_SP._vis_box(level, Vector3(3.3, 0.2, 3.3), pos + Vector3(0.0, 2.9, 0.0), mats["dark_metal"])
	var dp := pos + door_dir * 1.52
	var door := _SP._vis_box(level, Vector3(1.2, 2.2, 0.06), dp + Vector3(0.0, 1.1, 0.0), mats["dark_metal"])
	door.rotation.y = atan2(door_dir.x, door_dir.z)
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(0.4, 0.12, 0.1)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.3, 0.2)
	lamp.emission_energy_multiplier = 0.4
	var lb := _SP._vis_box(level, Vector3(0.36, 0.14, 0.1), dp + door_dir * 0.05 + Vector3(0.0, 2.45, 0.0), lamp)
	lb.rotation.y = atan2(door_dir.x, door_dir.z)
	lamps.append({"pos": dp + door_dir * 1.2, "mat": lamp})


static func _ac(level: Node3D, pos: Vector3, mats: Dictionary, big: bool = false) -> void:
	var sz := Vector3(2.2, 1.3, 1.5) if big else Vector3(1.4, 1.1, 1.1)
	_SP._solid_box(level, sz, pos + Vector3(0.0, sz.y * 0.5, 0.0), mats["metal"])
	var fan := _SP._vis_cyl(level, sz.z * 0.32, sz.z * 0.32, 0.06, pos + Vector3(0.0, sz.y + 0.03, 0.0), mats["dark_metal"])
	fan.name = "Fan"


static func _water_tower(level: Node3D, pos: Vector3, mats: Dictionary) -> void:
	for lx in [-1.1, 1.1]:
		for lz in [-1.1, 1.1]:
			_SP._solid_box(level, Vector3(0.2, 3.0, 0.2), pos + Vector3(lx, 1.5, lz), mats["rust"])
	_SP._vis_box(level, Vector3(2.6, 0.15, 2.6), pos + Vector3(0.0, 3.05, 0.0), mats["dark_metal"])
	_SP._vis_cyl(level, 1.6, 1.6, 3.2, pos + Vector3(0.0, 4.7, 0.0), mats["tank"], 28)
	var cap := _SP._vis_cyl(level, 0.0, 1.8, 1.0, pos + Vector3(0.0, 6.8, 0.0), mats["dark_metal"], 28)
	cap.name = "TankCap"


static func _billboard(level: Node3D, pos: Vector3, facing_z: float, mats: Dictionary, neon: String) -> void:
	for lx in [-3.5, 0.0, 3.5]:
		_SP._solid_box(level, Vector3(0.25, 2.6, 0.25), pos + Vector3(lx, 1.3, 0.0), mats["rust"])
	var panel := _SP._vis_box(level, Vector3(9.0, 4.0, 0.3), pos + Vector3(0.0, 4.6, 0.0), mats["dark_metal"])
	panel.name = "Billboard"
	_SP._vis_box(level, Vector3(8.4, 3.4, 0.05), pos + Vector3(0.0, 4.6, facing_z * 0.18), mats[neon])
	_SP._vis_box(level, Vector3(9.4, 0.2, 1.0), pos + Vector3(0.0, 2.6, facing_z * 0.3), mats["rust"])
	_SP._add_omni(level, pos + Vector3(0.0, 4.6, facing_z * 2.0), (mats[neon] as StandardMaterial3D).emission, 1.6, 12.0)


static func _skylight(level: Node3D, pos: Vector3, mats: Dictionary) -> void:
	_SP._solid_box(level, Vector3(3.0, 0.7, 2.0), pos + Vector3(0.0, 0.35, 0.0), mats["metal"])
	_SP._vis_box(level, Vector3(2.7, 0.05, 1.7), pos + Vector3(0.0, 0.72, 0.0), mats["window_cool"])


static func _solar_row(level: Node3D, pos: Vector3, count: int, mats: Dictionary) -> void:
	for i in count:
		var p := _SP._solid_box(level, Vector3(1.8, 0.08, 1.2), pos + Vector3(float(i) * 2.0, 0.75, 0.0), mats["solar"])
		p.rotation.x = -0.45
		_SP._vis_box(level, Vector3(0.08, 0.6, 0.08), pos + Vector3(float(i) * 2.0, 0.3, 0.3), mats["metal"])


static func _crates(level: Node3D, pos: Vector3, mats: Dictionary) -> void:
	_SP._solid_box(level, Vector3(1.2, 1.2, 1.2), pos + Vector3(0.0, 0.6, 0.0), mats["crate"])
	_SP._solid_box(level, Vector3(1.0, 1.0, 1.0), pos + Vector3(1.15, 0.5, 0.15), mats["crate"])


static func _planter(level: Node3D, pos: Vector3, length: float, mats: Dictionary) -> void:
	_SP._solid_box(level, Vector3(length, 0.8, 1.0), pos + Vector3(0.0, 0.4, 0.0), mats["brick"])
	_SP._vis_box(level, Vector3(length - 0.2, 0.5, 0.8), pos + Vector3(0.0, 1.0, 0.0), mats["plant"])


static func _antenna(level: Node3D, pos: Vector3, h: float, mats: Dictionary) -> void:
	_SP._solid_cyl(level, 0.08, 0.14, h, pos + Vector3(0.0, h * 0.5, 0.0), mats["metal"])
	_SP._vis_sphere(level, 0.16, pos + Vector3(0.0, h + 0.1, 0.0), mats["red_light"])


static func _dress_b1(level: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var y := 0.0
	_hut(level, Vector3(-11.0, y, 100.5), Vector3(1.0, 0.0, 0.0), mats, lamps)
	_ac(level, Vector3(-4.0, y, 112.0), mats, true)
	_ac(level, Vector3(4.0, y, 108.0), mats)
	_ac(level, Vector3(6.0, y, 108.2), mats)
	_crates(level, Vector3(-1.0, y, 102.5), mats)
	_skylight(level, Vector3(2.0, y, 117.0), mats)
	_antenna(level, Vector3(-12.0, y, 120.0), 6.0, mats)
	_SP._add_omni(level, Vector3(-6.0, 2.5, 110.0), Color(1.0, 0.8, 0.6), 0.6, 12.0)
	# B1E perch.
	_hut(level, Vector3(19.0, 3.5, 115.0), Vector3(-1.0, 0.0, 0.0), mats, lamps)
	_water_tower(level, Vector3(18.0, 3.5, 104.0), mats)
	_ac(level, Vector3(13.5, 3.5, 101.0), mats)


static func _dress_b2(level: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var y := -2.0
	_hut(level, Vector3(-12.0, y, 66.5), Vector3(1.0, 0.0, 0.0), mats, lamps)
	_billboard(level, Vector3(2.0, y, 66.0), 1.0, mats, "neon_pink")
	_ac(level, Vector3(-8.0, y, 80.0), mats, true)
	_ac(level, Vector3(2.0, y, 79.0), mats)
	_skylight(level, Vector3(-1.0, y, 86.0), mats)
	_crates(level, Vector3(7.0, y, 86.0), mats)
	_solar_row(level, Vector3(-14.0, y, 72.0), 3, mats)
	# B2E.
	_hut(level, Vector3(22.0, 1.0, 70.5), Vector3(-1.0, 0.0, 0.0), mats, lamps)
	_ac(level, Vector3(17.0, 1.0, 76.0), mats)
	_crates(level, Vector3(15.5, 1.0, 86.0), mats)
	_antenna(level, Vector3(22.5, 1.0, 88.5), 5.0, mats)


static func _dress_b3(level: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var y := 3.0
	# A rooftop garden.
	_hut(level, Vector3(14.0, y, 34.5), Vector3(-1.0, 0.0, 0.0), mats, lamps)
	_planter(level, Vector3(-2.0, y, 52.0), 6.0, mats)
	_planter(level, Vector3(8.0, y, 46.0), 5.0, mats)
	_planter(level, Vector3(-5.0, y, 39.0), 6.0, mats)
	for tp in [Vector3(11.0, y, 54.0), Vector3(-9.0, y, 35.5)]:
		_SP._solid_cyl(level, 0.18, 0.24, 2.6, tp + Vector3(0.0, 1.3, 0.0), mats["tank"])
		_SP._vis_sphere(level, 1.3, tp + Vector3(0.0, 3.0, 0.0), mats["plant"])
	_ac(level, Vector3(1.0, y, 44.0), mats, true)
	_water_tower(level, Vector3(10.5, y, 39.0), mats)
	for lp in [Vector3(-4.0, y, 47.0), Vector3(6.0, y, 41.0)]:
		_SP._vis_cyl(level, 0.05, 0.05, 2.2, lp + Vector3(0.0, 1.1, 0.0), mats["dark_metal"])
		_SP._vis_sphere(level, 0.18, lp + Vector3(0.0, 2.3, 0.0), mats["window"])
	# B3W, the low warehouse roof.
	_hut(level, Vector3(-25.0, -1.0, 36.5), Vector3(1.0, 0.0, 0.0), mats, lamps)
	_crates(level, Vector3(-20.0, -1.0, 41.0), mats)
	_ac(level, Vector3(-17.0, -1.0, 52.0), mats)
	_skylight(level, Vector3(-22.0, -1.0, 46.5), mats)


static func _dress_b4(level: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var y := 3.0
	_hut(level, Vector3(-14.0, y, 2.5), Vector3(1.0, 0.0, 0.0), mats, lamps)
	_water_tower(level, Vector3(-9.0, y, 15.0), mats)
	_ac(level, Vector3(0.5, y, 20.0), mats, true)
	_ac(level, Vector3(-14.0, y, 22.0), mats)
	_crates(level, Vector3(2.0, y, 9.0), mats)
	_solar_row(level, Vector3(-16.0, y, 8.5), 2, mats)
	_antenna(level, Vector3(7.0, y, 25.5), 7.0, mats)
	# B4W sniper perch.
	_hut(level, Vector3(-27.0, 6.0, 18.5), Vector3(1.0, 0.0, 0.0), mats, lamps)
	_ac(level, Vector3(-22.0, 6.0, 6.5), mats)
	_billboard(level, Vector3(-24.0, 6.0, 23.4), -1.0, mats, "neon_cyan")


static func _dress_b5(level: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var y := 7.0
	_hut(level, Vector3(-8.0, y, -28.0), Vector3(1.0, 0.0, 0.0), mats, lamps)
	_ac(level, Vector3(-2.0, y, -12.0), mats, true)
	_ac(level, Vector3(8.0, y, -18.0), mats, true)
	_crates(level, Vector3(-6.0, y, -20.0), mats)
	_skylight(level, Vector3(3.0, y, -24.0), mats)
	_antenna(level, Vector3(12.0, y, -32.0), 10.0, mats)
	_antenna(level, Vector3(-8.5, y, -8.0), 8.0, mats)
	# B5E lower annex.
	_hut(level, Vector3(25.0, 2.0, -24.0), Vector3(-1.0, 0.0, 0.0), mats, lamps)
	_ac(level, Vector3(19.0, 2.0, -13.0), mats)
	_crates(level, Vector3(18.0, 2.0, -26.0), mats)


static func _dress_b6(level: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var y := 4.0
	_hut(level, Vector3(-11.0, y, -43.0), Vector3(1.0, 0.0, 0.0), mats, lamps)
	_hut(level, Vector3(10.0, y, -68.0), Vector3(-1.0, 0.0, 0.0), mats, lamps)
	# Helipad.
	var pc := Vector3(0.0, y, -58.0)
	_SP._vis_cyl(level, 6.2, 6.2, 0.04, pc + Vector3(0.0, 0.04, 0.0), mats["dark_metal"], 40)
	_SP._vis_cyl(level, 5.6, 5.6, 0.045, pc + Vector3(0.0, 0.045, 0.0), mats["tar"], 40)
	_SP._vis_box(level, Vector3(0.6, 0.05, 4.0), pc + Vector3(-1.3, 0.06, 0.0), mats["pad_mark"])
	_SP._vis_box(level, Vector3(0.6, 0.05, 4.0), pc + Vector3(1.3, 0.06, 0.0), mats["pad_mark"])
	_SP._vis_box(level, Vector3(2.0, 0.05, 0.6), pc + Vector3(0.0, 0.06, 0.0), mats["pad_mark"])
	for i in 12:
		var a := float(i) * TAU / 12.0
		_SP._vis_sphere(level, 0.12, pc + Vector3(cos(a) * 6.0, 0.15, sin(a) * 6.0), mats["neon_cyan"])
	_ac(level, Vector3(-9.0, y, -52.0), mats, true)
	_ac(level, Vector3(8.0, y, -47.0), mats)
	_crates(level, Vector3(-6.0, y, -66.0), mats)
	_crates(level, Vector3(5.0, y, -45.0), mats)


## Decorative zig-zag fire escapes down the gap-facing walls.
static func _facade_fire_escapes(level: Node3D, mats: Dictionary) -> void:
	# [x, z (wall face), top y, facing z]
	var spots := [[4.0, 91.0, -2.0, 1.0], [-2.0, 58.0, 3.0, 1.0], [-10.0, 0.0, 3.0, -1.0], [8.0, -41.0, 4.0, 1.0], [-4.0, 64.0, -2.0, -1.0]]
	for s in spots:
		var x := float(s[0])
		var fz := float(s[1]) + float(s[3]) * 0.75
		var top := float(s[2])
		var y := top - 1.6
		var k := 0
		while y > top - 18.0:
			_SP._vis_box(level, Vector3(4.0, 0.08, 1.4), Vector3(x, y, fz), mats["rust"])
			_SP._vis_box(level, Vector3(4.0, 0.9, 0.05), Vector3(x, y + 0.45, fz + float(s[3]) * 0.68), mats["rust"])
			var st := _SP._vis_box(level, Vector3(0.9, 0.06, 3.8), Vector3(x + (1.2 if k % 2 == 0 else -1.2), y - 1.6, fz), mats["rust"])
			st.rotation.z = 0.0
			st.rotation.y = PI * 0.5
			st.rotation.x = 0.0
			st.rotation_degrees = Vector3(0.0, 90.0, 40.0 if k % 2 == 0 else -40.0)
			y -= 3.4
			k += 1
