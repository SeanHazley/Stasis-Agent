extends RefCounted

## MISSION 04 // THE HOLLOW TOMB
## Laid out south (+z) to north (-z), stepping down as it goes:
##   Moonlit field -> small walled graveyard and mausoleum (surface, y 0)
##   -> stair -> Ossuary (y -16.5) -> Crypt of Sarcophagi (y -16.5)
##   -> grand stair -> Hall of the Buried Kings (y -31.5, 28 m high)
##   -> stair -> the Warden's Pit, a boss arena (y -39).

const _TexGen := preload("res://scripts/tex_gen.gd")
const _SP := preload("res://scripts/story_penthouse_level.gd")
const _SC := preload("res://scripts/story_citadel_level.gd")
const _Atmosphere := preload("res://scripts/tomb_atmosphere.gd")

const LAYOUT_VERSION := 1
## Underground is drawn on a small plan and built this much bigger: rooms, heights and
## stairs scale; props (tombs, doors, braziers) keep their real size and are placed by it.
const S := 1.5
const Y1 := -16.5
const Y2 := -31.5
const Y3 := -39.0
const GATE_RAISE := 11.0
## The surface is built around the head of the stair, which sits at plan z 87.5.
const OZ := 87.5 * S - 87.5
const SOUL := Color(0.38, 0.95, 0.78)
## Where Nocturne starts on the dirt road (surface plan z; the graveyard gate is at 112).
const START_Z := 220.0
const EMBER := Color(1.0, 0.46, 0.16)


## Plan position underground -> world.
static func _u(x: float, y: float, z: float) -> Vector3:
	return Vector3(x * S, y, z * S)


## Surface position (stair head at z 87.5) -> world.
static func _g(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z + OZ)


static func build(root: Node3D) -> Dictionary:
	var level := Node3D.new()
	level.name = "HollowTombLevel"
	root.add_child(level)
	var mats := _make_palette()
	var lamps: Array[Dictionary] = []
	_build_night(level)
	_build_field(level, mats)
	_build_graveyard(level, mats)
	_build_first_stair(level, mats)
	_build_ossuary(level, mats, lamps)
	_build_crypt(level, mats, lamps)
	_build_grand_stair(level, mats)
	_build_kings_hall(level, mats, lamps)
	var gate := _build_arena(level, mats)

	var encounters: Array[Dictionary] = [
		{
			# The dig crew's sentries.
			"id": "field", "prime_z": 999.0, "room_z": 999.0, "past_below_y": -4.0, "diff": 2,
			"posted": [
				{"pos": _g(-3.6, 0.1, 115.0), "kind": "rifleman", "look": _g(-6.0, 0.1, 140.0)},
				{"pos": _g(3.6, 0.1, 115.0), "kind": "rifleman", "look": _g(6.0, 0.1, 140.0)},
				{"pos": _g(27.0, 0.1, 116.0), "kind": "rifleman", "look": _g(27.0, 0.1, 80.0),
					"patrol": [_g(27.0, 0.1, 116.0), _g(27.0, 0.1, 74.0)]},
				{"pos": _g(-14.0, 0.1, 134.0), "kind": "rifleman", "look": _g(0.0, 0.1, 150.0),
					"patrol": [_g(-14.0, 0.1, 134.0), _g(12.0, 0.1, 131.0)]},
			],
			"entries": [], "waves": [],
		},
		{
			# Stepping between the graves is what wakes them.
			"id": "graves", "prime_z": 109.0 + OZ, "room_z": 109.0 + OZ, "past_below_y": -4.0, "diff": 2,
			"alert_on_prime": true, "posted": [], "entries": [],
			"graves": _grave_spots(),
			"waves": [
				# One set group per room and no follow-ups: once they are down, the room is done.
				{"after": 0.3, "max_alive": 9, "units": ["zombie", "zombie", "zombie", "zombie", "zombie", "zombie"]},
			],
		},
		{
			"id": "ossuary", "prime_z": 86.0 * S, "room_z": 67.0 * S, "below_y": -1.5, "diff": 2,
			"posted": [
				{"pos": _u(-5.0, Y1 + 0.1, 55.0), "kind": "zombie", "look": _u(-11.0, Y1, 55.0)},
				{"pos": _u(6.0, Y1 + 0.1, 51.0), "kind": "zombie", "look": _u(11.0, Y1, 48.0)},
				{"pos": _u(0.5, Y1 + 0.1, 46.0), "kind": "zombie", "look": _u(0.0, Y1, 38.0)},
				{"pos": _u(-7.0, Y1 + 0.1, 57.5), "kind": "zombie", "look": _u(-11.0, Y1, 63.0)},
				{"pos": _u(-3.4, Y1 + 0.1, 38.6), "kind": "rifleman", "look": _u(0.0, Y1, 60.0)},
				{"pos": _u(3.6, Y1 + 0.1, 39.4), "kind": "breacher", "look": _u(0.0, Y1, 60.0)},
			],
			"entries": [_u(-10.6, Y1 + 0.1, 44.0), _u(10.6, Y1 + 0.1, 56.0)],
			"graves": [_u(-7.0, Y1 + 0.05, 61.0), _u(7.5, Y1 + 0.05, 60.0), _u(-8.0, Y1 + 0.05, 48.0), _u(8.0, Y1 + 0.05, 43.0)],
			"waves": [
				{"after": 2.0, "max_alive": 99, "units": ["zombie", "zombie", "rifleman"]},
			],
		},
		{
			"id": "crypt", "prime_z": 54.0 * S, "room_z": 35.0 * S, "below_y": -1.5, "diff": 3,
			"posted": [
				{"pos": _u(0.0, Y1 + 0.1, 20.0), "kind": "rifleman", "look": _u(0.0, Y1, 34.0),
					"patrol": [_u(0.0, Y1 + 0.1, 26.0), _u(0.0, Y1 + 0.1, 2.0)]},
				{"pos": _u(-15.5, Y1 + 0.1, 14.0), "kind": "rifleman", "look": _u(0.0, Y1, 24.0)},
				{"pos": _u(15.5, Y1 + 0.1, 6.0), "kind": "grenadier", "look": _u(0.0, Y1, 24.0)},
				{"pos": _u(0.0, Y1 + 0.1, -5.0), "kind": "marksman", "look": _u(0.0, Y1, 34.0)},
				{"pos": _u(-6.0, Y1 + 0.1, 27.0), "kind": "zombie", "look": _u(-12.0, Y1, 30.0)},
				{"pos": _u(6.5, Y1 + 0.1, 11.0), "kind": "zombie", "look": _u(12.0, Y1, 10.0)},
				{"pos": _u(-15.0, Y1 + 0.1, -4.0), "kind": "zombie", "look": _u(-19.0, Y1, -5.0)},
				{"pos": _u(15.0, Y1 + 0.1, 28.0), "kind": "zombie", "look": _u(19.0, Y1, 30.0)},
			],
			"entries": [_u(-18.4, Y1 + 0.1, 24.0), _u(18.4, Y1 + 0.1, 0.0)],
			"graves": [_u(-12.0, Y1 + 0.05, 30.5), _u(12.0, Y1 + 0.05, 30.5), _u(-6.2, Y1 + 0.05, 14.5), _u(6.2, Y1 + 0.05, 20.5),
				_u(-12.0, Y1 + 0.05, 2.5), _u(12.0, Y1 + 0.05, 14.5), _u(-6.2, Y1 + 0.05, -3.0), _u(12.0, Y1 + 0.05, -3.0)],
			"waves": [
				{"after": 2.0, "max_alive": 99, "units": ["zombie", "ghoul", "zombie", "breacher"]},
			],
		},
		{
			"id": "kings", "past_z": -92.0 * S - 1.0, "prime_z": -2.0 * S, "room_z": -27.0 * S, "below_y": -1.5, "diff": 4,
			"posted": [
				{"pos": _u(-8.0, Y2 + 0.1, -46.0), "kind": "rifleman", "look": _u(0.0, Y2, -28.0)},
				{"pos": _u(8.0, Y2 + 0.1, -50.0), "kind": "rifleman", "look": _u(0.0, Y2, -28.0),
					"patrol": [_u(8.0, Y2 + 0.1, -50.0), _u(8.0, Y2 + 0.1, -70.0), _u(-8.0, Y2 + 0.1, -70.0), _u(-8.0, Y2 + 0.1, -54.0)]},
				{"pos": _u(17.0, Y2 + 0.1, -76.0), "kind": "marksman", "look": _u(0.0, Y2, -30.0)},
				{"pos": _u(0.0, Y2 + 0.1, -76.0), "kind": "juggernaut", "look": _u(0.0, Y2, -30.0)},
				{"pos": _u(-15.0, Y2 + 0.1, -58.0), "kind": "zombie", "look": _u(-20.0, Y2, -58.0)},
				{"pos": _u(15.0, Y2 + 0.1, -38.0), "kind": "zombie", "look": _u(20.0, Y2, -38.0)},
				{"pos": _u(-17.0, Y2 + 0.1, -78.0), "kind": "rifleman", "look": _u(0.0, Y2, -50.0)},
				{"pos": _u(-7.5, Y2 + 0.1, -69.0), "kind": "zombie", "look": _u(-7.0, Y2, -80.0)},
				{"pos": _u(18.0, Y2 + 0.1, -63.0), "kind": "zombie", "look": _u(22.0, Y2, -67.0)},
			],
			"entries": [_u(-24.3, Y2 + 0.1, -66.0), _u(24.3, Y2 + 0.1, -50.0)],
			"graves": [_u(-13.0, Y2 + 0.05, -36.0), _u(13.0, Y2 + 0.05, -46.0), _u(-13.0, Y2 + 0.05, -49.0), _u(-4.0, Y2 + 0.05, -58.0),
				_u(5.0, Y2 + 0.05, -62.0), _u(13.0, Y2 + 0.05, -66.0), _u(-13.0, Y2 + 0.05, -72.0)],
			"waves": [
				{"after": 1.5, "max_alive": 99, "units": ["zombie", "ghoul", "zombie", "ghoul", "breacher"]},
			],
		},
	]

	var portals: Array[Dictionary] = [
		{"pos": _g(0.0, 0.1, 90.5), "width": 2.4},
		{"pos": _u(0.0, Y1 + 0.1, 67.5), "width": 4.0},
		{"pos": _u(0.0, Y1 + 0.1, 36.0), "width": 4.6},
		{"pos": _u(0.0, Y1 + 0.1, -8.0), "width": 7.0},
		{"pos": _u(0.0, Y2 + 0.1, -28.0), "width": 7.0},
		{"pos": _u(0.0, Y2 + 0.1, -82.0), "width": 7.0},
		{"pos": _u(0.0, Y3 + 0.1, -92.0), "width": 7.0},
	]

	return {
		"layout_version": LAYOUT_VERSION,
		"level_root": level,
		"spawn_pos": _g(_road_x(START_Z), 0.1, START_Z),
		"ballroom_entry_pos": _g(0.0, 0.1, 90.0),
		"ledger_pos": _u(0.0, Y3 + 0.1, -100.0),
		"goal_pos": _u(0.0, Y3 + 0.1, -100.0),
		"goal_only": true,
		"encounters": encounters,
		"portals": portals,
		"door_lamps": lamps,
		"pickups": [
			{"pos": _g(-8.6, 0.0, 109.5), "weapon_id": "shotgun", "label": "GALA-12 PUMP SHOTGUN"},
			{"pos": _u(9.6, Y1, 64.0), "weapon_id": "smg", "label": "VX-9 SMG"},
			{"pos": _u(-17.5, Y1, 7.0), "weapon_id": "magnum", "label": "BLACKHAWK .50 MAGNUM"},
			{"pos": _u(-21.0, Y2, -78.0), "weapon_id": "rifle", "label": "MARKSMAN RIFLE"},
		],
		"ammo_boxes": [
			_g(9.0, 0.05, 109.0), _g(20.0, 0.05, 68.0), _u(-9.6, Y1 + 0.05, 64.0), _u(17.5, Y1 + 0.05, 24.0),
			_u(20.0, Y2 + 0.05, -34.0), _u(-20.0, Y2 + 0.05, -76.0), _u(-2.6, Y2 + 0.05, -80.0), _u(2.6, Y2 + 0.05, -80.0),
			_u(-21.0, Y3 + 0.05, -106.0), _u(21.0, Y3 + 0.05, -106.0), _u(-21.0, Y3 + 0.05, -130.0), _u(21.0, Y3 + 0.05, -130.0),
		],
		"bounds": Rect2(-55.5, -215.0, 111.0, 493.0),
		"surface_y": -1.5,
		"sight_range": 21.0,
		# Boss arena
		"boss_trigger_z": -99.0 * S,
		"boss_gate": gate,
		"boss_pos": _u(0.0, Y3 + 1.2, -131.0),
		"boss_area": Rect2(-29.0, -205.0, 58.0, 55.0),
		"boss_graves": [_u(-16.0, Y3 + 0.05, -104.0), _u(16.0, Y3 + 0.05, -104.0), _u(-19.0, Y3 + 0.05, -118.0),
			_u(19.0, Y3 + 0.05, -118.0), _u(-13.0, Y3 + 0.05, -133.0), _u(13.0, Y3 + 0.05, -133.0)],
	}


static func _grave_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for sx in [-1.0, 1.0]:
		for x in [7.0, 12.4, 18.0]:
			for z in [74.0, 80.5, 87.0, 93.5, 100.0]:
				out.append(_g(float(sx) * float(x), 0.05, float(z) + 1.3))
	return out


# ---------------------------------------------------------------- look & light

static func _make_palette() -> Dictionary:
	var stone := _TexGen.gothic_stone(Color(0.50, 0.52, 0.52))
	stone.roughness = 0.94
	var dark_stone := _TexGen.gothic_stone(Color(0.33, 0.36, 0.37))
	dark_stone.roughness = 0.95
	var floor_stone := _TexGen.concrete_floor(Color(0.44, 0.46, 0.45))
	var hall_floor := _TexGen.concrete_floor(Color(0.36, 0.40, 0.41))
	hall_floor.roughness = 0.72
	var pit_floor := _TexGen.concrete_floor(Color(0.46, 0.39, 0.35))
	var earth := _TexGen.concrete_wall(Color(0.16, 0.15, 0.12))
	earth.roughness = 1.0
	var turf := _TexGen.fabric(Color(0.13, 0.17, 0.12), 1.0)
	# These cover large surfaces: tile in world space so no slab stretches its texture.
	for m in [stone, dark_stone, floor_stone, hall_floor, pit_floor, earth, turf]:
		var sm := m as StandardMaterial3D
		sm.uv1_triplanar = true
		sm.uv1_world_triplanar = true
		sm.uv1_scale = Vector3.ONE * 0.28
	turf.uv1_scale = Vector3.ONE * 0.6
	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color(0.66, 0.61, 0.49)
	bone.roughness = 0.88
	var bone_dark := StandardMaterial3D.new()
	bone_dark.albedo_color = Color(0.05, 0.045, 0.04)
	bone_dark.roughness = 1.0
	return {
		"stone": stone, "dark_stone": dark_stone, "floor": floor_stone, "hall_floor": hall_floor, "pit_floor": pit_floor,
		"earth": earth, "turf": turf, "bone": bone, "bone_dark": bone_dark,
		"wood": _TexGen.weathered_wood(Color(0.32, 0.23, 0.16)),
		"dark_wood": _TexGen.weathered_wood(Color(0.17, 0.12, 0.09)),
		"dead_bark": _TexGen.weathered_wood(Color(0.12, 0.11, 0.11)),
		"iron": _TexGen.gunmetal(Color(0.13, 0.13, 0.14), 0.8, 0.5),
		"brass": _TexGen.gunmetal(Color(0.46, 0.38, 0.22), 0.7, 0.6),
		"canvas": _TexGen.fabric(Color(0.30, 0.31, 0.26), 0.95),
		"soul": _SC._glow(SOUL, 2.6), "ember": _SC._glow(EMBER, 3.0), "candle": _SC._glow(Color(1.0, 0.74, 0.40), 2.4),
		"worklamp": _SC._glow(Color(1.0, 0.95, 0.82), 3.4),
	}


static func _build_night(parent: Node3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.035, 0.05, 0.12)
	sky_mat.sky_horizon_color = Color(0.20, 0.26, 0.40)
	sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.05)
	sky_mat.ground_horizon_color = Color(0.15, 0.20, 0.31)
	sky_mat.sky_curve = 0.12
	sky_mat.sun_angle_max = 7.0
	sky_mat.sun_curve = 0.06
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.25
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.05
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.tonemap_white = 5.0
	var we := WorldEnvironment.new()
	we.name = "TombNight"
	we.environment = env
	parent.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.68, 0.79, 1.0)
	moon.shadow_enabled = true
	moon.shadow_bias = 0.03
	moon.shadow_normal_bias = 1.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	moon.directional_shadow_max_distance = 80.0
	# Behind the mausoleum, so it stands in silhouette as you walk up.
	moon.rotation_degrees = Vector3(-27.0, 158.0, 0.0)
	parent.add_child(moon)
	var disk := MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = 5.2
	dm.height = 10.4
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(0.86, 0.91, 1.0)
	dmat.disable_fog = true
	dm.material = dmat
	disk.mesh = dm
	disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disk.position = _g(0.0, 0.0, 110.0) + moon.transform.basis.z * 150.0
	parent.add_child(disk)
	var atm := _Atmosphere.new()
	atm.name = "Atmosphere"
	atm.set("env", env)
	atm.set("moon", moon)
	atm.set("disk", disk)
	atm.set("arena_z", -92.0 * S)
	atm.set("moon_energy", 1.15)
	parent.add_child(atm)


# ---------------------------------------------------------------- shared pieces

## One collider, but the visible surface is cut into tiles: each mesh only accepts a handful
## of lights in this renderer, so a single huge slab would drop most of its torches.
static func _slab(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, cell: float = 8.0) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	parent.add_child(sb)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	sb.add_child(cs)
	var nx := maxi(1, int(ceil(sz.x / cell)))
	var ny := maxi(1, int(ceil(sz.y / cell)))
	var nz := maxi(1, int(ceil(sz.z / cell)))
	var mesh := BoxMesh.new()
	mesh.size = Vector3(sz.x / float(nx), sz.y / float(ny), sz.z / float(nz))
	mesh.material = mat
	for ix in nx:
		for iy in ny:
			for iz in nz:
				var mi := MeshInstance3D.new()
				mi.mesh = mesh
				mi.position = Vector3((float(ix) + 0.5) * mesh.size.x, (float(iy) + 0.5) * mesh.size.y, (float(iz) + 0.5) * mesh.size.z) - sz * 0.5
				sb.add_child(mi)


## Wall along x at depth z (local floor y 0) with one centred opening.
static func _gable(parent: Node3D, z: float, half_w: float, h: float, gap_half: float, gap_h: float, mat: Material, thick: float = 1.0) -> void:
	var side := half_w - gap_half
	for sx in [-1.0, 1.0]:
		_slab(parent, Vector3(side, h, thick), Vector3(float(sx) * (gap_half + side * 0.5), h * 0.5, z), mat)
	_slab(parent, Vector3(gap_half * 2.0, h - gap_h, thick), Vector3(0.0, gap_h + (h - gap_h) * 0.5, z), mat)


## Gable on the underground plan.
static func _ugable(parent: Node3D, z: float, half_w: float, h: float, gap_half: float, gap_h: float, mat: Material, thick: float) -> void:
	_gable(parent, z * S, half_w * S, h * S, gap_half * S, gap_h * S, mat, thick)


static func _arch_trim(parent: Node3D, z: float, gap_half: float, gap_h: float, mats: Dictionary) -> void:
	z *= S
	gap_half *= S
	gap_h *= S
	for sx in [-1.0, 1.0]:
		_SP._solid_box(parent, Vector3(0.7, gap_h, 1.5), Vector3(float(sx) * (gap_half + 0.3), gap_h * 0.5, z), mats["stone"])
	_SP._vis_box(parent, Vector3(gap_half * 2.0 + 2.0, 0.8, 1.6), Vector3(0.0, gap_h + 0.3, z), mats["stone"])
	for s in [1.0, -1.0]:
		_skull(parent, Vector3(0.0, gap_h + 0.35, z + float(s) * 0.86), 2.2, 0.0 if float(s) < 0.0 else PI, mats)


static func _room(parent: Node3D, nm: String, y: float) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position.y = y
	parent.add_child(n)
	return n


## Stone steps down toward -z over a smooth ramp collider.
static func _steps_down(parent: Node3D, z0: float, y0: float, run: float, drop: float, width: float, mats: Dictionary) -> void:
	var n := int(round(drop / 0.28))
	var d := run / float(n)
	var r := drop / float(n)
	for k in n:
		var top := y0 - float(k + 1) * r
		_SP._vis_box(parent, Vector3(width, 1.2, d + 0.01), Vector3(0.0, top - 0.6 + r * 0.5, z0 - (float(k) + 0.5) * d), mats["stone"] if k % 6 == 0 else mats["floor"])
	var ang := atan2(drop, run)
	var sb := StaticBody3D.new()
	sb.name = "StairRamp"
	sb.collision_layer = 1
	sb.collision_mask = 0
	var length := sqrt(run * run + drop * drop) + 0.1
	sb.position = Vector3(0.0, y0 - drop * 0.5 - 0.25 / cos(ang), z0 - run * 0.5)
	sb.rotation.x = ang
	# Rotating +x lifts the -z end; this stair falls away toward -z.
	sb.rotation.x = -ang
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(width, 0.5, length)
	cs.shape = bx
	sb.add_child(cs)
	parent.add_child(sb)


static func _brazier(parent: Node3D, pos: Vector3, mats: Dictionary, ember: bool = false, rng: float = 13.0, energy: float = 2.2) -> void:
	pos *= S
	_SP._solid_cyl(parent, 0.18, 0.34, 1.1, pos + Vector3(0.0, 0.55, 0.0), mats["dark_stone"])
	_SP._vis_cyl(parent, 0.52, 0.26, 0.4, pos + Vector3(0.0, 1.28, 0.0), mats["iron"])
	_flame(parent, pos + Vector3(0.0, 1.42, 0.0), 1.0, mats["ember"] if ember else mats["soul"])
	_SP._add_omni(parent, pos + Vector3(0.0, 2.2, 0.0), EMBER if ember else SOUL, energy * 1.25, rng * 1.4)


static func _flame(parent: Node3D, pos: Vector3, s: float, mat: Material) -> void:
	for i in 4:
		var f := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = (0.17 - 0.025 * float(i)) * s
		cm.height = (0.42 + 0.17 * float(i % 3)) * s
		cm.radial_segments = 8
		cm.material = mat
		f.mesh = cm
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := float(i) * 1.9
		f.position = pos + Vector3(cos(a) * 0.12 * s, cm.height * 0.5, sin(a) * 0.12 * s)
		f.rotation = Vector3(sin(a) * 0.16, 0.0, -cos(a) * 0.16)
		parent.add_child(f)


static func _sconce(parent: Node3D, pos: Vector3, out: Vector3, mats: Dictionary, light: bool = true) -> void:
	_SP._vis_box(parent, Vector3(0.14, 0.14, 0.14) + out.abs() * 0.3, pos + out * 0.2, mats["iron"])
	_SP._vis_cyl(parent, 0.17, 0.08, 0.22, pos + out * 0.42, mats["iron"])
	_flame(parent, pos + out * 0.42 + Vector3(0.0, 0.08, 0.0), 0.62, mats["soul"])
	if light:
		_SP._add_omni(parent, pos + out * 0.9 + Vector3(0.0, 0.4, 0.0), SOUL, 1.7, 10.0)


static var _skull_mesh: ArrayMesh = null


## A small two-surface skull (bone, dark sockets), shared by every pile and wall. Faces -z.
static func skull_mesh(mats: Dictionary) -> ArrayMesh:
	if _skull_mesh == null:
		var st := SurfaceTool.new()
		var cran := SphereMesh.new()
		cran.radius = 0.12
		cran.height = 0.23
		cran.radial_segments = 14
		cran.rings = 8
		st.append_from(cran, 0, Transform3D(Basis.from_scale(Vector3(0.92, 1.0, 1.14)), Vector3(0.0, 0.03, 0.02)))
		var jaw := BoxMesh.new()
		jaw.size = Vector3(0.115, 0.10, 0.11)
		st.append_from(jaw, 0, Transform3D(Basis(), Vector3(0.0, -0.085, -0.045)))
		var cheek := BoxMesh.new()
		cheek.size = Vector3(0.17, 0.035, 0.07)
		st.append_from(cheek, 0, Transform3D(Basis(), Vector3(0.0, -0.030, -0.075)))
		_skull_mesh = st.commit()
		var sd := SurfaceTool.new()
		var eye := SphereMesh.new()
		eye.radius = 0.034
		eye.height = 0.06
		eye.radial_segments = 10
		eye.rings = 6
		for sx in [-1.0, 1.0]:
			sd.append_from(eye, 0, Transform3D(Basis(), Vector3(float(sx) * 0.046, 0.010, -0.106)))
		var nose := BoxMesh.new()
		nose.size = Vector3(0.024, 0.036, 0.03)
		sd.append_from(nose, 0, Transform3D(Basis(), Vector3(0.0, -0.030, -0.104)))
		for i in 4:
			var tooth := BoxMesh.new()
			tooth.size = Vector3(0.008, 0.03, 0.01)
			sd.append_from(tooth, 0, Transform3D(Basis(), Vector3(-0.036 + 0.024 * float(i), -0.092, -0.098)))
		sd.commit(_skull_mesh)
		_skull_mesh.surface_set_material(0, mats["bone"])
		_skull_mesh.surface_set_material(1, mats["bone_dark"])
	return _skull_mesh


static func _skull(parent: Node3D, pos: Vector3, s: float, yaw: float, mats: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = skull_mesh(mats)
	mi.position = pos
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * s
	parent.add_child(mi)


static func _skull_field(parent: Node3D, xfs: Array[Transform3D], mats: Dictionary) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = skull_mesh(mats)
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	parent.add_child(mmi)


static func _skull_pile(parent: Node3D, pos: Vector3, mats: Dictionary, count: int = 26) -> void:
	pos *= S
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 97.0 + pos.z * 13.0)
	var xfs: Array[Transform3D] = []
	for i in count:
		var h := pow(rng.randf(), 1.6) * 0.75
		var rad := (0.85 - h) * sqrt(rng.randf())
		var a := rng.randf() * TAU
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))
		xfs.append(Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.95, 1.2)), pos + Vector3(cos(a) * rad, 0.10 + h, sin(a) * rad)))
	_skull_field(parent, xfs, mats)


## A burial shelf wall: rows of niches packed with skulls. `out` points into the room.
static func _bone_niches(parent: Node3D, x: float, z0: float, z1: float, out_x: float, rows: int, mats: Dictionary) -> void:
	x *= S
	z0 *= S
	z1 *= S
	rows += 3
	var zc := (z0 + z1) * 0.5
	var ln := absf(z1 - z0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x * 11.0 + z0 * 3.0)
	var xfs: Array[Transform3D] = []
	_SP._vis_box(parent, Vector3(0.06, float(rows) * 0.95 + 0.3, ln), Vector3(x + out_x * 0.03, 0.6 + float(rows) * 0.475, zc), mats["bone_dark"])
	for r in rows + 1:
		_SP._vis_box(parent, Vector3(0.62, 0.16, ln), Vector3(x + out_x * 0.31, 0.62 + float(r) * 0.95, zc), mats["stone"])
	for s in 4:
		_SP._vis_box(parent, Vector3(0.6, float(rows) * 0.95 + 0.2, 0.22), Vector3(x + out_x * 0.3, 0.6 + float(rows) * 0.475, z0 + (z1 - z0) * float(s) / 3.0), mats["stone"])
	for r in rows:
		var n := int(ln / 0.34)
		for i in n:
			if rng.randf() < 0.13:
				continue
			var yaw := (-PI * 0.5 if out_x > 0.0 else PI * 0.5) + rng.randf_range(-0.45, 0.45)
			var p := Vector3(x + out_x * rng.randf_range(0.30, 0.42), 0.82 + float(r) * 0.95, minf(z0, z1) + 0.17 + float(i) * 0.34)
			xfs.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(1.0, 1.25)), p))
	_skull_field(parent, xfs, mats)


## Stone coffin on a plinth: chest-high cover. `open` slides the lid half off.
static func _sarcophagus(parent: Node3D, pos: Vector3, along_z: bool, mats: Dictionary, open: bool = false) -> void:
	pos *= S
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = 0.0 if along_z else PI * 0.5
	parent.add_child(n)
	_SP._solid_box(n, Vector3(1.7, 0.25, 3.1), Vector3(0.0, 0.125, 0.0), mats["dark_stone"])
	_SP._solid_box(n, Vector3(1.3, 0.75, 2.6), Vector3(0.0, 0.62, 0.0), mats["stone"])
	for i in 4:
		_SP._vis_box(n, Vector3(1.38, 0.62, 0.10), Vector3(0.0, 0.62, -1.05 + float(i) * 0.7), mats["dark_stone"])
	var lid := Node3D.new()
	lid.position = Vector3(0.42 if open else 0.0, 1.08, 0.12 if open else 0.0)
	lid.rotation = Vector3(0.0, 0.16, -0.10) if open else Vector3.ZERO
	n.add_child(lid)
	_SP._vis_box(lid, Vector3(1.45, 0.16, 2.75), Vector3.ZERO, mats["stone"])
	_SP._vis_box(lid, Vector3(1.05, 0.10, 2.35), Vector3(0.0, 0.12, 0.0), mats["stone"])
	if open:
		_SP._vis_box(n, Vector3(1.0, 0.03, 2.2), Vector3(-0.05, 1.0, 0.0), mats["bone_dark"])
		return
	# A recumbent effigy carved on the lid.
	_SP._vis_sphere(lid, 0.17, Vector3(0.0, 0.26, -0.85), mats["stone"])
	_SP._vis_box(lid, Vector3(0.52, 0.18, 0.75), Vector3(0.0, 0.22, -0.30), mats["stone"])
	_SP._vis_box(lid, Vector3(0.40, 0.14, 1.05), Vector3(0.0, 0.20, 0.55), mats["stone"])
	_SP._vis_box(lid, Vector3(0.05, 0.05, 1.25), Vector3(0.0, 0.33, 0.1), mats["dark_stone"])


## A robed, hooded king leaning on a sword, `h` metres tall, facing local +z.
static func _statue(parent: Node3D, pos: Vector3, yaw: float, h: float, mats: Dictionary) -> void:
	pos *= S
	h *= S
	var s := h / 5.0
	_SP._solid_box(parent, Vector3(3.0, 1.2, 3.0) * maxf(s * 0.62, 0.6), pos + Vector3(0.0, 0.6 * maxf(s * 0.62, 0.6), 0.0), mats["dark_stone"])
	var n := Node3D.new()
	n.position = pos + Vector3(0.0, 1.2 * maxf(s * 0.62, 0.6), 0.0)
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	parent.add_child(n)
	var m: Material = mats["stone"]
	_SP._vis_cyl(n, 0.55, 0.95, 2.6, Vector3(0.0, 1.3, 0.0), m)
	for i in 7:
		var a := -1.2 + float(i) * 0.4
		var fold := _SP._vis_cyl(n, 0.08, 0.17, 2.5, Vector3(sin(a) * 0.74, 1.25, cos(a) * 0.74), m)
		fold.rotation = Vector3(-cos(a) * 0.13, 0.0, sin(a) * 0.13)
	_SP._vis_cyl(n, 0.62, 0.52, 1.1, Vector3(0.0, 3.05, 0.0), m)
	var shoulders := _SP._vis_sphere(n, 0.62, Vector3(0.0, 3.55, 0.0), m)
	shoulders.scale = Vector3(1.35, 0.55, 0.85)
	var hood := _SP._vis_sphere(n, 0.42, Vector3(0.0, 4.18, 0.02), m)
	hood.scale = Vector3(0.92, 1.15, 1.0)
	_SP._vis_sphere(n, 0.29, Vector3(0.0, 4.12, 0.20), mats["bone_dark"])
	for sx in [-1.0, 1.0]:
		var arm := _SP._vis_cyl(n, 0.20, 0.26, 1.45, Vector3(float(sx) * 0.52, 2.95, 0.42), m)
		arm.rotation = Vector3(-0.75, 0.0, float(sx) * -0.55)
		_SP._vis_sphere(n, 0.05, Vector3(float(sx) * 0.10, 4.16, 0.46), mats["soul"])
	_SP._vis_box(n, Vector3(0.16, 2.3, 0.06), Vector3(0.0, 1.35, 0.98), m)
	_SP._vis_box(n, Vector3(0.86, 0.14, 0.14), Vector3(0.0, 2.45, 0.98), m)
	_SP._vis_cyl(n, 0.06, 0.06, 0.5, Vector3(0.0, 2.72, 0.98), m)


## Carved pillar with base, banded shaft and spreading capital.
static func _pillar(parent: Node3D, pos: Vector3, h: float, r: float, mats: Dictionary) -> void:
	pos *= S
	h *= S
	r *= 1.25
	_SP._solid_box(parent, Vector3(r * 2.9, 0.7, r * 2.9), pos + Vector3(0.0, 0.35, 0.0), mats["dark_stone"])
	_SP._solid_cyl(parent, r * 0.92, r, h, pos + Vector3(0.0, h * 0.5, 0.0), mats["stone"])
	for i in 8:
		var a := TAU * float(i) / 8.0
		_SP._vis_cyl(parent, r * 0.16, r * 0.18, h - 1.8, pos + Vector3(cos(a) * r * 0.95, h * 0.5, sin(a) * r * 0.95), mats["stone"])
	_SP._vis_cyl(parent, r * 1.15, r * 1.15, 0.24, pos + Vector3(0.0, h * 0.42, 0.0), mats["dark_stone"])
	_SP._vis_cyl(parent, r * 1.8, r * 1.0, 1.0, pos + Vector3(0.0, h - 0.9, 0.0), mats["stone"])
	_SP._vis_box(parent, Vector3(r * 3.7, 0.4, r * 3.7), pos + Vector3(0.0, h - 0.2, 0.0), mats["dark_stone"])


## Broken-open floor where something claws its way up.
static func _burst_grave(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	pos *= S
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 53.0 + pos.z * 17.0)
	_SP._vis_cyl(parent, 0.80, 0.95, 0.05, pos + Vector3(0.0, 0.01, 0.0), mats["earth"])
	for i in 9:
		var a := TAU * float(i) / 9.0 + rng.randf_range(-0.2, 0.2)
		var sz := Vector3(rng.randf_range(0.25, 0.5), 0.09, rng.randf_range(0.2, 0.42))
		var sl := _SP._vis_box(parent, sz, pos + Vector3(cos(a) * 0.95, 0.09, sin(a) * 0.95), mats["dark_stone"])
		sl.rotation = Vector3(rng.randf_range(-0.4, 0.4), a, rng.randf_range(-0.4, 0.4))


## Rafter-thick roots pushing through a ceiling.
static func _roots(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	pos *= S
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 71.0 + pos.z * 23.0)
	for i in 6:
		var ln := rng.randf_range(0.8, 2.4)
		var c := _SP._vis_cyl(parent, 0.07, 0.015, ln, pos + Vector3(rng.randf_range(-0.9, 0.9), -ln * 0.46, rng.randf_range(-0.9, 0.9)), mats["dead_bark"], 8)
		c.rotation = Vector3(rng.randf_range(-0.35, 0.35), 0.0, rng.randf_range(-0.35, 0.35))


# ---------------------------------------------------------------- the surface

const _GRASS_SHADER := "
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
varying float h;
void vertex() {
	h = UV.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float g = sin(TIME * 1.3 + w.x * 0.35 + w.z * 0.22) + 0.5 * sin(TIME * 2.9 + w.x * 1.1);
	VERTEX.x += g * 0.07 * h * h;
	VERTEX.z += g * 0.04 * h * h;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	ALBEDO = mix(vec3(0.045, 0.065, 0.045), vec3(0.24, 0.31, 0.24), h) * (0.75 + 0.5 * COLOR.r);
	ROUGHNESS = 1.0;
}
"


const _ROAD_SHADER := "
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, specular_disabled;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.3 + 7.0) * 0.3 + noise(p * 5.1 + 3.0) * 0.15; }
float rut(float u) { return smoothstep(0.20, 0.03, abs(abs(u) - 0.42)); }
float height(vec2 p, float u) { return fbm(p * 2.2) * 0.10 + noise(p * 11.0) * 0.025 - rut(u + (noise(p * 0.7) - 0.5) * 0.12) * 0.05; }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float u = UV.x * 2.0 - 1.0;
	float r = rut(u + (noise(p * 0.7) - 0.5) * 0.12);
	float n = fbm(p * 1.1);
	vec3 col = mix(vec3(0.23, 0.16, 0.10), vec3(0.42, 0.31, 0.20), n);
	col *= mix(1.0, 0.76, r);
	float mane = smoothstep(0.22, 0.05, abs(u)) * smoothstep(0.42, 0.62, noise(p * 1.7));
	col = mix(col, vec3(0.10, 0.13, 0.08), mane * 0.75);
	float stone = smoothstep(0.80, 0.88, noise(p * 10.0)) * (1.0 - r);
	col = mix(col, vec3(0.42, 0.39, 0.34), stone * 0.4);
	float e = 0.06;
	float h = height(p, u);
	vec3 nw = normalize(vec3(h - height(p + vec2(e, 0.0), u + e / 2.4), e, h - height(p + vec2(0.0, e), u)));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = mix(1.0, 0.8, r);
	ALPHA = smoothstep(0.0, 0.22, 1.0 - abs(u) - fbm(p * 1.6) * 0.42);
}
"


## Centre line of the dirt road: straight at the graveyard gate, winding further out.
static func _road_x(z: float) -> float:
	return smoothstep(120.0, 150.0, z) * 6.0 * sin((z - 120.0) * 0.045)


## A flat ribbon that follows the centre line; ruts, stones and ragged edges are in the shader.
static func _dirt_road(f: Node3D, z0: float, z1: float, half: float) -> void:
	var sh := Shader.new()
	sh.code = _ROAD_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	# In lengths, because each mesh only accepts a handful of lights.
	var step := 12.0
	var z := z0
	while z < z1 - 0.01:
		var ze := minf(z + step, z1)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 12
		for i in n:
			var za := lerpf(z, ze, float(i) / float(n))
			var zb := lerpf(z, ze, float(i + 1) / float(n))
			var a0 := Vector3(_road_x(za) - half, 0.0, za)
			var a1 := Vector3(_road_x(za) + half, 0.0, za)
			var b0 := Vector3(_road_x(zb) - half, 0.0, zb)
			var b1 := Vector3(_road_x(zb) + half, 0.0, zb)
			for v in [[a0, 0.0], [a1, 1.0], [b1, 1.0], [a0, 0.0], [b1, 1.0], [b0, 0.0]]:
				st.set_uv(Vector2(float(v[1]), 0.0))
				st.set_normal(Vector3.UP)
				st.add_vertex(v[0] as Vector3)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.position.y = 0.025
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(mi)
		z = ze


## What stands along the road: bare trees, a broken field fence and the gap in the wall.
static func _roadside(f: Node3D, mats: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in 7:
		var z := 146.0 + float(i) * 13.0
		var s := -1.0 if i % 2 == 0 else 1.0
		_SC._dead_tree(f, Vector3(_road_x(z) + s * rng.randf_range(5.0, 7.0), 0.0, z), mats, rng.randf_range(6.0, 9.0))
	for sx in [-1.0, 1.0]:
		var s := float(sx)
		var prev := Vector3.INF
		for i in 13:
			var z := 194.0 + float(i) * 3.2
			# A post missing here and there.
			if rng.randf() < 0.16:
				prev = Vector3.INF
				continue
			var p := Vector3(_road_x(z) + s * 4.0, 0.0, z)
			var post := _SP._solid_box(f, Vector3(0.14, 1.25, 0.14), p + Vector3(0.0, 0.6, 0.0), mats["dark_wood"])
			post.rotation = Vector3(rng.randf_range(-0.09, 0.09), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.09, 0.09))
			if prev != Vector3.INF:
				for h in [0.5, 0.95]:
					if rng.randf() < 0.2:
						continue
					var a := prev + Vector3(0.0, float(h) + rng.randf_range(-0.06, 0.06), 0.0)
					var b := p + Vector3(0.0, float(h) + rng.randf_range(-0.10, 0.06), 0.0)
					var rail := _SP._vis_box(f, Vector3(0.06, 0.11, a.distance_to(b) + 0.2), (a + b) * 0.5, mats["wood"])
					rail.basis = Basis.looking_at((b - a).normalized())
			prev = p
	# Gateposts where the road comes through the field wall; one leaf of the gate hangs open.
	var gx := _road_x(189.5)
	for sx in [-1.0, 1.0]:
		_SP._solid_box(f, Vector3(0.9, 2.0, 0.9), Vector3(gx + float(sx) * 3.4, 1.0, 189.5), mats["stone"])
		_SP._vis_box(f, Vector3(1.1, 0.2, 1.1), Vector3(gx + float(sx) * 3.4, 2.08, 189.5), mats["dark_stone"])
	var leaf := Node3D.new()
	leaf.position = Vector3(gx - 2.9, 0.0, 189.2)
	leaf.rotation = Vector3(0.0, 1.25, -0.05)
	f.add_child(leaf)
	for h in [0.35, 0.72, 1.09]:
		_SP._vis_box(leaf, Vector3(2.7, 0.13, 0.06), Vector3(1.4, float(h), 0.0), mats["wood"])
	for x in [0.1, 1.4, 2.7]:
		_SP._vis_box(leaf, Vector3(0.12, 1.2, 0.09), Vector3(float(x), 0.72, 0.0), mats["dark_wood"])


static func _build_field(level: Node3D, mats: Dictionary) -> void:
	var f := _room(level, "Field", 0.0)
	f.position.z = OZ
	# Four slabs leave the stair hole open (x -2.4..2.4, z 79.5..87.5) under the mausoleum.
	_slab(f, Vector3(290.0, 1.0, 222.5), Vector3(0.0, -0.5, 198.75), mats["turf"], 24.0)
	_slab(f, Vector3(290.0, 1.0, 149.5), Vector3(0.0, -0.5, 4.75), mats["turf"], 24.0)
	for sx in [-1.0, 1.0]:
		_slab(f, Vector3(142.6, 1.0, 8.0), Vector3(float(sx) * 73.7, -0.5, 83.5), mats["turf"], 24.0)
	_dirt_road(f, 93.4, 252.0, 2.9)
	_roadside(f, mats)

	# Tall grass.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 7:
		var a := rng.randf() * TAU
		var o := Vector3(rng.randf_range(-0.2, 0.2), 0.0, rng.randf_range(-0.2, 0.2))
		var side := Vector3(cos(a), 0.0, sin(a)) * 0.03
		var tip := o + Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(0.38, 0.72), rng.randf_range(-0.14, 0.14))
		for v in [[o - side, 0.0], [o + side, 0.0], [tip, 1.0]]:
			st.set_uv(Vector2(0.5, float(v[1])))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0] as Vector3)
	var tuft := st.commit()
	var sh := Shader.new()
	sh.code = _GRASS_SHADER
	var gm := ShaderMaterial.new()
	gm.shader = sh
	tuft.surface_set_material(0, gm)
	var spots: Array[Transform3D] = []
	while spots.size() < 25000:
		var x := rng.randf_range(-78.0, 78.0)
		var z := rng.randf_range(18.0, 254.0)
		if absf(x - _road_x(z)) < 2.2 and z > 88.0:
			continue
		var in_yard := absf(x) < 23.5 and z > 65.0 and z < 112.0
		if in_yard and (rng.randf() < 0.7 or (absf(x) < 5.4 and z < 93.0)):
			continue
		var s := rng.randf_range(0.7, 1.35) * (0.55 if in_yard else 1.0)
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(x, 0.0, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tuft
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		mm.set_instance_color(i, Color(rng.randf(), 0.0, 0.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Grass"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(mmi)

	# Low drystone walls mark the field; an unseen barrier stands on them.
	for w in [[Vector3(-56.0, 0.0, 134.0), Vector3(0.8, 1.1, 204.5)], [Vector3(56.0, 0.0, 134.0), Vector3(0.8, 1.1, 204.5)],
			[Vector3(0.0, 0.0, 236.0), Vector3(112.0, 1.1, 0.8)], [Vector3(0.0, 0.0, 32.0), Vector3(112.0, 1.1, 0.8)]]:
		var wp: Vector3 = w[0]
		var ws: Vector3 = w[1]
		if wp.z < 200.0:
			_slab(f, ws, wp + Vector3(0.0, 0.55, 0.0), mats["dark_stone"], 6.0)
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.position = wp + Vector3(0.0, 6.0, 0.0)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(ws.x, 12.0, ws.z)
		cs.shape = bx
		sb.add_child(cs)
		f.add_child(sb)

	# The field's south wall, open where the road comes through.
	var gap := _road_x(189.5)
	for sx in [-1.0, 1.0]:
		var end := gap + float(sx) * 3.8
		var ln := 56.0 - float(sx) * end
		_slab(f, Vector3(ln, 1.1, 0.8), Vector3(end + float(sx) * ln * 0.5, 0.55, 189.5), mats["dark_stone"], 6.0)

	# Dark hills and a bare treeline close the horizon.
	# In a node of their own: the hills reach down into the tomb, so they hide once he's below.
	var hz := Node3D.new()
	hz.name = "Horizon"
	f.add_child(hz)
	for i in 24:
		var a := TAU * float(i) / 24.0
		var hill := _SP._vis_sphere(hz, 30.0, Vector3(cos(a) * 104.0, -13.0, 138.0 + sin(a) * 152.0), mats["turf"])
		hill.scale = Vector3(1.2, rng.randf_range(0.65, 0.95), 1.2)
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 52:
		var a := TAU * float(i) / 52.0 + rng.randf_range(-0.08, 0.08)
		var r := rng.randf_range(64.0, 74.0)
		_SC._dead_tree(hz, Vector3(cos(a) * r, 0.0, 136.0 + sin(a) * r * 1.65), mats, rng.randf_range(6.0, 11.0))
	for p in [Vector3(-31.0, 0.0, 138.0), Vector3(36.0, 0.0, 126.0), Vector3(-38.0, 0.0, 90.0), Vector3(15.0, 0.0, 152.0), Vector3(-17.0, 0.0, 166.0), Vector3(38.0, 0.0, 62.0), Vector3(-34.0, 0.0, 50.0)]:
		_SC._dead_tree(f, p, mats, 7.5)
	for i in 42:
		var bp := Vector3(rng.randf_range(-50.0, 50.0), 0.0, rng.randf_range(118.0, 232.0))
		if absf(bp.x - _road_x(bp.z)) < 5.0 or absf(bp.z - 189.5) < 1.5:
			continue
		var br := _SP._solid_cyl(f, 0.35, 0.65, 0.8, bp + Vector3(0.0, 0.3, 0.0), mats["dark_stone"], 9)
		br.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))


static func _build_graveyard(level: Node3D, mats: Dictionary) -> void:
	var g := _room(level, "Graveyard", 0.0)
	g.position.z = OZ
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# Iron railings round the plot, gate on the south side.
	var runs := [[Vector3(-24.0, 0.0, 112.0), Vector3(-2.6, 0.0, 112.0)], [Vector3(2.6, 0.0, 112.0), Vector3(24.0, 0.0, 112.0)],
		[Vector3(-24.0, 0.0, 64.0), Vector3(24.0, 0.0, 64.0)], [Vector3(-24.0, 0.0, 64.0), Vector3(-24.0, 0.0, 112.0)], [Vector3(24.0, 0.0, 64.0), Vector3(24.0, 0.0, 112.0)]]
	var bars: Array[Transform3D] = []
	for run in runs:
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var ln := a.distance_to(b)
		var mid := (a + b) * 0.5
		var along_x := absf(a.x - b.x) > 0.1
		var ext := Vector3(ln, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, ln)
		_SP._solid_box(g, ext + Vector3(0.0 if along_x else 0.35, 0.45, 0.35 if along_x else 0.0), mid + Vector3(0.0, 0.22, 0.0), mats["dark_stone"])
		for h in [0.62, 1.55]:
			_SP._vis_box(g, ext + Vector3(0.0 if along_x else 0.05, 0.05, 0.05 if along_x else 0.0), mid + Vector3(0.0, float(h), 0.0), mats["iron"])
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.position = mid + Vector3(0.0, 0.95, 0.0)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = ext + Vector3(0.0 if along_x else 0.2, 1.9, 0.2 if along_x else 0.0)
		cs.shape = bx
		sb.add_child(cs)
		g.add_child(sb)
		var n := int(ln / 0.32)
		for i in n:
			bars.append(Transform3D(Basis(), a.lerp(b, (float(i) + 0.5) / float(n)) + Vector3(0.0, 1.05, 0.0)))
		for i in int(ln / 5.3) + 1:
			var pp := a.lerp(b, float(i) / float(int(ln / 5.3)))
			_SP._solid_box(g, Vector3(0.6, 2.2, 0.6), pp + Vector3(0.0, 1.1, 0.0), mats["stone"])
			_SP._vis_box(g, Vector3(0.8, 0.2, 0.8), pp + Vector3(0.0, 2.25, 0.0), mats["dark_stone"])
	var bar_mesh := CylinderMesh.new()
	bar_mesh.top_radius = 0.006
	bar_mesh.bottom_radius = 0.024
	bar_mesh.height = 1.5
	bar_mesh.radial_segments = 6
	bar_mesh.material = mats["iron"]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bar_mesh
	mm.instance_count = bars.size()
	for i in bars.size():
		mm.set_instance_transform(i, bars[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	g.add_child(mmi)
	for sx in [-1.0, 1.0]:
		_SP._solid_box(g, Vector3(0.9, 3.4, 0.9), Vector3(float(sx) * 2.6, 1.7, 112.0), mats["stone"])
		_SP._vis_sphere(g, 0.42, Vector3(float(sx) * 2.6, 3.75, 112.0), mats["dark_stone"])

	# Headstones, each with a mound in front of it.
	for sp in _grave_spots():
		var h := Vector3(sp.x + rng.randf_range(-0.15, 0.15), 0.0, sp.z - OZ - 1.3)
		var node := Node3D.new()
		node.position = h
		node.rotation = Vector3(rng.randf_range(-0.12, 0.10), rng.randf_range(-0.15, 0.15), rng.randf_range(-0.10, 0.10))
		g.add_child(node)
		var kind := rng.randi() % 3
		_SP._vis_box(node, Vector3(1.1, 0.2, 0.5), Vector3(0.0, 0.08, 0.0), mats["dark_stone"])
		if kind == 0:
			_SP._solid_box(node, Vector3(0.85, 1.0, 0.2), Vector3(0.0, 0.5, 0.0), mats["stone"])
			var arc := _SP._vis_cyl(node, 0.425, 0.425, 0.2, Vector3(0.0, 1.0, 0.0), mats["stone"])
			arc.rotation.x = PI * 0.5
		elif kind == 1:
			_SP._solid_box(node, Vector3(0.24, 1.6, 0.22), Vector3(0.0, 0.8, 0.0), mats["stone"])
			_SP._vis_box(node, Vector3(0.95, 0.24, 0.22), Vector3(0.0, 1.15, 0.0), mats["stone"])
		else:
			_SP._solid_box(node, Vector3(0.75, 1.25, 0.28), Vector3(0.0, 0.62, 0.0), mats["dark_stone"])
			_SP._vis_box(node, Vector3(0.95, 0.16, 0.4), Vector3(0.0, 1.3, 0.0), mats["stone"])
		var mound := _SP._vis_sphere(g, 0.6, Vector3(h.x, -0.08, h.z + 1.3), mats["earth"])
		mound.scale = Vector3(0.95, 0.38, 1.6)

	# The mausoleum: a small temple front over the stair.
	_gable(g, 90.5, 4.0, 4.6, 1.3, 3.2, mats["stone"], 0.7)
	for sx in [-1.0, 1.0]:
		var s := float(sx)
		_slab(g, Vector3(0.7, 4.6, 13.0), Vector3(s * 4.0, 2.3, 84.35), mats["stone"], 5.0)
		_SP._solid_cyl(g, 0.28, 0.34, 4.0, Vector3(s * 2.3, 2.2, 92.6), mats["stone"])
		_SP._solid_cyl(g, 0.28, 0.34, 4.0, Vector3(s * 3.9, 2.2, 92.6), mats["stone"])
		for px in [2.3, 3.9]:
			_SP._vis_box(g, Vector3(0.9, 0.3, 0.9), Vector3(s * float(px), 4.3, 92.6), mats["dark_stone"])
		_sconce(g, Vector3(s * 1.75, 2.3, 90.9), Vector3(0.0, 0.0, 1.0), mats, true)
		# Solid flanks beside the stair hole.
		_SP._solid_box(g, Vector3(1.3, 0.9, 8.0), Vector3(s * 3.05, 0.45, 83.5), mats["dark_stone"])
		var urn := _SP._vis_cyl(g, 0.26, 0.14, 0.6, Vector3(s * 3.05, 1.2, 86.0), mats["brass"])
		urn.name = "Urn"
	_slab(g, Vector3(8.7, 4.6, 0.7), Vector3(0.0, 2.3, 78.0), mats["stone"], 5.0)
	_SP._solid_box(g, Vector3(9.8, 0.55, 16.4), Vector3(0.0, 4.75, 85.4), mats["dark_stone"])
	# Pitched roof and pediment.
	var roof := PrismMesh.new()
	roof.size = Vector3(9.8, 2.3, 16.4)
	roof.material = mats["stone"]
	var rmi := MeshInstance3D.new()
	rmi.mesh = roof
	rmi.position = Vector3(0.0, 6.17, 85.4)
	g.add_child(rmi)
	_SP._vis_box(g, Vector3(0.22, 1.7, 0.22), Vector3(0.0, 8.0, 93.0), mats["dark_stone"])
	_SP._vis_box(g, Vector3(1.0, 0.22, 0.22), Vector3(0.0, 8.2, 93.0), mats["dark_stone"])
	_skull(g, Vector3(0.0, 5.75, 93.72), 3.6, PI, mats)
	# Flush with the ground: even a low lip stops the player dead.
	_SP._vis_box(g, Vector3(8.6, 0.05, 6.2), Vector3(0.0, 0.0, 90.55), mats["floor"])
	_SP._add_omni(g, Vector3(0.0, 2.9, 87.0), SOUL, 1.8, 9.0)

	# The Syndicate dig crew's kit: tent, crates, work lamp.
	_SC._crate_stack(g, Vector3(-11.0, 0.0, 109.4), mats)
	_SP._solid_box(g, Vector3(1.4, 0.8, 0.8), Vector3(10.5, 0.4, 109.8), mats["wood"])
	var tent := PrismMesh.new()
	tent.size = Vector3(3.6, 2.2, 4.4)
	tent.material = mats["canvas"]
	var tmi := MeshInstance3D.new()
	tmi.mesh = tent
	tmi.position = Vector3(-31.0, 1.1, 114.0)
	g.add_child(tmi)
	_SP._solid_box(g, Vector3(2.4, 1.5, 4.2), Vector3(-31.0, 0.7, 114.0), mats["canvas"])
	for lp in [Vector3(-5.4, 0.0, 110.0), Vector3(31.0, 0.0, 100.0)]:
		_SP._solid_cyl(g, 0.05, 0.07, 2.6, lp + Vector3(0.0, 1.3, 0.0), mats["iron"], 8)
		_SP._vis_box(g, Vector3(0.6, 0.36, 0.2), lp + Vector3(0.0, 2.7, 0.0), mats["worklamp"])
		_SP._add_omni(g, lp + Vector3(0.0, 2.5, 0.8), Color(1.0, 0.92, 0.76), 2.2, 13.0)


# ---------------------------------------------------------------- underground

static func _build_first_stair(level: Node3D, mats: Dictionary) -> void:
	var s := _room(level, "MausoleumStair", 0.0)
	var top := 87.5 * S
	_steps_down(s, top, 0.0, 30.0, -Y1, 4.8, mats)
	for sx in [-1.0, 1.0]:
		_slab(s, Vector3(0.8, 17.6, 30.4), Vector3(float(sx) * 2.8, -8.8, top - 15.0), mats["dark_stone"], 5.0)
		for d in [5.0, 12.0, 19.0, 26.0]:
			_sconce(s, Vector3(float(sx) * 2.4, -float(d) * 0.55 + 2.3, top - float(d)), Vector3(-float(sx), 0.0, 0.0), mats, (float(sx) > 0.0) == (int(d) % 2 == 0))
	_slab(s, Vector3(6.4, 17.6, 0.8), Vector3(0.0, -9.2, top + 0.45), mats["dark_stone"], 5.0)
	# Roof over the lower flight, stepping down with it (the field covers the upper part).
	for i in 4:
		_slab(s, Vector3(6.4, 0.8, 7.0), Vector3(0.0, -0.9 - float(i) * 2.4, top - 11.3 - float(i) * 5.6), mats["dark_stone"], 5.0)


static func _shell(r: Node3D, z0: float, z1: float, hw: float, h: float, floor_mat: Material, mats: Dictionary, ceil_mat: Material) -> void:
	z0 *= S
	z1 *= S
	hw *= S
	h *= S
	var ln := z0 - z1
	var zc := (z0 + z1) * 0.5
	_slab(r, Vector3(hw * 2.0 + 2.0, 1.0, ln), Vector3(0.0, -0.5, zc), floor_mat)
	_slab(r, Vector3(hw * 2.0 + 2.0, 1.0, ln), Vector3(0.0, h + 0.5, zc), ceil_mat)
	for sx in [-1.0, 1.0]:
		_slab(r, Vector3(1.0, h, ln), Vector3(float(sx) * (hw + 0.5), h * 0.5, zc), mats["dark_stone"])


static func _build_ossuary(level: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var r := _room(level, "Ossuary", Y1)
	var h := 7.0
	_shell(r, 68.0, 36.0, 12.0, h, mats["floor"], mats, mats["earth"])
	_ugable(r, 67.6, 12.0, h, 1.6, 4.0, mats["dark_stone"], 0.8)
	_arch_trim(r, 36.0, 2.5, 4.4, mats)
	for z in [64.0, 57.0, 50.0, 43.0]:
		for sx in [-1.0, 1.0]:
			var s := float(sx)
			_SP._solid_box(r, Vector3(1.8, h * S, 1.6), Vector3(s * 11.4 * S, h * S * 0.5, (float(z) + 3.0 if float(z) < 64.0 else 66.6) * S), mats["stone"])
		_SP._vis_box(r, Vector3(24.0 * S, 1.1, 1.2), Vector3(0.0, h * S - 0.55, (float(z) + 3.0 if float(z) < 64.0 else 66.6) * S), mats["stone"])
	# Bone shelves between the buttresses (doors take two of the bays).
	for bay in [[-1.0, 58.8, 54.2], [-1.0, 51.8, 47.2], [1.0, 51.8, 47.2], [-1.0, 65.8, 61.2], [1.0, 65.8, 61.2], [1.0, 44.8, 40.2]]:
		var s: float = bay[0]
		_bone_niches(r, s * 12.0, bay[1], bay[2], -s, 5, mats)
	_oak(r, Vector3(-11.94, 0.0, 44.0), Vector3(1.0, 0.0, 0.0), mats, lamps, Y1)
	_oak(r, Vector3(11.94, 0.0, 56.0), Vector3(-1.0, 0.0, 0.0), mats, lamps, Y1)
	for p in [Vector3(-4.8, 0.0, 60.0), Vector3(4.8, 0.0, 53.0), Vector3(-4.8, 0.0, 46.5), Vector3(4.6, 0.0, 61.5), Vector3(-7.6, 0.0, 53.4), Vector3(5.2, 0.0, 45.0), Vector3(-2.6, 0.0, 55.4)]:
		_sarcophagus(r, p, true, mats, p.z < 55.0 and p.x > 0.0)
	_brazier(r, Vector3(-8.6, 0.0, 53.0), mats)
	_brazier(r, Vector3(8.6, 0.0, 46.5), mats)
	_brazier(r, Vector3(8.8, 0.0, 66.0), mats)
	_brazier(r, Vector3(-8.6, 0.0, 39.2), mats)
	for p in [Vector3(-10.0, 0.0, 65.4), Vector3(2.8, 0.0, 62.0), Vector3(9.6, 0.0, 38.6), Vector3(-2.2, 0.0, 51.0)]:
		_skull_pile(r, p, mats)
	for p in [Vector3(-7.0, 0.0, 61.0), Vector3(7.5, 0.0, 60.0), Vector3(-8.0, 0.0, 48.0), Vector3(8.0, 0.0, 43.0)]:
		_burst_grave(r, p, mats)
	for p in [Vector3(-3.0, h, 57.0), Vector3(5.0, h, 49.0), Vector3(0.0, h, 41.0)]:
		_roots(r, p, mats)


static func _oak(r: Node3D, pos: Vector3, facing: Vector3, mats: Dictionary, lamps: Array[Dictionary], y: float) -> void:
	pos *= S
	var before := lamps.size()
	_SC._oak_door(r, pos, facing, mats, lamps)
	for i in range(before, lamps.size()):
		lamps[i]["pos"] = (lamps[i]["pos"] as Vector3) + Vector3(0.0, y, 0.0)


static func _build_crypt(level: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var r := _room(level, "Crypt", Y1)
	var h := 9.0
	_shell(r, 36.0, -8.0, 20.0, h, mats["floor"], mats, mats["dark_stone"])
	_ugable(r, 36.0, 20.0, h, 2.5, 4.4, mats["dark_stone"], 0.9)
	_ugable(r, -8.0, 20.0, h, 4.0, 6.4, mats["dark_stone"], 0.9)
	_arch_trim(r, -8.0, 4.0, 6.4, mats)
	for z in [29.0, 17.0, 5.0]:
		for x in [-9.0, 9.0]:
			_pillar(r, Vector3(float(x), 0.0, float(z)), h, 0.85, mats)
		_SP._vis_box(r, Vector3(40.0 * S, 1.2, 1.4), Vector3(0.0, h * S - 0.6, float(z) * S), mats["stone"])
	for sx in [-1.0, 1.0]:
		_SP._vis_box(r, Vector3(1.4, 1.0, 44.0 * S), Vector3(float(sx) * 9.0 * S, h * S - 0.5, 14.0 * S), mats["stone"])
	# Rows of tombs make the lanes.
	var opened := [Vector3(-6.2, 0.0, 23.0), Vector3(12.0, 0.0, 23.0), Vector3(6.2, 0.0, 0.0)]
	for p in [Vector3(-6.2, 0.0, 23.0), Vector3(6.2, 0.0, 26.0), Vector3(-12.0, 0.0, 23.0), Vector3(12.0, 0.0, 23.0), Vector3(6.2, 0.0, 14.5),
			Vector3(-6.2, 0.0, 8.5), Vector3(-12.0, 0.0, 9.0), Vector3(12.0, 0.0, 8.0), Vector3(6.2, 0.0, 0.0), Vector3(-6.2, 0.0, 1.5), Vector3(15.8, 0.0, 17.0),
			Vector3(-3.0, 0.0, 26.5), Vector3(3.0, 0.0, 19.0), Vector3(-15.6, 0.0, 19.0), Vector3(15.6, 0.0, 30.0), Vector3(-3.0, 0.0, 5.0), Vector3(-15.6, 0.0, 7.0), Vector3(9.2, 0.0, -4.0)]:
		_sarcophagus(r, p, true, mats, p in opened)
	for p in [Vector3(-12.0, 0.0, 30.5), Vector3(12.0, 0.0, 30.5), Vector3(-6.2, 0.0, 14.5), Vector3(6.2, 0.0, 20.5), Vector3(-12.0, 0.0, 2.5), Vector3(12.0, 0.0, 14.5), Vector3(-6.2, 0.0, -3.0), Vector3(12.0, 0.0, -3.0)]:
		_burst_grave(r, p, mats)
	for bay in [[-1.0, 34.0, 27.0], [-1.0, 20.0, 12.0], [1.0, 34.0, 27.0], [1.0, 12.0, 4.0], [-1.0, 4.0, -5.0]]:
		var s: float = bay[0]
		_bone_niches(r, s * 20.0, bay[1], bay[2], -s, 6, mats)
	_oak(r, Vector3(-19.94, 0.0, 24.0), Vector3(1.0, 0.0, 0.0), mats, lamps, Y1)
	_oak(r, Vector3(19.94, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0), mats, lamps, Y1)
	for p in [Vector3(-15.5, 0.0, 26.0), Vector3(15.5, 0.0, 22.0), Vector3(-3.4, 0.0, 12.0), Vector3(3.4, 0.0, 6.0), Vector3(-15.5, 0.0, 1.0), Vector3(15.5, 0.0, -5.0), Vector3(-3.8, 0.0, 32.5)]:
		_brazier(r, p, mats)
	for p in [Vector3(-18.0, 0.0, 34.0), Vector3(3.6, 0.0, 33.0), Vector3(-9.0, 0.0, -6.0), Vector3(17.6, 0.0, 14.6)]:
		_skull_pile(r, p, mats, 34)
	for p in [Vector3(-14.0, h, 15.0), Vector3(0.0, h, 23.0), Vector3(14.0, h, 11.0), Vector3(3.0, h, -1.0)]:
		_roots(r, p, mats)


static func _build_grand_stair(level: Node3D, mats: Dictionary) -> void:
	var r := _room(level, "GrandStair", 0.0)
	_steps_down(r, -8.0 * S, Y1, 30.0, Y1 - Y2, 12.0, mats)
	for sx in [-1.0, 1.0]:
		var s := float(sx)
		_slab(r, Vector3(1.0, 32.0, 30.0), Vector3(s * 6.5, Y2 + 15.0, -18.0 * S), mats["dark_stone"], 7.0)
		for i in 4:
			var d := 3.5 + float(i) * 7.6
			var fy := Y1 - d * 0.5
			_SP._vis_box(r, Vector3(0.6, 14.0, 1.1), Vector3(s * 5.75, fy + 6.0, -8.0 * S - d - 2.8), mats["stone"])
			_sconce(r, Vector3(s * 6.0, fy + 2.8, -8.0 * S - d), Vector3(-s, 0.0, 0.0), mats, true)
	_slab(r, Vector3(14.0, 1.0, 30.0), Vector3(0.0, Y1 + 13.0, -18.0 * S), mats["dark_stone"], 7.0)


static func _build_kings_hall(level: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var r := _room(level, "HallOfKings", Y2)
	var h := 19.0
	_shell(r, -28.0, -82.0, 26.0, h, mats["hall_floor"], mats, mats["dark_stone"])
	_ugable(r, -28.0, 26.0, h, 4.0, 9.0, mats["dark_stone"], 0.9)
	_ugable(r, -82.0, 26.0, h, 4.0, 7.0, mats["dark_stone"], 0.9)
	_arch_trim(r, -28.0, 4.0, 9.0, mats)
	_arch_trim(r, -82.0, 4.0, 7.0, mats)
	# Colossal kings line the walls, pillars carry the vault.
	for z in [-37.0, -52.0, -67.0]:
		for sx in [-1.0, 1.0]:
			var s := float(sx)
			_statue(r, Vector3(s * 22.0, 0.0, float(z)), -s * PI * 0.5, 11.0, mats)
			_pillar(r, Vector3(s * 11.0, 0.0, float(z) - 7.0), h, 1.25, mats)
			_brazier(r, Vector3(s * 17.0, 0.0, float(z) + 5.0), mats, false, 16.0, 2.6)
	for i in 5:
		var z := (-32.0 - float(i) * 11.5) * S
		_SP._vis_box(r, Vector3(52.0 * S, 1.8, 1.8), Vector3(0.0, h * S - 0.9, z), mats["stone"])
	# Hanging fire bowls down the middle.
	for z in [-40.0, -55.0, -70.0]:
		var p := Vector3(0.0, 11.0, float(z) * S)
		_SP._vis_cyl(r, 0.05, 0.05, h * S - 11.0, p + Vector3(0.0, (h * S - 11.0) * 0.5, 0.0), mats["iron"], 6)
		_SP._vis_cyl(r, 1.4, 0.6, 0.7, p, mats["iron"])
		_flame(r, p + Vector3(0.0, 0.3, 0.0), 2.6, mats["soul"])
		_SP._add_omni(r, p + Vector3(0.0, -0.6, 0.0), SOUL, 4.0, 27.0)
	# Tombs of the lesser dead down the nave: low cover.
	for p in [Vector3(-5.0, 0.0, -36.0), Vector3(5.0, 0.0, -40.0), Vector3(-4.6, 0.0, -48.0), Vector3(4.6, 0.0, -54.0), Vector3(-5.0, 0.0, -63.0), Vector3(5.4, 0.0, -70.0), Vector3(-15.0, 0.0, -43.0), Vector3(15.0, 0.0, -57.0), Vector3(-16.0, 0.0, -73.0),
			Vector3(-7.6, 0.0, -42.0), Vector3(8.0, 0.0, -33.0), Vector3(-2.4, 0.0, -55.4), Vector3(8.4, 0.0, -61.0), Vector3(1.8, 0.0, -66.0), Vector3(-8.2, 0.0, -75.6), Vector3(16.0, 0.0, -70.0)]:
		_sarcophagus(r, p, int(absf(p.z)) % 2 == 0, mats, int(absf(p.z)) % 3 == 0)
	for p in [Vector3(-13.0, 0.0, -36.0), Vector3(13.0, 0.0, -46.0), Vector3(-13.0, 0.0, -49.0), Vector3(-4.0, 0.0, -58.0), Vector3(5.0, 0.0, -62.0), Vector3(13.0, 0.0, -66.0), Vector3(-13.0, 0.0, -72.0)]:
		_burst_grave(r, p, mats)
	_oak(r, Vector3(-25.94, 0.0, -66.0), Vector3(1.0, 0.0, 0.0), mats, lamps, Y2)
	_oak(r, Vector3(25.94, 0.0, -50.0), Vector3(-1.0, 0.0, 0.0), mats, lamps, Y2)
	for p in [Vector3(-24.0, 0.0, -30.0), Vector3(24.0, 0.0, -30.5), Vector3(-7.0, 0.0, -80.0), Vector3(7.0, 0.0, -80.0), Vector3(23.0, 0.0, -79.5)]:
		_skull_pile(r, p, mats, 46)


static func _build_arena(level: Node3D, mats: Dictionary) -> StaticBody3D:
	var st := _room(level, "PitStair", 0.0)
	_steps_down(st, -82.0 * S, Y2, 15.0, Y2 - Y3, 12.0, mats)
	for sx in [-1.0, 1.0]:
		_slab(st, Vector3(1.0, 20.0, 15.0), Vector3(float(sx) * 6.5, Y3 + 9.0, -87.0 * S), mats["dark_stone"], 6.0)
		for d in [4.0, 11.0]:
			_sconce(st, Vector3(float(sx) * 6.0, Y2 - float(d) * 0.5 + 2.8, -82.0 * S - float(d)), Vector3(-float(sx), 0.0, 0.0), mats, true)
	_slab(st, Vector3(14.0, 1.0, 15.0), Vector3(0.0, Y2 + 11.5, -87.0 * S), mats["dark_stone"], 6.0)

	var r := _room(level, "WardensPit", Y3)
	var h := 22.0
	_shell(r, -92.0, -144.0, 26.0, h, mats["pit_floor"], mats, mats["earth"])
	_ugable(r, -92.0, 26.0, h, 4.0, 7.0, mats["dark_stone"], 0.9)
	_arch_trim(r, -92.0, 4.0, 7.0, mats)
	_slab(r, Vector3(54.0 * S, h * S, 1.0), Vector3(0.0, h * S * 0.5, -144.0 * S), mats["dark_stone"])
	# Cut the corners so the pit reads round.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var n := Node3D.new()
			n.position = Vector3(float(sx) * 22.5, 0.0, -118.0 + float(sz) * 22.5) * S
			n.rotation.y = float(sx) * float(sz) * PI * 0.25
			r.add_child(n)
			_slab(n, Vector3(17.0 * S, h * S, 1.2), Vector3(0.0, h * S * 0.5, 0.0), mats["dark_stone"])
	# Four broken pillars: the only hard cover from the fire.
	for p in [Vector3(-11.0, 0.0, -109.0), Vector3(11.0, 0.0, -109.0), Vector3(-11.0, 0.0, -125.0), Vector3(11.0, 0.0, -125.0)]:
		_pillar(r, p, 7.0 if p.x * (p.z + 117.0) > 0.0 else h, 1.3, mats)
	for i in 10:
		var a := TAU * (float(i) + 0.5) / 10.0
		var p := Vector3(sin(a) * 23.0, 0.0, -118.0 + cos(a) * 22.5)
		if absf(p.x) < 7.0:
			continue
		_brazier(r, p * Vector3(0.93, 1.0, 1.0), mats, true, 15.0, 2.6)
	# Rings carved into the floor.
	for ring in [6.0, 14.0, 19.5]:
		var t := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = float(ring) * S - 0.14
		tm.outer_radius = float(ring) * S + 0.14
		tm.rings = 64
		tm.ring_segments = 6
		tm.material = mats["dark_stone"]
		t.mesh = tm
		t.scale.y = 0.25
		t.position = Vector3(0.0, 0.0, -117.0 * S)
		r.add_child(t)
	# The plinth the Warden sleeps on, an ember-lit arch behind it.
	_SP._solid_cyl(r, 3.0, 3.6, 0.5, Vector3(0.0, 0.25, -131.0 * S), mats["dark_stone"], 10)
	_SP._solid_cyl(r, 2.2, 2.6, 0.7, Vector3(0.0, 0.85, -131.0 * S), mats["stone"], 10)
	for sx in [-1.0, 1.0]:
		_statue(r, Vector3(float(sx) * 9.0, 0.0, -140.0), 0.0, 9.0, mats)
		_skull_pile(r, Vector3(float(sx) * 4.6, 0.0, -133.0), mats, 60)
		_skull_pile(r, Vector3(float(sx) * 14.0, 0.0, -138.5), mats, 60)
	for i in 9:
		var a := PI * float(i) / 8.0
		_SP._vis_box(r, Vector3(1.5, 2.4, 0.9), Vector3(cos(a) * 7.8, 7.5 + sin(a) * 9.0, -143.2 * S), mats["stone"]).rotation.z = a
	_SP._vis_box(r, Vector3(13.0, 13.5, 0.12), Vector3(0.0, 6.8, -143.55 * S), mats["bone_dark"])
	_SP._add_omni(r, Vector3(0.0, 8.0, -139.5 * S), EMBER, 4.5, 25.0)
	_SP._add_omni(r, Vector3(0.0, 17.0, -116.0 * S), Color(1.0, 0.72, 0.5), 3.4, 44.0)
	for p in [Vector3(-16.0, 0.0, -104.0), Vector3(16.0, 0.0, -104.0), Vector3(-19.0, 0.0, -118.0), Vector3(19.0, 0.0, -118.0), Vector3(-13.0, 0.0, -133.0), Vector3(13.0, 0.0, -133.0)]:
		_burst_grave(r, p, mats)

	# Portcullis that drops behind Nocturne.
	var gates: Array[StaticBody3D] = []
	var hold := _room(level, "PitGate", Y3)
	_SC._portcullis(hold, 0.0, -92.0 * S - 0.9, 12.0, 10.5, mats, gates)
	gates[0].position.y = GATE_RAISE
	return gates[0]
