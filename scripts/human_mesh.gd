class_name HumanMesh
extends RefCounted

## Procedural sculpted human anatomy & garment meshes using smooth-lofted SurfaceTool ArrayMeshes.
## Convention: -Z is character forward (face/chest), +Z is back, +Y is up, +X is right.
## UV layout for closed profiles: u=0.0/1.0 (+Z back), u=0.25 (-X left), u=0.5 (-Z front), u=0.75 (+X right),
## v=0.0 (top) -> v=1.0 (bottom).

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


## Sculpted human head + neck matching TexGen.human_face UVs:
## v~0.30 brow, v~0.38 eyes, v~0.52 nose, v~0.68 lips, v~0.82 jaw/chin, v~1.0 neck base.
static func head_and_neck(segs: int = 32) -> ArrayMesh:
	var key := "head_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	# Stations: [v, y, rx, rz, z_off]
	var stations: Array = [
		[0.000,  0.138, 0.002, 0.002,  0.004], # Crown pole
		[0.080,  0.126, 0.048, 0.056,  0.004], # Upper parietal
		[0.180,  0.098, 0.076, 0.090,  0.004], # Cranium dome
		[0.240,  0.074, 0.081, 0.096,  0.003], # Upper forehead
		[0.295,  0.052, 0.082, 0.097,  0.001], # Brow ridge (matches human_face v=0.295)
		[0.382,  0.025, 0.080, 0.095,  0.001], # Eye sockets (matches human_face v=0.382)
		[0.480,  0.000, 0.081, 0.094,  0.000], # Cheekbones / mid nose bridge
		[0.555, -0.020, 0.077, 0.091, -0.001], # Nose tip / nostrils (matches human_face v=0.558)
		[0.625, -0.038, 0.071, 0.086, -0.001], # Philtrum / under-nose
		[0.682, -0.053, 0.067, 0.083, -0.001], # Lips / mandible corner (matches human_face v=0.682)
		[0.755, -0.071, 0.060, 0.077,  0.000], # Jawline taper
		[0.805, -0.086, 0.052, 0.068,  0.004], # Chin prominence
		[0.875, -0.104, 0.049, 0.054,  0.014], # Under-chin / upper throat
		[0.940, -0.136, 0.053, 0.055,  0.016], # Mid neck (SCM + throat)
		[1.000, -0.180, 0.070, 0.066,  0.016], # Neck base seated in collar
	]

	var rings: Array = []
	for st_row in stations:
		var v: float = st_row[0]
		var y: float = st_row[1]
		var rx: float = st_row[2]
		var rz: float = st_row[3]
		var zc: float = st_row[4]
		var ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			var front := clampf(-cz, 0.0, 1.0) # 1 at -Z front
			var back := clampf(cz, 0.0, 1.0)   # 1 at +Z back
			var side := absf(sx)

			var px := sx * rx
			var pz := cz * rz + zc

			# Cranium narrowing slightly toward temples in front, fuller at back occiput
			if v < 0.36:
				var temple_pinch := exp(-pow((absf(u - 0.5) - 0.16) / 0.08, 2.0)) * 0.004
				px -= signf(sx) * temple_pinch * (1.0 - v / 0.36)
				pz += back * 0.008 * sin(clampf(v / 0.36, 0.0, 1.0) * PI)

			# Brow ridge overhang (v ~ 0.295)
			var brow_env := exp(-pow((v - 0.295) / 0.045, 2.0)) * exp(-pow((u - 0.5) / 0.12, 2.0))
			pz -= brow_env * 0.008

			# Eye socket orbital hollows aligned with TexGen.human_face (|u - 0.5| = 0.066, v = 0.382)
			var eye_v := exp(-pow((v - 0.382) / 0.044, 2.0))
			var eye_l := exp(-pow((u - 0.434) / 0.036, 2.0))
			var eye_r := exp(-pow((u - 0.566) / 0.036, 2.0))
			pz += eye_v * (eye_l + eye_r) * 0.011

			# Sculpted protruding nose bridge -> nose tip (v ~ 0.33..0.565 at u=0.5)
			var nose_u := exp(-pow((u - 0.50) / 0.034, 2.0))
			var nose_bridge := smoothstep(0.28, 0.53, v) * (1.0 - smoothstep(0.545, 0.605, v))
			var nostril_widen := exp(-pow((v - 0.555) / 0.028, 2.0)) * exp(-pow((u - 0.50) / 0.054, 2.0))
			pz -= nose_u * nose_bridge * 0.025
			pz -= nostril_widen * 0.008

			# Cheekbones (zygomatic highlight around v~0.48, |u-0.5|=0.098)
			var cheek_v := exp(-pow((v - 0.48) / 0.06, 2.0))
			var cheek_u := exp(-pow((absf(u - 0.50) - 0.105) / 0.055, 2.0))
			px += signf(sx) * cheek_v * cheek_u * 0.005
			pz -= cheek_v * cheek_u * 0.006

			# Upper & lower lips ridge + mouth cleft (v ~ 0.682)
			var lip_u := exp(-pow((u - 0.50) / 0.050, 2.0))
			var upper_lip := exp(-pow((v - 0.664) / 0.018, 2.0))
			var lip_cleft := exp(-pow((v - 0.682) / 0.009, 2.0))
			var lower_lip := exp(-pow((v - 0.700) / 0.018, 2.0))
			pz -= lip_u * (upper_lip * 0.008 + lower_lip * 0.007 - lip_cleft * 0.004)

			# Sculpted jawline angles + forward chin
			var jaw_v := exp(-pow((v - 0.74) / 0.08, 2.0))
			var mandible_corner := exp(-pow((absf(u - 0.50) - 0.22) / 0.06, 2.0))
			px += signf(sx) * jaw_v * mandible_corner * 0.007
			var chin_v := exp(-pow((v - 0.805) / 0.045, 2.0))
			var chin_u := exp(-pow((u - 0.50) / 0.062, 2.0))
			pz -= chin_v * chin_u * 0.011

			# Subtle neck sternocleidomastoid & throat contour (v > 0.87)
			if v > 0.87:
				var neck_t := clampf((v - 0.87) / 0.13, 0.0, 1.0)
				pz -= front * exp(-pow((u - 0.50) / 0.04, 2.0)) * 0.004 * sin(neck_t * PI)
				px += side * 0.003 * neck_t

			ring.append(Vector3(px, y, pz))
		rings.append({"v": v, "pts": ring})

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, false, false, false)

	# Sculpted ears integrated into the same single-surface mesh
	for ear_side in [-1.0, 1.0]:
		_append_ear(st, ear_side)

	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## Appends a low-profile sculpted human ear auricle mapped to clean side-head skin UVs.
static func _append_ear(st: SurfaceTool, side_sign: float) -> void:
	var segs := 12
	var ear_rings: Array = []
	var profile := [
		[0.0,  0.028, 0.004, 0.010,  0.002],
		[0.25, 0.016, 0.011, 0.016,  0.003],
		[0.55, 0.000, 0.013, 0.015,  0.004],
		[0.80,-0.018, 0.010, 0.012,  0.002],
		[1.00,-0.030, 0.005, 0.008,  0.000],
	]
	for row in profile:
		var v: float = 0.45 + float(row[0]) * 0.05
		var y: float = row[1] + 0.006
		var rx: float = row[2]
		var rz: float = row[3]
		var z_shift: float = row[4]
		var ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var lx := -sin(theta) * rx
			var lz := cos(theta) * rz + z_shift
			var flair := clampf(side_sign * lx / maxf(rx, 0.001), 0.0, 1.0)
			var px := side_sign * 0.077 + lx * 0.72
			var pz := 0.016 + lz + flair * 0.007
			ring.append(Vector3(px, y, pz))
		ear_rings.append({"v": v, "pts": ring})
	# Remap ear UVs into neutral side-cheek skin area (u~0.20..0.24, v~0.45..0.50)
	_append_closed_loft_uv_box(st, ear_rings, 0.20, 0.24)


static func _append_closed_loft_uv_box(st: SurfaceTool, rings: Array, u_min: float, u_max: float) -> void:
	var r_count := rings.size()
	var segs: int = rings[0].pts.size() - 1
	for r in range(r_count - 1):
		var r0: Dictionary = rings[r]
		var r1: Dictionary = rings[r + 1]
		var v0: float = r0.v
		var v1: float = r1.v
		var p0s: Array = r0.pts
		var p1s: Array = r1.pts
		for s in range(segs):
			var u0 := lerpf(u_min, u_max, float(s) / float(segs))
			var u1 := lerpf(u_min, u_max, float(s + 1) / float(segs))
			_add_tri(st, p0s[s], Vector2(u0, v0), p1s[s], Vector2(u0, v1), p0s[s + 1], Vector2(u1, v0))
			_add_tri(st, p0s[s + 1], Vector2(u1, v0), p1s[s], Vector2(u0, v1), p1s[s + 1], Vector2(u1, v1))
	var top_pts: Array = rings[0].pts
	var ct := _ring_center(top_pts, segs)
	var vt: float = rings[0].v
	for s in range(segs):
		var u0 := lerpf(u_min, u_max, float(s) / float(segs))
		var u1 := lerpf(u_min, u_max, float(s + 1) / float(segs))
		_add_tri(st, ct, Vector2((u_min + u_max) * 0.5, vt), top_pts[s], Vector2(u0, vt), top_pts[s + 1], Vector2(u1, vt))
	var bot_pts: Array = rings[r_count - 1].pts
	var cb := _ring_center(bot_pts, segs)
	var vb: float = rings[r_count - 1].v
	for s in range(segs):
		var u0 := lerpf(u_min, u_max, float(s) / float(segs))
		var u1 := lerpf(u_min, u_max, float(s + 1) / float(segs))
		_add_tri(st, cb, Vector2((u_min + u_max) * 0.5, vb), bot_pts[s + 1], Vector2(u1, vb), bot_pts[s], Vector2(u0, vb))


## Layered sculpted swept-back noir hair sitting flush around cranium, temples, & nape.
static func swept_hair(segs: int = 28) -> ArrayMesh:
	var key := "hair_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	# Hugs head_and_neck (+6..10mm thickness) so side silhouette is naturally cranial, never boxy.
	var stations: Array = [
		[0.00,  0.147, 0.005, 0.006,  0.005], # Crown apex (9mm above skull 0.138)
		[0.14,  0.134, 0.052, 0.062,  0.006], # Upper parietal wave
		[0.30,  0.106, 0.081, 0.095,  0.006], # Cranium dome
		[0.48,  0.072, 0.086, 0.102,  0.005], # Upper forehead hairline
		[0.66,  0.034, 0.085, 0.101,  0.008], # Temples above ears & occiput
		[0.84, -0.014, 0.076, 0.092,  0.014], # Sideburns & upper nape
		[1.00, -0.066, 0.058, 0.070,  0.016], # Lower nape taper flush to neck/occiput
	]

	var rings: Array = []
	for st_row in stations:
		var v: float = st_row[0]
		var y: float = st_row[1]
		var rx: float = st_row[2]
		var rz: float = st_row[3]
		var zc: float = st_row[4]
		var ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			var front_amt := clampf(-cz, 0.0, 1.0)
			var back_amt := clampf(cz, 0.0, 1.0)

			# Curve front hairline up onto upper forehead (~y=0.070) leaving brows, eyes, nose, cheeks open
			var front_mask := pow(front_amt, 1.35)
			var py := y + front_mask * lerpf(0.004, 0.122, v)
			var pz := cz * rz + zc + front_mask * lerpf(0.002, 0.038, v)
			var px := sx * rx

			# Taper sideburns in front of ears (|u - 0.5| ~ 0.175) and lift slightly above ears (|u - 0.5| ~ 0.25)
			var ear_lift := exp(-pow((absf(u - 0.50) - 0.25) / 0.055, 2.0))
			if v > 0.52:
				py += ear_lift * (v - 0.52) * 0.048
				var sb := exp(-pow((absf(u - 0.50) - 0.165) / 0.040, 2.0))
				py -= sb * (v - 0.52) * 0.036

			# Subtle longitudinal swept-back hair locks (especially visible from rear/side camera)
			var strand_wave := sin((u - 0.5) * 24.0) * 0.0022 + cos((u - 0.5) * 42.0) * 0.0012
			var ridge_scale := sin(clampf(v, 0.06, 0.94) * PI)
			px += sx * strand_wave * ridge_scale
			pz += cz * strand_wave * ridge_scale

			# Gentle feathered front wave (no boxy top shelf)
			var front_wave := exp(-pow((v - 0.34) / 0.16, 2.0)) * exp(-pow((u - 0.50) / 0.15, 2.0))
			py += front_wave * 0.005
			pz -= front_wave * 0.003
			pz += back_amt * sin(clampf(v, 0.0, 1.0) * PI) * 0.005

			ring.append(Vector3(px, py, pz))
		rings.append({"v": v, "pts": ring})

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, true, true, false)
	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## Tight close-cropped crew/buzz haircut sitting flush on cranium and temples.
static func short_hair(segs: int = 28) -> ArrayMesh:
	var key := "short_hair_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var stations: Array = [
		[0.00,  0.143, 0.004, 0.005,  0.004],
		[0.16,  0.130, 0.050, 0.059,  0.004],
		[0.36,  0.101, 0.079, 0.093,  0.004],
		[0.58,  0.068, 0.084, 0.099,  0.004],
		[0.80,  0.030, 0.082, 0.097,  0.006],
		[1.00, -0.025, 0.072, 0.084,  0.012],
	]

	var rings: Array = []
	for st_row in stations:
		var v: float = st_row[0]
		var y: float = st_row[1]
		var rx: float = st_row[2]
		var rz: float = st_row[3]
		var zc: float = st_row[4]
		var ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			var front_amt := clampf(-cz, 0.0, 1.0)
			var front_mask := pow(front_amt, 1.35)
			var py := y + front_mask * lerpf(0.002, 0.092, v)
			var pz := cz * rz + zc + front_mask * lerpf(0.002, 0.032, v)
			var px := sx * rx
			var ear_lift := exp(-pow((absf(u - 0.50) - 0.25) / 0.055, 2.0))
			if v > 0.55:
				py += ear_lift * (v - 0.55) * 0.038
			ring.append(Vector3(px, py, pz))
		rings.append({"v": v, "pts": ring})

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, true, true, false)
	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## Longer swept-back layered hair flowing past the nape toward the collar.
static func long_hair(segs: int = 28) -> ArrayMesh:
	var key := "long_hair_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var stations: Array = [
		[0.00,  0.148, 0.005, 0.006,  0.005],
		[0.12,  0.135, 0.054, 0.064,  0.006],
		[0.26,  0.106, 0.083, 0.097,  0.006],
		[0.42,  0.072, 0.088, 0.104,  0.007],
		[0.58,  0.025, 0.088, 0.106,  0.012],
		[0.74, -0.045, 0.084, 0.102,  0.022],
		[0.88, -0.115, 0.078, 0.094,  0.030],
		[1.00, -0.165, 0.062, 0.072,  0.034],
	]

	var rings: Array = []
	for st_row in stations:
		var v: float = st_row[0]
		var y: float = st_row[1]
		var rx: float = st_row[2]
		var rz: float = st_row[3]
		var zc: float = st_row[4]
		var ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			var front_amt := clampf(-cz, 0.0, 1.0)
			var back_amt := clampf(cz, 0.0, 1.0)
			var front_mask := pow(front_amt, 1.25)

			# Sweep front open so face stays clear while side/back hair drapes down past ears to collar
			var py := y + front_mask * lerpf(0.006, 0.228, v)
			var pz := cz * rz + zc + front_mask * lerpf(0.004, 0.068, v)
			var px := sx * rx
			var wave := sin((u - 0.5) * 20.0 + v * 3.0) * 0.003 * sin(v * PI)
			px += sx * wave
			pz += (cz * wave) + back_amt * sin(v * PI) * 0.008
			ring.append(Vector3(px, py, pz))
		rings.append({"v": v, "pts": ring})

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, true, true, false)
	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## Contoured wraparound Noir sunglasses hugging eye sockets and nose bridge without clipping.
static func noir_shades(segs: int = 24) -> ArrayMesh:
	var key := "shades_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var mesh := _loft_thick_arc(
		0.34, 0.66, segs,
		[
			[0.0, 0.037, 0.088, 0.112, -0.004],
			[0.5, 0.021, 0.090, 0.116, -0.005],
			[1.0, 0.007, 0.085, 0.110, -0.003],
		],
		0.008, false
	)
	_cache[key] = mesh
	return mesh


## Contoured lower-face tactical mask hugging nose bridge, cheeks, jaw, and chin.
static func half_mask(segs: int = 24) -> ArrayMesh:
	var key := "half_mask_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var stations: Array = [
		[0.00,  0.004, 0.084, 0.100, -0.004],
		[0.28, -0.020, 0.082, 0.100, -0.005],
		[0.58, -0.052, 0.074, 0.092, -0.004],
		[0.84, -0.084, 0.062, 0.080,  0.000],
		[1.00, -0.102, 0.054, 0.068,  0.006],
	]
	var outer_rings: Array = []
	var inner_rings: Array = []
	var u_start := 0.25
	var u_end := 0.75
	var thickness := 0.009
	for row in stations:
		var v: float = row[0]
		var y: float = row[1]
		var rx: float = row[2]
		var rz: float = row[3]
		var zc: float = row[4]
		var o_ring: Array = []
		var i_ring: Array = []
		for s in range(segs + 1):
			var frac := float(s) / float(segs)
			var u := lerpf(u_start, u_end, frac)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			# Extra forward projection over nose bridge/tip & chin so skin never pokes through
			var center_u := exp(-pow((u - 0.50) / 0.085, 2.0))
			var nose_prow := center_u * (1.0 - smoothstep(0.45, 0.90, v)) * 0.024
			var chin_prow := center_u * smoothstep(0.60, 0.95, v) * 0.014
			var px := sx * rx
			var pz := cz * rz + zc - nose_prow - chin_prow
			o_ring.append(Vector3(px, y, pz))
			i_ring.append(Vector3(sx * maxf(rx - thickness, 0.002), y, cz * maxf(rz - thickness, 0.002) + zc - (nose_prow + chin_prow) * 0.7))
		outer_rings.append({"v": v, "pts": o_ring})
		inner_rings.append({"v": v, "pts": i_ring})

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_open_loft(st, outer_rings, false)
	_append_open_loft(st, inner_rings, true)
	_append_rim_bridge(st, inner_rings[0].pts, outer_rings[0].pts, segs)
	_append_rim_bridge(st, outer_rings[outer_rings.size() - 1].pts, inner_rings[inner_rings.size() - 1].pts, segs)
	_append_strip_edge(st, outer_rings, inner_rings, 0, true)
	_append_strip_edge(st, outer_rings, inner_rings, segs, false)
	var mesh := _commit_smooth(st, false)
	_cache[key] = mesh
	return mesh


## Curved high-cut ballistic tactical helmet with brow rim, ear arches, and nape cover.
static func tactical_helmet(segs: int = 32) -> ArrayMesh:
	var key := "helmet_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var outer_rings: Array = []
	var inner_rings: Array = []
	var stations: Array = [
		[0.00, 0.158, 0.004, 0.004, 0.008],
		[0.18, 0.146, 0.068, 0.080, 0.008],
		[0.40, 0.114, 0.098, 0.115, 0.006],
		[0.65, 0.072, 0.104, 0.122, 0.006],
		[0.88, 0.036, 0.102, 0.119, 0.008],
		[1.00, 0.024, 0.098, 0.115, 0.010],
	]
	var thickness := 0.011
	for st_row in stations:
		var v: float = st_row[0]
		var y: float = st_row[1]
		var rx: float = st_row[2]
		var rz: float = st_row[3]
		var zc: float = st_row[4]
		var o_ring: Array = []
		var i_ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			var back := clampf(cz, 0.0, 1.0)
			var front := clampf(-cz, 0.0, 1.0)

			# High-cut arch over ears (u~0.25, 0.75) and lower coverage on nape (+Z)
			var ear_arch := exp(-pow((absf(u - 0.50) - 0.25) / 0.08, 2.0))
			var lower_drop := back * 0.065 - ear_arch * 0.018 - front * 0.008
			var py := y - lower_drop * pow(v, 1.6)
			var px := sx * rx
			var pz := cz * rz + zc

			# Subtle brow flare at bottom front rim
			if v > 0.85:
				pz -= front * 0.006 * ((v - 0.85) / 0.15)

			o_ring.append(Vector3(px, py, pz))
			i_ring.append(Vector3(sx * maxf(rx - thickness, 0.002), py - (thickness * 0.25 if v < 0.2 else 0.0), cz * maxf(rz - thickness, 0.002) + zc))
		outer_rings.append({"v": v, "pts": o_ring})
		inner_rings.append({"v": v, "pts": i_ring})

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, outer_rings, true, false, false)
	_append_closed_loft(st, inner_rings, true, false, true)
	# Connect bottom rim between outer[-1] and inner[-1]
	_append_rim_bridge(st, outer_rings[outer_rings.size() - 1].pts, inner_rings[inner_rings.size() - 1].pts, segs)
	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## Sleek curved wrap-around tactical visor sitting cleanly across enemy eye/brow region.
static func curved_visor(segs: int = 24) -> ArrayMesh:
	var key := "visor_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var mesh := _loft_thick_arc(
		0.33, 0.67, segs,
		[
			[0.0, 0.036, 0.088, 0.104, -0.004],
			[0.5, 0.016, 0.092, 0.108, -0.006],
			[1.0, -0.004, 0.086, 0.102, -0.003],
		],
		0.010, false
	)
	_cache[key] = mesh
	return mesh


## Sculpted human torso (or tailored noir coat torso) from pelvis overlap (y=-0.14) to neck socket (y=0.49).
static func human_torso(segs: int = 32, coat_style: bool = false) -> ArrayMesh:
	var key := "torso_%d_%s" % [segs, "coat" if coat_style else "base"]
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var bulk := 1.06 if coat_style else 1.0
	# [v, y, rx, rz, z_off] â€” origin y=0 is cinched waist (~0.98m world)
	var stations: Array = [
		[0.00,  0.490, 0.070, 0.066,  0.002], # Neck collar socket
		[0.08,  0.455, 0.118, 0.086,  0.004], # Trapezius slope
		[0.18,  0.408, 0.184 * bulk, 0.106 * bulk, 0.004], # Upper shoulder slope blending into deltoid
		[0.24,  0.372, 0.196 * bulk, 0.114 * bulk, 0.003], # Shoulder socket / upper chest breadth
		[0.34,  0.305, 0.180 * bulk, 0.120 * bulk, 0.002], # Chest / pectorals / scapulae
		[0.52,  0.195, 0.164 * bulk, 0.110 * bulk, 0.004], # Mid ribcage / lats
		[0.72,  0.065, 0.144 * bulk, 0.098 * bulk, 0.004], # Tapered waist
		[0.84,  0.000, 0.140 * bulk, 0.096 * bulk, 0.003], # Waist belt cinch
		[1.00, -0.140, 0.162 * bulk, 0.108 * bulk, 0.004], # Pelvis / hip flare
	]

	var rings: Array = []
	for st_row in stations:
		var v: float = st_row[0]
		var y: float = st_row[1]
		var rx: float = st_row[2]
		var rz: float = st_row[3]
		var zc: float = st_row[4]
		var ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			var back := clampf(cz, 0.0, 1.0)

			var px := sx * rx
			var pz := cz * rz + zc

			# Pectoral chest curve + subtle central sternum cleft in front (-Z)
			var pec_v := exp(-pow((v - 0.34) / 0.12, 2.0))
			var pec_lobe := exp(-pow((absf(u - 0.50) - 0.09) / 0.065, 2.0))
			var sternum := exp(-pow((u - 0.50) / 0.026, 2.0))
			pz -= pec_v * pec_lobe * (0.011 if not coat_style else 0.007)
			pz += pec_v * sternum * (0.005 if coat_style else 0.004) # Coat V-front inset

			# Shoulder scapulae & central spine groove on back (+Z)
			var scap_v := exp(-pow((v - 0.30) / 0.13, 2.0))
			var scap_lobe := exp(-pow((absf(absf(u - 0.50) - 0.50) - 0.10) / 0.065, 2.0))
			var spine_u := exp(-pow(minf(u, 1.0 - u) / 0.032, 2.0))
			pz += scap_v * scap_lobe * 0.010
			pz -= back * spine_u * sin(clampf(v, 0.1, 0.9) * PI) * 0.008

			# Smoothly rounded lateral shoulder blend (no boxy shelf)
			var sh_v := exp(-pow((v - 0.24) / 0.07, 2.0))
			var sh_u := exp(-pow((absf(u - 0.50) - 0.25) / 0.09, 2.0))
			px += signf(sx) * sh_v * sh_u * (0.008 if coat_style else 0.006)

			# Tailored coat vertical seam pleats & glute curve at pelvis
			if coat_style and v > 0.45:
				var belt_pinch := 1.0 - exp(-pow((v - 0.84) / 0.08, 2.0))
				var coat_fold := sin(u * TAU * 6.0) * 0.0035 * ((v - 0.45) / 0.55) * belt_pinch
				px += sx * coat_fold
				pz += cz * coat_fold
			if coat_style:
				# Crisp waist cinch under the leather belt so torso yaw twist never clips the belt strap
				var waist_cinch := exp(-pow((v - 0.84) / 0.09, 2.0))
				px *= lerpf(1.0, 0.94, waist_cinch)
				pz = lerpf(pz, cz * (rz * 0.93) + zc, waist_cinch)
			if coat_style and v > 0.84:
				# Tuck lower pelvis hem slightly inside coat_skirt so forward sprint lean never creates a waist lip
				var tuck := (v - 0.84) / 0.16
				px *= lerpf(1.0, 0.94, tuck)
				pz = lerpf(pz, cz * (rz * 0.91) + zc, tuck)
			if v > 0.85:
				var glute := exp(-pow((absf(absf(u - 0.50) - 0.50) - 0.10) / 0.07, 2.0))
				pz += glute * ((v - 0.85) / 0.15) * (0.008 if coat_style else 0.014)

			ring.append(Vector3(px, y, pz))
		rings.append({"v": v, "pts": ring})

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, true, true, false)
	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## Contoured ballistic chest rig / vest tucked inside the player's trenchcoat front V.
static func player_chest_vest(segs: int = 28) -> ArrayMesh:
	var key := "p_vest_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var stations: Array = [
		[0.0, 0.37, 0.132, 0.108, -0.010],
		[0.4, 0.24, 0.156, 0.122, -0.012],
		[0.8, 0.10, 0.140, 0.106, -0.008],
		[1.0, 0.02, 0.132, 0.098, -0.004],
	]
	var mesh := _loft_elliptical_profile(stations, segs, 0.004)
	_cache[key] = mesh
	return mesh


## Curved upturned noir trenchcoat storm collar wrapping back & sides of neck.
static func storm_collar(segs: int = 28) -> Dictionary:
	var key := "collar_%d" % segs
	if _cache.has(key):
		return _cache[key] as Dictionary

	var stations: Array = [
		[0.00, 0.545, 0.102, 0.102, 0.004], # Upper upturned rim flaring out
		[0.50, 0.485, 0.090, 0.088, 0.003], # Mid collar neck hug
		[1.00, 0.415, 0.104, 0.098, 0.002], # Base stitched into coat shoulders
	]
	var thickness := 0.010
	var outer_rings: Array = []
	var inner_rings: Array = []
	for row in stations:
		var v: float = row[0]
		var y: float = row[1]
		var rx: float = row[2]
		var rz: float = row[3]
		var zc: float = row[4]
		var o_ring: Array = []
		var i_ring: Array = []
		for s in range(segs + 1):
			var u := fposmod(lerpf(0.57, 1.43, float(s) / float(segs)), 1.0)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			o_ring.append(Vector3(sx * rx, y, cz * rz + zc))
			i_ring.append(Vector3(sx * (rx - thickness), y, cz * (rz - thickness) + zc))
		outer_rings.append({"v": v, "pts": o_ring})
		inner_rings.append({"v": v, "pts": i_ring})

	var st_out := SurfaceTool.new()
	st_out.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_open_loft(st_out, outer_rings, false)
	_append_rim_bridge(st_out, inner_rings[0].pts, outer_rings[0].pts, segs)
	_append_rim_bridge(st_out, outer_rings[outer_rings.size() - 1].pts, inner_rings[inner_rings.size() - 1].pts, segs)
	_append_strip_edge(st_out, outer_rings, inner_rings, 0, true)
	_append_strip_edge(st_out, outer_rings, inner_rings, segs, false)
	var outer := _commit_smooth(st_out, false)

	var st_in := SurfaceTool.new()
	st_in.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_open_loft(st_in, inner_rings, true)
	var inner := _commit_smooth(st_in, false)

	var out := {"outer": outer, "inner": inner}
	_cache[key] = out
	return out


## Sculpted crimson lapel trims contoured cleanly outside the coat chest V.
static func coat_lapel(side_sign: float) -> ArrayMesh:
	var key := "lapel_%d" % int(signf(side_sign))
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var segs := 16
	# [v, y, half_width, half_thick, x_center, z_center, chest_roll]
	# z_center sits 6..9mm proud of coat torso & vest front surface so zero clipping occurs.
	var stations: Array = [
		[0.00, 0.440, 0.017, 0.007, 0.084, -0.094, 0.36],
		[0.24, 0.355, 0.025, 0.008, 0.072, -0.124, 0.28],
		[0.50, 0.260, 0.027, 0.008, 0.058, -0.133, 0.22],
		[0.76, 0.155, 0.022, 0.007, 0.044, -0.124, 0.16],
		[1.00, 0.045, 0.014, 0.006, 0.032, -0.108, 0.10],
	]
	var rings: Array = []
	for st_row in stations:
		var v: float = st_row[0]
		var y: float = st_row[1]
		var rx: float = st_row[2]
		var rz: float = st_row[3]
		var x_center: float = side_sign * float(st_row[4])
		var z_center: float = st_row[5]
		var roll: float = side_sign * float(st_row[6])
		var c_r := cos(roll)
		var s_r := sin(roll)
		var ring: Array = []
		for s in range(segs + 1):
			var theta := (float(s) / float(segs)) * TAU
			var lx := -sin(theta) * rx
			var lz := cos(theta) * rz
			var px := x_center + lx * c_r - lz * s_r
			var pz := z_center + lz * c_r + lx * s_r
			ring.append(Vector3(px, y, pz))
		rings.append({"v": v, "pts": ring})

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, true, true, false)
	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## Organically pleated & flared lower trenchcoat skirt (tailored open front + center-back walking vent, outer + lining).
static func coat_skirt(segs: int = 32) -> Dictionary:
	var key := "skirt_%d" % segs
	if _cache.has(key):
		return _cache[key] as Dictionary

	# Open front slit at -Z (widening cleanly in a tailored inverted-V down to flank the knees),
	# solid sculpted hip wrap across +Z back, and a crisp center-back walking vent below v=0.46.
	# Origin at CoatTail pivot (~0.94m world), top rim tucked inside waist belt (0.962m), hem at ~0.30m world.
	var rows: Array = [
		[0.00,  0.022, 0.144, 0.098, 0.004], # Tucked cleanly inside waist belt (zero belt poke at -38 deg)
		[0.08, -0.012, 0.152, 0.105, 0.006], # Smooth emergence right below belt bottom edge
		[0.18, -0.065, 0.174, 0.122, 0.014], # Fitted upper hip wrap (no sprint back-hump)
		[0.32, -0.160, 0.200, 0.148, 0.028], # Mid hip / upper thigh drape
		[0.46, -0.265, 0.220, 0.172, 0.045], # Center-back vent apex / thigh sweep
		[0.64, -0.390, 0.240, 0.196, 0.064], # Mid-lower thigh flare
		[0.82, -0.515, 0.256, 0.218, 0.082], # Knee-level drapery
		[1.00, -0.625, 0.268, 0.234, 0.098], # Lower hem flare
	]

	var half_segs := maxi(segs / 2, 8)
	var vent_row_idx := 4
	var thickness := 0.011
	var r_outer_rings: Array = []
	var r_inner_rings: Array = []
	var l_outer_rings: Array = []
	var l_inner_rings: Array = []

	for r_idx in range(rows.size()):
		var row: Array = rows[r_idx]
		var v: float = row[0]
		var y: float = row[1]
		var rx: float = row[2]
		var rz: float = row[3]
		var zc: float = row[4]

		# Front opening sweeps smoothly from waist buckle flanks (u=0.560/1.440) to knee panels (u=0.656/1.344)
		var open_half := lerpf(0.060, 0.156, pow(v, 0.74))
		# Refined tailored center-back walking vent opens below the seat (r_idx > vent_row_idx)
		var vent_half := 0.0
		if r_idx > vent_row_idx:
			var vt := clampf((v - 0.46) / 0.54, 0.0, 1.0)
			vent_half = 0.0165 * pow(vt, 1.15)

		var r_u_start := 0.5 + open_half
		var r_u_end := 1.0 - vent_half
		var l_u_start := 1.0 + vent_half
		var l_u_end := 1.5 - open_half

		var pleat_amp := pow(v, 1.25)
		var r_o: Array = []
		var r_i: Array = []
		var l_o: Array = []
		var l_i: Array = []

		for s in range(half_segs + 1):
			var frac := float(s) / float(half_segs)
			var edge_fade := sin(clampf(frac, 0.0, 1.0) * PI)

			# Right half: front-right edge -> right hip -> back-right vent edge
			var ur := lerpf(r_u_start, r_u_end, frac)
			var tr := ur * TAU
			var sxr := -sin(tr)
			var czr := cos(tr)
			var dist_br := absf(ur - 1.0)
			var seam_r := exp(-pow(dist_br / 0.020, 2.0)) * 0.0035 * sin(clampf(v / 0.46, 0.0, 1.0) * PI) if r_idx <= vent_row_idx else 0.0
			var pleat_r := (sin(dist_br * TAU * 6.5) * 0.0085 + cos(dist_br * TAU * 12.0) * 0.003) * pleat_amp * (0.20 + 0.80 * edge_fade) - seam_r
			var hem_yr := y - (clampf(czr, 0.0, 1.0) * 0.024 - clampf(-czr, 0.0, 1.0) * 0.016) * pow(v, 1.8)
			var prxr := rx + pleat_r
			var przr := rz + pleat_r
			r_o.append(Vector3(sxr * prxr, hem_yr, czr * przr + zc))
			r_i.append(Vector3(sxr * (prxr - thickness), hem_yr + 0.002, czr * (przr - thickness) + zc))

			# Left half: back-left vent edge -> left hip -> front-left edge (exact mirror symmetry)
			var ul := lerpf(l_u_start, l_u_end, frac)
			var tl := ul * TAU
			var sxl := -sin(tl)
			var czl := cos(tl)
			var dist_bl := absf(ul - 1.0)
			var seam_l := exp(-pow(dist_bl / 0.020, 2.0)) * 0.0035 * sin(clampf(v / 0.46, 0.0, 1.0) * PI) if r_idx <= vent_row_idx else 0.0
			var pleat_l := (sin(dist_bl * TAU * 6.5) * 0.0085 + cos(dist_bl * TAU * 12.0) * 0.003) * pleat_amp * (0.20 + 0.80 * edge_fade) - seam_l
			var hem_yl := y - (clampf(czl, 0.0, 1.0) * 0.024 - clampf(-czl, 0.0, 1.0) * 0.016) * pow(v, 1.8)
			var prxl := rx + pleat_l
			var przl := rz + pleat_l
			l_o.append(Vector3(sxl * prxl, hem_yl, czl * przl + zc))
			l_i.append(Vector3(sxl * (prxl - thickness), hem_yl + 0.002, czl * (przl - thickness) + zc))

		r_outer_rings.append({"v": v, "pts": r_o})
		r_inner_rings.append({"v": v, "pts": r_i})
		l_outer_rings.append({"v": v, "pts": l_o})
		l_inner_rings.append({"v": v, "pts": l_i})

	var last_r := rows.size() - 1
	var st_out := SurfaceTool.new()
	st_out.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Continuous UV across both halves (0.0..0.5 right, 0.5..1.0 left) welds upper back seam cleanly
	_append_open_loft_uv(st_out, r_outer_rings, 0.0, 0.5, false)
	_append_open_loft_uv(st_out, l_outer_rings, 0.5, 1.0, false)
	# Cap front tailored edges, back walking vent edges, top waist rim, and bottom hems
	_append_strip_edge(st_out, r_outer_rings, r_inner_rings, 0, true)
	_append_strip_edge(st_out, l_outer_rings, l_inner_rings, half_segs, false)
	_append_strip_edge_range(st_out, r_outer_rings, r_inner_rings, half_segs, vent_row_idx, false)
	_append_strip_edge_range(st_out, l_outer_rings, l_inner_rings, 0, vent_row_idx, true)
	_append_rim_bridge(st_out, r_inner_rings[0].pts, r_outer_rings[0].pts, half_segs)
	_append_rim_bridge(st_out, l_inner_rings[0].pts, l_outer_rings[0].pts, half_segs)
	_append_rim_bridge(st_out, r_outer_rings[last_r].pts, r_inner_rings[last_r].pts, half_segs)
	_append_rim_bridge(st_out, l_outer_rings[last_r].pts, l_inner_rings[last_r].pts, half_segs)
	var outer_mesh := _commit_smooth(st_out, false)

	var st_in := SurfaceTool.new()
	st_in.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_open_loft_uv(st_in, r_inner_rings, 0.0, 0.5, true)
	_append_open_loft_uv(st_in, l_inner_rings, 0.5, 1.0, true)
	var inner_mesh := _commit_smooth(st_in, false)

	var res := {"outer": outer_mesh, "inner": inner_mesh}
	_cache[key] = res
	return res


## Contoured leather waist belt + sculpted metallic buckle.
static func waist_belt(segs: int = 28, rx: float = 0.155, rz: float = 0.108) -> Dictionary:
	var key := "belt_%d_%.2f" % [segs, rx]
	if _cache.has(key):
		return _cache[key] as Dictionary

	var strap := _loft_elliptical_profile([
		[0.0,  0.032, rx * 1.03, rz * 1.04, 0.003],
		[0.5,  0.000, rx * 1.06, rz * 1.07, 0.003],
		[1.0, -0.032, rx * 1.03, rz * 1.04, 0.003],
	], segs, 0.0)

	# Contoured curved front buckle
	var buckle := _loft_thick_arc(
		0.455, 0.545, 12,
		[
			[0.0,  0.036, rx * 1.09, rz * 1.11, 0.001],
			[0.5,  0.000, rx * 1.11, rz * 1.14, 0.001],
			[1.0, -0.036, rx * 1.09, rz * 1.11, 0.001],
		],
		0.010, false
	)
	var res := {"strap": strap, "buckle": buckle}
	_cache[key] = res
	return res


## Enemy contoured ballistic plate carrier fitted snugly over a human torso.
static func enemy_plate_carrier(segs: int = 32) -> ArrayMesh:
	var key := "plate_carrier_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var stations: Array = [
		[0.00, 0.395, 0.135, 0.114, 0.002], # Upper harness / shoulder straps
		[0.16, 0.355, 0.168, 0.132, 0.001], # Top SAPI chest plate bevel
		[0.42, 0.250, 0.178, 0.138, 0.000], # Mid chest armor plate
		[0.72, 0.135, 0.164, 0.124, 0.002], # Lower plate / cummerbund
		[1.00, 0.055, 0.156, 0.115, 0.003], # Waistline cummerbund hem
	]

	var rings: Array = []
	for st_row in stations:
		var v: float = st_row[0]
		var y: float = st_row[1]
		var rx: float = st_row[2]
		var rz: float = st_row[3]
		var zc: float = st_row[4]
		var ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			var front := clampf(-cz, 0.0, 1.0)
			var back := clampf(cz, 0.0, 1.0)

			# Squarish chamfered front & back ballistic plates, tucked slightly at rib sides
			var plate_sq := pow(front, 2.0) + pow(back, 2.0)
			var side_tuck := pow(absf(sx), 2.5) * 0.014 * sin(v * PI)
			var px := sx * (rx - side_tuck)
			var pz := cz * (rz + plate_sq * 0.012) + zc

			# Top shoulder strap arch cutout over collar & neck
			if v < 0.20:
				var neck_u := exp(-pow((u - 0.50) / 0.11, 2.0)) + exp(-pow(minf(u, 1.0 - u) / 0.11, 2.0))
				var cut := neck_u * (1.0 - v / 0.20) * 0.035
				ring.append(Vector3(px, y - cut, pz))
			else:
				ring.append(Vector3(px, y, pz))
		rings.append({"v": v, "pts": ring})

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, true, true, false)
	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## Contoured ballistic collar guard for enemy armor.
static func enemy_collar_guard(segs: int = 24) -> ArrayMesh:
	var key := "e_collar_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var mesh := _loft_thick_arc(
		0.60, 1.40, segs,
		[
			[0.0, 0.485, 0.096, 0.092, 0.004],
			[0.5, 0.445, 0.104, 0.098, 0.004],
			[1.0, 0.395, 0.116, 0.108, 0.003],
		],
		0.014, false, true
	)
	_cache[key] = mesh
	return mesh


## Curved rounded ballistic pauldron armor plate hugging shoulder deltoid.
static func enemy_pauldron(side_sign: float, segs: int = 24) -> ArrayMesh:
	var key := "pauldron_%d_%d" % [int(signf(side_sign)), segs]
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	# Arc covering outer lateral hemisphere of shoulder
	var u0 := 0.58 if side_sign > 0.0 else 0.08
	var u1 := 0.92 if side_sign > 0.0 else 0.42
	var mesh := _loft_thick_arc(
		u0, u1, segs,
		[
			[0.0,  0.062, 0.068, 0.072, 0.0],
			[0.35, 0.020, 0.084, 0.090, 0.0],
			[0.75,-0.045, 0.082, 0.088, 0.0],
			[1.0, -0.095, 0.074, 0.078, 0.0],
		],
		0.012, false
	)
	_cache[key] = mesh
	return mesh


## Sculpted bevelled tactical mag pouch (smooth rounded capsule-box).
static func rounded_pouch(size: Vector3 = Vector3(0.068, 0.115, 0.042), segs: int = 24) -> ArrayMesh:
	var key := "pouch_%.3f_%.3f_%.3f_%d" % [size.x, size.y, size.z, segs]
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var stations: Array = [
		[0.00,  hy,        hx * 0.65, hz * 0.65, 0.0],
		[0.16,  hy * 0.82, hx * 1.02, hz * 1.02, 0.0],
		[0.50,  0.0,       hx * 1.00, hz * 1.00, 0.0],
		[0.84, -hy * 0.82, hx * 0.96, hz * 0.96, 0.0],
		[1.00, -hy,        hx * 0.65, hz * 0.65, 0.0],
	]
	var rings: Array = []
	for row in stations:
		var v: float = row[0]
		var y: float = row[1]
		var rx: float = row[2]
		var rz: float = row[3]
		var ring: Array = []
		for s in range(segs + 1):
			var theta := (float(s) / float(segs)) * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			# Superellipse n=4 for sleek rounded-corner pouch cross section
			var norm_pow := pow(absf(sx), 4.0) + pow(absf(cz), 4.0)
			var scale_r := pow(maxf(norm_pow, 0.001), -0.25)
			ring.append(Vector3(sx * scale_r * rx, y, cz * scale_r * rz))
		rings.append({"v": v, "pts": ring})

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, true, true, false)
	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## Sculpted human thigh (hip y=+0.05 down to knee ball y=-0.44), smooth ball-joint ends.
static func thigh(segs: int = 24, bulk: float = 1.0) -> ArrayMesh:
	var key := "thigh_%d_%.2f" % [segs, bulk]
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var stations: Array = [
		[0.00,  0.055, 0.022 * bulk, 0.024 * bulk,  0.000], # Hip ball dome
		[0.08,  0.030, 0.068 * bulk, 0.072 * bulk,  0.002], # Hip socket
		[0.20, -0.045, 0.082 * bulk, 0.088 * bulk,  0.001], # Upper thigh / glute fold
		[0.44, -0.165, 0.076 * bulk, 0.082 * bulk, -0.006], # Mid-thigh quadriceps swell
		[0.74, -0.315, 0.062 * bulk, 0.066 * bulk, -0.003], # Distal thigh taper
		[0.90, -0.405, 0.053 * bulk, 0.056 * bulk,  0.000], # Knee joint cylinder
		[0.96, -0.435, 0.042 * bulk, 0.044 * bulk,  0.000], # Spherical knee cap bottom
		[1.00, -0.452, 0.016 * bulk, 0.018 * bulk,  0.000], # Rounded pole inside shin
	]
	var mesh := _loft_elliptical_profile(stations, segs, 0.005)
	_cache[key] = mesh
	return mesh


## Sculpted human calf / shin (knee ball y=+0.042 down to ankle y=-0.37) + contoured kneecap.
static func shin_and_kneepad(segs: int = 24, bulk: float = 1.0) -> Dictionary:
	var key := "shin_%d_%.2f" % [segs, bulk]
	if _cache.has(key):
		return _cache[key] as Dictionary

	var stations: Array = [
		[0.00,  0.044, 0.018 * bulk, 0.020 * bulk, 0.000], # Rounded knee ball apex
		[0.07,  0.022, 0.046 * bulk, 0.048 * bulk, 0.000], # Knee joint sphere
		[0.16, -0.032, 0.055 * bulk, 0.059 * bulk, 0.004], # Upper shin
		[0.38, -0.120, 0.058 * bulk, 0.067 * bulk, 0.015], # Gastrocnemius calf muscle (+Z swell)
		[0.66, -0.230, 0.048 * bulk, 0.054 * bulk, 0.008], # Lower calf taper
		[0.88, -0.325, 0.040 * bulk, 0.044 * bulk, 0.002], # Slender ankle
		[1.00, -0.370, 0.038 * bulk, 0.042 * bulk, 0.000], # Seated inside boot collar
	]
	var shin_mesh := _loft_elliptical_profile(stations, segs, 0.004)

	# Contoured knee pad / patella guard hugging front -Z of knee
	var pad_mesh := _loft_thick_arc(
		0.34, 0.66, segs,
		[
			[0.0,  0.048, 0.064 * bulk, 0.068 * bulk, -0.004],
			[0.5,  0.000, 0.068 * bulk, 0.074 * bulk, -0.008],
			[1.0, -0.048, 0.062 * bulk, 0.066 * bulk, -0.004],
		],
		0.012, false
	)
	var res := {"shin": shin_mesh, "kneepad": pad_mesh}
	_cache[key] = res
	return res


## Contoured lace-up combat boot (shaft y=-0.27 down to sole y=-0.45 relative to knee).
static func combat_boot(segs: int = 24) -> Dictionary:
	var key := "boot_%d" % segs
	if _cache.has(key):
		return _cache[key] as Dictionary

	# Boot leather upper: ankle shaft -> forward-sweeping instep -> toe box & heel
	var upper_stations: Array = [
		[0.00, -0.275, 0.047, 0.053,  0.002], # Padded boot collar around shin
		[0.24, -0.335, 0.048, 0.058, -0.006], # Lace-up ankle bend
		[0.52, -0.388, 0.053, 0.088, -0.036], # Instep / vamp sweep forward (-Z)
		[0.78, -0.422, 0.057, 0.114, -0.054], # Toe box + heel counter
		[1.00, -0.434, 0.054, 0.110, -0.054], # Meets rubber lug sole
	]
	var boot_rings: Array = []
	for row in upper_stations:
		var v: float = row[0]
		var y: float = row[1]
		var rx: float = row[2]
		var rz: float = row[3]
		var zc: float = row[4]
		var ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			# Flatten bottom slightly and round toe nicely
			var toe := clampf(-cz, 0.0, 1.0)
			var px := sx * rx * (1.0 - toe * 0.12)
			var pz := cz * rz + zc
			# Subtle front lace tongue ridge
			if v > 0.10 and v < 0.72:
				var lace := exp(-pow((u - 0.50) / 0.08, 2.0))
				pz -= lace * 0.007
			ring.append(Vector3(px, y, pz))
		boot_rings.append({"v": v, "pts": ring})

	var st_boot := SurfaceTool.new()
	st_boot.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st_boot, boot_rings, true, true, false)
	var boot_mesh := _commit_smooth(st_boot, true)

	# Thick lugged rubber sole + defined heel block reaching y = -0.450 (floor contact)
	var sole_stations: Array = [
		[0.0, -0.431, 0.057, 0.114, -0.054],
		[0.5, -0.441, 0.059, 0.116, -0.054],
		[1.0, -0.450, 0.057, 0.114, -0.054],
	]
	var sole_mesh := _loft_elliptical_profile(sole_stations, segs, 0.0)
	var res := {"boot": boot_mesh, "sole": sole_mesh}
	_cache[key] = res
	return res


## Sculpted human upper arm (smooth shoulder dome y=+0.044 down to elbow ball y=-0.305).
static func upper_arm(segs: int = 24, coat_sleeve: bool = true) -> ArrayMesh:
	var key := "uarm_%d_%s" % [segs, "coat" if coat_sleeve else "tac"]
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var bulk := 1.05 if coat_sleeve else 1.0
	var stations: Array = [
		[0.00,  0.044, 0.014 * bulk, 0.016 * bulk,  0.000], # Rounded shoulder dome apex tucked into torso
		[0.08,  0.024, 0.042 * bulk, 0.046 * bulk,  0.000], # Upper shoulder curve
		[0.20, -0.015, 0.056 * bulk, 0.062 * bulk,  0.002], # Smooth deltoid contour
		[0.50, -0.130, 0.052 * bulk, 0.058 * bulk, -0.002], # Bicep (-Z) / tricep (+Z)
		[0.82, -0.240, 0.046 * bulk, 0.049 * bulk,  0.000], # Distal sleeve taper
		[0.92, -0.275, 0.045 * bulk, 0.047 * bulk,  0.000], # Elbow ball equator (matches forearm)
		[0.97, -0.296, 0.034 * bulk, 0.036 * bulk,  0.000], # Spherical elbow overlap
		[1.00, -0.308, 0.014 * bulk, 0.016 * bulk,  0.000], # Rounded elbow pole
	]
	var mesh := _loft_elliptical_profile(stations, segs, 0.003)
	_cache[key] = mesh
	return mesh


## Sculpted human forearm (spherical elbow ball y=+0.038 down to wrist y=-0.245) with tailored cuff.
static func forearm(segs: int = 24, coat_cuff: bool = true) -> ArrayMesh:
	var key := "farm_%d_%s" % [segs, "coat" if coat_cuff else "tac"]
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var bulk := 1.04 if coat_cuff else 1.0
	var stations: Array = [
		[0.00,  0.038, 0.014 * bulk, 0.016 * bulk,  0.000], # Rounded elbow dome nested cleanly in upper arm
		[0.06,  0.024, 0.036 * bulk, 0.038 * bulk,  0.000], # Upper elbow ball curve
		[0.14,  0.000, 0.045 * bulk, 0.047 * bulk,  0.000], # Elbow pivot equator (seamless at 0..120 deg bend!)
		[0.32, -0.065, 0.047 * bulk, 0.050 * bulk, -0.002], # Muscular forearm swell
		[0.68, -0.175, 0.039 * bulk, 0.038 * bulk,  0.000], # Lower forearm taper
		[0.86, -0.220, 0.042 * bulk, 0.039 * bulk,  0.000] if coat_cuff else [0.86, -0.220, 0.037, 0.034, 0.000], # Sleeve cuff ridge
		[1.00, -0.245, 0.034,        0.031,         0.000], # Wrist joint
	]
	var mesh := _loft_elliptical_profile(stations, segs, 0.003)
	_cache[key] = mesh
	return mesh


## Sculpted gloved human hand (wrist at y=0.0 down to fingertips y=-0.135) with curled fingers & thumb.
static func gloved_hand(is_right: bool, segs: int = 24) -> ArrayMesh:
	var key := "hand_%s_%d" % ["R" if is_right else "L", segs]
	if _cache.has(key):
		return _cache[key] as ArrayMesh

	var palm_sign := -1.0 if is_right else 1.0 # Inner palm faces inward toward gun!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Sculpted palm & curled finger-cluster mitt
	var palm_stations: Array = [
		[0.00,  0.010, 0.024, 0.031,  0.000, 0.000], # Wrist socket
		[0.26, -0.025, 0.021, 0.038,  0.000, 0.000], # Metacarpal palm
		[0.54, -0.068, 0.019, 0.037,  0.003 * palm_sign, -0.004], # Knuckles
		[0.80, -0.104, 0.017, 0.032,  0.016 * palm_sign, -0.006], # Curled proximal fingers
		[1.00, -0.122, 0.012, 0.024,  0.028 * palm_sign, -0.005], # Curled fingertips
	]
	var palm_rings: Array = []
	for row in palm_stations:
		var v: float = row[0]
		var y: float = row[1]
		var rx: float = row[2]
		var rz: float = row[3]
		var xc: float = row[4]
		var zc: float = row[5]
		var ring: Array = []
		for s in range(segs + 1):
			var theta := (float(s) / float(segs)) * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			# Subtle 4-knuckle finger-groove modulation on outer fingers
			var finger_wave := 0.0
			if v > 0.50:
				finger_wave = cos(cz * PI * 3.5) * 0.0022 * ((v - 0.50) / 0.50)
			ring.append(Vector3(sx * (rx + finger_wave) + xc, y, cz * rz + zc))
		palm_rings.append({"v": v, "pts": ring})
	_append_closed_loft(st, palm_rings, true, true, false)

	# 2. Sculpted opposing thumb
	var thumb_segs := 14
	var thumb_stations: Array = [
		[0.0, -0.018, 0.013, 0.014, 0.010 * palm_sign, -0.024],
		[0.5, -0.048, 0.011, 0.012, 0.020 * palm_sign, -0.042],
		[1.0, -0.072, 0.008, 0.009, 0.026 * palm_sign, -0.052],
	]
	var thumb_rings: Array = []
	for row in thumb_stations:
		var v: float = row[0]
		var y: float = row[1]
		var rx: float = row[2]
		var rz: float = row[3]
		var xc: float = row[4]
		var zc: float = row[5]
		var ring: Array = []
		for s in range(thumb_segs + 1):
			var theta := (float(s) / float(thumb_segs)) * TAU
			ring.append(Vector3(-sin(theta) * rx + xc, y, cos(theta) * rz + zc))
		thumb_rings.append({"v": v, "pts": ring})
	_append_closed_loft(st, thumb_rings, true, true, false)

	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## ============================================================================
## Internal SurfaceTool Lofting & Normal Welding Helpers
## ============================================================================

static func _loft_elliptical_profile(stations: Array, segs: int, bulge_noise: float = 0.0) -> ArrayMesh:
	var rings: Array = []
	for st_row in stations:
		var v: float = st_row[0]
		var y: float = st_row[1]
		var rx: float = st_row[2]
		var rz: float = st_row[3]
		var zc: float = st_row[4]
		var ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			var mod_r := 1.0 + sin(u * TAU * 3.0) * bulge_noise * sin(v * PI)
			ring.append(Vector3(sx * rx * mod_r, y, cz * rz * mod_r + zc))
		rings.append({"v": v, "pts": ring})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, true, true, false)
	return _commit_smooth(st, true)


## Builds a watertight thickened curved arc strip (for visors, pauldrons, collars, kneepads).
static func _loft_thick_arc(u_start: float, u_end: float, segs: int, stations: Array, thickness: float, flip_outer: bool = false, wrap_seam: bool = false) -> ArrayMesh:
	var outer_rings: Array = []
	var inner_rings: Array = []
	for row in stations:
		var v: float = row[0]
		var y: float = row[1]
		var rx: float = row[2]
		var rz: float = row[3]
		var zc: float = row[4]
		var o_ring: Array = []
		var i_ring: Array = []
		for s in range(segs + 1):
			var frac := float(s) / float(segs)
			var u := lerpf(u_start, u_end, frac)
			if wrap_seam:
				u = fposmod(u, 1.0)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			o_ring.append(Vector3(sx * rx, y, cz * rz + zc))
			i_ring.append(Vector3(sx * maxf(rx - thickness, 0.002), y, cz * maxf(rz - thickness, 0.002) + zc))
		outer_rings.append({"v": v, "pts": o_ring})
		inner_rings.append({"v": v, "pts": i_ring})

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_open_loft(st, outer_rings, flip_outer)
	_append_open_loft(st, inner_rings, not flip_outer)
	# Bridge top, bottom, and both side edges for solid thickness
	_append_rim_bridge(st, inner_rings[0].pts, outer_rings[0].pts, segs)
	_append_rim_bridge(st, outer_rings[outer_rings.size() - 1].pts, inner_rings[inner_rings.size() - 1].pts, segs)
	_append_strip_edge(st, outer_rings, inner_rings, 0, not flip_outer)
	_append_strip_edge(st, outer_rings, inner_rings, segs, flip_outer)
	return _commit_smooth(st, false)


static func _append_closed_loft(st: SurfaceTool, rings: Array, cap_top: bool, cap_bottom: bool, flip: bool) -> void:
	var r_count := rings.size()
	if r_count < 2:
		return
	var segs: int = rings[0].pts.size() - 1
	for r in range(r_count - 1):
		var r0: Dictionary = rings[r]
		var r1: Dictionary = rings[r + 1]
		var v0: float = r0.v
		var v1: float = r1.v
		var p0s: Array = r0.pts
		var p1s: Array = r1.pts
		for s in range(segs):
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var p00: Vector3 = p0s[s]
			var p10: Vector3 = p0s[s + 1]
			var p01: Vector3 = p1s[s]
			var p11: Vector3 = p1s[s + 1]
			if not flip:
				_add_tri(st, p00, Vector2(u0, v0), p01, Vector2(u0, v1), p10, Vector2(u1, v0))
				_add_tri(st, p10, Vector2(u1, v0), p01, Vector2(u0, v1), p11, Vector2(u1, v1))
			else:
				_add_tri(st, p00, Vector2(u0, v0), p10, Vector2(u1, v0), p01, Vector2(u0, v1))
				_add_tri(st, p10, Vector2(u1, v0), p11, Vector2(u1, v1), p01, Vector2(u0, v1))

	if cap_top:
		var top_pts: Array = rings[0].pts
		var c := _ring_center(top_pts, segs)
		var v_top: float = rings[0].v
		for s in range(segs):
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			if not flip:
				_add_tri(st, c, Vector2(0.5, v_top), top_pts[s], Vector2(u0, v_top), top_pts[s + 1], Vector2(u1, v_top))
			else:
				_add_tri(st, c, Vector2(0.5, v_top), top_pts[s + 1], Vector2(u1, v_top), top_pts[s], Vector2(u0, v_top))

	if cap_bottom:
		var bot_pts: Array = rings[r_count - 1].pts
		var c := _ring_center(bot_pts, segs)
		var v_bot: float = rings[r_count - 1].v
		for s in range(segs):
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			if not flip:
				_add_tri(st, c, Vector2(0.5, v_bot), bot_pts[s + 1], Vector2(u1, v_bot), bot_pts[s], Vector2(u0, v_bot))
			else:
				_add_tri(st, c, Vector2(0.5, v_bot), bot_pts[s], Vector2(u0, v_bot), bot_pts[s + 1], Vector2(u1, v_bot))


static func _append_open_loft(st: SurfaceTool, rings: Array, flip: bool) -> void:
	_append_closed_loft(st, rings, false, false, flip)


static func _append_open_loft_uv(st: SurfaceTool, rings: Array, u_min: float, u_max: float, flip: bool) -> void:
	var r_count := rings.size()
	if r_count < 2:
		return
	var segs: int = rings[0].pts.size() - 1
	for r in range(r_count - 1):
		var r0: Dictionary = rings[r]
		var r1: Dictionary = rings[r + 1]
		var v0: float = r0.v
		var v1: float = r1.v
		var p0s: Array = r0.pts
		var p1s: Array = r1.pts
		for s in range(segs):
			var u0 := lerpf(u_min, u_max, float(s) / float(segs))
			var u1 := lerpf(u_min, u_max, float(s + 1) / float(segs))
			var p00: Vector3 = p0s[s]
			var p10: Vector3 = p0s[s + 1]
			var p01: Vector3 = p1s[s]
			var p11: Vector3 = p1s[s + 1]
			if not flip:
				_add_tri(st, p00, Vector2(u0, v0), p01, Vector2(u0, v1), p10, Vector2(u1, v0))
				_add_tri(st, p10, Vector2(u1, v0), p01, Vector2(u0, v1), p11, Vector2(u1, v1))
			else:
				_add_tri(st, p00, Vector2(u0, v0), p10, Vector2(u1, v0), p01, Vector2(u0, v1))
				_add_tri(st, p10, Vector2(u1, v0), p11, Vector2(u1, v1), p01, Vector2(u0, v1))


static func _append_rim_bridge(st: SurfaceTool, ring_a: Array, ring_b: Array, segs: int) -> void:
	for s in range(segs):
		var u0 := float(s) / float(segs)
		var u1 := float(s + 1) / float(segs)
		var a0: Vector3 = ring_a[s]
		var a1: Vector3 = ring_a[s + 1]
		var b0: Vector3 = ring_b[s]
		var b1: Vector3 = ring_b[s + 1]
		_add_tri(st, a0, Vector2(u0, 0.0), b0, Vector2(u0, 1.0), a1, Vector2(u1, 0.0))
		_add_tri(st, a1, Vector2(u1, 0.0), b0, Vector2(u0, 1.0), b1, Vector2(u1, 1.0))


static func _append_strip_edge(st: SurfaceTool, outer_rings: Array, inner_rings: Array, col_idx: int, flip: bool) -> void:
	_append_strip_edge_range(st, outer_rings, inner_rings, col_idx, 0, flip)


static func _append_strip_edge_range(st: SurfaceTool, outer_rings: Array, inner_rings: Array, col_idx: int, r_start: int, flip: bool) -> void:
	for r in range(maxi(r_start, 0), outer_rings.size() - 1):
		var v0: float = outer_rings[r].v
		var v1: float = outer_rings[r + 1].v
		var o0: Vector3 = outer_rings[r].pts[col_idx]
		var o1: Vector3 = outer_rings[r + 1].pts[col_idx]
		var i0: Vector3 = inner_rings[r].pts[col_idx]
		var i1: Vector3 = inner_rings[r + 1].pts[col_idx]
		if not flip:
			_add_tri(st, o0, Vector2(0.0, v0), o1, Vector2(0.0, v1), i0, Vector2(1.0, v0))
			_add_tri(st, i0, Vector2(1.0, v0), o1, Vector2(0.0, v1), i1, Vector2(1.0, v1))
		else:
			_add_tri(st, o0, Vector2(0.0, v0), i0, Vector2(1.0, v0), o1, Vector2(0.0, v1))
			_add_tri(st, i0, Vector2(1.0, v0), i1, Vector2(1.0, v1), o1, Vector2(0.0, v1))


static func _ring_center(pts: Array, segs: int) -> Vector3:
	var c := Vector3.ZERO
	for s in range(segs):
		c += pts[s] as Vector3
	return c / float(maxi(segs, 1))


static func _add_tri(st: SurfaceTool, a: Vector3, uva: Vector2, b: Vector3, uvb: Vector2, c: Vector3, uvc: Vector2) -> void:
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_uv(uvc)
	st.add_vertex(c)


static func _commit_smooth(st: SurfaceTool, weld_seam: bool) -> ArrayMesh:
	st.index()
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	if not weld_seam:
		return mesh

	# Average vertex normals across UV seam splits (u=0 vs u=1) so closed silhouettes have zero back crease.
	var mdt := MeshDataTool.new()
	if mdt.create_from_surface(mesh, 0) != OK:
		return mesh
	var count := mdt.get_vertex_count()
	var groups: Dictionary = {}
	for i in count:
		var p := mdt.get_vertex(i)
		var qkey := Vector3i(roundi(p.x * 20000.0), roundi(p.y * 20000.0), roundi(p.z * 20000.0))
		if not groups.has(qkey):
			groups[qkey] = [i]
		else:
			(groups[qkey] as Array).append(i)
	var changed := false
	for key in groups:
		var idxs: Array = groups[key]
		if idxs.size() <= 1:
			continue
		var avg := Vector3.ZERO
		for idx in idxs:
			avg += mdt.get_vertex_normal(idx)
		if avg.length_squared() > 0.0001:
			avg = avg.normalized()
			for idx in idxs:
				mdt.set_vertex_normal(idx, avg)
			changed = true
	if changed:
		mesh.clear_surfaces()
		mdt.commit_to_surface(mesh)
	return mesh


## ============================================================================
## Hostile soldier kit (enemy-only meshes; the player never uses these)
## ============================================================================

## Point on a rounded rectangle (half extents hx/hz, corner radius rc) in the
## direction of azimuth theta, using the same (-sin, cos) convention as the lofts.
static func _rrect_pt(theta: float, hx: float, hz: float, rc: float) -> Vector2:
	var r := clampf(rc, 0.0005, minf(hx, hz))
	var dx := -sin(theta)
	var dz := cos(theta)
	return Vector2(signf(dx) * (hx - r) + r * dx, signf(dz) * (hz - r) + r * dz)


static func _rrect_ring(y: float, hx: float, hz: float, rc: float, zc: float, segs: int) -> Array:
	var ring: Array = []
	for s in range(segs + 1):
		var p := _rrect_pt(float(s) / float(segs) * TAU, hx, hz, rc)
		ring.append(Vector3(p.x, y, p.y + zc))
	return ring


## Bevelled rounded box lofted along Y (centre at origin). rc = corner radius
## around Y, rv = edge bevel radius on the top/bottom faces. The workhorse that
## replaces raw BoxMesh gear: pouches, receivers, plates, stocks.
static func rounded_block(size: Vector3, rc: float = 0.01, rv: float = 0.006, segs: int = 16) -> ArrayMesh:
	var key := "rblock_%.3f_%.3f_%.3f_%.3f_%.3f_%d" % [size.x, size.y, size.z, rc, rv, segs]
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var bv := clampf(rv, 0.0005, minf(hy, minf(hx, hz)) * 0.95)
	var rings: Array = []
	var angles := [0.0, 0.25, 0.5, 0.75, 1.0]
	for a in angles:
		var ang: float = float(a) * PI * 0.5
		var inset := bv - bv * sin(ang)
		var y := hy - bv + bv * cos(ang)
		rings.append({"v": 0.5 - y / size.y, "pts": _rrect_ring(y, hx - inset, hz - inset, rc - inset, 0.0, segs)})
	for i in range(angles.size() - 1, -1, -1):
		var ang: float = float(angles[i]) * PI * 0.5
		var inset := bv - bv * sin(ang)
		var y := -(hy - bv + bv * cos(ang))
		rings.append({"v": 0.5 - y / size.y, "pts": _rrect_ring(y, hx - inset, hz - inset, rc - inset, 0.0, segs)})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, true, true, false)
	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## Strap / sling / bandolier: a small rounded-rect section swept along a path.
## `side` is the direction the strap's width lies along.
static func sweep_band(key: String, path: Array, side: Vector3, half_w: float, half_t: float, segs: int = 8) -> ArrayMesh:
	var ck := "band_" + key
	if _cache.has(ck):
		return _cache[ck] as ArrayMesh
	var n := path.size()
	var rings: Array = []
	for i in n:
		var p: Vector3 = path[i]
		var a: Vector3 = path[maxi(i - 1, 0)]
		var b: Vector3 = path[mini(i + 1, n - 1)]
		var t := (b - a).normalized()
		var s := (side - t * side.dot(t)).normalized()
		var nrm := t.cross(s).normalized()
		var ring: Array = []
		for k in range(segs + 1):
			var q := _rrect_pt(float(k) / float(segs) * TAU, half_w, half_t, half_t * 0.9)
			ring.append(p + s * q.x + nrm * q.y)
		rings.append({"v": float(i) / float(maxi(n - 1, 1)), "pts": ring})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, true, true, false)
	var mesh := _commit_smooth(st, true)
	_cache[ck] = mesh
	return mesh


## Public cached wrapper around the thick curved arc (armour plates, faceplates).
static func arc_plate(key: String, u0: float, u1: float, stations: Array, thickness: float, segs: int = 20, wrap: bool = false) -> ArrayMesh:
	var ck := "arcplate_" + key
	if _cache.has(ck):
		return _cache[ck] as ArrayMesh
	var mesh := _loft_thick_arc(u0, u1, segs, stations, thickness, false, wrap)
	_cache[ck] = mesh
	return mesh


## Modern high-cut ballistic helmet (FAST / MICH style): a proper dome that stands
## ~2.5 cm off the skull, brow rim just above the eyes, cut high over the ears,
## dropping lower over the nape, with a rolled rim edge. Head-node space.
static func enemy_helmet(segs: int = 36) -> ArrayMesh:
	var key := "e_helmet_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var rx := 0.113
	var ry := 0.13
	var rz := 0.129
	var cy := 0.035
	var zc := 0.006
	var thick := 0.011
	var n_rings := 12
	var outer: Array = []
	var inner: Array = []
	for r in range(n_rings + 1):
		var t := float(r) / float(n_rings)
		var o_ring: Array = []
		var i_ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			var f := (1.0 - cz) * 0.5 # 0 at back, 1 at front
			var ear := exp(-pow((absf(u - 0.5) - 0.25) / 0.075, 2.0))
			var rim_y := lerpf(-0.028, 0.060, smoothstep(0.0, 1.0, f)) + ear * 0.030
			var phi_rim := asin(clampf((rim_y - cy) / ry, -0.95, 0.95))
			var phi := lerpf(PI * 0.5, phi_rim, pow(t, 0.85))
			# Slightly flattened crown like a real shell.
			var flat := 1.0 - 0.06 * pow(sin(phi), 4.0)
			var cp := cos(phi)
			var sp := sin(phi) * flat
			# Rolled rim: the last ring flares out a touch.
			var flare := 1.0 + (0.035 if r == n_rings else 0.0)
			o_ring.append(Vector3(sx * rx * cp * flare, cy + ry * sp, cz * rz * cp * flare + zc))
			i_ring.append(Vector3(sx * (rx - thick) * cp, cy + (ry - thick) * sp, cz * (rz - thick) * cp + zc))
		outer.append({"v": t, "pts": o_ring})
		inner.append({"v": t, "pts": i_ring})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, outer, false, false, false)
	_append_closed_loft(st, inner, false, false, true)
	_append_rim_bridge(st, outer[n_rings].pts, inner[n_rings].pts, segs)
	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## Wrap-around ballistic goggles: a curved tinted lens over the eyes and a
## moulded rubber frame behind it. Head-node space.
static func enemy_goggles(segs: int = 20) -> Dictionary:
	var key := "e_goggles_%d" % segs
	if _cache.has(key):
		return _cache[key] as Dictionary
	var lens := _loft_thick_arc(0.365, 0.635, segs, [
		[0.0, 0.050, 0.091, 0.115, -0.001],
		[0.5, 0.027, 0.095, 0.121, -0.003],
		[1.0, 0.004, 0.091, 0.116, -0.001],
	], 0.006, false)
	var frame := _loft_thick_arc(0.345, 0.655, segs, [
		[0.0, 0.056, 0.088, 0.110, 0.000],
		[0.5, 0.027, 0.093, 0.117, -0.002],
		[1.0, -0.002, 0.088, 0.111, 0.000],
	], 0.014, false)
	var res := {"lens": lens, "frame": frame}
	_cache[key] = res
	return res


## Soft-armour plate carrier with front / back plates and a wrap-around
## cummerbund, rounded-rectangle section (flat plate faces, rounded edges).
## Torso-node space (y=0 is the waist).
static func enemy_carrier(segs: int = 32) -> ArrayMesh:
	var key := "e_carrier_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	# [y, hx, hz, corner radius, z offset]
	var stations: Array = [
		[0.395, 0.136, 0.104, 0.045, -0.002],
		[0.388, 0.148, 0.116, 0.052, -0.002],
		[0.345, 0.170, 0.133, 0.060, -0.004],
		[0.290, 0.183, 0.139, 0.065, -0.004],
		[0.200, 0.176, 0.133, 0.066, -0.002],
		[0.110, 0.163, 0.122, 0.062, 0.000],
		[0.040, 0.156, 0.116, 0.058, 0.000],
		[0.030, 0.148, 0.108, 0.052, 0.000],
	]
	var rings: Array = []
	for i in stations.size():
		var row: Array = stations[i]
		rings.append({"v": float(i) / float(stations.size() - 1), "pts": _rrect_ring(row[0], row[1], row[2], row[3], row[4], segs)})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, true, true, false)
	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh


## Combat-shirt mock collar / neck gaiter round the base of the neck (torso space).
## bulk > 1 gives a loosely wound scarf (shemagh).
static func enemy_gaiter(bulk: float = 1.0, segs: int = 24) -> ArrayMesh:
	var key := "e_gaiter_%.2f_%d" % [bulk, segs]
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var b := bulk
	var mesh := _loft_thick_arc(0.0, 1.0, segs, [
		[0.0, 0.505 - (b - 1.0) * 0.06, 0.066 * b, 0.068 * b, 0.010],
		[0.35, 0.478, 0.078 * b, 0.080 * b, 0.008],
		[0.7, 0.448, 0.092 * b, 0.090 * b, 0.004],
		[1.0, 0.425, 0.104 * b, 0.096 * b, 0.002],
	], 0.012, false, true)
	_cache[key] = mesh
	return mesh


## Soft boonie hat: crown + stitched droopy brim (brim is a single sheet: use a
## double-sided material). Head-node space.
static func boonie_hat(segs: int = 28) -> Dictionary:
	var key := "boonie_%d" % segs
	if _cache.has(key):
		return _cache[key] as Dictionary
	var crown := _loft_elliptical_profile([
		[0.00, 0.182, 0.070, 0.080, 0.004],
		[0.15, 0.178, 0.096, 0.108, 0.004],
		[0.45, 0.140, 0.106, 0.121, 0.005],
		[1.00, 0.074, 0.111, 0.127, 0.006],
	], segs, 0.012)
	var rings: Array = []
	var brim_rows := [[0.0, 0.080, 0.106, 0.122], [0.5, 0.068, 0.150, 0.164], [1.0, 0.046, 0.192, 0.204]]
	for row in brim_rows:
		var ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var droop := 0.012 * sin(theta * 3.0 + 0.7) * float(row[0])
			ring.append(Vector3(-sin(theta) * float(row[2]), float(row[1]) + droop, cos(theta) * float(row[3]) + 0.006))
		rings.append({"v": float(row[0]), "pts": ring})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, false, false, false)
	var brim := _commit_smooth(st, true)
	var res := {"crown": crown, "brim": brim}
	_cache[key] = res
	return res


## Ragged ghillie shawl draped over the shoulders (single sheet, double-sided
## material). Torso-node space; longer at the back, frayed hem.
static func ghillie_shawl(segs: int = 48) -> ArrayMesh:
	var key := "ghillie_%d" % segs
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var rows := [
		[0.00, 0.500, 0.080, 0.080, 0.012],
		[0.22, 0.455, 0.175, 0.140, 0.010],
		[0.50, 0.380, 0.258, 0.182, 0.008],
		[0.78, 0.290, 0.272, 0.196, 0.010],
		[1.00, 0.205, 0.268, 0.198, 0.012],
	]
	var rings: Array = []
	for row in rows:
		var v: float = row[0]
		var ring: Array = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var sx := -sin(theta)
			var cz := cos(theta)
			var back := clampf(cz, 0.0, 1.0)
			var front := clampf(-cz, 0.0, 1.0)
			# Hash-based fray: alternating long and short tatters at the hem.
			var hsh := fposmod(sin(float(s % segs) * 12.9898) * 43758.5453, 1.0)
			var lump := 1.0 + (hsh - 0.5) * 0.10 * v
			var y: float = float(row[1]) - back * 0.07 * v * v + front * 0.05 * v * v
			if v >= 0.99:
				y -= hsh * 0.075
			ring.append(Vector3(sx * float(row[2]) * lump, y, cz * float(row[3]) * lump + float(row[4])))
		rings.append({"v": v, "pts": ring})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_closed_loft(st, rings, false, false, false)
	# Burlap tatters: hanging strips off the hem and a layer over the shoulders.
	for layer in [[2, 0.05, 0.09], [3, 0.05, 0.10], [4, 0.07, 0.13]]:
		var ring_pts: Array = rings[int(layer[0])].pts
		for k in segs:
			var hsh := fposmod(sin(float(k * 7 + int(layer[0]) * 31) * 78.233) * 43758.5453, 1.0)
			var base: Vector3 = ring_pts[k]
			var outv := Vector3(base.x, 0.0, base.z - 0.01)
			outv = outv.normalized() if outv.length_squared() > 0.0001 else Vector3.FORWARD
			var tang := Vector3(outv.z, 0.0, -outv.x)
			var length: float = float(layer[1]) + hsh * float(layer[2])
			var w := 0.010 + hsh * 0.008
			var swing := tang * (hsh - 0.5) * 0.03
			var p0 := base + outv * 0.004
			var p1 := p0 + Vector3.DOWN * length * 0.5 + outv * 0.010 + swing * 0.5
			var p2 := p0 + Vector3.DOWN * length + outv * 0.022 + swing
			var pts := [p0, p1, p2]
			var ws := [w, w * 0.85, w * 0.45]
			for j in 2:
				var a0: Vector3 = pts[j] - tang * float(ws[j])
				var a1: Vector3 = pts[j] + tang * float(ws[j])
				var b0: Vector3 = pts[j + 1] - tang * float(ws[j + 1])
				var b1: Vector3 = pts[j + 1] + tang * float(ws[j + 1])
				var v0 := float(j) * 0.5
				var v1 := v0 + 0.5
				_add_tri(st, a0, Vector2(0.0, v0), b0, Vector2(0.0, v1), a1, Vector2(1.0, v0))
				_add_tri(st, a1, Vector2(1.0, v0), b0, Vector2(0.0, v1), b1, Vector2(1.0, v1))
	var mesh := _commit_smooth(st, true)
	_cache[key] = mesh
	return mesh
