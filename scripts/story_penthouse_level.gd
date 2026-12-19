class_name StoryPenthouseLevel
extends RefCounted

## Mission 01 ("PENTHOUSE"):
## Nocturne infiltrates an opulent high-rise gala in the Upper Spires at midnight and climbs
## the tower floor by floor: sky garden and Grand Ballroom on the gala level, the grand
## staircase up to the Velvet Gallery, a service stairwell up to the Conservatory (whose
## side mezzanines are a second layer of walkways), and a last stairwell up to the Host's
## Study. He steals the Vault Ledger and exfiltrates across the Skybridge to the helipad.

const _TexGen := preload("res://scripts/tex_gen.gd")
const _PropUtil := preload("res://scripts/prop_util.gd")

const FLOOR_H := 0.45 # Raised elevation for Host's Study & Skybridge Helipad


const LAYOUT_VERSION := 3
## Floor-by-floor stacking. Each zone is built in its own local coordinates and then lifted
## one storey (STOREY) and pushed north by one stairwell's run (STAIR_RUN).
const STOREY := 4.5
const STAIR_RUN := 12.0
const STAIR_W := 9.0
## Conservatory side mezzanine walkway height (top surface, zone-local).
const MEZZ_Y := 5.375
const GALLERY_OFF := Vector3(0.0, STOREY, -STAIR_RUN)
const CONSERV_OFF := Vector3(0.0, STOREY * 2.0, -STAIR_RUN * 2.0)
## The north wing was already shifted by STUDY_SHIFT; this is the extra lift on top of that.
const NORTH_OFF := Vector3(0.0, STOREY * 3.0, -STAIR_RUN * 3.0)
const STUDY_SHIFT := -44.0 # The Host's Study, Skybridge & Helipad sit beyond the new Conservatory


static func build(root: Node3D) -> Dictionary:
	var level := Node3D.new()
	level.name = "PenthouseGalaLevel"
	root.add_child(level)

	_build_sky_and_lighting(level)
	var mats := _make_palette()
	var lamps: Array[Dictionary] = []
	_build_distant_spires(level, mats)
	_build_tower_mass(level, mats)
	_build_sky_dock_and_garden(level, mats, lamps)
	_build_arrival_terrace(level, mats)
	_build_grand_ballroom(level, mats, lamps)
	# Second floor: the Velvet Gallery, up the grand staircase.
	_build_stairwell(level, -4.0, 0.0, mats, lamps, "GrandStaircase", true)
	var li := lamps.size()
	var gallery := _zone(level, "GalleryFloor", GALLERY_OFF)
	_build_velvet_gallery(gallery, mats, lamps)
	_build_zone_south_wall(gallery, -4.45, 12.0, 8.2, mats)
	_offset_lamps(lamps, li, GALLERY_OFF)
	# Third floor: the Conservatory, up the service stairwell.
	_build_stairwell(level, -46.0 + GALLERY_OFF.z, GALLERY_OFF.y, mats, lamps, "ServiceStair", false)
	li = lamps.size()
	var conserv := _zone(level, "ConservatoryFloor", CONSERV_OFF)
	_build_conservatory(conserv, mats, lamps)
	_build_zone_south_wall(conserv, -46.3, 12.0, 8.2, mats)
	_build_conservatory_mezzanine_stairs(conserv, mats)
	_offset_lamps(lamps, li, CONSERV_OFF)
	# Fourth floor: the Host's Study, Skybridge and helipad.
	_build_stairwell(level, -90.0 + CONSERV_OFF.z, CONSERV_OFF.y, mats, lamps, "StudyStair", false)
	li = lamps.size()
	var north_off := Vector3(0.0, NORTH_OFF.y, STUDY_SHIFT + NORTH_OFF.z)
	var study_root := _zone(level, "NorthWing", north_off)
	var study_info := _build_hosts_study(study_root, mats, lamps)
	_build_zone_south_wall(study_root, -46.45, 14.0, FLOOR_H + 8.8, mats)
	_build_skybridge_and_helipad(study_root, mats, lamps)
	_offset_lamps(lamps, li, north_off)
	_build_tower_podium(level, mats)

	var fh := FLOOR_H + 0.1
	var spawn_pos := Vector3(0.0, 0.1, 124.0)
	var ballroom_entry := Vector3(0.0, 0.1, 43.0)
	var ledger_pos: Vector3 = (study_info["ledger_pos"] as Vector3) + Vector3(0.0, 0.0, STUDY_SHIFT) + NORTH_OFF
	var goal_pos := Vector3(0.0, fh, -98.0 + STUDY_SHIFT) + NORTH_OFF

	# Encounters are no longer "everyone at once". Each one has:
	#  posted  - guards already on station (patrolling / idling, unaware) once the room is primed
	#  entries - service doors reinforcements arrive through, out of the player's sight
	#  waves   - reinforcement squads released over time once that encounter's alarm is raised,
	#            only while the room's live headcount is at or below "max_alive"
	var encounters: Array[Dictionary] = [
		{
			"id": "garden",
			"prime_z": 999.0,
			"room_z": 999.0,
			"diff": 1,
			"posted": [
				{"pos": Vector3(3.0, 0.1, 76.5), "kind": "rifleman", "look": Vector3(3.0, 0.1, 112.0)},
				{"pos": Vector3(-3.2, 0.1, 77.5), "kind": "rifleman", "look": Vector3(0.0, 0.1, 112.0),
					"patrol": [Vector3(-3.2, 0.1, 77.5), Vector3(-9.5, 0.1, 79.5)]},
				{"pos": Vector3(7.2, 0.1, 96.0), "kind": "rifleman", "look": Vector3(7.2, 0.1, 110.0),
					"patrol": [Vector3(7.2, 0.1, 96.0), Vector3(7.2, 0.1, 106.5), Vector3(-7.2, 0.1, 106.5), Vector3(-7.2, 0.1, 89.0), Vector3(7.2, 0.1, 89.0)]},
				{"pos": Vector3(-12.0, 0.1, 95.0), "kind": "rifleman", "look": Vector3(-4.0, 0.1, 108.0)},
			],
			"entries": [Vector3(-12.4, 0.1, 86.0), Vector3(12.4, 0.1, 104.0), Vector3(-2.6, 0.1, 40.5), Vector3(2.6, 0.1, 40.5)],
			"waves": [
				{"after": 4.0, "max_alive": 4, "units": ["rifleman", "rifleman"]},
				{"after": 13.0, "max_alive": 3, "units": ["breacher", "rifleman"]},
			],
		},
		{
			"id": "terrace",
			"prime_z": 999.0,
			"room_z": 72.0,
			"diff": 2,
			"posted": [
				{"pos": Vector3(-4.6, 0.1, 49.5), "kind": "rifleman", "look": Vector3(0.0, 0.1, 72.0)},
				{"pos": Vector3(1.4, 0.1, 55.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, 72.0),
					"patrol": [Vector3(1.4, 0.1, 55.0), Vector3(1.4, 0.1, 67.0)]},
				{"pos": Vector3(3.2, 0.1, 47.0), "kind": "marksman", "look": Vector3(0.0, 0.1, 90.0)},
			],
			"entries": [Vector3(-2.6, 0.1, 40.5), Vector3(2.6, 0.1, 40.5)],
			"waves": [
				{"after": 3.0, "max_alive": 3, "units": ["breacher", "rifleman"]},
			],
		},
		{
			"id": "ballroom",
			"prime_z": 80.0,
			"room_z": 43.0,
			"diff": 2,
			"posted": [
				{"pos": Vector3(-6.5, 0.1, 26.5), "kind": "rifleman", "look": Vector3(0.0, 0.1, 44.0),
					"patrol": [Vector3(-6.5, 0.1, 26.5), Vector3(-1.6, 0.1, 24.0), Vector3(-1.6, 0.1, 37.0)]},
				{"pos": Vector3(6.6, 0.1, 16.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, 40.0)},
				{"pos": Vector3(-11.8, 0.1, 29.5), "kind": "rifleman", "look": Vector3(-2.0, 0.1, 30.0)},
				{"pos": Vector3(13.2, 0.6, 21.5), "kind": "marksman", "look": Vector3(0.0, 0.1, 40.0)},
				{"pos": Vector3(0.0, 0.1, 6.0), "kind": "breacher", "look": Vector3(0.0, 0.1, 30.0),
					"patrol": [Vector3(0.0, 0.1, 6.0), Vector3(0.0, 0.1, 15.0)]},
			],
			"entries": [Vector3(-14.0, 0.1, -2.4), Vector3(14.0, 0.1, -2.4), Vector3(0.0, STOREY * 0.5 + 0.1, -10.0)],
			"waves": [
				{"after": 4.0, "max_alive": 5, "units": ["rifleman", "breacher"]},
				{"after": 12.0, "max_alive": 4, "units": ["marksman", "rifleman"]},
				{"after": 22.0, "max_alive": 3, "units": ["grenadier", "rifleman"]},
			],
		},
		_shift_enc({
			"id": "gallery",
			"prime_z": 24.0,
			"room_z": -14.0,
			"diff": 3,
			"posted": [
				{"pos": Vector3(-3.6, 0.1, -19.5), "kind": "rifleman", "look": Vector3(0.0, 0.1, -4.0)},
				{"pos": Vector3(0.0, 0.1, -26.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, 0.0)},
				{"pos": Vector3(9.4, 0.1, -16.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, -10.0),
					"patrol": [Vector3(9.4, 0.1, -16.0), Vector3(9.4, 0.1, -40.0)]},
				{"pos": Vector3(-6.0, 0.1, -40.5), "kind": "grenadier", "look": Vector3(0.0, 0.1, -10.0)},
				# Sentry on the grand staircase landing, watching the flight below.
				{"pos": Vector3(2.8, -STOREY * 0.5 + 0.1, 2.0), "kind": "rifleman", "look": Vector3(-4.0, -STOREY * 0.5 + 0.1, 2.0)},
			],
			"entries": [Vector3(-10.8, 0.1, -26.0), Vector3(10.8, 0.1, -26.0), Vector3(0.0, STOREY * 0.5 + 0.1, -52.0)],
			"waves": [
				{"after": 4.0, "max_alive": 4, "units": ["breacher", "rifleman"]},
				{"after": 13.0, "max_alive": 3, "units": ["marksman", "grenadier"]},
			],
		}, GALLERY_OFF),
		_shift_enc({
			"id": "conservatory",
			"prime_z": -27.0,
			"room_z": -71.0,
			"diff": 3,
			"posted": [
				{"pos": Vector3(-7.6, 0.1, -57.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, -46.0),
					"patrol": [Vector3(-7.6, 0.1, -57.0), Vector3(-7.6, 0.1, -79.0)]},
				{"pos": Vector3(7.6, 0.1, -79.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, -46.0),
					"patrol": [Vector3(7.6, 0.1, -79.0), Vector3(7.6, 0.1, -57.0)]},
				{"pos": Vector3(2.6, 0.1, -55.5), "kind": "rifleman", "look": Vector3(0.0, 0.1, -40.0)},
				{"pos": Vector3(-11.6, 0.1, -66.0), "kind": "breacher", "look": Vector3(0.0, 0.1, -66.0)},
				{"pos": Vector3(10.2, 0.1, -88.0), "kind": "marksman", "look": Vector3(0.0, 0.1, -50.0)},
				# Second layer: the side mezzanines overlooking the koi pond.
				{"pos": Vector3(-16.8, MEZZ_Y + 0.1, -62.0), "kind": "marksman", "look": Vector3(0.0, 0.1, -60.0),
					"patrol": [Vector3(-16.8, MEZZ_Y + 0.1, -52.0), Vector3(-16.8, MEZZ_Y + 0.1, -84.0)]},
				{"pos": Vector3(16.8, MEZZ_Y + 0.1, -80.0), "kind": "rifleman", "look": Vector3(0.0, 0.1, -70.0),
					"patrol": [Vector3(16.8, MEZZ_Y + 0.1, -80.0), Vector3(16.8, MEZZ_Y + 0.1, -56.0)]},
				# Service-stair landing sentry.
				{"pos": Vector3(-2.6, -STOREY * 0.5 + 0.1, -40.0), "kind": "rifleman", "look": Vector3(3.0, -STOREY * 0.5 + 0.1, -40.0)},
			],
			"entries": [Vector3(-16.0, 0.1, -88.4), Vector3(16.0, 0.1, -88.4), Vector3(-16.0, 0.1, -47.6), Vector3(16.0, 0.1, -47.6), Vector3(0.0, fh, -97.0) + NORTH_OFF - CONSERV_OFF],
			"waves": [
				{"after": 4.0, "max_alive": 5, "units": ["rifleman", "breacher"]},
				{"after": 12.0, "max_alive": 4, "units": ["rifleman", "marksman"]},
				{"after": 22.0, "max_alive": 3, "units": ["juggernaut"]},
			],
		}, CONSERV_OFF),
		_shift_enc({
			"id": "study",
			"prime_z": -96.0,
			"room_z": -127.0,
			"diff": 4,
			"posted": [
				{"pos": Vector3(-5.4, fh, -99.0), "kind": "rifleman", "look": Vector3(0.0, fh, -88.0)},
				{"pos": Vector3(5.4, fh, -99.0), "kind": "rifleman", "look": Vector3(0.0, fh, -88.0),
					"patrol": [Vector3(5.4, fh, -99.0), Vector3(10.0, fh, -105.0)]},
				{"pos": Vector3(-4.5, fh, -111.0), "kind": "marksman", "look": Vector3(0.0, fh, -90.0)},
				{"pos": Vector3(3.2, fh, -105.5), "kind": "juggernaut", "look": Vector3(0.0, fh, -90.0)},
				# Study-stair landing sentry, back turned to the climb.
				{"pos": Vector3(2.4, 0.1 - STOREY * 0.5, -84.0), "kind": "rifleman", "look": Vector3(2.4, 0.1 - STOREY * 0.5, -92.0)},
			],
			"entries": [Vector3(-12.2, fh, -101.5), Vector3(12.2, fh, -101.5), Vector3(-12.2, fh, -110.5), Vector3(12.2, fh, -110.5)],
			"waves": [
				{"after": 5.0, "max_alive": 4, "units": ["rifleman", "breacher"]},
				{"after": 15.0, "max_alive": 3, "units": ["rifleman", "rifleman"]},
			],
		}, NORTH_OFF),
		_shift_enc({
			"id": "exfil",
			"manual": true, # Triggered explicitly when Nocturne steals the Ledger
			"prime_z": -9999.0,
			"room_z": -9999.0,
			"diff": 4,
			"alert_on_prime": true,
			"posted": [
				{"pos": Vector3(-2.6, fh, -126.5), "kind": "breacher", "look": Vector3(0.0, fh, -110.0)},
				{"pos": Vector3(5.4, fh, -138.5), "kind": "rifleman", "look": Vector3(0.0, fh, -120.0)},
				{"pos": Vector3(-5.4, fh, -139.0), "kind": "rifleman", "look": Vector3(0.0, fh, -120.0)},
			],
			"entries": [Vector3(-9.3, fh, -147.4), Vector3(9.3, fh, -147.4), Vector3(-12.2, fh, -110.5), Vector3(12.2, fh, -110.5)],
			"waves": [
				{"after": 3.0, "max_alive": 5, "units": ["breacher", "rifleman"]},
				{"after": 11.0, "max_alive": 4, "units": ["marksman", "grenadier"]},
				{"after": 20.0, "max_alive": 3, "units": ["juggernaut", "rifleman"]},
			],
		}, NORTH_OFF),
	]

	# Doorways between zones, south to north. Reinforcements route through these
	# instead of grinding against walls toward the player.
	var portals: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.1, 72.0), "width": 10.0},
		{"pos": Vector3(0.0, 0.1, 44.0), "width": 7.0},
		{"pos": Vector3(0.0, 0.1, -4.0), "width": 8.0},
		{"pos": Vector3(0.0, 0.1, -46.0) + GALLERY_OFF, "width": 8.0},
		{"pos": Vector3(0.0, 0.1, -90.5) + CONSERV_OFF, "width": 8.0},
		{"pos": Vector3(0.0, fh, -120.0) + NORTH_OFF, "width": 7.0},
		{"pos": Vector3(0.0, fh, -132.0) + NORTH_OFF, "width": 8.5},
	]

	var pickups: Array[Dictionary] = [
		{"pos": Vector3(-14.2, 0.0, 8.0), "weapon_id": "smg", "label": "VX-9 SMG"},
		{"pos": Vector3(8.8, 0.0, -24.0) + GALLERY_OFF, "weapon_id": "magnum", "label": "BLACKHAWK .50 MAGNUM"},
		{"pos": Vector3(-8.0, 0.0, -86.0) + CONSERV_OFF, "weapon_id": "shotgun", "label": "GALA-12 PUMP SHOTGUN"},
	]

	var gel_caches: Array[Vector3] = [
		Vector3(11.0, 0.05, 117.0),
		Vector3(-9.5, 0.05, 29.0),
		Vector3(10.5, 0.05, 14.0),
		Vector3(-7.5, 0.05, -24.0) + GALLERY_OFF,
		Vector3(-11.5, 0.05, -58.0) + CONSERV_OFF,
		Vector3(16.8, MEZZ_Y + 0.05, -88.0) + CONSERV_OFF,
		Vector3(8.0, fh - 0.05, -103.0) + NORTH_OFF,
	]

	_spread_lamplight(level)

	return {
		"layout_version": LAYOUT_VERSION,
		"level_root": level,
		"spawn_pos": spawn_pos,
		"ballroom_entry_pos": ballroom_entry,
		"ledger_pos": ledger_pos,
		"ledger_node": study_info["ledger_node"],
		"ledger_beacon_mat": study_info["ledger_beacon_mat"],
		"exfil_gate": study_info["exfil_gate"],
		"goal_pos": goal_pos,
		"encounters": encounters,
		"portals": portals,
		"door_lamps": lamps,
		"pickups": pickups,
		"gel_caches": gel_caches,
		"bounds": Rect2(-21.5, -192.0, 43.0, 330.0),
	}


static func _make_palette() -> Dictionary:
	var dark_marble := _TexGen.concrete_floor(Color(0.34, 0.33, 0.36))
	dark_marble.roughness = 0.74
	dark_marble.metallic = 0.08
	var ivory_marble := _TexGen.gothic_stone(Color(0.76, 0.73, 0.67))
	ivory_marble.roughness = 0.76
	var wall_obsidian := _TexGen.concrete_wall(Color(0.36, 0.34, 0.37))
	wall_obsidian.roughness = 0.84
	var wall_panel := _TexGen.weathered_wood(Color(0.44, 0.29, 0.21))
	wall_panel.roughness = 0.80
	var crimson_velvet := _TexGen.fabric(Color(0.44, 0.10, 0.12), 0.88)
	var ivory_cloth := _TexGen.fabric(Color(0.84, 0.81, 0.74), 0.86)
	var leather_club := _TexGen.leather(Color(0.24, 0.13, 0.10), 0.78)
	var brass := _TexGen.gunmetal(Color(0.74, 0.58, 0.28), 0.74, 0.56)
	var steel := _TexGen.gunmetal(Color(0.22, 0.25, 0.30), 0.76, 0.48)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.20, 0.30, 0.42, 0.28)
	glass.roughness = 0.72
	glass.metallic = 0.15
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var gold_glow := StandardMaterial3D.new()
	gold_glow.albedo_color = Color(1.0, 0.88, 0.58)
	gold_glow.roughness = 0.72
	gold_glow.emission_enabled = true
	gold_glow.emission = Color(1.0, 0.80, 0.42)
	gold_glow.emission_energy_multiplier = 2.6
	var cyan_glow := StandardMaterial3D.new()
	cyan_glow.albedo_color = Color(0.42, 0.90, 1.0)
	cyan_glow.roughness = 0.72
	cyan_glow.emission_enabled = true
	cyan_glow.emission = Color(0.32, 0.86, 1.0)
	cyan_glow.emission_energy_multiplier = 2.2
	var red_glow := StandardMaterial3D.new()
	red_glow.albedo_color = Color(1.0, 0.28, 0.22)
	red_glow.roughness = 0.72
	red_glow.emission_enabled = true
	red_glow.emission = Color(1.0, 0.22, 0.18)
	red_glow.emission_energy_multiplier = 2.8
	var spire_body := _TexGen.concrete_wall(Color(0.08, 0.10, 0.15))
	spire_body.roughness = 0.88
	var greenery := _TexGen.fabric(Color(0.14, 0.28, 0.18), 0.90)
	return {
		"dark_marble": dark_marble,
		"ivory_marble": ivory_marble,
		"wall_obsidian": wall_obsidian,
		"wall_panel": wall_panel,
		"crimson_velvet": crimson_velvet,
		"ivory_cloth": ivory_cloth,
		"leather_club": leather_club,
		"brass": brass,
		"steel": steel,
		"glass": glass,
		"gold_glow": gold_glow,
		"cyan_glow": cyan_glow,
		"red_glow": red_glow,
		"spire_body": spire_body,
		"greenery": greenery,
	}


static func _build_sky_and_lighting(parent: Node3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.03, 0.04, 0.09)
	sky_mat.sky_horizon_color = Color(0.14, 0.13, 0.20)
	sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.06)
	sky_mat.ground_horizon_color = Color(0.10, 0.09, 0.14)
	sky_mat.sky_curve = 0.24
	sky_mat.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.34, 0.40)
	env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.11, 0.12, 0.18)
	env.fog_density = 0.003
	env.fog_sky_affect = 0.4
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.05
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.tonemap_white = 5.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.name = "PenthouseEnvironment"
	we.environment = env
	parent.add_child(we)

	# Cool midnight moonlight raking diagonally across the Upper Spires
	var moon := DirectionalLight3D.new()
	moon.name = "SpireMoonlight"
	moon.light_color = Color(0.72, 0.80, 1.0)
	moon.light_energy = 1.15
	moon.shadow_enabled = true
	moon.shadow_bias = 0.025
	moon.shadow_normal_bias = 0.9
	moon.shadow_blur = 0.75
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	moon.directional_shadow_max_distance = 90.0
	moon.directional_shadow_split_1 = 0.07
	moon.directional_shadow_split_2 = 0.18
	moon.directional_shadow_split_3 = 0.42
	moon.directional_shadow_blend_splits = true
	moon.rotation_degrees = Vector3(-46.0, 28.0, 0.0)
	parent.add_child(moon)

	# Warm golden city-glow bounce from below the spires
	var bounce := DirectionalLight3D.new()
	bounce.name = "CityBounce"
	bounce.light_color = Color(1.0, 0.74, 0.44)
	bounce.light_energy = 0.34
	bounce.shadow_enabled = false
	bounce.rotation_degrees = Vector3(24.0, -145.0, 0.0)
	parent.add_child(bounce)


static func _build_distant_spires(parent: Node3D, mats: Dictionary) -> void:
	var skyline := Node3D.new()
	skyline.name = "UpperSpiresSkyline"
	parent.add_child(skyline)

	var specs := [
		# [x, z, width, depth, height, beacon_mat_key]
		[-62.0, 48.0, 18.0, 18.0, 115.0, "gold_glow"],
		[-54.0, 6.0, 22.0, 16.0, 148.0, "cyan_glow"],
		[-68.0, -34.0, 20.0, 20.0, 165.0, "gold_glow"],
		[-52.0, -78.0, 18.0, 18.0, 138.0, "red_glow"],
		[-44.0, -182.0, 24.0, 22.0, 185.0, "gold_glow"],
		[62.0, 52.0, 20.0, 18.0, 122.0, "gold_glow"],
		[56.0, 10.0, 22.0, 20.0, 156.0, "gold_glow"],
		[66.0, -32.0, 18.0, 22.0, 170.0, "cyan_glow"],
		[54.0, -76.0, 20.0, 18.0, 142.0, "gold_glow"],
		[46.0, -178.0, 22.0, 20.0, 178.0, "cyan_glow"],
		[-16.0, -202.0, 26.0, 24.0, 215.0, "gold_glow"],
		[22.0, -206.0, 24.0, 22.0, 198.0, "red_glow"],
		[0.0, -240.0, 32.0, 26.0, 260.0, "gold_glow"],
		[-92.0, -128.0, 28.0, 24.0, 210.0, "cyan_glow"],
		[92.0, -124.0, 26.0, 24.0, 202.0, "gold_glow"],
		[-40.0, 172.0, 24.0, 22.0, 155.0, "gold_glow"],
		[42.0, 178.0, 22.0, 22.0, 168.0, "cyan_glow"],
	]
	for sp in specs:
		var sx: float = float(sp[0])
		var sz: float = float(sp[1])
		var sw: float = float(sp[2])
		var sd: float = float(sp[3])
		var sh: float = float(sp[4])
		var glow_mat: Material = mats[str(sp[5])]
		var base_y := -85.0
		_vis_box(skyline, Vector3(sw, sh, sd), Vector3(sx, base_y + sh * 0.5, sz), mats["spire_body"])
		# Art-Deco stepped crown & glowing penthouse window bands
		var crown_y := base_y + sh
		_vis_box(skyline, Vector3(sw * 0.72, 10.0, sd * 0.72), Vector3(sx, crown_y + 5.0, sz), mats["spire_body"])
		_vis_box(skyline, Vector3(sw + 0.3, 0.9, sd + 0.3), Vector3(sx, crown_y - 6.0, sz), glow_mat)
		_vis_box(skyline, Vector3(sw + 0.3, 0.65, sd + 0.3), Vector3(sx, crown_y - 18.0, sz), mats["gold_glow"])
		_vis_box(skyline, Vector3(sw + 0.3, 0.65, sd + 0.3), Vector3(sx, crown_y - 32.0, sz), glow_mat)
		# Needle spire antenna + red aviation beacon
		_vis_cyl(skyline, 0.35, 0.85, 18.0, Vector3(sx, crown_y + 19.0, sz), mats["steel"], 24)
		_vis_sphere(skyline, 0.9, Vector3(sx, crown_y + 28.0, sz), mats["red_glow"])


static func _build_arrival_terrace(parent: Node3D, mats: Dictionary) -> void:
	var grp := Node3D.new()
	grp.name = "ArrivalTerrace"
	parent.add_child(grp)

	# Terrace deck (z = 44..72, width 22m)
	_solid_box(grp, Vector3(22.0, 0.8, 28.0), Vector3(0.0, -0.4, 58.0), mats["dark_marble"])
	# Crimson gala carpet runner with gold trim leading straight to entrance
	_vis_box(grp, Vector3(4.6, 0.03, 27.6), Vector3(0.0, 0.015, 58.0), mats["crimson_velvet"])
	for sx in [-2.4, 2.4]:
		_vis_box(grp, Vector3(0.16, 0.035, 27.6), Vector3(sx, 0.018, 58.0), mats["brass"])

	# Perimeter brass & glass balustrades (solid collision so Nocturne can't fall off terrace)
	# Open gateway from the sky garden (x = -4..4), glass balustrade either side
	for gx in [-7.4, 7.4]:
		_solid_box(grp, Vector3(6.8, 1.25, 0.35), Vector3(gx, 0.625, 71.8), mats["glass"])
		_vis_box(grp, Vector3(6.9, 0.10, 0.42), Vector3(gx, 1.26, 71.8), mats["brass"])
	for gx in [-4.0, 4.0]:
		_solid_box(grp, Vector3(0.7, 3.2, 0.7), Vector3(gx, 1.6, 71.8), mats["ivory_marble"])
		_vis_box(grp, Vector3(0.85, 0.16, 0.85), Vector3(gx, 3.25, 71.8), mats["brass"])
		_vis_sphere(grp, 0.24, Vector3(gx, 3.55, 71.8), mats["gold_glow"])
	for sx in [-10.8, 10.8]:
		_solid_box(grp, Vector3(0.35, 1.25, 28.0), Vector3(sx, 0.625, 58.0), mats["glass"])
		_vis_box(grp, Vector3(0.42, 0.10, 28.0), Vector3(sx, 1.26, 58.0), mats["brass"])

	# Sculpted marble planters & brass stanchion lanterns framing the red carpet
	for pz in [62.0, 52.0]:
		for sx in [-6.4, 6.4]:
			_solid_box(grp, Vector3(2.8, 1.05, 1.5), Vector3(sx, 0.525, pz), mats["ivory_marble"])
			_vis_box(grp, Vector3(2.95, 0.10, 1.65), Vector3(sx, 1.08, pz), mats["brass"])
			_vis_box(grp, Vector3(2.2, 0.72, 1.0), Vector3(sx, 1.42, pz), mats["greenery"])
	for lz in [67.0, 57.0, 47.5]:
		for sx in [-3.4, 3.4]:
			_vis_cyl(grp, 0.09, 0.13, 1.15, Vector3(sx, 0.575, lz), mats["brass"], 24)
			_vis_sphere(grp, 0.14, Vector3(sx, 1.22, lz), mats["gold_glow"])
	_add_omni(grp, Vector3(0.0, 4.4, 58.0), Color(1.0, 0.82, 0.52), 2.4, 24.0)

	# Grand Art-Deco Penthouse Entrance Facade at z = 44 (open 8m central archway)
	_solid_box(grp, Vector3(15.0, 10.5, 0.8), Vector3(-11.5, 5.25, 44.0), mats["wall_obsidian"])
	_solid_box(grp, Vector3(15.0, 10.5, 0.8), Vector3(11.5, 5.25, 44.0), mats["wall_obsidian"])
	_solid_box(grp, Vector3(8.0, 5.5, 0.8), Vector3(0.0, 7.75, 44.0), mats["wall_obsidian"])
	# Brass archway molding & gala marquee header
	for sx in [-4.15, 4.15]:
		_vis_box(grp, Vector3(0.32, 5.2, 1.05), Vector3(sx, 2.6, 44.0), mats["brass"])
	_vis_box(grp, Vector3(8.8, 0.36, 1.15), Vector3(0.0, 5.15, 44.0), mats["brass"])
	_vis_box(grp, Vector3(6.4, 0.22, 0.22), Vector3(0.0, 5.65, 44.55), mats["gold_glow"])


static func _build_grand_ballroom(parent: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var grp := Node3D.new()
	grp.name = "GrandBallroom"
	parent.add_child(grp)

	# Expansive veined marble floor & coffered ceiling (z = -4..44, x = -19..19)
	_solid_box(grp, Vector3(38.0, 0.8, 48.0), Vector3(0.0, -0.4, 20.0), mats["dark_marble"])
	_solid_box(grp, Vector3(38.0, 0.6, 48.0), Vector3(0.0, 10.6, 20.0), mats["wall_obsidian"])
	# Central crimson gala carpet & brass geometric inlays
	_vis_box(grp, Vector3(5.2, 0.025, 47.6), Vector3(0.0, 0.012, 20.0), mats["crimson_velvet"])
	for sx in [-2.7, 2.7]:
		_vis_box(grp, Vector3(0.16, 0.03, 47.6), Vector3(sx, 0.015, 20.0), mats["brass"])
	for cz in [34.0, 20.0, 6.0]:
		_vis_box(grp, Vector3(34.0, 0.02, 0.22), Vector3(0.0, 0.012, cz), mats["brass"])

	# Panoramic floor-to-ceiling Spire View Windows along West (x = -19) & East (x = +19) walls
	for side_x in [-19.0, 19.0]:
		_solid_box(grp, Vector3(0.6, 1.1, 48.0), Vector3(side_x, 0.55, 20.0), mats["wall_obsidian"])
		_solid_box(grp, Vector3(0.6, 2.0, 48.0), Vector3(side_x, 9.5, 20.0), mats["wall_obsidian"])
		_solid_box(grp, Vector3(0.28, 7.6, 48.0), Vector3(side_x, 4.9, 20.0), mats["glass"])
		for mz in [40.0, 32.0, 24.0, 16.0, 8.0, 0.0]:
			_solid_box(grp, Vector3(0.75, 10.4, 0.9), Vector3(side_x, 5.2, mz), mats["wall_obsidian"])
			_vis_box(grp, Vector3(0.85, 10.2, 0.16), Vector3(side_x, 5.1, mz), mats["brass"])

	# 8 Monumental Fluted Marble & Brass Columns (high tactical cover!)
	for cz in [36.0, 24.0, 12.0, 2.0]:
		for cx in [-8.2, 8.2]:
			_solid_cyl(grp, 0.68, 0.72, 10.4, Vector3(cx, 5.2, cz), mats["ivory_marble"], 28)
			_vis_box(grp, Vector3(1.75, 0.45, 1.75), Vector3(cx, 0.225, cz), mats["dark_marble"])
			_vis_box(grp, Vector3(1.62, 0.14, 1.62), Vector3(cx, 0.52, cz), mats["brass"])
			_vis_box(grp, Vector3(1.70, 0.28, 1.70), Vector3(cx, 10.0, cz), mats["brass"])

	# 3 Tiered Brass & Crystal Gala Chandeliers overhead
	for ch_z in [33.0, 20.0, 7.0]:
		_build_chandelier(grp, Vector3(0.0, 8.2, ch_z), mats)

	# West Wing: Curved-style Obsidian & Brass Champagne Bar (waist-high low cover!)
	_solid_box(grp, Vector3(1.4, 1.16, 11.5), Vector3(-12.2, 0.58, 20.0), mats["wall_obsidian"])
	_vis_box(grp, Vector3(1.62, 0.12, 11.7), Vector3(-12.2, 1.20, 20.0), mats["ivory_marble"])
	_vis_box(grp, Vector3(1.66, 0.08, 11.74), Vector3(-12.2, 0.06, 20.0), mats["brass"])
	_solid_box(grp, Vector3(3.4, 1.16, 1.2), Vector3(-13.8, 0.58, 25.2), mats["wall_obsidian"])
	_solid_box(grp, Vector3(3.4, 1.16, 1.2), Vector3(-13.8, 0.58, 14.8), mats["wall_obsidian"])
	# Backlit champagne bottle rack behind bar
	_solid_box(grp, Vector3(0.9, 3.8, 9.2), Vector3(-16.2, 1.9, 20.0), mats["wall_panel"])
	for shelf_y in [1.4, 2.2, 3.0]:
		_vis_box(grp, Vector3(0.6, 0.08, 8.4), Vector3(-15.7, shelf_y, 20.0), mats["brass"])
		_vis_box(grp, Vector3(0.12, 0.08, 8.2), Vector3(-15.9, shelf_y + 0.10, 20.0), mats["gold_glow"])
	_add_omni(grp, Vector3(-13.8, 3.4, 20.0), Color(1.0, 0.78, 0.42), 2.2, 16.0)

	# East Wing: Gala Jazz Stage & Matte-Obsidian Grand Piano
	_solid_box(grp, Vector3(6.4, 0.45, 12.0), Vector3(14.5, 0.225, 19.0), mats["wall_panel"])
	_vis_box(grp, Vector3(6.6, 0.08, 12.2), Vector3(14.5, 0.47, 19.0), mats["brass"])
	# Grand Piano body & lid
	_solid_box(grp, Vector3(2.2, 0.95, 2.8), Vector3(14.6, 0.92, 19.0), mats["wall_obsidian"])
	var lid := _vis_box(grp, Vector3(2.1, 0.08, 2.7), Vector3(14.9, 1.72, 19.0), mats["wall_obsidian"])
	lid.rotation_degrees = Vector3(0.0, 0.0, -24.0)
	_vis_box(grp, Vector3(1.5, 0.10, 0.45), Vector3(13.6, 1.12, 19.0), mats["ivory_cloth"])
	_add_omni(grp, Vector3(14.0, 4.2, 19.0), Color(1.0, 0.84, 0.56), 2.2, 16.0)

	# Gala Banquet Tables (dressed in ivory linen with warm centerpieces — crisp low cover!)
	var tables := [
		Vector3(-4.2, 0.0, 31.0), Vector3(4.6, 0.0, 30.0),
		Vector3(-5.0, 0.0, 18.0), Vector3(4.8, 0.0, 22.0),
		Vector3(-4.5, 0.0, 9.0), Vector3(5.2, 0.0, 11.0),
		Vector3(12.2, 0.0, 32.0), Vector3(-13.0, 0.0, 34.0),
	]
	for tp in tables:
		_build_banquet_table(grp, tp, mats)

	# VIP Guard Alcove pedestal for VX-9 SMG pickup (x = -14.2, z = 8.0)
	_solid_box(grp, Vector3(2.2, 0.72, 1.4), Vector3(-14.2, 0.36, 8.0), mats["wall_obsidian"])
	_vis_box(grp, Vector3(2.3, 0.08, 1.5), Vector3(-14.2, 0.74, 8.0), mats["brass"])

	# North Ballroom Wall dividing into Velvet Gallery at z = -4 (central 10m archway)
	_solid_box(grp, Vector3(14.0, 10.5, 0.9), Vector3(-12.0, 5.25, -4.0), mats["wall_obsidian"])
	_solid_box(grp, Vector3(14.0, 10.5, 0.9), Vector3(12.0, 5.25, -4.0), mats["wall_obsidian"])
	_solid_box(grp, Vector3(10.0, 5.5, 0.9), Vector3(0.0, 7.75, -4.0), mats["wall_obsidian"])
	for sx in [-5.15, 5.15]:
		_vis_box(grp, Vector3(0.32, 5.2, 1.15), Vector3(sx, 2.6, -4.0), mats["brass"])
	_vis_box(grp, Vector3(10.8, 0.36, 1.15), Vector3(0.0, 5.15, -4.0), mats["brass"])
	# Kitchen service doors in the north wall corners
	_service_door(grp, Vector3(-14.0, 0.0, -3.52), Vector3(0.0, 0.0, 1.0), mats, lamps)
	_service_door(grp, Vector3(14.0, 0.0, -3.52), Vector3(0.0, 0.0, 1.0), mats, lamps)


static func _build_velvet_gallery(parent: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var grp := Node3D.new()
	grp.name = "VelvetGallery"
	parent.add_child(grp)

	# Floor & ceiling (z = -46..-4, width 24m)
	_solid_box(grp, Vector3(24.0, 0.8, 42.0), Vector3(0.0, -0.4, -25.0), mats["dark_marble"])
	_solid_box(grp, Vector3(24.0, 0.6, 42.0), Vector3(0.0, 8.2, -25.0), mats["wall_obsidian"])
	_vis_box(grp, Vector3(4.4, 0.025, 41.8), Vector3(0.0, 0.012, -25.0), mats["crimson_velvet"])
	for sx in [-2.3, 2.3]:
		_vis_box(grp, Vector3(0.14, 0.03, 41.8), Vector3(sx, 0.015, -25.0), mats["brass"])

	# Rich mahogany paneled side walls with framed gilded art pieces & wall sconces
	for side_x in [-12.0, 12.0]:
		_solid_box(grp, Vector3(0.8, 8.2, 42.0), Vector3(side_x, 4.1, -25.0), mats["wall_panel"])
		var inward := 0.48 if side_x < 0.0 else -0.48
		for az in [-11.0, -21.0, -31.0, -40.0]:
			# Gilded picture frame + painted dark canvas
			_vis_box(grp, Vector3(0.12, 2.6, 3.8), Vector3(side_x + inward, 3.2, az), mats["brass"])
			_vis_box(grp, Vector3(0.15, 2.2, 3.4), Vector3(side_x + inward * 1.05, 3.2, az), mats["crimson_velvet"] if int(absf(az)) % 2 == 1 else mats["spire_body"])
			# Warm gallery sconce light bar above frame
			_vis_box(grp, Vector3(0.24, 0.12, 1.4), Vector3(side_x + inward * 1.2, 4.75, az), mats["gold_glow"])

	# Velvet partition screens & tufted leather lounge sofas (rich staggered low + high cover!)
	for pz in [-13.0, -34.0]:
		for sx in [-5.8, 5.8]:
			_solid_box(grp, Vector3(3.6, 2.5, 0.45), Vector3(sx, 1.25, pz), mats["crimson_velvet"])
			_vis_box(grp, Vector3(3.75, 0.12, 0.52), Vector3(sx, 2.52, pz), mats["brass"])
	for lz in [-18.5, -29.5]:
		for sx in [-6.4, 6.4]:
			_solid_box(grp, Vector3(2.8, 0.96, 1.15), Vector3(sx, 0.48, lz), mats["leather_club"])
			_solid_box(grp, Vector3(1.8, 0.54, 0.95), Vector3(sx * 0.55, 0.27, lz), mats["ivory_marble"])

	# Central Syndicate VIP Security Checkpoint Desk (z = -24, waist-high cover!)
	_solid_box(grp, Vector3(5.2, 1.15, 1.5), Vector3(0.0, 0.575, -24.0), mats["wall_obsidian"])
	_vis_box(grp, Vector3(5.4, 0.10, 1.65), Vector3(0.0, 1.18, -24.0), mats["brass"])
	for mx in [-1.2, 1.2]:
		var mon := _vis_box(grp, Vector3(0.95, 0.56, 0.08), Vector3(mx, 1.52, -23.9), mats["cyan_glow"])
		mon.rotation_degrees = Vector3(-14.0, 0.0, 0.0)

	# Gallery lighting
	_add_omni(grp, Vector3(0.0, 6.4, -14.0), Color(1.0, 0.80, 0.52), 2.4, 20.0)
	_add_omni(grp, Vector3(0.0, 6.4, -26.0), Color(0.68, 0.88, 1.0), 2.0, 18.0)
	_add_omni(grp, Vector3(0.0, 6.4, -38.0), Color(1.0, 0.78, 0.48), 2.4, 20.0)

	# North Gallery Wall into the Host's Private Study at z = -46 (open 9m archway)
	_solid_box(grp, Vector3(7.5, 8.2, 0.9), Vector3(-8.25, 4.1, -46.0), mats["wall_panel"])
	_solid_box(grp, Vector3(7.5, 8.2, 0.9), Vector3(8.25, 4.1, -46.0), mats["wall_panel"])
	_solid_box(grp, Vector3(9.0, 3.4, 0.9), Vector3(0.0, 6.5, -46.0), mats["wall_panel"])
	for sx in [-4.65, 4.65]:
		_vis_box(grp, Vector3(0.30, 4.8, 1.10), Vector3(sx, 2.4, -46.0), mats["brass"])
	_vis_box(grp, Vector3(9.6, 0.32, 1.10), Vector3(0.0, 4.85, -46.0), mats["brass"])
	# Staff doors between the paintings
	_service_door(grp, Vector3(-11.58, 0.0, -26.0), Vector3(1.0, 0.0, 0.0), mats, lamps)
	_service_door(grp, Vector3(11.58, 0.0, -26.0), Vector3(-1.0, 0.0, 0.0), mats, lamps)


static func _build_hosts_study(parent: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> Dictionary:
	var grp := Node3D.new()
	grp.name = "HostsStudy"
	parent.add_child(grp)

	# Smooth marble entry ramp/stairs from y = 0 up to FLOOR_H = 0.45 (z = -46..-49)
	var ramp_len := 3.2
	var ramp_ang := atan2(FLOOR_H, ramp_len)
	var ramp := _solid_box(grp, Vector3(9.0, 0.30, sqrt(ramp_len * ramp_len + FLOOR_H * FLOOR_H)), Vector3(0.0, FLOOR_H * 0.5 - 0.14, -47.6), mats["ivory_marble"])
	ramp.rotation.x = ramp_ang

	# Elevated Study Floor & Vaulted Ceiling (z = -76..-48, width 28m)
	_solid_box(grp, Vector3(28.0, 1.0, 28.0), Vector3(0.0, FLOOR_H - 0.5, -62.0), mats["dark_marble"])
	_solid_box(grp, Vector3(28.0, 0.6, 28.0), Vector3(0.0, FLOOR_H + 8.6, -62.0), mats["wall_obsidian"])
	# Plush circular-style crimson study rug under desk & Ledger dais
	_vis_box(grp, Vector3(12.0, 0.025, 16.0), Vector3(0.0, FLOOR_H + 0.012, -62.0), mats["crimson_velvet"])
	_vis_box(grp, Vector3(12.4, 0.02, 16.4), Vector3(0.0, FLOOR_H + 0.008, -62.0), mats["brass"])

	# Side walls lined with towering mahogany library bookcases
	for side_x in [-14.0, 14.0]:
		_solid_box(grp, Vector3(0.9, 8.8, 28.0), Vector3(side_x, FLOOR_H + 4.4, -62.0), mats["wall_panel"])
		var inset := 0.85 if side_x < 0.0 else -0.85
		for bz in [-53.0, -62.0, -71.0]:
			_solid_box(grp, Vector3(0.9, 6.4, 6.2), Vector3(side_x + inset, FLOOR_H + 3.2, bz), mats["wall_obsidian"])
			for sy in [1.4, 2.6, 3.8, 5.0]:
				_vis_box(grp, Vector3(0.18, 0.08, 5.8), Vector3(side_x + inset * 1.4, FLOOR_H + sy, bz), mats["brass"])
				_vis_box(grp, Vector3(0.10, 0.06, 5.4), Vector3(side_x + inset * 1.3, FLOOR_H + sy + 0.14, bz), mats["gold_glow"])

	# Hidden library doors between the bookcases (the Host's private guard comes through these)
	for dz in [-57.5, -66.5]:
		_service_door(grp, Vector3(-13.53, FLOOR_H, dz), Vector3(1.0, 0.0, 0.0), mats, lamps)
		_service_door(grp, Vector3(13.53, FLOOR_H, dz), Vector3(-1.0, 0.0, 0.0), mats, lamps)

	# Study Columns & Low Marble Cover Credenzas
	for sx in [-7.6, 7.6]:
		_solid_cyl(grp, 0.58, 0.62, 8.6, Vector3(sx, FLOOR_H + 4.3, -55.0), mats["ivory_marble"], 28)
		_solid_box(grp, Vector3(3.2, 1.12, 1.1), Vector3(sx, FLOOR_H + 0.56, -66.0), mats["wall_panel"])
		_vis_box(grp, Vector3(3.35, 0.10, 1.25), Vector3(sx, FLOOR_H + 1.15, -66.0), mats["brass"])

	# Executive Obsidian Desk (z = -59, waist-high cover in front of Ledger pedestal)
	_solid_box(grp, Vector3(5.6, 1.08, 1.4), Vector3(0.0, FLOOR_H + 0.54, -58.5), mats["wall_obsidian"])
	_vis_box(grp, Vector3(5.8, 0.10, 1.55), Vector3(0.0, FLOOR_H + 1.10, -58.5), mats["brass"])

	# THE VAULT LEDGER PEDESTAL (z = -64.0)
	var ledger_pos := Vector3(0.0, FLOOR_H, -64.0)
	_solid_cyl(grp, 0.82, 0.98, 1.05, ledger_pos + Vector3(0.0, 0.525, 0.0), mats["ivory_marble"], 28)
	_vis_cyl(grp, 0.88, 0.88, 0.09, ledger_pos + Vector3(0.0, 1.06, 0.0), mats["brass"], 28)
	_vis_box(grp, Vector3(0.88, 0.08, 0.68), ledger_pos + Vector3(0.0, 1.14, 0.0), mats["crimson_velvet"])

	# Illuminated 3D Syndicate Ledger Book (removed cleanly when Nocturne steals it!)
	var ledger_node := Node3D.new()
	ledger_node.name = "SyndicateLedger"
	ledger_node.position = ledger_pos + Vector3(0.0, 1.24, 0.0)
	grp.add_child(ledger_node)
	var book := _vis_box(ledger_node, Vector3(0.56, 0.11, 0.42), Vector3.ZERO, mats["crimson_velvet"])
	book.rotation_degrees = Vector3(0.0, 14.0, 0.0)
	var clasp := _vis_box(ledger_node, Vector3(0.60, 0.04, 0.46), Vector3(0.0, 0.0, 0.0), mats["brass"])
	clasp.rotation_degrees = Vector3(0.0, 14.0, 0.0)
	var emblem := _vis_box(ledger_node, Vector3(0.18, 0.03, 0.18), Vector3(0.0, 0.06, 0.0), mats["gold_glow"])
	emblem.rotation_degrees = Vector3(0.0, 59.0, 0.0)

	# Glowing vertical beacon ring around Ledger pedestal (turns crimson on alarm!)
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(0.96, 0.78, 0.34, 0.65)
	beacon_mat.roughness = 0.72
	beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(0.96, 0.78, 0.34)
	beacon_mat.emission_energy_multiplier = 2.6
	_vis_cyl(grp, 1.15, 1.15, 0.05, ledger_pos + Vector3(0.0, 0.04, 0.0), beacon_mat, 28)
	_add_omni(grp, ledger_pos + Vector3(0.0, 2.8, 0.0), Color(1.0, 0.84, 0.46), 3.0, 18.0)
	_build_chandelier(grp, Vector3(0.0, FLOOR_H + 6.6, -60.0), mats)

	# North Panoramic Study Wall at z = -76 with Security Glass Gate leading to Skybridge!
	_solid_box(grp, Vector3(10.0, 8.8, 0.9), Vector3(-9.0, FLOOR_H + 4.4, -76.0), mats["wall_obsidian"])
	_solid_box(grp, Vector3(10.0, 8.8, 0.9), Vector3(9.0, FLOOR_H + 4.4, -76.0), mats["wall_obsidian"])
	_solid_box(grp, Vector3(8.0, 4.0, 0.9), Vector3(0.0, FLOOR_H + 6.8, -76.0), mats["wall_obsidian"])
	for sx in [-4.15, 4.15]:
		_vis_box(grp, Vector3(0.32, 4.8, 1.15), Vector3(sx, FLOOR_H + 2.4, -76.0), mats["brass"])
	_vis_box(grp, Vector3(8.6, 0.32, 1.15), Vector3(0.0, FLOOR_H + 4.85, -76.0), mats["brass"])

	# Sliding Blast-Glass Exfiltration Gate (starts closed until Ledger is stolen!)
	var exfil_gate := _solid_box(grp, Vector3(7.9, 4.7, 0.45), Vector3(0.0, FLOOR_H + 2.35, -76.0), mats["glass"])
	exfil_gate.name = "ExfilGate"
	_vis_box(exfil_gate, Vector3(7.9, 0.16, 0.55), Vector3(0.0, 0.0, 0.0), mats["red_glow"])

	return {
		"ledger_pos": ledger_pos,
		"ledger_node": ledger_node,
		"ledger_beacon_mat": beacon_mat,
		"exfil_gate": exfil_gate,
	}


static func _build_skybridge_and_helipad(parent: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var grp := Node3D.new()
	grp.name = "SkybridgeHelipad"
	parent.add_child(grp)

	# Illuminated Glass-and-Steel Skybridge (z = -76..-88, width 10m)
	_solid_box(grp, Vector3(10.0, 0.8, 12.0), Vector3(0.0, FLOOR_H - 0.4, -82.0), mats["dark_marble"])
	for sx in [-4.85, 4.85]:
		_solid_box(grp, Vector3(0.30, 1.25, 12.0), Vector3(sx, FLOOR_H + 0.625, -82.0), mats["glass"])
		_vis_box(grp, Vector3(0.36, 0.10, 12.0), Vector3(sx, FLOOR_H + 1.28, -82.0), mats["brass"])
		_vis_box(grp, Vector3(0.14, 0.08, 11.6), Vector3(sx * 0.92, FLOOR_H + 0.04, -82.0), mats["cyan_glow"])
	# Low cover planters along skybridge
	_solid_box(grp, Vector3(2.2, 1.05, 1.2), Vector3(-2.6, FLOOR_H + 0.525, -80.5), mats["steel"])
	_solid_box(grp, Vector3(2.2, 1.05, 1.2), Vector3(2.6, FLOOR_H + 0.525, -84.0), mats["steel"])

	# Extraction Helipad Platform (z = -88..-108, 22m x 20m)
	var pad_c := Vector3(0.0, FLOOR_H, -98.0)
	_solid_box(grp, Vector3(22.0, 0.9, 20.0), pad_c + Vector3(0.0, -0.45, 0.0), mats["steel"])
	_vis_cyl(grp, 7.6, 7.8, 0.04, pad_c + Vector3(0.0, 0.02, 0.0), mats["dark_marble"], 32)
	# Glowing Helipad "H" & Extraction Ring
	_vis_box(grp, Vector3(0.65, 0.05, 6.2), pad_c + Vector3(-2.0, 0.03, 0.0), mats["gold_glow"])
	_vis_box(grp, Vector3(0.65, 0.05, 6.2), pad_c + Vector3(2.0, 0.03, 0.0), mats["gold_glow"])
	_vis_box(grp, Vector3(4.6, 0.05, 0.65), pad_c + Vector3(0.0, 0.03, 0.0), mats["gold_glow"])

	# Helipad perimeter safety barriers & glowing aviation beacons
	_solid_box(grp, Vector3(22.0, 1.15, 0.35), pad_c + Vector3(0.0, 0.575, -9.8), mats["glass"])
	for sx in [-10.8, 10.8]:
		_solid_box(grp, Vector3(0.35, 1.15, 20.0), pad_c + Vector3(sx, 0.575, 0.0), mats["glass"])
	for bi in 8:
		var ang := float(bi) * TAU / 8.0
		var bp := pad_c + Vector3(cos(ang) * 8.6, 0.25, sin(ang) * 8.6)
		_vis_cyl(grp, 0.16, 0.22, 0.48, bp, mats["steel"], 24)
		_vis_sphere(grp, 0.16, bp + Vector3(0.0, 0.32, 0.0), mats["cyan_glow"] if bi % 2 == 0 else mats["gold_glow"])

	# Stair-heads at the far corners: the Syndicate's exfil-response squads come up here
	_build_stair_head(grp, pad_c + Vector3(-9.3, 0.0, -8.0), Vector3(0.0, 0.0, 1.0), mats, lamps)
	_build_stair_head(grp, pad_c + Vector3(9.3, 0.0, -8.0), Vector3(0.0, 0.0, 1.0), mats, lamps)

	# Tactical low cover crates/barriers on Helipad flanks
	_solid_box(grp, Vector3(3.0, 1.12, 1.0), pad_c + Vector3(-6.2, 0.56, 4.5), mats["steel"])
	_solid_box(grp, Vector3(3.0, 1.12, 1.0), pad_c + Vector3(6.2, 0.56, 4.5), mats["steel"])

	# Sleek Noir Extraction VTOL Craft hovering off the northern edge of the Helipad
	var vtol := Node3D.new()
	vtol.name = "ExtractionVTOL"
	vtol.position = pad_c + Vector3(0.0, 4.4, -15.5)
	vtol.rotation_degrees = Vector3(4.0, 12.0, -3.0)
	grp.add_child(vtol)
	_vis_box(vtol, Vector3(3.2, 1.6, 8.8), Vector3.ZERO, mats["wall_obsidian"])
	_vis_box(vtol, Vector3(2.4, 0.9, 2.8), Vector3(0.0, 0.1, 4.4), mats["cyan_glow"])
	_vis_box(vtol, Vector3(9.8, 0.35, 2.2), Vector3(0.0, 0.45, -0.5), mats["steel"])
	for nx in [-4.9, 4.9]:
		_vis_cyl(vtol, 0.72, 0.82, 2.4, Vector3(nx, 0.35, -0.5), mats["steel"], 24)
		_vis_cyl(vtol, 0.58, 0.58, 0.16, Vector3(nx, -0.88, -0.5), mats["cyan_glow"], 24)
	_add_omni(grp, pad_c + Vector3(0.0, 4.8, 0.0), Color(0.46, 0.86, 1.0), 2.8, 26.0)


static func _build_tower_mass(parent: Node3D, mats: Dictionary) -> void:
	var grp := Node3D.new()
	grp.name = "SpireTowerMass"
	parent.add_child(grp)
	# The tower the gala sits on, dropping away into the city below the balustrades.
	_vis_box(grp, Vector3(32.0, 84.0, 296.0), Vector3(0.0, -43.0, -11.0), mats["spire_body"])
	for band_y in [-6.0, -14.0, -22.0, -34.0, -48.0]:
		_vis_box(grp, Vector3(32.4, 0.5, 296.4), Vector3(0.0, band_y, -11.0), mats["gold_glow"] if int(band_y) % 4 == 2 else mats["cyan_glow"])
	# Separate helipad pylon across the skybridge gap (rises to the top-floor helipad).
	var pad_z := -142.0 + NORTH_OFF.z
	_vis_box(grp, Vector3(18.0, 84.0 + NORTH_OFF.y, 18.0), Vector3(0.0, -43.0 + NORTH_OFF.y * 0.5, pad_z), mats["spire_body"])
	_vis_box(grp, Vector3(18.4, 0.5, 18.4), Vector3(0.0, -8.0 + NORTH_OFF.y, pad_z), mats["red_glow"])
	# The gala tower crown rising above the ballroom, seen from the outdoor approach.
	_vis_box(grp, Vector3(39.0, 30.0, 47.0), Vector3(0.0, 26.0, 20.0), mats["wall_obsidian"])
	_vis_box(grp, Vector3(30.0, 14.0, 38.0), Vector3(0.0, 48.0, 20.0), mats["wall_obsidian"])
	_vis_box(grp, Vector3(18.0, 10.0, 24.0), Vector3(0.0, 60.0, 20.0), mats["wall_obsidian"])
	for wy in [15.0, 19.0, 23.0, 27.0, 31.0, 35.0, 39.0]:
		_vis_box(grp, Vector3(39.3, 0.55, 47.3), Vector3(0.0, wy, 20.0), mats["gold_glow"] if int(wy) % 8 == 7 else mats["cyan_glow"])
	_vis_box(grp, Vector3(30.3, 0.6, 38.3), Vector3(0.0, 45.0, 20.0), mats["gold_glow"])
	_vis_box(grp, Vector3(18.3, 0.6, 24.3), Vector3(0.0, 58.0, 20.0), mats["gold_glow"])
	_vis_cyl(grp, 0.5, 1.2, 22.0, Vector3(0.0, 76.0, 20.0), mats["steel"], 24)
	_vis_sphere(grp, 1.1, Vector3(0.0, 87.5, 20.0), mats["red_glow"])
	# Giant gala marquee over the entrance.
	_vis_box(grp, Vector3(16.0, 2.2, 0.5), Vector3(0.0, 13.2, 44.9), mats["wall_obsidian"])
	_vis_box(grp, Vector3(15.0, 0.18, 0.6), Vector3(0.0, 12.25, 44.95), mats["gold_glow"])
	_vis_box(grp, Vector3(15.0, 0.18, 0.6), Vector3(0.0, 14.15, 44.95), mats["gold_glow"])


static func _build_sky_dock_and_garden(parent: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var grp := Node3D.new()
	grp.name = "SkyDockAndGarden"
	parent.add_child(grp)
	var paving := _TexGen.concrete_floor(Color(0.27, 0.27, 0.30))
	paving.roughness = 0.82

	# Open-air deck outside the gala: landing dock (z 112..136) + sky garden (z 72..112)
	_solid_box(grp, Vector3(34.0, 0.8, 64.0), Vector3(0.0, -0.4, 104.0), paving)
	_vis_box(grp, Vector3(4.2, 0.03, 64.0), Vector3(0.0, 0.015, 104.0), mats["ivory_marble"])
	for sx in [-2.2, 2.2]:
		_vis_box(grp, Vector3(0.14, 0.035, 64.0), Vector3(sx, 0.018, 104.0), mats["brass"])

	# Perimeter balustrades so nobody steps off into the city
	_solid_box(grp, Vector3(34.0, 1.25, 0.35), Vector3(0.0, 0.625, 135.8), mats["glass"])
	_vis_box(grp, Vector3(34.2, 0.10, 0.42), Vector3(0.0, 1.26, 135.8), mats["brass"])
	for sx in [-16.8, 16.8]:
		_solid_box(grp, Vector3(0.35, 1.25, 64.0), Vector3(sx, 0.625, 104.0), mats["glass"])
		_vis_box(grp, Vector3(0.42, 0.10, 64.0), Vector3(sx, 1.26, 104.0), mats["brass"])
		# Shoulders where the wide garden meets the narrower gala terrace
		_solid_box(grp, Vector3(6.2, 1.25, 0.35), Vector3(signf(sx) * 13.85, 0.625, 72.0), mats["glass"])
		_vis_box(grp, Vector3(6.3, 0.10, 0.42), Vector3(signf(sx) * 13.85, 1.26, 72.0), mats["brass"])

	# --- Landing dock: the stealth VTOL that dropped Nocturne off ---
	var pad_c := Vector3(0.0, 0.0, 124.0)
	_vis_cyl(grp, 7.0, 7.2, 0.04, pad_c + Vector3(0.0, 0.02, 0.0), mats["dark_marble"], 32)
	for bi in 10:
		var ang := float(bi) * TAU / 10.0
		var bp := pad_c + Vector3(cos(ang) * 7.6, 0.2, sin(ang) * 7.6)
		_vis_cyl(grp, 0.12, 0.16, 0.4, bp, mats["steel"], 24)
		_vis_sphere(grp, 0.13, bp + Vector3(0.0, 0.28, 0.0), mats["cyan_glow"])
	var vtol := Node3D.new()
	vtol.name = "InsertionVTOL"
	vtol.position = Vector3(-10.5, 2.1, 128.5)
	vtol.rotation_degrees = Vector3(0.0, 32.0, 0.0)
	grp.add_child(vtol)
	_solid_box(vtol, Vector3(3.0, 1.5, 8.4), Vector3.ZERO, mats["wall_obsidian"])
	_vis_box(vtol, Vector3(2.2, 0.8, 2.6), Vector3(0.0, 0.1, 4.2), mats["cyan_glow"])
	_vis_box(vtol, Vector3(9.4, 0.3, 2.0), Vector3(0.0, 0.4, -0.5), mats["steel"])
	for nx in [-4.7, 4.7]:
		_vis_cyl(vtol, 0.68, 0.78, 2.2, Vector3(nx, 0.3, -0.5), mats["steel"], 24)
	for lx in [-1.1, 1.1]:
		_vis_box(vtol, Vector3(0.18, 1.4, 0.18), Vector3(lx, -1.35, 2.0), mats["steel"])
		_vis_box(vtol, Vector3(0.18, 1.4, 0.18), Vector3(lx, -1.35, -2.4), mats["steel"])
	_add_omni(grp, Vector3(-7.0, 3.4, 126.0), Color(0.46, 0.86, 1.0), 1.8, 14.0)

	# Parked luxury hover-cars along the east edge of the dock (low hard cover)
	for cz in [128.0, 119.0]:
		_solid_box(grp, Vector3(2.2, 0.95, 4.6), Vector3(12.4, 0.62, cz), mats["wall_obsidian"])
		_vis_box(grp, Vector3(1.9, 0.5, 2.2), Vector3(12.4, 1.32, cz - 0.3), mats["glass"])
		_vis_box(grp, Vector3(2.0, 0.08, 0.1), Vector3(12.4, 0.55, cz - 2.32), mats["gold_glow"])
		_vis_box(grp, Vector3(2.0, 0.08, 0.1), Vector3(12.4, 0.55, cz + 2.32), mats["red_glow"])

	# Bollard line marking the dock / garden threshold
	for bx in [-14.0, -10.5, -7.0, -3.6, 3.6, 7.0, 10.5, 14.0]:
		_solid_cyl(grp, 0.22, 0.26, 0.9, Vector3(bx, 0.45, 112.0), mats["steel"], 24)
		_vis_sphere(grp, 0.12, Vector3(bx, 0.98, 112.0), mats["gold_glow"])

	# --- Sky garden ---
	# Reflecting pool + fountain (solid: large central hard cover)
	_solid_box(grp, Vector3(10.0, 0.9, 10.0), Vector3(0.0, 0.45, 97.0), mats["ivory_marble"])
	_vis_box(grp, Vector3(9.2, 0.05, 9.2), Vector3(0.0, 0.92, 97.0), mats["glass"])
	_vis_box(grp, Vector3(10.2, 0.08, 10.2), Vector3(0.0, 0.94, 97.0), mats["brass"])
	_solid_cyl(grp, 0.7, 0.9, 2.2, Vector3(0.0, 1.1, 97.0), mats["ivory_marble"], 28)
	_vis_cyl(grp, 1.8, 1.8, 0.12, Vector3(0.0, 2.2, 97.0), mats["brass"], 28)
	_vis_cyl(grp, 0.25, 0.35, 1.4, Vector3(0.0, 2.9, 97.0), mats["ivory_marble"], 24)
	_vis_sphere(grp, 0.32, Vector3(0.0, 3.75, 97.0), mats["gold_glow"])
	_add_omni(grp, Vector3(0.0, 3.0, 97.0), Color(0.62, 0.86, 1.0), 1.6, 12.0)

	# Hedge walls (chest-high cover) framing garden rooms
	for hz in [106.0, 84.0]:
		for sx in [-11.8, 11.8]:
			_solid_box(grp, Vector3(4.6, 1.35, 1.0), Vector3(sx, 0.675, hz), mats["greenery"])
			_vis_box(grp, Vector3(4.7, 0.12, 1.1), Vector3(sx, 0.06, hz), mats["ivory_marble"])

	# Glass-roofed gazebos on both flanks
	for gx in [-12.0, 12.0]:
		var gc := Vector3(gx, 0.0, 95.0)
		for ox in [-1.9, 1.9]:
			for oz in [-1.9, 1.9]:
				_solid_cyl(grp, 0.16, 0.18, 3.2, gc + Vector3(ox, 1.6, oz), mats["brass"], 24)
		_vis_box(grp, Vector3(4.6, 0.14, 4.6), gc + Vector3(0.0, 3.25, 0.0), mats["brass"])
		var roof := _vis_box(grp, Vector3(3.4, 0.9, 3.4), gc + Vector3(0.0, 3.75, 0.0), mats["glass"])
		roof.rotation_degrees = Vector3(0.0, 45.0, 0.0)
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_solid_box(grp, Vector3(2.4, 0.5, 0.7), gc + Vector3(0.0, 0.25, 1.2), mats["leather_club"])
		_add_omni(grp, gc + Vector3(0.0, 2.8, 0.0), Color(1.0, 0.82, 0.52), 1.4, 9.0)

	# Ornamental trees in stone planters
	for tp in [Vector3(-6.5, 0.0, 109.5), Vector3(6.5, 0.0, 109.5), Vector3(-14.0, 0.0, 77.0), Vector3(14.0, 0.0, 88.0), Vector3(-6.8, 0.0, 86.5)]:
		_build_garden_tree(grp, tp, mats)

	# Lamp posts lining the central walk
	for lz in [108.0, 100.0, 92.0, 84.0, 76.0]:
		for sx in [-3.2, 3.2]:
			_vis_cyl(grp, 0.07, 0.11, 3.0, Vector3(sx, 1.5, lz), mats["steel"], 24)
			_vis_sphere(grp, 0.2, Vector3(sx, 3.1, lz), mats["gold_glow"])
	for lz in [104.0, 80.0]:
		_add_omni(grp, Vector3(0.0, 3.6, lz), Color(1.0, 0.82, 0.54), 1.8, 14.0)

	# Syndicate security checkpoint just outside the gala terrace
	_solid_box(grp, Vector3(2.4, 2.4, 2.6), Vector3(7.6, 1.2, 77.5), mats["wall_obsidian"])
	_vis_box(grp, Vector3(2.5, 0.7, 2.7), Vector3(7.6, 1.75, 77.5), mats["glass"])
	_vis_box(grp, Vector3(2.6, 0.12, 2.8), Vector3(7.6, 2.46, 77.5), mats["red_glow"])
	for gx in [-1.3, 1.3]:
		_solid_box(grp, Vector3(0.25, 2.3, 0.6), Vector3(gx, 1.15, 79.0), mats["steel"])
	_vis_box(grp, Vector3(2.85, 0.25, 0.6), Vector3(0.0, 2.42, 79.0), mats["steel"])
	_vis_box(grp, Vector3(2.4, 0.06, 0.08), Vector3(0.0, 2.25, 79.3), mats["cyan_glow"])
	var arm := _vis_box(grp, Vector3(5.2, 0.12, 0.12), Vector3(-4.4, 1.05, 79.0), mats["red_glow"])
	arm.rotation_degrees = Vector3(0.0, 0.0, 12.0)
	_solid_box(grp, Vector3(3.0, 1.1, 0.8), Vector3(-7.4, 0.55, 78.0), mats["steel"])
	_solid_box(grp, Vector3(3.0, 1.1, 0.8), Vector3(4.4, 0.55, 74.5), mats["steel"])
	_add_omni(grp, Vector3(4.0, 3.2, 77.0), Color(1.0, 0.36, 0.30), 1.2, 9.0)

	# Rooftop service stair-heads: where Syndicate reinforcements come up from the floors below
	_build_stair_head(grp, Vector3(-15.0, 0.0, 86.0), Vector3(1.0, 0.0, 0.0), mats, lamps)
	_build_stair_head(grp, Vector3(15.0, 0.0, 104.0), Vector3(-1.0, 0.0, 0.0), mats, lamps)


static func _build_conservatory(parent: Node3D, mats: Dictionary, lamps: Array[Dictionary]) -> void:
	var grp := Node3D.new()
	grp.name = "Conservatory"
	parent.add_child(grp)
	var roof_h := 14.0

	# Floor (z = -46..-92) - runs under the study ramp so there are no gaps at the arch
	_solid_box(grp, Vector3(40.0, 0.8, 46.0), Vector3(0.0, -0.4, -69.0), mats["dark_marble"])
	_vis_box(grp, Vector3(4.4, 0.025, 44.0), Vector3(0.0, 0.012, -68.0), mats["ivory_marble"])
	for cz in [-52.0, -60.0, -76.0, -84.0]:
		_vis_box(grp, Vector3(36.0, 0.02, 0.18), Vector3(0.0, 0.012, cz), mats["brass"])

	# Glass vault roof with steel ribs (moonlight pours in)
	var roof := _vis_box(grp, Vector3(40.0, 0.1, 44.0), Vector3(0.0, roof_h, -68.0), mats["glass"])
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for rz in [-50.0, -56.0, -62.0, -68.0, -74.0, -80.0, -86.0]:
		_vis_box(grp, Vector3(40.0, 0.35, 0.3), Vector3(0.0, roof_h - 0.1, rz), mats["steel"])
	for rx in [-12.0, 0.0, 12.0]:
		_vis_box(grp, Vector3(0.3, 0.35, 44.0), Vector3(rx, roof_h - 0.1, -68.0), mats["steel"])

	# Panoramic glass side walls with steel mullions
	for side_x in [-20.0, 20.0]:
		_solid_box(grp, Vector3(0.6, 1.1, 44.0), Vector3(side_x, 0.55, -68.0), mats["wall_obsidian"])
		_solid_box(grp, Vector3(0.28, roof_h - 1.1, 44.0), Vector3(side_x, 1.1 + (roof_h - 1.1) * 0.5, -68.0), mats["glass"])
		for mz in [-48.0, -55.5, -63.0, -70.5, -78.0, -85.5]:
			_solid_box(grp, Vector3(0.7, roof_h, 0.7), Vector3(side_x, roof_h * 0.5, mz), mats["steel"])

	# South wall: widen the gallery's archway wall out to the conservatory's width
	for sx in [-16.0, 16.0]:
		_solid_box(grp, Vector3(8.0, roof_h, 0.9), Vector3(sx, roof_h * 0.5, -46.3), mats["wall_obsidian"])
	_solid_box(grp, Vector3(24.0, roof_h - 8.2, 0.9), Vector3(0.0, 8.2 + (roof_h - 8.2) * 0.5, -46.3), mats["wall_obsidian"])

	# North wall with the arch up into the Host's Study (x = -4.5..4.5)
	for sx in [-12.25, 12.25]:
		_solid_box(grp, Vector3(15.5, roof_h, 0.9), Vector3(sx, roof_h * 0.5, -90.0), mats["wall_obsidian"])
		_vis_box(grp, Vector3(0.32, 4.8, 1.15), Vector3(signf(sx) * 4.65, 2.4, -90.0), mats["brass"])
	_solid_box(grp, Vector3(9.0, roof_h - 5.0, 0.9), Vector3(0.0, 5.0 + (roof_h - 5.0) * 0.5, -90.0), mats["wall_obsidian"])
	_vis_box(grp, Vector3(9.6, 0.32, 1.15), Vector3(0.0, 4.85, -90.0), mats["brass"])

	# Mezzanine galleries (scenery) carried on columns that double as cover
	# Walkable mezzanine galleries: a second layer of walkways (and sniper perches) over the pond.
	for side_x in [-16.8, 16.8]:
		var sgn: float = signf(side_x)
		_solid_box(grp, Vector3(5.86, 0.35, 43.0), Vector3(sgn * 16.93, MEZZ_Y - 0.175, -68.0), mats["dark_marble"])
		var rail_x: float = side_x - sgn * 2.75
		for seg in [[-46.8, -71.0], [-74.0, -89.6]]:
			var za: float = seg[0]
			var zb: float = seg[1]
			_solid_box(grp, Vector3(0.12, 1.1, za - zb), Vector3(rail_x, MEZZ_Y + 0.55, (za + zb) * 0.5), mats["glass"])
			_vis_box(grp, Vector3(0.18, 0.08, za - zb), Vector3(rail_x, MEZZ_Y + 1.14, (za + zb) * 0.5), mats["brass"])
		for cz in [-52.0, -61.0, -75.0, -84.0]:
			_solid_cyl(grp, 0.42, 0.46, 5.2, Vector3(side_x - signf(side_x) * 2.4, 2.6, cz), mats["ivory_marble"], 24)
			if cz == -61.0 or cz == -84.0:
				_add_omni(grp, Vector3(side_x - signf(side_x) * 2.4, 4.4, cz), Color(1.0, 0.82, 0.52), 1.0, 8.0)

	# Koi pond & tiered fountain (big central hard cover)
	_solid_box(grp, Vector3(11.0, 0.85, 12.0), Vector3(0.0, 0.425, -68.0), mats["ivory_marble"])
	_vis_box(grp, Vector3(10.2, 0.05, 11.2), Vector3(0.0, 0.87, -68.0), mats["glass"])
	_vis_box(grp, Vector3(11.2, 0.08, 12.2), Vector3(0.0, 0.89, -68.0), mats["brass"])
	_solid_cyl(grp, 0.9, 1.1, 2.6, Vector3(0.0, 1.3, -68.0), mats["ivory_marble"], 28)
	_vis_cyl(grp, 2.2, 2.2, 0.14, Vector3(0.0, 2.6, -68.0), mats["brass"], 28)
	_vis_cyl(grp, 0.3, 0.45, 1.8, Vector3(0.0, 3.5, -68.0), mats["ivory_marble"], 24)
	_vis_cyl(grp, 1.1, 1.1, 0.1, Vector3(0.0, 4.4, -68.0), mats["brass"], 28)
	_vis_sphere(grp, 0.4, Vector3(0.0, 4.9, -68.0), mats["gold_glow"])
	_add_omni(grp, Vector3(0.0, 4.0, -68.0), Color(0.56, 0.86, 1.0), 2.2, 16.0)

	# Palm planters
	for pp in [Vector3(-9.0, 0.0, -53.5), Vector3(9.0, 0.0, -53.5), Vector3(-9.0, 0.0, -82.5), Vector3(9.0, 0.0, -82.5)]:
		_build_palm(grp, pp, mats)

	# Long flower beds along the flanks (waist-high cover lanes)
	for sx in [-11.0, 11.0]:
		for bz in [-61.0, -71.0]:
			_solid_box(grp, Vector3(1.3, 1.05, 5.6), Vector3(sx, 0.525, bz), mats["ivory_marble"])
			_vis_box(grp, Vector3(1.1, 0.4, 5.3), Vector3(sx, 1.2, bz), mats["greenery"])

	# Orchid display cases flanking the centre walk
	for cp in [Vector3(-4.0, 0.0, -56.0), Vector3(4.0, 0.0, -80.0)]:
		_solid_box(grp, Vector3(1.4, 0.9, 1.4), cp + Vector3(0.0, 0.45, 0.0), mats["wall_obsidian"])
		_vis_box(grp, Vector3(1.2, 1.1, 1.2), cp + Vector3(0.0, 1.45, 0.0), mats["glass"])
		_vis_sphere(grp, 0.28, cp + Vector3(0.0, 1.3, 0.0), mats["crimson_velvet"])

	# Weapon plinth for the shotgun pickup
	_solid_box(grp, Vector3(2.0, 0.72, 1.3), Vector3(-8.0, 0.36, -86.0), mats["wall_obsidian"])
	_vis_box(grp, Vector3(2.1, 0.08, 1.4), Vector3(-8.0, 0.74, -86.0), mats["brass"])

	_add_omni(grp, Vector3(0.0, 9.0, -54.0), Color(0.70, 0.82, 1.0), 1.6, 22.0)
	_add_omni(grp, Vector3(0.0, 9.0, -82.0), Color(0.70, 0.82, 1.0), 1.6, 22.0)

	# Service doors for reinforcements
	_service_door(grp, Vector3(-16.0, 0.0, -89.55), Vector3(0.0, 0.0, 1.0), mats, lamps)
	_service_door(grp, Vector3(16.0, 0.0, -89.55), Vector3(0.0, 0.0, 1.0), mats, lamps)
	_service_door(grp, Vector3(-16.0, 0.0, -46.75), Vector3(0.0, 0.0, -1.0), mats, lamps)
	_service_door(grp, Vector3(16.0, 0.0, -46.75), Vector3(0.0, 0.0, -1.0), mats, lamps)


static func _build_garden_tree(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	_solid_box(parent, Vector3(1.8, 0.8, 1.8), pos + Vector3(0.0, 0.4, 0.0), mats["ivory_marble"])
	_vis_box(parent, Vector3(1.9, 0.08, 1.9), pos + Vector3(0.0, 0.82, 0.0), mats["brass"])
	_vis_cyl(parent, 0.14, 0.2, 2.6, pos + Vector3(0.0, 2.1, 0.0), mats["leather_club"], 24)
	_vis_sphere(parent, 1.25, pos + Vector3(0.0, 3.7, 0.0), mats["greenery"])
	_vis_sphere(parent, 0.85, pos + Vector3(0.5, 4.5, 0.3), mats["greenery"])


static func _build_palm(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	_solid_box(parent, Vector3(1.9, 1.0, 1.9), pos + Vector3(0.0, 0.5, 0.0), mats["ivory_marble"])
	_vis_box(parent, Vector3(2.0, 0.08, 2.0), pos + Vector3(0.0, 1.02, 0.0), mats["brass"])
	_vis_cyl(parent, 0.16, 0.26, 5.2, pos + Vector3(0.0, 3.6, 0.0), mats["leather_club"], 24)
	for fi in 7:
		var frond := Node3D.new()
		frond.position = pos + Vector3(0.0, 6.1, 0.0)
		frond.rotation_degrees = Vector3(0.0, float(fi) * 360.0 / 7.0, 0.0)
		parent.add_child(frond)
		var leaf := _vis_box(frond, Vector3(0.55, 0.05, 2.6), Vector3(0.0, -0.45, 1.2), mats["greenery"])
		leaf.rotation_degrees = Vector3(-24.0, 0.0, 0.0)


static func _build_stair_head(parent: Node3D, pos: Vector3, facing: Vector3, mats: Dictionary, lamps: Array[Dictionary], z_off: float = 0.0) -> void:
	# Small rooftop access block; its door faces back into the play space.
	var depth := 2.6
	var width := 3.0
	var size := Vector3(depth, 3.0, width) if absf(facing.x) > 0.5 else Vector3(width, 3.0, depth)
	_solid_box(parent, size, pos + Vector3(0.0, 1.5, 0.0), mats["wall_obsidian"])
	_vis_box(parent, size + Vector3(0.2, 0.14, 0.2), pos + Vector3(0.0, 3.05, 0.0), mats["brass"])
	_service_door(parent, pos + facing * (depth * 0.5 + 0.03), facing, mats, lamps, z_off)


static func _service_door(parent: Node3D, pos: Vector3, facing: Vector3, mats: Dictionary, lamps: Array[Dictionary], z_off: float = 0.0) -> void:
	var door := Node3D.new()
	door.name = "ServiceDoor"
	door.position = pos
	door.rotation.y = atan2(facing.x, facing.z)
	parent.add_child(door)
	_vis_box(door, Vector3(1.7, 2.5, 0.1), Vector3(0.0, 1.25, 0.05), mats["steel"])
	_vis_box(door, Vector3(0.08, 1.9, 0.04), Vector3(0.0, 1.2, 0.11), mats["wall_obsidian"])
	for fx in [-0.92, 0.92]:
		_vis_box(door, Vector3(0.14, 2.62, 0.16), Vector3(fx, 1.31, 0.08), mats["brass"])
	_vis_box(door, Vector3(1.98, 0.14, 0.16), Vector3(0.0, 2.62, 0.08), mats["brass"])
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(0.45, 0.10, 0.08)
	lamp_mat.roughness = 0.72
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.22, 0.16)
	lamp_mat.emission_energy_multiplier = 0.35
	_vis_box(door, Vector3(0.5, 0.14, 0.12), Vector3(0.0, 2.86, 0.1), lamp_mat)
	lamps.append({"pos": pos + facing * 1.2 + Vector3(0.0, 0.0, z_off), "mat": lamp_mat})


static func _build_chandelier(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	var ch := Node3D.new()
	ch.position = pos
	parent.add_child(ch)
	# Suspension rod to ceiling
	_vis_cyl(ch, 0.08, 0.08, 2.4, Vector3(0.0, 1.2, 0.0), mats["brass"], 24)
	# Two concentric brass rings with warm crystal light bulbs
	for tier in [[1.9, 0.0, 10], [1.15, -0.65, 6]]:
		var rad: float = float(tier[0])
		var ty: float = float(tier[1])
		var bulbs: int = int(tier[2])
		_vis_cyl(ch, rad, rad, 0.12, Vector3(0.0, ty, 0.0), mats["brass"], 28)
		for bi in bulbs:
			var ang := float(bi) * TAU / float(bulbs)
			_vis_sphere(ch, 0.13, Vector3(cos(ang) * rad, ty - 0.16, sin(ang) * rad), mats["gold_glow"])
	_add_omni(parent, pos + Vector3(0.0, -0.6, 0.0), Color(1.0, 0.84, 0.52), 3.0, 26.0)


static func _build_banquet_table(parent: Node3D, pos: Vector3, mats: Dictionary) -> void:
	_solid_cyl(parent, 1.32, 1.36, 0.94, pos + Vector3(0.0, 0.47, 0.0), mats["ivory_cloth"], 28)
	_vis_cyl(parent, 1.38, 1.38, 0.06, pos + Vector3(0.0, 0.95, 0.0), mats["brass"], 28)
	_vis_cyl(parent, 0.11, 0.14, 0.34, pos + Vector3(0.0, 1.14, 0.0), mats["brass"], 24)
	_vis_sphere(parent, 0.14, pos + Vector3(0.0, 1.36, 0.0), mats["gold_glow"])


## A zone node: everything built under it is lifted / shifted by `off`.
static func _zone(parent: Node3D, nm: String, off: Vector3) -> Node3D:
	var z := Node3D.new()
	z.name = nm
	z.position = off
	parent.add_child(z)
	return z


## Service-door lamp positions are reported in world space; lift the ones a zone just added.
static func _offset_lamps(lamps: Array[Dictionary], from_i: int, off: Vector3) -> void:
	for i in range(from_i, lamps.size()):
		lamps[i]["pos"] = (lamps[i]["pos"] as Vector3) + off


## Encounter data is authored in the zone's own coordinates; move it onto its floor.
static func _shift_enc(e: Dictionary, off: Vector3) -> Dictionary:
	var posted: Array = []
	for item in (e.get("posted", []) as Array):
		var d := (item as Dictionary).duplicate()
		d["pos"] = (d["pos"] as Vector3) + off
		if d.has("look"):
			d["look"] = (d["look"] as Vector3) + off
		if d.has("patrol"):
			var pts: Array = []
			for pp in (d["patrol"] as Array):
				pts.append((pp as Vector3) + off)
			d["patrol"] = pts
		posted.append(d)
	e["posted"] = posted
	var entries: Array = []
	for en in (e.get("entries", []) as Array):
		entries.append((en as Vector3) + off)
	e["entries"] = entries
	return e


## An enclosed stairwell climbing one storey between floors, heading north (-z) from z0:
## a 5 m flight, a 2 m half-landing, a second 5 m flight. Walls run down to the tower
## podium so the climb reads as going up through the building.
static func _build_stairwell(parent: Node3D, z0: float, y0: float, mats: Dictionary, _lamps: Array[Dictionary], nm: String, grand: bool) -> void:
	var grp := Node3D.new()
	grp.name = nm
	parent.add_child(grp)
	var hw := STAIR_W * 0.5
	var flight := 5.0
	var land := STAIR_RUN - flight * 2.0
	var half := STOREY * 0.5
	var ceil_y := y0 + STOREY + 8.5
	var base := -1.0
	var zc := z0 - STAIR_RUN * 0.5
	var wall_mat: Material = mats["ivory_marble"] if grand else mats["wall_panel"]
	var step_mat: Material = mats["ivory_marble"] if grand else mats["dark_marble"]
	for sx in [-1.0, 1.0]:
		_solid_box(grp, Vector3(0.6, ceil_y - base, STAIR_RUN + 0.6), Vector3(sx * (hw + 0.3), (ceil_y + base) * 0.5, zc), wall_mat)
		# Dado rail and a warm cove light strip along each wall.
		_vis_box(grp, Vector3(0.08, 0.12, STAIR_RUN), Vector3(sx * (hw - 0.02), y0 + STOREY + 6.8, zc), mats["gold_glow"])
	_solid_box(grp, Vector3(STAIR_W + 1.2, 0.5, STAIR_RUN + 0.6), Vector3(0.0, ceil_y + 0.25, zc), mats["wall_obsidian"])
	# Solid core under the stairs: no gaps to slip into.
	if y0 > base + 0.05:
		_solid_box(grp, Vector3(STAIR_W, y0 - base, flight), Vector3(0.0, (y0 + base) * 0.5, z0 - flight * 0.5), mats["dark_marble"])
	_solid_box(grp, Vector3(STAIR_W, y0 + half - base, land + flight), Vector3(0.0, (y0 + half + base) * 0.5, z0 - flight - (land + flight) * 0.5), mats["dark_marble"])
	_stair_run(grp, 0.0, STAIR_W, z0, y0, flight, half, -1.0, step_mat, mats, grand)
	_stair_run(grp, 0.0, STAIR_W, z0 - flight - land, y0 + half, flight, half, -1.0, step_mat, mats, grand)
	if grand:
		_vis_box(grp, Vector3(3.2, 0.02, land), Vector3(0.0, y0 + half + 0.01, z0 - flight - land * 0.5), mats["crimson_velvet"])
	# Handrails along both walls, following each flight.
	for sx in [-1.0, 1.0]:
		for fl in [[z0, y0], [z0 - flight - land, y0 + half]]:
			var fz: float = fl[0]
			var fy: float = fl[1]
			var rail := _vis_box(grp, Vector3(0.07, 0.07, sqrt(flight * flight + half * half)), Vector3(sx * (hw - 0.12), fy + half * 0.5 + 0.95, fz - flight * 0.5), mats["brass"])
			rail.rotation.x = atan2(half, flight)
	_add_omni(grp, Vector3(0.0, y0 + half + 3.2, z0 - flight - land * 0.5), Color(1.0, 0.82, 0.54), 2.0, 14.0)
	_add_omni(grp, Vector3(0.0, y0 + STOREY + 3.0, z0 - STAIR_RUN + 1.0), Color(1.0, 0.80, 0.52), 1.4, 10.0)


## One straight flight of 12 steps. dir_z = -1 climbs toward -z, +1 toward +z.
## Visual steps sit on an invisible ramp through the nosings so feet and AI glide up.
static func _stair_run(parent: Node3D, xc: float, width: float, zs: float, ys: float, run: float, rise: float, dir_z: float, step_mat: Material, mats: Dictionary, runner: bool) -> void:
	var n := 12
	var r := rise / float(n)
	var d := run / float(n)
	for k in n:
		var top := ys + float(k + 1) * r
		var cz := zs + dir_z * (float(k) + 0.5) * d
		_vis_box(parent, Vector3(width, top - ys + 0.02, d), Vector3(xc, (top + ys) * 0.5 - 0.01, cz), step_mat)
		_vis_box(parent, Vector3(width, 0.03, 0.05), Vector3(xc, top + 0.012, zs + dir_z * (float(k) * d + 0.025)), mats["brass"])
		if runner:
			_vis_box(parent, Vector3(3.2, 0.02, d), Vector3(xc, top + 0.01, cz), mats["crimson_velvet"])
	var za := zs - dir_z * d
	var zb := zs + dir_z * float(n - 1) * d
	var length := sqrt((zb - za) * (zb - za) + rise * rise)
	var thick := 0.3
	var ang := atan2(rise, absf(zb - za))
	var sb := StaticBody3D.new()
	sb.name = "StairRamp"
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = Vector3(xc, ys + rise * 0.5 - thick * 0.5 * cos(ang), (za + zb) * 0.5)
	sb.rotation.x = ang if dir_z < 0.0 else -ang
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, thick, length)
	cs.shape = shape
	sb.add_child(cs)
	parent.add_child(sb)
	# The top tread is flat: give it its own collider flush with the landing.
	var tb := StaticBody3D.new()
	tb.name = "StairTopTread"
	tb.collision_layer = 1
	tb.collision_mask = 0
	tb.position = Vector3(xc, ys + rise - thick * 0.5, zs + dir_z * (float(n) - 0.5) * d)
	var tcs := CollisionShape3D.new()
	var tshape := BoxShape3D.new()
	tshape.size = Vector3(width, thick, d + 0.02)
	tcs.shape = tshape
	tb.add_child(tcs)
	parent.add_child(tb)


## Closes the open south face of a raised floor, leaving the stairwell mouth in the middle.
static func _build_zone_south_wall(zone: Node3D, z: float, half_w: float, h: float, mats: Dictionary) -> void:
	var seg := half_w - STAIR_W * 0.5
	for sx in [-1.0, 1.0]:
		_solid_box(zone, Vector3(seg, h, 0.9), Vector3(sx * (STAIR_W * 0.5 + seg * 0.5), h * 0.5, z), mats["wall_panel"])
		_vis_box(zone, Vector3(0.30, minf(h, 7.6), 1.1), Vector3(sx * (STAIR_W * 0.5 + 0.15), minf(h, 7.6) * 0.5, z), mats["brass"])
	if h > 7.6:
		_solid_box(zone, Vector3(STAIR_W, h - 7.6, 0.9), Vector3(0.0, 7.6 + (h - 7.6) * 0.5, z), mats["wall_panel"])
		_vis_box(zone, Vector3(STAIR_W + 0.6, 0.3, 1.1), Vector3(0.0, 7.6, z), mats["brass"])


## Stairs up to the conservatory's side mezzanines: rising south along the inner columns,
## onto a landing that meets the gap in the mezzanine railing.
static func _build_conservatory_mezzanine_stairs(zone: Node3D, mats: Dictionary) -> void:
	for sgn in [-1.0, 1.0]:
		var xc: float = sgn * 12.9
		_stair_run(zone, xc, 2.0, -86.0, 0.0, 12.0, MEZZ_Y, 1.0, mats["dark_marble"], mats, false)
		# Stepped solid core under the flight.
		for i in range(1, 4):
			var h := MEZZ_Y * float(i) * 3.0 / 12.0
			_solid_box(zone, Vector3(2.0, h, 3.0), Vector3(xc, h * 0.5, -86.0 + float(i) * 3.0 + 1.5), mats["dark_marble"])
		# Landing bridging to the mezzanine.
		_solid_box(zone, Vector3(2.15, MEZZ_Y, 3.0), Vector3(sgn * 12.975, MEZZ_Y * 0.5, -72.5), mats["dark_marble"])
		_vis_box(zone, Vector3(2.2, 0.06, 3.05), Vector3(sgn * 12.975, MEZZ_Y + 0.03, -72.5), mats["brass"])
		# Open-side handrail.
		var rail := _vis_box(zone, Vector3(0.07, 0.07, sqrt(144.0 + MEZZ_Y * MEZZ_Y)), Vector3(sgn * 11.95, MEZZ_Y * 0.5 + 0.95, -80.0), mats["brass"])
		rail.rotation.x = -atan2(MEZZ_Y, 12.0)
		_solid_box(zone, Vector3(0.1, 1.0, 3.0), Vector3(sgn * 11.95, MEZZ_Y + 0.5, -72.5), mats["glass"])
		_solid_box(zone, Vector3(2.2, 1.0, 0.1), Vector3(sgn * 12.975, MEZZ_Y + 0.5, -71.05), mats["glass"])
		_vis_box(zone, Vector3(2.2, 0.07, 0.14), Vector3(sgn * 12.975, MEZZ_Y + 1.02, -71.05), mats["brass"])


## The tower body under the raised floors, so the building reads solid from outside.
static func _build_tower_podium(parent: Node3D, mats: Dictionary) -> void:
	var grp := Node3D.new()
	grp.name = "TowerPodium"
	parent.add_child(grp)
	var body: Material = mats["spire_body"]
	var g_bot := GALLERY_OFF.y - 0.8
	_vis_box(grp, Vector3(24.8, g_bot + 1.0, 42.0), Vector3(0.0, (g_bot - 1.0) * 0.5, -25.0 + GALLERY_OFF.z), body)
	var c_bot := CONSERV_OFF.y - 0.8
	_vis_box(grp, Vector3(40.6, c_bot + 1.0, 46.0), Vector3(0.0, (c_bot - 1.0) * 0.5, -69.0 + CONSERV_OFF.z), body)
	var n_bot := NORTH_OFF.y + FLOOR_H - 1.0
	var n_z := STUDY_SHIFT + NORTH_OFF.z
	_vis_box(grp, Vector3(28.9, n_bot + 1.0, 30.0), Vector3(0.0, (n_bot - 1.0) * 0.5, -61.0 + n_z), body)
	# Glowing floor bands so each storey reads from the garden.
	for band in [[GALLERY_OFF, 24.9, 42.1, -25.0], [CONSERV_OFF, 40.7, 46.1, -69.0]]:
		var off: Vector3 = band[0]
		_vis_box(grp, Vector3(float(band[1]), 0.3, float(band[2])), Vector3(0.0, off.y - 1.4, float(band[3]) + off.z), mats["gold_glow"])


static func _solid_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	parent.add_child(sb)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	sb.add_child(col)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = sz
	mesh.material = mat
	mi.mesh = mesh
	sb.add_child(mi)
	return sb


static func _solid_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, segs: int = 28) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	parent.add_child(sb)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = maxf(top_r, bot_r)
	shape.height = h
	col.shape = shape
	sb.add_child(col)
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = h
	mesh.radial_segments = maxi(segs, 24)
	mesh.material = mat
	mi.mesh = mesh
	sb.add_child(mi)
	return sb


static func _vis_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = sz
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _vis_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, segs: int = 24) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = h
	mesh.radial_segments = maxi(segs, 24)
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _vis_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r * 2.0
	mesh.radial_segments = 32
	mesh.rings = 16
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


## The rooms were near-black away from each lamp: let every lamp in the tower reach
## further with a softer falloff, so walls and floors read between the pools of light.
## (Only this level's lights; other missions share _add_omni.)
static func _spread_lamplight(level: Node3D) -> void:
	for l in level.find_children("*", "OmniLight3D", true, false):
		var o := l as OmniLight3D
		o.light_energy *= 1.12
		o.omni_range *= 1.45
		o.omni_attenuation = 0.65


static func _add_omni(parent: Node3D, pos: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = col
	light.light_energy = energy
	light.omni_range = rng
	light.shadow_enabled = false
	parent.add_child(light)
	return light
