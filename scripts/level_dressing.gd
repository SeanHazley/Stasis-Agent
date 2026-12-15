class_name LevelDressing
extends RefCounted

## Non-obstructing environmental storytelling, architectural dressing & lighting accents
## for all four multi-chamber combat arenas (Blackwater Dockyard, Ashen Citadel,
## Ironworks Crucible, Meridian Skyline Rooftop) and Aether Training Bay (Tutorial).
## Strictly preserves StyleChecks invariants (StandardMaterial3D roughness >= 0.72,
## SphereMesh radial_segments >= 32, CylinderMesh radial_segments >= 24) and keeps all
## doorways, corridors, enemy spawns, and player spawn (0, 0.1, 14) unobstructed.

const _TexGen = preload("res://scripts/tex_gen.gd")
const _ArenaProps = preload("res://scripts/arena_props.gd")

static var _soft_tex: ImageTexture = null


static func dress_arena(root: Node3D, env_id: String, chambers: Array = []) -> void:
	if root == null:
		return
	var existing := root.get_node_or_null("LevelDressing")
	if existing != null:
		root.remove_child(existing)
		existing.queue_free()

	var dressing := Node3D.new()
	dressing.name = "LevelDressing"
	root.add_child(dressing)

	var norm_chambers: Array[Dictionary] = _normalize_chambers(env_id, chambers)
	match env_id:
		"dockyard":
			_dress_dockyard(dressing, norm_chambers)
		"citadel":
			_dress_citadel(dressing, norm_chambers)
		"foundry":
			_dress_foundry(dressing, norm_chambers)
		"rooftop":
			_dress_rooftop(dressing, norm_chambers)
		"tutorial":
			_dress_tutorial(dressing)
		_:
			pass


# ==============================================================================
# Chamber Metadata Normalization & Clearance Helpers
# ==============================================================================
static func _normalize_chambers(env_id: String, raw_chambers: Array) -> Array[Dictionary]:
	var src: Array = raw_chambers if not raw_chambers.is_empty() else _default_chambers(env_id)
	var out: Array[Dictionary] = []
	for item in src:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var min_x: float = float(d.get("min_x", -16.0))
		var max_x: float = float(d.get("max_x", 16.0))
		var min_z: float = float(d.get("min_z", -16.0))
		var max_z: float = float(d.get("max_z", 16.0))
		var bounds_v: Variant = d.get("bounds", null)
		if bounds_v is Rect2 and not d.has("min_x"):
			var r: Rect2 = bounds_v as Rect2
			min_x = r.position.x
			max_x = r.position.x + r.size.x
			min_z = r.position.y
			max_z = r.position.y + r.size.y
		var doors: Array[Dictionary] = []
		var raw_doors: Variant = d.get("doors", [])
		if raw_doors is Array:
			for dv in (raw_doors as Array):
				if dv is Dictionary:
					var dd: Dictionary = dv
					doors.append({
						"pos": dd.get("pos", Vector3.ZERO) as Vector3,
						"width": float(dd.get("width", 6.0)),
						"along_z": bool(dd.get("along_z", false)),
					})
		out.append({
			"id": str(d.get("id", "ch_%d" % out.size())),
			"name": str(d.get("name", "")),
			"min_x": min_x,
			"max_x": max_x,
			"min_z": min_z,
			"max_z": max_z,
			"floor_y": float(d.get("floor_y", 0.0)),
			"ceil_y": float(d.get("ceil_y", 6.0)),
			"doors": doors,
		})
	return out


static func _default_chambers(env_id: String) -> Array:
	match env_id:
		"dockyard":
			var g0 := {"pos": Vector3(0.0, 0.0, -10.4), "width": 6.0, "along_z": false}
			var g1 := {"pos": Vector3(-3.0, 0.0, -36.4), "width": 6.0, "along_z": false}
			var g2 := {"pos": Vector3(14.4, 0.0, -50.0), "width": 6.0, "along_z": true}
			return [
				{"id": "cargo_apron", "name": "CARGO STAGING APRON", "min_x": -16.0, "max_x": 16.0, "min_z": -10.0, "max_z": 18.0, "floor_y": 0.0, "ceil_y": 6.0, "doors": [g0]},
				{"id": "container_canyon", "name": "CONTAINER CANYON", "min_x": -10.0, "max_x": 10.0, "min_z": -36.0, "max_z": -10.8, "floor_y": 0.0, "ceil_y": 6.0, "doors": [g0, g1]},
				{"id": "crane_warehouse", "name": "CRANE WAREHOUSE FLOOR", "min_x": -22.0, "max_x": 14.0, "min_z": -64.0, "max_z": -36.8, "floor_y": 0.0, "ceil_y": 6.0, "doors": [g1, g2]},
				{"id": "security_vault", "name": "PIER SECURITY VAULT", "min_x": 14.8, "max_x": 36.8, "min_z": -64.0, "max_z": -36.0, "floor_y": 0.0, "ceil_y": 6.0, "doors": [g2]},
			]
		"citadel":
			var g0 := {"pos": Vector3(4.0, 0.0, -10.4), "width": 6.0, "along_z": false}
			var g1 := {"pos": Vector3(-6.4, 0.0, -27.0), "width": 6.0, "along_z": true}
			var g2 := {"pos": Vector3(-20.0, 0.0, -54.4), "width": 6.4, "along_z": false}
			return [
				{"id": "outer_cloister", "name": "OUTER CLOISTER", "min_x": -15.0, "max_x": 15.0, "min_z": -10.0, "max_z": 18.0, "floor_y": 0.0, "ceil_y": 6.0, "doors": [g0]},
				{"id": "sunken_arcade", "name": "SUNKEN ARCADE", "min_x": -6.0, "max_x": 18.0, "min_z": -38.0, "max_z": -10.8, "floor_y": 0.0, "ceil_y": 6.0, "doors": [g0, g1]},
				{"id": "obelisk_courtyard", "name": "OBELISK COURTYARD", "min_x": -34.0, "max_x": -6.8, "min_z": -54.0, "max_z": -14.0, "floor_y": 0.0, "ceil_y": 6.0, "doors": [g1, g2]},
				{"id": "high_rotunda", "name": "HIGH ROTUNDA", "min_x": -32.0, "max_x": -8.0, "min_z": -82.0, "max_z": -54.8, "floor_y": 0.0, "ceil_y": 6.0, "doors": [g2]},
			]
		"foundry":
			var g0 := {"pos": Vector3(0.0, 0.0, -10.4), "width": 6.0, "along_z": false}
			var g1 := {"pos": Vector3(0.0, 0.0, -36.4), "width": 6.4, "along_z": false}
			var g2 := {"pos": Vector3(6.0, 0.0, -66.4), "width": 6.4, "along_z": false}
			return [
				{"id": "intake_forge", "name": "INTAKE FORGE", "min_x": -15.0, "max_x": 15.0, "min_z": -10.0, "max_z": 18.0, "floor_y": 0.0, "ceil_y": 6.4, "doors": [g0]},
				{"id": "slag_trench", "name": "SLAG TRENCH CROSSING", "min_x": -12.0, "max_x": 12.0, "min_z": -36.0, "max_z": -10.8, "floor_y": 0.0, "ceil_y": 6.4, "doors": [g0, g1]},
				{"id": "crucible_hall", "name": "CRUCIBLE HALL", "min_x": -24.0, "max_x": 24.0, "min_z": -66.0, "max_z": -36.8, "floor_y": 0.0, "ceil_y": 6.4, "doors": [g1, g2]},
				{"id": "smelter_core", "name": "SMELTER CORE", "min_x": -10.0, "max_x": 22.0, "min_z": -94.0, "max_z": -66.8, "floor_y": 0.0, "ceil_y": 6.4, "doors": [g2]},
			]
		"rooftop":
			var g0 := {"pos": Vector3(-4.0, 0.0, -10.4), "width": 6.0, "along_z": false}
			var g1 := {"pos": Vector3(6.4, 0.0, -24.0), "width": 6.0, "along_z": true}
			var g2 := {"pos": Vector3(19.8, 0.0, -48.4), "width": 6.4, "along_z": false}
			return [
				{"id": "penthouse_terrace", "name": "ACCESS PENTHOUSE TERRACE", "min_x": -15.0, "max_x": 15.0, "min_z": -10.0, "max_z": 18.0, "floor_y": 0.0, "ceil_y": 4.2, "doors": [g0]},
				{"id": "hvac_alley", "name": "HVAC CONDUIT ALLEY", "min_x": -14.0, "max_x": 6.0, "min_z": -36.0, "max_z": -10.8, "floor_y": 0.0, "ceil_y": 4.2, "doors": [g0, g1]},
				{"id": "skylight_atrium", "name": "SKYLIGHT ATRIUM DECK", "min_x": 6.8, "max_x": 32.8, "min_z": -48.0, "max_z": -12.0, "floor_y": 0.0, "ceil_y": 4.2, "doors": [g1, g2]},
				{"id": "helipad_crown", "name": "HELIPAD EXTRACTION CROWN", "min_x": 5.8, "max_x": 33.8, "min_z": -80.0, "max_z": -48.8, "floor_y": 0.0, "ceil_y": 4.2, "doors": [g2]},
			]
		_:
			return []


static func _collect_unique_doors(chambers: Array[Dictionary]) -> Array[Dictionary]:
	var unique: Array[Dictionary] = []
	for ch in chambers:
		var doors: Array = ch.get("doors", [])
		for dv in doors:
			if not (dv is Dictionary):
				continue
			var dd: Dictionary = dv
			var dp: Vector3 = dd.get("pos", Vector3.ZERO)
			var seen := false
			for ex in unique:
				if (ex["pos"] as Vector3).distance_to(dp) < 0.8:
					seen = true
					break
			if not seen:
				unique.append(dd)
	return unique


static func _near_any_door(pt: Vector3, all_doors: Array[Dictionary], span_pad: float = 2.0, depth_pad: float = 2.4) -> bool:
	for d in all_doors:
		var dp: Vector3 = d["pos"]
		var half_w: float = float(d["width"]) * 0.5 + span_pad
		var along_z: bool = bool(d["along_z"])
		if along_z:
			if absf(pt.x - dp.x) <= depth_pad and absf(pt.z - dp.z) <= half_w:
				return true
		else:
			if absf(pt.z - dp.z) <= depth_pad and absf(pt.x - dp.x) <= half_w:
				return true
	return false


static func _is_exterior_wall_point(
	pt: Vector3,
	inward_normal: Vector3,
	chambers: Array[Dictionary],
	self_idx: int
) -> bool:
	var probe := pt - inward_normal.normalized() * 1.8
	for i in chambers.size():
		if i == self_idx:
			continue
		var c: Dictionary = chambers[i]
		if probe.x >= float(c["min_x"]) - 0.6 and probe.x <= float(c["max_x"]) + 0.6 and probe.z >= float(c["min_z"]) - 0.6 and probe.z <= float(c["max_z"]) + 0.6:
			return false
	return true


static func _near_spawn_zone(pt: Vector3, env_id: String) -> bool:
	if pt.x >= -6.0 and pt.x <= 6.0 and pt.z >= 9.5 and pt.z <= 17.5:
		return true
	if env_id == "dockyard" and pt.x >= -7.0 and pt.x <= 7.0 and pt.z >= -0.5 and pt.z <= 9.0:
		return true
	return false


static func _sample_wall_spans(a: float, b: float, step: float, margin: float = 3.2) -> Array[float]:
	var lo := minf(a, b) + margin
	var hi := maxf(a, b) - margin
	var pts: Array[float] = []
	if hi <= lo:
		pts.append((a + b) * 0.5)
		return pts
	var count := maxi(int(floor((hi - lo) / step)) + 1, 2)
	for i in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		pts.append(lerpf(lo, hi, t))
	return pts


# ==============================================================================
# 1. BLACKWATER DOCKYARD (Multi-Chamber Midnight Freight Complex)
# ==============================================================================
static func _dress_dockyard(root: Node3D, chambers: Array[Dictionary]) -> void:
	var steel_mat := _TexGen.gunmetal(Color(0.18, 0.21, 0.25), 0.76, 0.48)
	var dark_mat := _TexGen.gunmetal(Color(0.12, 0.14, 0.17), 0.78, 0.44)
	var brass_mat := _TexGen.gunmetal(Color(0.52, 0.42, 0.22), 0.74, 0.50)
	var hazard_mat := _TexGen.armor(Color(0.64, 0.46, 0.14), 0.80, 0.20)
	var tarp_olive := _TexGen.fabric(Color(0.22, 0.27, 0.24), 0.90)
	var tarp_slate := _TexGen.fabric(Color(0.20, 0.24, 0.29), 0.90)
	var wood_mat := _TexGen.wood_crate(Color(0.38, 0.30, 0.22))

	var oil_outer := StandardMaterial3D.new()
	oil_outer.albedo_color = Color(0.08, 0.11, 0.14)
	oil_outer.roughness = 0.74
	oil_outer.metallic = 0.34
	oil_outer.metallic_specular = 0.78

	var oil_sheen := StandardMaterial3D.new()
	oil_sheen.albedo_color = Color(0.14, 0.15, 0.21)
	oil_sheen.roughness = 0.72
	oil_sheen.metallic = 0.42
	oil_sheen.metallic_specular = 0.85

	var all_doors := _collect_unique_doors(chambers)

	# Gate-flanking dockside safety beacons at every inter-chamber blast gate
	for d in all_doors:
		var dp: Vector3 = d["pos"]
		var hw: float = float(d["width"]) * 0.5 + 0.68
		var along_z: bool = bool(d["along_z"])
		for side: float in [-1.0, 1.0]:
			var bp := dp + (Vector3(0.0, 3.65, side * hw) if along_z else Vector3(side * hw, 3.65, 0.0))
			_build_safety_beacon(root, bp, Color(1.0, 0.56, 0.16), dark_mat, false)

	for ci in chambers.size():
		var ch: Dictionary = chambers[ci]
		var min_x: float = float(ch["min_x"])
		var max_x: float = float(ch["max_x"])
		var min_z: float = float(ch["min_z"])
		var max_z: float = float(ch["max_z"])
		var cx: float = (min_x + max_x) * 0.5
		var cz: float = (min_z + max_z) * 0.5
		var w: float = max_x - min_x
		var d_z: float = max_z - min_z
		var ceil_y: float = float(ch["ceil_y"])
		var hoist_y: float = ceil_y - 0.52

		# 1) Overhead Cargo Hoists & Chains suspended high from ceiling trusses
		var hoist_pts: Array[Vector3] = []
		if w >= 28.0:
			hoist_pts.append(Vector3(cx - w * 0.26, hoist_y, cz - d_z * 0.18))
			hoist_pts.append(Vector3(cx + w * 0.26, hoist_y, cz + d_z * 0.18))
		else:
			hoist_pts.append(Vector3(cx, hoist_y, cz - d_z * 0.20))
			hoist_pts.append(Vector3(cx + w * 0.18, hoist_y, cz + d_z * 0.22))
		for hp in hoist_pts:
			_build_cargo_hoist(root, hp, steel_mat, dark_mat, brass_mat, hazard_mat)

		# 2) Exterior clerestory light shafts & iron hood brows (skip shared interior walls & doors)
		var wall_defs := [
			["N", Vector3(0.0, 0.0, 1.0), Vector3(-28.0, 0.0, 0.0), min_x, max_x, min_z],
			["S", Vector3(0.0, 0.0, -1.0), Vector3(28.0, 0.0, 0.0), min_x, max_x, max_z],
			["W", Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 28.0), min_z, max_z, min_x],
			["E", Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, -28.0), min_z, max_z, max_x],
		]
		var shafts_placed := 0
		var steam_placed := 0
		var tarps_placed := 0
		for wd in wall_defs:
			var tag: String = wd[0]
			var in_n: Vector3 = wd[1]
			var s_rot: Vector3 = wd[2]
			var span_a: float = float(wd[3])
			var span_b: float = float(wd[4])
			var fixed_c: float = float(wd[5])
			var is_ns := (tag == "N" or tag == "S")
			var samples := _sample_wall_spans(span_a, span_b, 8.5, 3.8)

			for si in samples.size():
				var sc: float = samples[si]
				var wall_pt := Vector3(sc, 0.0, fixed_c) if is_ns else Vector3(fixed_c, 0.0, sc)
				var is_ext := _is_exterior_wall_point(wall_pt, in_n, chambers, ci)
				var near_door := _near_any_door(wall_pt, all_doors, 2.6, 2.2)

				# Iron window brow brackets high on exterior walls (clear of doors)
				if is_ext and not near_door:
					var brow_pos := wall_pt + Vector3(0.0, ceil_y - 0.24, 0.0) + in_n * 0.14
					var brow_sz := Vector3(5.2, 0.14, 0.24) if is_ns else Vector3(0.24, 0.14, 5.2)
					_box(root, brow_sz, brow_pos, dark_mat, false)
					# Angled moonlight shaft streaming down from selected exterior clerestory bays
					if shafts_placed < 2 and (si + ci) % 2 == 0:
						var s_pos := wall_pt + Vector3(0.0, ceil_y - 0.92, 0.0) + in_n * 0.45
						var cone := _ArenaProps.light_cone(root, s_pos, Color(0.56, 0.78, 1.0), 6.2, 0.68, 2.25, 0.105)
						cone.rotation_degrees = s_rot
						cone.position = s_pos + (cone.transform.basis * Vector3(0.0, -3.1, 0.0))
						shafts_placed += 1

				# Steam pipe risers flush along clear wall bays (1-2 per chamber)
				if steam_placed < 2 and not near_door and (si == 0 or si == samples.size() - 1) and ((ci + si) % 2 == 0):
					var p_pos := wall_pt + Vector3(0.0, 2.15, 0.0) + in_n * 0.06
					_build_steam_riser(root, p_pos, in_n, steel_mat, brass_mat)
					steam_placed += 1

				# Draped tarp cargo pallets flush against clear exterior walls (away from spawns/doors)
				if tarps_placed < 2 and is_ext and not near_door:
					var tarp_pos := wall_pt + in_n * 0.58
					if not _near_spawn_zone(tarp_pos, "dockyard") and (si % 2 == 1 or samples.size() <= 2):
						var rot_y := 0.0 if is_ns else PI * 0.5
						_build_draped_tarp_pallet(root, tarp_pos, rot_y, tarp_olive if (tarps_placed % 2 == 0) else tarp_slate, wood_mat, brass_mat)
						tarps_placed += 1

		# 3) High-mounted corner safety beacon (amber in bays 0-2, cyan-amber mix in Security Vault Ch3)
		var beacon_col := Color(0.32, 0.86, 1.0) if ci == 3 else Color(1.0, 0.56, 0.16)
		for corner_pt in [
			Vector3(min_x + 0.55, 3.45, min_z + 0.55),
			Vector3(max_x - 0.55, 3.45, max_z - 0.55),
		]:
			if not _near_any_door(corner_pt, all_doors, 2.2, 2.2):
				_build_safety_beacon(root, corner_pt, beacon_col, dark_mat, true)

		# 4) Subtle flush oil-slick puddles on chamber floor (roughness >= 0.72)
		for pi in 2:
			var ox: float = lerpf(min_x + 3.2, max_x - 3.2, 0.24 if pi == 0 else 0.76)
			var oz: float = lerpf(min_z + 3.2, max_z - 3.2, 0.72 if pi == 0 else 0.28)
			var op := Vector3(ox, 0.003, oz)
			if not _near_spawn_zone(op, "dockyard") and not _near_any_door(op, all_doors, 1.6, 2.0):
				var rad := 1.25 if pi == 0 else 1.08
				_cyl(root, rad, 0.004, op, oil_outer, 32, Vector3.ZERO, false)
				_cyl(root, rad * 0.60, 0.005, op + Vector3(rad * 0.14, 0.001, -rad * 0.10), oil_sheen, 32, Vector3.ZERO, false)


static func _build_cargo_hoist(
	parent: Node3D,
	pos: Vector3,
	steel_mat: Material,
	dark_mat: Material,
	brass_mat: Material,
	hazard_mat: Material
) -> void:
	var h := Node3D.new()
	h.position = pos
	parent.add_child(h)
	# Trolley carriage & winch drum
	_box(h, Vector3(0.95, 0.26, 0.64), Vector3.ZERO, dark_mat, false)
	_cyl(h, 0.14, 0.56, Vector3(0.0, -0.18, 0.0), brass_mat, 24, Vector3(0.0, 0.0, 90.0), false)
	# Twin vertical hoist cables/chains down to y = 3.55 local (-1.90)
	for sx: float in [-0.20, 0.20]:
		_cyl(h, 0.020, 1.75, Vector3(sx, -1.05, 0.0), steel_mat, 24, Vector3.ZERO, false)
	# Spreader beam & dual crane hooks
	_box(h, Vector3(1.15, 0.14, 0.22), Vector3(0.0, -1.92, 0.0), hazard_mat, false)
	for sx: float in [-0.46, 0.46]:
		_box(h, Vector3(0.07, 0.18, 0.07), Vector3(sx, -2.06, 0.0), dark_mat, false)
		_box(h, Vector3(0.14, 0.06, 0.07), Vector3(sx + 0.04, -2.14, 0.0), dark_mat, false)


static func _build_steam_riser(
	parent: Node3D,
	pos: Vector3,
	inward_normal: Vector3,
	steel_mat: Material,
	brass_mat: Material
) -> void:
	var holder := Node3D.new()
	holder.position = pos
	var flat_n := Vector3(inward_normal.x, 0.0, inward_normal.z).normalized()
	if flat_n.length_squared() > 0.01:
		holder.rotation.y = atan2(flat_n.x, flat_n.z)
	parent.add_child(holder)

	_cyl(holder, 0.075, 3.6, Vector3(0.0, 0.0, 0.06), steel_mat, 24, Vector3.ZERO, false)
	for fy: float in [-1.4, -0.35, 0.75, 1.55]:
		_cyl(holder, 0.115, 0.06, Vector3(0.0, fy, 0.06), brass_mat, 24, Vector3.ZERO, false)
	# Elbow & relief valve nozzle
	_cyl(holder, 0.055, 0.22, Vector3(0.0, 0.35, 0.16), steel_mat, 24, Vector3(90.0, 0.0, 0.0), false)
	_cyl(holder, 0.095, 0.03, Vector3(0.0, 0.45, 0.22), brass_mat, 24, Vector3.ZERO, false)

	var p := CPUParticles3D.new()
	p.position = Vector3(0.0, 0.38, 0.28)
	p.amount = 24
	p.lifetime = 2.4
	p.randomness = 0.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.08
	p.direction = Vector3(0.0, 1.0, 0.35)
	p.spread = 22.0
	p.gravity = Vector3(0.0, 0.28, 0.0)
	p.initial_velocity_min = 0.45
	p.initial_velocity_max = 0.85
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.65

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(0.82, 0.88, 0.94, 0.0),
		Color(0.82, 0.88, 0.94, 0.32),
		Color(0.76, 0.82, 0.90, 0.16),
		Color(0.76, 0.82, 0.90, 0.0),
	])
	p.color_ramp = grad
	p.mesh = _make_particle_quad(Vector2(0.42, 0.42))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(p)


static func _build_safety_beacon(
	parent: Node3D,
	pos: Vector3,
	col: Color,
	housing_mat: Material,
	with_light: bool = true
) -> void:
	var b := Node3D.new()
	b.position = pos
	parent.add_child(b)
	_cyl(b, 0.11, 0.08, Vector3(0.0, -0.08, 0.0), housing_mat, 24, Vector3.ZERO, false)
	_cyl(b, 0.095, 0.04, Vector3(0.0, 0.10, 0.0), housing_mat, 24, Vector3.ZERO, false)
	for i in 4:
		var ang := float(i) * PI * 0.5
		_box(b, Vector3(0.02, 0.16, 0.02), Vector3(cos(ang) * 0.095, 0.01, sin(ang) * 0.095), housing_mat, false)

	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = col
	lens_mat.roughness = 0.72
	lens_mat.emission_enabled = true
	lens_mat.emission = col
	lens_mat.emission_energy_multiplier = 2.0
	_sphere(b, 0.075, Vector3(0.0, 0.01, 0.0), lens_mat, 32, false)

	if with_light:
		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 0.04, 0.0)
		light.light_color = col
		light.light_energy = 0.65
		light.omni_range = 6.8
		light.omni_attenuation = 1.15
		light.shadow_enabled = false
		b.add_child(light)


static func _build_draped_tarp_pallet(
	parent: Node3D,
	pos: Vector3,
	rot_y: float,
	tarp_mat: Material,
	wood_mat: Material,
	brass_mat: Material
) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	parent.add_child(holder)

	_box(holder, Vector3(1.55, 0.11, 1.05), Vector3(0.0, 0.055, 0.0), wood_mat, false)
	_box(holder, Vector3(1.38, 0.54, 0.90), Vector3(0.0, 0.38, 0.0), tarp_mat, true)
	var crown := _box(holder, Vector3(1.44, 0.16, 0.96), Vector3(-0.04, 0.68, 0.0), tarp_mat, false)
	crown.rotation_degrees = Vector3(0.0, 0.0, 5.0)
	for sz: float in [-1.0, 1.0]:
		var flap := _box(holder, Vector3(1.40, 0.42, 0.05), Vector3(0.0, 0.42, sz * 0.47), tarp_mat, false)
		flap.rotation_degrees = Vector3(sz * 8.0, 0.0, 0.0)
	for sx: float in [-0.55, 0.0, 0.55]:
		_cyl(holder, 0.025, 0.03, Vector3(sx, 0.16, 0.50), brass_mat, 24, Vector3(90.0, 0.0, 0.0), false)


# ==============================================================================
# 2. ASHEN CITADEL (Multi-Chamber Sunset Sandstone Complex)
# ==============================================================================
static func _dress_citadel(root: Node3D, chambers: Array[Dictionary]) -> void:
	var stone_mat := _TexGen.concrete_wall(Color(0.58, 0.50, 0.41))
	var trim_mat := _TexGen.concrete_floor(Color(0.66, 0.57, 0.46))
	var iron_mat := _TexGen.gunmetal(Color(0.16, 0.17, 0.20), 0.78, 0.46)
	var brass_mat := _TexGen.gunmetal(Color(0.58, 0.46, 0.24), 0.74, 0.52)
	var crimson_mat := _TexGen.fabric(Color(0.48, 0.15, 0.13), 0.88)
	var saffron_mat := _TexGen.fabric(Color(0.62, 0.44, 0.16), 0.88)
	var ivy_dark := _TexGen.fabric(Color(0.16, 0.26, 0.15), 0.92)
	var ivy_light := _TexGen.fabric(Color(0.24, 0.35, 0.18), 0.92)

	var all_doors := _collect_unique_doors(chambers)

	for ci in chambers.size():
		var ch: Dictionary = chambers[ci]
		var min_x: float = float(ch["min_x"])
		var max_x: float = float(ch["max_x"])
		var min_z: float = float(ch["min_z"])
		var max_z: float = float(ch["max_z"])
		var cx: float = (min_x + max_x) * 0.5
		var cz: float = (min_z + max_z) * 0.5

		var wall_defs := [
			["N", Vector3(0.0, 0.0, 1.0), 0.0, min_x, max_x, min_z],
			["S", Vector3(0.0, 0.0, -1.0), PI, min_x, max_x, max_z],
			["W", Vector3(1.0, 0.0, 0.0), PI * 0.5, min_z, max_z, min_x],
			["E", Vector3(-1.0, 0.0, 0.0), -PI * 0.5, min_z, max_z, max_x],
		]

		var lanterns_placed := 0
		var plinths_placed := 0
		var ivy_placed := 0
		var shafts_placed := 0

		for wd in wall_defs:
			var tag: String = wd[0]
			var in_n: Vector3 = wd[1]
			var rot_y: float = float(wd[2])
			var span_a: float = float(wd[3])
			var span_b: float = float(wd[4])
			var fixed_c: float = float(wd[5])
			var is_ns := (tag == "N" or tag == "S")
			var samples := _sample_wall_spans(span_a, span_b, 7.6, 3.5)

			for si in samples.size():
				var sc: float = samples[si]
				var wall_pt := Vector3(sc, 0.0, fixed_c) if is_ns else Vector3(fixed_c, 0.0, sc)
				var is_ext := _is_exterior_wall_point(wall_pt, in_n, chambers, ci)
				var near_door := _near_any_door(wall_pt, all_doors, 2.2, 2.0)

				# 1) Hanging Karnaca Cloth Banners mounted flush along upper cloister walls (y = 3.88)
				if not near_door:
					var cloth_m: Material = crimson_mat if ((si + ci) % 2 == 0) else saffron_mat
					_build_karnaca_banner(root, wall_pt + Vector3(0.0, 3.88, 0.0) + in_n * 0.14, rot_y, cloth_m, brass_mat, iron_mat)

				# 2) Carved Stone Plinths with bronze amphorae tucked flush against clear walls
				if plinths_placed < 2 and is_ext and not near_door and si == 0:
					var p_pt := wall_pt + in_n * 0.40
					if not _near_spawn_zone(p_pt, "citadel"):
						_build_stone_plinth(root, p_pt, rot_y, stone_mat, trim_mat, brass_mat)
						plinths_placed += 1

				# 3) Wall-Creeping Ivy climbing pilasters (lush in Sunken Arcade & Obelisk Courtyard)
				var max_ivy := 5 if (ci == 1 or ci == 2) else 3
				if ivy_placed < max_ivy and not near_door and (si + ci) % 2 == 1:
					var ivy_pt := wall_pt + in_n * 0.14
					if not _near_spawn_zone(ivy_pt, "citadel"):
						_build_wall_ivy(root, ivy_pt, ivy_dark, ivy_light)
						ivy_placed += 1

				# 4) Warm Slanted Sunset Shafts streaming from west exterior cloister arches
				if tag == "W" and is_ext and shafts_placed < 2:
					var sh_pos := wall_pt + Vector3(0.38, 4.95, 0.0)
					var cone := _ArenaProps.light_cone(root, sh_pos, Color(1.0, 0.74, 0.36), 8.0, 0.74, 2.45, 0.11)
					cone.rotation_degrees = Vector3(0.0, 0.0, 42.0)
					cone.position = sh_pos + (cone.transform.basis * Vector3(0.0, -4.0, 0.0))
					shafts_placed += 1

				# 5) Ornate Wrought-Iron Wall Lanterns mounted flush on pilasters (2 lit per chamber)
				if lanterns_placed < 3 and not near_door and (si == samples.size() - 1):
					var l_pos := wall_pt + Vector3(0.0, 2.78, 0.0) + in_n * 0.03
					_build_wall_lantern(root, l_pos, in_n, iron_mat, brass_mat, lanterns_placed < 2)
					lanterns_placed += 1

			# 6) Flush perimeter stone curb segments (split cleanly around any doorway!)
			var seg_n := maxi(int(floor((span_b - span_a) / 4.0)), 3)
			var seg_len := (span_b - span_a) / float(seg_n)
			for ki in seg_n:
				var kc: float = span_a + (float(ki) + 0.5) * seg_len
				var curb_pt := Vector3(kc, 0.11, fixed_c) if is_ns else Vector3(fixed_c, 0.11, kc)
				if _near_any_door(curb_pt, all_doors, 0.9, 1.6):
					continue
				var c_sz := Vector3(seg_len - 0.06, 0.22, 0.34) if is_ns else Vector3(0.34, 0.22, seg_len - 0.06)
				_box(root, c_sz, curb_pt + in_n * 0.18, trim_mat, false)

		# Monumental flush octagonal stone medallion ring centered in Obelisk Courtyard (Ch2)
		if ci == 2 or str(ch["id"]) == "obelisk_courtyard":
			_cyl(root, 3.65, 0.012, Vector3(cx, 0.006, cz), trim_mat, 32, Vector3.ZERO, false)
			_cyl(root, 3.25, 0.014, Vector3(cx, 0.007, cz), stone_mat, 32, Vector3.ZERO, false)


static func _build_karnaca_banner(
	parent: Node3D,
	pos: Vector3,
	rot_y: float,
	cloth_mat: Material,
	brass_mat: Material,
	iron_mat: Material
) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation.y = rot_y
	parent.add_child(b)

	_box(b, Vector3(0.98, 0.05, 0.05), Vector3(0.0, 0.0, 0.06), brass_mat, false)
	for sx: float in [-0.46, 0.46]:
		_box(b, Vector3(0.06, 0.08, 0.18), Vector3(sx, 0.0, -0.02), iron_mat, false)
		_cyl(b, 0.042, 0.06, Vector3(sx + signf(sx) * 0.05, 0.0, 0.06), brass_mat, 24, Vector3(0.0, 0.0, 90.0), false)

	_box(b, Vector3(0.76, 1.48, 0.024), Vector3(0.0, -0.78, 0.06), cloth_mat, false)
	_box(b, Vector3(0.68, 0.08, 0.030), Vector3(0.0, -0.18, 0.06), brass_mat, false)
	_box(b, Vector3(0.68, 0.06, 0.030), Vector3(0.0, -1.44, 0.06), brass_mat, false)
	for sx: float in [-0.22, 0.22]:
		_box(b, Vector3(0.28, 0.34, 0.022), Vector3(sx, -1.66, 0.06), cloth_mat, false)


static func _build_stone_plinth(
	parent: Node3D,
	pos: Vector3,
	rot_y: float,
	stone_mat: Material,
	trim_mat: Material,
	brass_mat: Material
) -> void:
	var p := Node3D.new()
	p.position = pos
	p.rotation.y = rot_y
	parent.add_child(p)
	_box(p, Vector3(0.92, 0.16, 0.68), Vector3(0.0, 0.08, 0.0), trim_mat, false)
	_box(p, Vector3(0.76, 0.68, 0.54), Vector3(0.0, 0.50, 0.0), stone_mat, false)
	_box(p, Vector3(0.88, 0.14, 0.64), Vector3(0.0, 0.91, 0.0), trim_mat, false)
	_cyl(p, 0.14, 0.10, Vector3(0.0, 1.03, 0.0), brass_mat, 24, Vector3.ZERO, false)
	_cyl(p, 0.20, 0.28, Vector3(0.0, 1.22, 0.0), brass_mat, 24, Vector3.ZERO, false)
	_cyl(p, 0.11, 0.12, Vector3(0.0, 1.42, 0.0), brass_mat, 24, Vector3.ZERO, false)


static func _build_wall_ivy(
	parent: Node3D,
	base_pos: Vector3,
	ivy_dark: Material,
	ivy_light: Material
) -> void:
	var v := Node3D.new()
	v.position = base_pos
	parent.add_child(v)
	var stem_mat := _TexGen.wood_crate(Color(0.22, 0.18, 0.14))
	for sx_v: float in [-0.14, 0.12]:
		var stem := _box(v, Vector3(0.035, 3.85, 0.035), Vector3(sx_v, 1.92, 0.0), stem_mat, false)
		stem.rotation_degrees = Vector3(0.0, 0.0, sx_v * 14.0)
	for i in 14:
		var t: float = float(i) / 13.0
		var y_off: float = 0.25 + t * 3.55
		var sway_x: float = sin(float(i) * 1.45) * 0.24
		var sway_z: float = cos(float(i) * 1.85) * 0.18
		var mat: Material = ivy_dark if (i % 2 == 0) else ivy_light
		var sz: float = 0.15 + float((i * 11) % 4) * 0.045
		var clump := _box(v, Vector3(sz * 1.35, sz * 0.75, sz * 1.15), Vector3(sway_x, y_off, sway_z), mat, false)
		clump.rotation_degrees = Vector3(float((i * 23) % 30) - 15.0, float((i * 37) % 50), float((i * 17) % 26) - 13.0)


static func _build_wall_lantern(
	parent: Node3D,
	pos: Vector3,
	outward_n: Vector3,
	iron_mat: Material,
	brass_mat: Material,
	with_light: bool = true
) -> void:
	var holder := Node3D.new()
	holder.position = pos
	var flat_n := Vector3(outward_n.x, 0.0, outward_n.z).normalized()
	if flat_n.length_squared() > 0.01:
		holder.rotation.y = atan2(flat_n.x, flat_n.z)
	parent.add_child(holder)

	_box(holder, Vector3(0.16, 0.44, 0.05), Vector3(0.0, 0.0, 0.02), iron_mat, false)
	_box(holder, Vector3(0.05, 0.06, 0.34), Vector3(0.0, 0.14, 0.18), iron_mat, false)
	_box(holder, Vector3(0.04, 0.24, 0.04), Vector3(0.0, 0.0, 0.20), iron_mat, false)
	_cyl(holder, 0.15, 0.08, Vector3(0.0, 0.06, 0.32), brass_mat, 24, Vector3.ZERO, false)
	_cyl(holder, 0.12, 0.06, Vector3(0.0, -0.22, 0.32), iron_mat, 24, Vector3.ZERO, false)

	var amber_mat := StandardMaterial3D.new()
	amber_mat.albedo_color = Color(1.0, 0.72, 0.32)
	amber_mat.roughness = 0.74
	amber_mat.emission_enabled = true
	amber_mat.emission = Color(1.0, 0.62, 0.24)
	amber_mat.emission_energy_multiplier = 1.65
	_cyl(holder, 0.095, 0.22, Vector3(0.0, -0.08, 0.32), amber_mat, 24, Vector3.ZERO, false)

	if with_light:
		var light := OmniLight3D.new()
		light.position = Vector3(0.0, -0.08, 0.42)
		light.light_color = Color(1.0, 0.68, 0.32)
		light.light_energy = 0.80
		light.omni_range = 8.2
		light.omni_attenuation = 1.0
		light.shadow_enabled = false
		holder.add_child(light)


# ==============================================================================
# 3. IRONWORKS CRUCIBLE (Multi-Chamber Molten Blast-Furnace Complex)
# ==============================================================================
static func _dress_foundry(root: Node3D, chambers: Array[Dictionary]) -> void:
	var steel_mat := _TexGen.gunmetal(Color(0.18, 0.20, 0.23), 0.76, 0.48)
	var rust_mat := _TexGen.corrugated_steel(Color(0.36, 0.20, 0.15))
	var brass_mat := _TexGen.gunmetal(Color(0.56, 0.44, 0.22), 0.74, 0.50)
	var hazard_mat := _TexGen.armor(Color(0.60, 0.44, 0.14), 0.78, 0.26)

	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(1.0, 0.48, 0.14)
	ember_mat.roughness = 0.72
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.38, 0.10)
	ember_mat.emission_energy_multiplier = 1.95

	var all_doors := _collect_unique_doors(chambers)

	for ci in chambers.size():
		var ch: Dictionary = chambers[ci]
		var min_x: float = float(ch["min_x"])
		var max_x: float = float(ch["max_x"])
		var min_z: float = float(ch["min_z"])
		var max_z: float = float(ch["max_z"])
		var cx: float = (min_x + max_x) * 0.5
		var cz: float = (min_z + max_z) * 0.5
		var w: float = max_x - min_x
		var d_z: float = max_z - min_z
		var ceil_y: float = float(ch["ceil_y"])
		var ladle_y: float = ceil_y - 1.05

		# 1) Overhead Molten Ladle & Chain Hoists suspended high above each chamber
		if w >= 30.0 or ci == 3:
			_build_molten_ladle_hoist(root, Vector3(cx - w * 0.24, ladle_y, cz), 0.0, steel_mat, rust_mat, ember_mat, true)
			_build_molten_ladle_hoist(root, Vector3(cx + w * 0.24, ladle_y, cz - d_z * 0.15), PI * 0.5, steel_mat, rust_mat, ember_mat, false)
		else:
			_build_molten_ladle_hoist(root, Vector3(cx + w * 0.22, ladle_y, cz - d_z * 0.12), 0.0, steel_mat, rust_mat, ember_mat, true)

		# 2) Recessed Glowing Furnace Grates + Exhaust Hoods & Industrial Pipe Manifolds
		var wall_defs := [
			["N", Vector3(0.0, 0.0, 1.0), min_x, max_x, min_z],
			["S", Vector3(0.0, 0.0, -1.0), min_x, max_x, max_z],
			["W", Vector3(1.0, 0.0, 0.0), min_z, max_z, min_x],
			["E", Vector3(-1.0, 0.0, 0.0), min_z, max_z, max_x],
		]
		var grates_placed := 0
		var manifolds_placed := 0
		var max_grates := 4 if w >= 32.0 else 2

		for wd in wall_defs:
			var tag: String = wd[0]
			var in_n: Vector3 = wd[1]
			var span_a: float = float(wd[2])
			var span_b: float = float(wd[3])
			var fixed_c: float = float(wd[4])
			var is_ns := (tag == "N" or tag == "S")
			var samples := _sample_wall_spans(span_a, span_b, 9.5, 4.2)

			for si in samples.size():
				var sc: float = samples[si]
				var wall_pt := Vector3(sc, 0.0, fixed_c) if is_ns else Vector3(fixed_c, 0.0, sc)
				var is_ext := _is_exterior_wall_point(wall_pt, in_n, chambers, ci)
				var near_door := _near_any_door(wall_pt, all_doors, 2.8, 2.2)
				if near_door:
					continue

				if grates_placed < max_grates and is_ext and (tag != "S" or ci > 0) and (si % 2 == 0):
					_build_furnace_grate_and_hood(root, wall_pt + Vector3(0.0, 1.32, 0.0) + in_n * 0.03, in_n, steel_mat, rust_mat, ember_mat)
					grates_placed += 1
				elif manifolds_placed < 2 and (si % 2 == 1 or not is_ext):
					_build_pipe_manifold(root, wall_pt + Vector3(0.0, 1.88, 0.0) + in_n * 0.04, in_n, steel_mat, rust_mat, brass_mat, hazard_mat)
					manifolds_placed += 1

		# 3) Rising molten heat-ember sparks along chamber flanks (kept off player spawn)
		var spark_ext := Vector3(minf(w * 0.34, 10.0), 0.15, minf(d_z * 0.30, 8.0))
		var spark_pos := Vector3(cx, 0.12, cz if ci > 0 else min_z + 5.5)
		_build_ember_particles(root, spark_pos, spark_ext, 44 if ci >= 2 else 30)


static func _build_molten_ladle_hoist(
	parent: Node3D,
	pos: Vector3,
	rot_y: float,
	steel_mat: Material,
	rust_mat: Material,
	ember_mat: Material,
	with_light: bool = true
) -> void:
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = rot_y
	parent.add_child(h)

	_box(h, Vector3(0.45, 0.30, 1.8), Vector3(0.0, 0.25, 0.0), steel_mat, false)
	for sx: float in [-0.48, 0.48]:
		_cyl(h, 0.025, 1.35, Vector3(sx, -0.58, 0.0), steel_mat, 24, Vector3.ZERO, false)
	_box(h, Vector3(1.18, 0.14, 0.18), Vector3(0.0, -1.26, 0.0), rust_mat, false)
	var ladle := Node3D.new()
	ladle.position = Vector3(0.0, -1.75, 0.0)
	ladle.rotation_degrees = Vector3(12.0, 0.0, 0.0)
	h.add_child(ladle)
	_cyl(ladle, 0.44, 0.72, Vector3.ZERO, rust_mat, 24, Vector3.ZERO, false)
	_cyl(ladle, 0.48, 0.09, Vector3(0.0, 0.30, 0.0), steel_mat, 24, Vector3.ZERO, false)
	_cyl(ladle, 0.38, 0.04, Vector3(0.0, 0.34, 0.0), ember_mat, 24, Vector3.ZERO, false)

	if with_light:
		var light := OmniLight3D.new()
		light.position = Vector3(0.0, -1.30, 0.15)
		light.light_color = Color(1.0, 0.48, 0.14)
		light.light_energy = 1.10
		light.omni_range = 9.0
		light.omni_attenuation = 0.95
		light.shadow_enabled = false
		h.add_child(light)


static func _build_furnace_grate_and_hood(
	parent: Node3D,
	pos: Vector3,
	outward_n: Vector3,
	steel_mat: Material,
	rust_mat: Material,
	ember_mat: Material
) -> void:
	var holder := Node3D.new()
	holder.position = pos
	var flat_n := Vector3(outward_n.x, 0.0, outward_n.z).normalized()
	if flat_n.length_squared() > 0.01:
		holder.rotation.y = atan2(flat_n.x, flat_n.z)
	parent.add_child(holder)

	_box(holder, Vector3(2.15, 1.18, 0.04), Vector3(0.0, 0.0, 0.02), ember_mat, false)
	_box(holder, Vector3(2.45, 0.16, 0.24), Vector3(0.0, 0.64, 0.08), steel_mat, false)
	_box(holder, Vector3(2.45, 0.16, 0.24), Vector3(0.0, -0.64, 0.08), steel_mat, false)
	for sx: float in [-1.14, 1.14]:
		_box(holder, Vector3(0.18, 1.44, 0.24), Vector3(sx, 0.0, 0.08), steel_mat, false)
	for ix in range(-3, 4):
		_box(holder, Vector3(0.065, 1.16, 0.10), Vector3(float(ix) * 0.28, 0.0, 0.09), steel_mat, false)

	var hood_canopy := _box(holder, Vector3(2.80, 0.44, 0.86), Vector3(0.0, 1.22, 0.34), rust_mat, false)
	hood_canopy.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
	_box(holder, Vector3(2.84, 0.09, 0.92), Vector3(0.0, 1.02, 0.42), steel_mat, false)
	_box(holder, Vector3(2.15, 0.38, 0.56), Vector3(0.0, 1.62, 0.24), steel_mat, false)
	for sx: float in [-0.55, 0.55]:
		_cyl(holder, 0.20, 2.35, Vector3(sx, 2.88, 0.18), rust_mat, 24, Vector3.ZERO, false)
		_cyl(holder, 0.24, 0.07, Vector3(sx, 2.15, 0.18), steel_mat, 24, Vector3.ZERO, false)


static func _build_pipe_manifold(
	parent: Node3D,
	pos: Vector3,
	outward_n: Vector3,
	steel_mat: Material,
	rust_mat: Material,
	brass_mat: Material,
	hazard_mat: Material
) -> void:
	var holder := Node3D.new()
	holder.position = pos
	var flat_n := Vector3(outward_n.x, 0.0, outward_n.z).normalized()
	if flat_n.length_squared() > 0.01:
		holder.rotation.y = atan2(flat_n.x, flat_n.z)
	parent.add_child(holder)

	_cyl(holder, 0.14, 2.6, Vector3(0.0, 0.0, 0.14), rust_mat, 24, Vector3(0.0, 0.0, 90.0), false)
	for sx: float in [-0.95, 0.0, 0.95]:
		_cyl(holder, 0.07, 2.4, Vector3(sx, 0.78, 0.12), steel_mat, 24, Vector3.ZERO, false)
		_cyl(holder, 0.11, 0.06, Vector3(sx, 0.18, 0.12), brass_mat, 24, Vector3.ZERO, false)
	for sx: float in [-0.62, 0.62]:
		_cyl(holder, 0.025, 0.16, Vector3(sx, 0.0, 0.24), steel_mat, 24, Vector3(90.0, 0.0, 0.0), false)
		_cyl(holder, 0.14, 0.03, Vector3(sx, 0.0, 0.32), hazard_mat, 24, Vector3(90.0, 0.0, 0.0), false)
	_cyl(holder, 0.10, 0.05, Vector3(0.0, 0.32, 0.24), brass_mat, 24, Vector3(90.0, 0.0, 0.0), false)


static func _build_ember_particles(parent: Node3D, pos: Vector3, extents: Vector3, amount: int = 36) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = 2.6
	p.preprocess = 1.2
	p.randomness = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 28.0
	p.gravity = Vector3(0.0, 0.35, 0.0)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.95
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.25

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.54, 0.16, 0.0),
		Color(1.0, 0.62, 0.20, 0.85),
		Color(1.0, 0.36, 0.10, 0.55),
		Color(0.80, 0.22, 0.08, 0.0),
	])
	p.color_ramp = grad
	p.mesh = _make_particle_quad(Vector2(0.08, 0.08))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)


# ==============================================================================
# 4. AETHER TRAINING BAY (TUTORIAL — Single 40x40 Bay Preserved)
# ==============================================================================
static func _dress_tutorial(root: Node3D) -> void:
	var steel_mat := _TexGen.gunmetal(Color(0.18, 0.22, 0.26), 0.76, 0.48)
	var dark_mat := _TexGen.gunmetal(Color(0.12, 0.15, 0.18), 0.78, 0.44)
	var panel_mat := _TexGen.armor(Color(0.14, 0.19, 0.23), 0.78, 0.30)

	var teal_mat := StandardMaterial3D.new()
	teal_mat.albedo_color = Color(0.24, 0.78, 0.68)
	teal_mat.roughness = 0.74
	teal_mat.metallic = 0.18
	teal_mat.emission_enabled = true
	teal_mat.emission = Color(0.18, 0.72, 0.62)
	teal_mat.emission_energy_multiplier = 0.85

	var lane_teal_mat := _TexGen.armor(Color(0.18, 0.54, 0.48), 0.82, 0.16)

	var z_marks: Array[float] = [9.0, 4.0, -1.0, -6.0, -11.0]
	for i in z_marks.size():
		var zm: float = z_marks[i]
		for sx: float in [-1.0, 1.0]:
			_box(root, Vector3(0.55, 0.016, 0.28), Vector3(sx * 6.32, 0.008, zm), panel_mat, false)
			for p_idx in (i + 1):
				var px: float = sx * (6.14 + float(p_idx) * 0.08)
				_box(root, Vector3(0.05, 0.020, 0.16), Vector3(px, 0.010, zm), teal_mat, false)
		_build_range_placard(root, Vector3(-5.8, 4.55, zm), i + 1, panel_mat, steel_mat, teal_mat)
		_build_range_placard(root, Vector3(5.8, 4.55, zm), i + 1, panel_mat, steel_mat, teal_mat)

	for gz in [8.0, 0.0, -8.0]:
		_build_telemetry_gantry(root, Vector3(0.0, 5.18, float(gz)), steel_mat, dark_mat, teal_mat)

	_build_weapon_rack(root, Vector3(-18.52, 0.0, 3.5), Vector3(1.0, 0.0, 0.0), steel_mat, dark_mat, teal_mat)
	_build_weapon_rack(root, Vector3(-18.52, 0.0, -10.5), Vector3(1.0, 0.0, 0.0), steel_mat, dark_mat, teal_mat)
	_build_weapon_rack(root, Vector3(18.52, 0.0, 3.5), Vector3(-1.0, 0.0, 0.0), steel_mat, dark_mat, teal_mat)
	_build_weapon_rack(root, Vector3(18.52, 0.0, -10.5), Vector3(-1.0, 0.0, 0.0), steel_mat, dark_mat, teal_mat)

	for sx: float in [-1.0, 1.0]:
		_box(root, Vector3(0.12, 0.012, 28.0), Vector3(sx * 5.95, 0.006, 0.0), lane_teal_mat, false)
	for sz: float in [12.8, 15.2]:
		_box(root, Vector3(2.8, 0.014, 0.10), Vector3(0.0, 0.007, sz), teal_mat, false)
	for sx: float in [-1.4, 1.4]:
		_box(root, Vector3(0.10, 0.014, 2.5), Vector3(sx, 0.007, 14.0), teal_mat, false)
	for cz in [11.5, 6.5, 1.5, -3.5, -8.5]:
		for side: float in [-1.0, 1.0]:
			var chev := _box(root, Vector3(0.55, 0.012, 0.09), Vector3(side * 0.22, 0.006, float(cz)), lane_teal_mat, false)
			chev.rotation_degrees = Vector3(0.0, side * -38.0, 0.0)

	for offset in [-15.0, -7.5, 0.0, 7.5, 15.0]:
		for s: float in [-1.0, 1.0]:
			_box(root, Vector3(0.69, 0.09, 0.69), Vector3(offset, 2.45, s * 18.85), teal_mat, false)
			_box(root, Vector3(0.69, 0.09, 0.69), Vector3(s * 18.85, 2.45, offset), teal_mat, false)


static func _build_range_placard(
	parent: Node3D,
	pos: Vector3,
	pips: int,
	panel_mat: Material,
	steel_mat: Material,
	teal_mat: Material
) -> void:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	_cyl(p, 0.018, 0.95, Vector3(0.0, 0.62, 0.0), steel_mat, 24, Vector3.ZERO, false)
	_box(p, Vector3(1.10, 0.36, 0.07), Vector3.ZERO, panel_mat, false)
	_box(p, Vector3(1.14, 0.04, 0.09), Vector3(0.0, 0.19, 0.0), teal_mat, false)
	for idx in pips:
		var ox: float = (float(idx) - float(pips - 1) * 0.5) * 0.18
		_box(p, Vector3(0.11, 0.16, 0.09), Vector3(ox, -0.02, 0.0), teal_mat, false)


static func _build_telemetry_gantry(
	parent: Node3D,
	pos: Vector3,
	steel_mat: Material,
	dark_mat: Material,
	teal_mat: Material
) -> void:
	var g := Node3D.new()
	g.position = pos
	parent.add_child(g)
	_box(g, Vector3(13.2, 0.20, 0.24), Vector3.ZERO, steel_mat, false)
	_box(g, Vector3(13.2, 0.04, 0.28), Vector3(0.0, -0.11, 0.0), teal_mat, false)
	for sx: float in [-6.3, 6.3]:
		_cyl(g, 0.032, 0.95, Vector3(sx, 0.52, 0.0), dark_mat, 24, Vector3.ZERO, false)
	for sx: float in [-3.2, 3.2]:
		_box(g, Vector3(0.32, 0.22, 0.34), Vector3(sx, -0.18, 0.0), dark_mat, false)
		_cyl(g, 0.055, 0.18, Vector3(sx, -0.26, 0.0), steel_mat, 24, Vector3.ZERO, false)
		_sphere(g, 0.032, Vector3(sx, -0.18, 0.18), teal_mat, 32, false)
		_ArenaProps.light_cone(g, Vector3(sx, -0.32, 0.0), Color(0.35, 0.92, 0.80), 3.6, 0.18, 1.35, 0.042)


static func _build_weapon_rack(
	parent: Node3D,
	pos: Vector3,
	outward_n: Vector3,
	steel_mat: Material,
	dark_mat: Material,
	teal_mat: Material
) -> void:
	var holder := Node3D.new()
	holder.position = pos
	var flat_n := Vector3(outward_n.x, 0.0, outward_n.z).normalized()
	if flat_n.length_squared() > 0.01:
		holder.rotation.y = atan2(flat_n.x, flat_n.z)
	parent.add_child(holder)

	_box(holder, Vector3(2.2, 0.24, 0.42), Vector3(0.0, 0.12, 0.21), dark_mat, false)
	_box(holder, Vector3(2.15, 2.05, 0.08), Vector3(0.0, 1.15, 0.04), steel_mat, false)
	_box(holder, Vector3(2.20, 0.07, 0.34), Vector3(0.0, 2.20, 0.17), teal_mat, false)
	for sx: float in [-1.05, 1.05]:
		_box(holder, Vector3(0.09, 2.05, 0.34), Vector3(sx, 1.15, 0.17), dark_mat, false)
	for rx: float in [-0.72, -0.24, 0.24, 0.72]:
		_box(holder, Vector3(0.06, 0.56, 0.12), Vector3(rx, 0.82, 0.16), dark_mat, false)
		_cyl(holder, 0.020, 0.62, Vector3(rx, 1.34, 0.16), steel_mat, 24, Vector3.ZERO, false)
		_box(holder, Vector3(0.05, 0.14, 0.09), Vector3(rx, 0.96, 0.24), dark_mat, false)


# ==============================================================================
# 5. MERIDIAN SKYLINE ROOFTOP (Multi-Chamber Noir Metropolis Skyline & Roof Details)
# ==============================================================================
static func _dress_rooftop(root: Node3D, chambers: Array[Dictionary]) -> void:
	var tower_dark := _TexGen.concrete_wall(Color(0.11, 0.13, 0.18))
	var tower_slate := _TexGen.concrete_wall(Color(0.15, 0.18, 0.24))
	var tower_stone := _TexGen.gothic_stone(Color(0.18, 0.19, 0.24))
	var crown_steel := _TexGen.gunmetal(Color(0.16, 0.19, 0.25), 0.78, 0.46)
	var copper_spire := _TexGen.gunmetal(Color(0.22, 0.34, 0.32), 0.78, 0.44)
	var duct_mat := _TexGen.gunmetal(Color(0.26, 0.29, 0.34), 0.78, 0.46)
	var drain_mat := _TexGen.gunmetal(Color(0.14, 0.16, 0.19), 0.82, 0.42)

	var win_amber := StandardMaterial3D.new()
	win_amber.albedo_color = Color(1.0, 0.80, 0.44)
	win_amber.roughness = 0.74
	win_amber.emission_enabled = true
	win_amber.emission = Color(1.0, 0.72, 0.32)
	win_amber.emission_energy_multiplier = 1.45

	var win_cyan := StandardMaterial3D.new()
	win_cyan.albedo_color = Color(0.62, 0.88, 1.0)
	win_cyan.roughness = 0.74
	win_cyan.emission_enabled = true
	win_cyan.emission = Color(0.42, 0.78, 0.98)
	win_cyan.emission_energy_multiplier = 1.25

	var win_ivory := StandardMaterial3D.new()
	win_ivory.albedo_color = Color(0.96, 0.92, 0.80)
	win_ivory.roughness = 0.74
	win_ivory.emission_enabled = true
	win_ivory.emission = Color(0.92, 0.86, 0.72)
	win_ivory.emission_energy_multiplier = 1.15

	var beacon_red := StandardMaterial3D.new()
	beacon_red.albedo_color = Color(1.0, 0.18, 0.14)
	beacon_red.roughness = 0.72
	beacon_red.emission_enabled = true
	beacon_red.emission = Color(1.0, 0.15, 0.10)
	beacon_red.emission_energy_multiplier = 2.8

	# Compute padded rooftop playable exclusion box so NO background skyscraper can ever clip Ch0-Ch3
	var excl_min_x := -24.0
	var excl_max_x := 44.0
	var excl_min_z := -90.0
	var excl_max_z := 28.0
	for ch in chambers:
		excl_min_x = minf(excl_min_x, float(ch["min_x"]) - 9.0)
		excl_max_x = maxf(excl_max_x, float(ch["max_x"]) + 9.0)
		excl_min_z = minf(excl_min_z, float(ch["min_z"]) - 9.0)
		excl_max_z = maxf(excl_max_z, float(ch["max_z"]) + 9.0)

	# 1) 360-degree Noir / Art-Deco / Gothic Metropolis Skyline encircling all 4 rooftop chambers
	var skyline_specs: Array[Dictionary] = [
		# North panoramic skyline (framing Ch3 Helipad Extraction Crown & deep skyline horizon)
		{"x": -34.0, "z": -108.0, "w": 14.0, "d": 14.0, "top": 28.0, "style": "deco", "win": 0, "mat": 0},
		{"x": -10.0, "z": -114.0, "w": 15.0, "d": 14.0, "top": 36.0, "style": "spire", "win": 1, "mat": 2},
		{"x": 14.0, "z": -108.0, "w": 16.0, "d": 14.0, "top": 32.0, "style": "deco", "win": 0, "mat": 1},
		{"x": 36.0, "z": -112.0, "w": 14.0, "d": 14.0, "top": 25.0, "style": "flat", "win": 2, "mat": 0},
		{"x": 58.0, "z": -104.0, "w": 14.0, "d": 14.0, "top": 30.0, "style": "spire", "win": 0, "mat": 2},
		{"x": -44.0, "z": -138.0, "w": 18.0, "d": 16.0, "top": 46.0, "style": "deco", "win": 1, "mat": 0},
		{"x": -4.0, "z": -144.0, "w": 20.0, "d": 18.0, "top": 56.0, "style": "spire", "win": 0, "mat": 1},
		{"x": 28.0, "z": -140.0, "w": 19.0, "d": 17.0, "top": 48.0, "style": "deco", "win": 2, "mat": 0},
		# West skyline (outside x <= -33)
		{"x": -42.0, "z": 12.0, "w": 13.0, "d": 14.0, "top": 26.0, "style": "deco", "win": 2, "mat": 0},
		{"x": -44.0, "z": -14.0, "w": 14.0, "d": 14.0, "top": 22.0, "style": "flat", "win": 0, "mat": 1},
		{"x": -42.0, "z": -42.0, "w": 14.0, "d": 15.0, "top": 30.0, "style": "spire", "win": 1, "mat": 2},
		{"x": -40.0, "z": -70.0, "w": 13.0, "d": 14.0, "top": 24.0, "style": "deco", "win": 0, "mat": 1},
		{"x": -70.0, "z": -6.0, "w": 18.0, "d": 17.0, "top": 48.0, "style": "deco", "win": 0, "mat": 0},
		{"x": -72.0, "z": -52.0, "w": 18.0, "d": 17.0, "top": 44.0, "style": "spire", "win": 1, "mat": 2},
		{"x": -66.0, "z": -86.0, "w": 17.0, "d": 16.0, "top": 38.0, "style": "deco", "win": 2, "mat": 0},
		# East skyline (outside x >= 51)
		{"x": 58.0, "z": 12.0, "w": 13.0, "d": 14.0, "top": 21.0, "style": "flat", "win": 2, "mat": 1},
		{"x": 62.0, "z": -16.0, "w": 14.0, "d": 15.0, "top": 31.0, "style": "deco", "win": 1, "mat": 0},
		{"x": 60.0, "z": -44.0, "w": 14.0, "d": 14.0, "top": 25.0, "style": "flat", "win": 0, "mat": 1},
		{"x": 62.0, "z": -72.0, "w": 14.0, "d": 15.0, "top": 34.0, "style": "spire", "win": 0, "mat": 2},
		{"x": 86.0, "z": -28.0, "w": 18.0, "d": 18.0, "top": 46.0, "style": "spire", "win": 0, "mat": 2},
		{"x": 86.0, "z": -64.0, "w": 18.0, "d": 18.0, "top": 42.0, "style": "deco", "win": 1, "mat": 0},
		{"x": 84.0, "z": 18.0, "w": 16.0, "d": 16.0, "top": 36.0, "style": "deco", "win": 1, "mat": 0},
		# South skyline (behind Ch0 spawn, outside z >= 40)
		{"x": -28.0, "z": 48.0, "w": 14.0, "d": 13.0, "top": 22.0, "style": "flat", "win": 0, "mat": 1},
		{"x": -4.0, "z": 52.0, "w": 15.0, "d": 14.0, "top": 32.0, "style": "deco", "win": 1, "mat": 0},
		{"x": 22.0, "z": 48.0, "w": 14.0, "d": 13.0, "top": 25.0, "style": "spire", "win": 2, "mat": 2},
		{"x": 46.0, "z": 46.0, "w": 13.0, "d": 13.0, "top": 20.0, "style": "flat", "win": 0, "mat": 1},
		{"x": 8.0, "z": 78.0, "w": 19.0, "d": 17.0, "top": 46.0, "style": "spire", "win": 0, "mat": 0},
	]
	var tower_mats: Array[Material] = [tower_dark, tower_slate, tower_stone]
	var win_mats: Array[Material] = [win_amber, win_cyan, win_ivory]

	for i in skyline_specs.size():
		var ts: Dictionary = skyline_specs[i]
		var tx: float = float(ts["x"])
		var tz: float = float(ts["z"])
		var tw: float = float(ts["w"])
		var td: float = float(ts["d"])
		# Safety guard: skip any tower overlapping the padded playable footprint
		var overlaps_x := (tx + tw * 0.5 > excl_min_x) and (tx - tw * 0.5 < excl_max_x)
		var overlaps_z := (tz + td * 0.5 > excl_min_z) and (tz - td * 0.5 < excl_max_z)
		if overlaps_x and overlaps_z:
			continue

		var top_y: float = float(ts["top"])
		var base_y := -44.0
		var total_h := top_y - base_y
		var tmat: Material = tower_mats[int(ts["mat"]) % tower_mats.size()]
		var wmat: Material = win_mats[int(ts["win"]) % win_mats.size()]
		var style: String = str(ts["style"])

		_box(root, Vector3(tw, total_h, td), Vector3(tx, base_y + total_h * 0.5, tz), tmat, false)
		_box(root, Vector3(tw + 0.55, 0.60, td + 0.55), Vector3(tx, top_y, tz), crown_steel, false)
		for sx_p: float in [-1.0, 1.0]:
			_box(root, Vector3(0.65, total_h, td + 0.32), Vector3(tx + sx_p * (tw * 0.47), base_y + total_h * 0.5, tz), crown_steel, false)

		var cols_x := clampi(int(tw / 2.6), 3, 6)
		var cell_w := (tw - 2.2) / float(cols_x) * 0.58
		var wy := top_y - 2.8
		var floor_idx := 0
		while wy > -20.0:
			var floor_seed := i * 31 + floor_idx * 17
			for cx_i in cols_x:
				var h_val := (floor_seed + cx_i * 13 + (cx_i * cx_i) * 7) % 11
				if h_val < 5:
					var wx := tx + ((float(cx_i) + 0.5) / float(cols_x) - 0.5) * (tw - 2.4)
					var cell_mat: Material = wmat if (h_val < 3) else win_mats[(int(ts["win"]) + 1) % win_mats.size()]
					_box(root, Vector3(cell_w, 0.95, td + 0.14), Vector3(wx, wy, tz), cell_mat, false)
			var side_seed := floor_seed + 5
			if side_seed % 3 != 1:
				var wz := tz + (float((side_seed % 3) - 1) * td * 0.24)
				_box(root, Vector3(tw + 0.14, 0.95, td * 0.28), Vector3(tx, wy, wz), wmat, false)
			wy -= 3.2
			floor_idx += 1

		if style == "deco":
			_box(root, Vector3(tw * 0.66, 4.8, td * 0.66), Vector3(tx, top_y + 2.4, tz), tmat, false)
			_box(root, Vector3(tw * 0.68, 0.28, td * 0.68), Vector3(tx, top_y + 4.7, tz), wmat, false)
			_box(root, Vector3(tw * 0.36, 3.8, td * 0.36), Vector3(tx, top_y + 6.4, tz), crown_steel, false)
			_cyl(root, 0.18, 6.5, Vector3(tx, top_y + 11.4, tz), crown_steel, 24, Vector3.ZERO, false)
			_sphere(root, 0.36, Vector3(tx, top_y + 14.8, tz), beacon_red, 32, false)
		elif style == "spire":
			var spire_cone := CylinderMesh.new()
			spire_cone.top_radius = 0.25
			spire_cone.bottom_radius = minf(tw, td) * 0.42
			spire_cone.height = 11.5
			spire_cone.radial_segments = 24
			spire_cone.material = copper_spire
			var sc_mi := MeshInstance3D.new()
			sc_mi.mesh = spire_cone
			sc_mi.position = Vector3(tx, top_y + 5.75, tz)
			sc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(sc_mi)
			_cyl(root, 0.14, 5.5, Vector3(tx, top_y + 14.0, tz), crown_steel, 24, Vector3.ZERO, false)
			_sphere(root, 0.38, Vector3(tx, top_y + 16.9, tz), beacon_red, 32, false)
		else:
			_box(root, Vector3(tw * 0.40, 2.2, td * 0.40), Vector3(tx, top_y + 1.1, tz), crown_steel, false)
			if i % 2 == 0:
				_sphere(root, 0.32, Vector3(tx + tw * 0.35, top_y + 1.0, tz + td * 0.35), beacon_red, 32, false)

	# Pale storm-lit full moon hanging high behind the northern skyline
	var moon_mat := StandardMaterial3D.new()
	moon_mat.albedo_color = Color(0.92, 0.96, 1.0)
	moon_mat.roughness = 0.85
	moon_mat.emission_enabled = true
	moon_mat.emission = Color(0.84, 0.90, 1.0)
	moon_mat.emission_energy_multiplier = 1.65
	_sphere(root, 6.2, Vector3(46.0, 62.0, -168.0), moon_mat, 32, false)

	# 2) Distant upward metropolis searchlight shafts cutting into the storm clouds
	for beam in [
		[Vector3(-34.0, 28.5, -108.0), Vector3(18.0, 0.0, -14.0), Color(0.56, 0.78, 1.0)],
		[Vector3(36.0, 25.5, -112.0), Vector3(16.0, 0.0, 16.0), Color(0.96, 0.74, 0.42)],
		[Vector3(-42.0, 30.5, -42.0), Vector3(-10.0, 0.0, -18.0), Color(0.56, 0.78, 1.0)],
		[Vector3(62.0, 31.5, -16.0), Vector3(-12.0, 0.0, 18.0), Color(0.96, 0.74, 0.42)],
	]:
		var bp: Vector3 = beam[0]
		var brot: Vector3 = beam[1]
		var bcol: Color = beam[2]
		var cone := _ArenaProps.light_cone(root, bp, bcol, 28.0, 0.95, 5.8, 0.055)
		cone.rotation_degrees = Vector3(180.0 + brot.x, brot.y, brot.z)
		cone.position = bp + (cone.transform.basis * Vector3(0.0, -14.0, 0.0))

	# 3) Per-chamber rooftop details: perimeter cable trays (split around doorways), storm drains & rain puddles
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.11, 0.14, 0.20)
	puddle_mat.roughness = 0.72
	puddle_mat.metallic = 0.40
	puddle_mat.metallic_specular = 0.84

	var all_doors := _collect_unique_doors(chambers)
	for ci in chambers.size():
		var ch: Dictionary = chambers[ci]
		var min_x: float = float(ch["min_x"])
		var max_x: float = float(ch["max_x"])
		var min_z: float = float(ch["min_z"])
		var max_z: float = float(ch["max_z"])

		# Exterior parapet cable trays (strictly hugging exterior parapets, avoiding all doors)
		var edges := [
			[true, min_x, max_x, min_z, Vector3(0.0, 0.0, 1.0)],
			[true, min_x, max_x, max_z, Vector3(0.0, 0.0, -1.0)],
			[false, min_z, max_z, min_x, Vector3(1.0, 0.0, 0.0)],
			[false, min_z, max_z, max_x, Vector3(-1.0, 0.0, 0.0)],
		]
		for ed in edges:
			var is_ns: bool = bool(ed[0])
			var sa: float = float(ed[1])
			var sb: float = float(ed[2])
			var fc: float = float(ed[3])
			var in_n: Vector3 = ed[4]
			var seg_n := maxi(int(floor((sb - sa) / 5.0)), 3)
			var seg_l := (sb - sa) / float(seg_n)
			for si in seg_n:
				var sc: float = sa + (float(si) + 0.5) * seg_l
				var pt := Vector3(sc, 0.16, fc) if is_ns else Vector3(fc, 0.16, sc)
				if not _is_exterior_wall_point(pt, in_n, chambers, ci):
					continue
				if _near_any_door(pt, all_doors, 1.2, 1.8):
					continue
				var sz := Vector3(seg_l - 0.12, 0.14, 0.22) if is_ns else Vector3(0.22, 0.14, seg_l - 0.12)
				_box(root, sz, pt + in_n * 0.14, duct_mat, false)

		# Corner storm-drain grates (non-blocking flush floor plates)
		for dp in [
			Vector3(min_x + 2.2, 0.01, min_z + 2.2),
			Vector3(max_x - 2.2, 0.01, max_z - 2.2),
		]:
			if not _near_any_door(dp, all_doors, 1.6, 2.0):
				_box(root, Vector3(0.65, 0.02, 0.65), dp, drain_mat, false)

		# Rain-slick reflective puddles across each rooftop deck (skip Ch3 central helipad apron)
		for pi in 2:
			var px: float = lerpf(min_x + 3.0, max_x - 3.0, 0.20 if pi == 0 else 0.80)
			var pz: float = lerpf(min_z + 3.0, max_z - 3.0, 0.78 if pi == 0 else 0.22)
			var pd := Vector3(px, 0.008, pz)
			if not _near_spawn_zone(pd, "rooftop") and not _near_any_door(pd, all_doors, 1.6, 2.0):
				_cyl(root, 1.35 if pi == 0 else 1.15, 0.008, pd, puddle_mat, 28, Vector3.ZERO, false)

	# 4) High-altitude drifting cloud wisps rising past the skyscraper parapets along the north & flank edges
	for wisp_cfg in [
		[Vector3(19.8, 0.8, -81.5), Vector3(15.0, 1.2, 1.5)],
		[Vector3(-15.8, 0.8, -18.0), Vector3(1.5, 1.2, 18.0)],
		[Vector3(34.5, 0.8, -36.0), Vector3(1.5, 1.2, 22.0)],
	]:
		var mist := CPUParticles3D.new()
		mist.position = wisp_cfg[0] as Vector3
		mist.amount = 26
		mist.lifetime = 6.5
		mist.preprocess = 3.0
		mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		mist.emission_box_extents = wisp_cfg[1] as Vector3
		mist.direction = Vector3(0.45, 0.35, 0.20)
		mist.spread = 35.0
		mist.gravity = Vector3(0.18, 0.08, 0.05)
		mist.initial_velocity_min = 0.45
		mist.initial_velocity_max = 1.15
		mist.scale_amount_min = 2.6
		mist.scale_amount_max = 4.8
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
		grad.colors = PackedColorArray([
			Color(0.54, 0.66, 0.86, 0.0),
			Color(0.54, 0.66, 0.86, 0.09),
			Color(0.68, 0.76, 0.90, 0.07),
			Color(0.68, 0.76, 0.90, 0.0),
		])
		mist.color_ramp = grad
		mist.mesh = _make_particle_quad(Vector2(1.0, 1.0))
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mist)


# ==============================================================================
# Shared Mesh & Particle Helpers
# ==============================================================================
static func _make_particle_quad(quad_size: Vector2) -> QuadMesh:
	if _soft_tex == null:
		var sz := 32
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		var half := float(sz - 1) * 0.5
		for y in sz:
			for x in sz:
				var dx := (float(x) - half) / half
				var dy := (float(y) - half) / half
				var d := sqrt(dx * dx + dy * dy)
				var a := clampf(1.0 - d, 0.0, 1.0)
				a = a * a
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		_soft_tex = ImageTexture.create_from_image(img)
	var quad := QuadMesh.new()
	quad.size = quad_size
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.85
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_tex
	quad.material = mat
	return quad


static func _box(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _cyl(
	parent: Node3D,
	radius: float,
	height: float,
	pos: Vector3,
	mat: Material,
	segs: int = 24,
	rot_deg: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = maxi(segs, 24)
	mesh.rings = 1
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _sphere(
	parent: Node3D,
	radius: float,
	pos: Vector3,
	mat: Material,
	segs: int = 32,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = maxi(segs, 32)
	mesh.rings = 16
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
