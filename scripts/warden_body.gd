extends RefCounted

## Builds the Hollow Warden: a lanky half-gargoyle, half-corpse about five metres tall, with
## a furnace burning behind its ribs. Everything hangs off named joints the boss script poses.
## Faces -z. Sizes are in metres.

const _Undead := preload("res://scripts/undead_mesh.gd")
const _HumanMesh := preload("res://scripts/human_mesh.gd")
const _TexGen := preload("res://scripts/tex_gen.gd")


static func build(visual: Node3D) -> Dictionary:
	var hide := _TexGen.concrete_wall(Color(0.40, 0.39, 0.36))
	hide.uv1_scale = Vector3.ONE * 0.9
	hide.uv1_triplanar = true
	hide.roughness = 0.9
	var dark := _TexGen.concrete_wall(Color(0.21, 0.20, 0.20))
	dark.uv1_scale = Vector3.ONE * 0.9
	var bone := _Undead.plain("warden_bone", Color(0.67, 0.61, 0.47))
	var horn := _Undead.plain("warden_horn", Color(0.13, 0.11, 0.10), 0.6)
	var gore := _Undead.plain("warden_gore", Color(0.11, 0.035, 0.025), 0.6)
	var rag := _Undead.rag_mat(Color(0.24, 0.12, 0.10))
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color(0.16, 0.14, 0.13)
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.36, 0.07)
	ember.emission_energy_multiplier = 0.0
	var eyes := StandardMaterial3D.new()
	eyes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eyes.albedo_color = Color(0.1, 0.09, 0.08)
	var membrane := StandardMaterial3D.new()
	membrane.albedo_color = Color(0.25, 0.12, 0.10)
	membrane.roughness = 0.85
	membrane.cull_mode = BaseMaterial3D.CULL_DISABLED
	membrane.backlight_enabled = true
	membrane.backlight = Color(0.45, 0.13, 0.05)
	var o := {"ember": ember, "eyes": eyes}

	# Digitigrade legs: thigh forward, shin back, long foot.
	for sd in [-1.0, 1.0]:
		var s := float(sd)
		var nm := "l" if s < 0.0 else "r"
		var leg := _Undead._joint(visual, nm + "_leg", Vector3(s * 0.36, 2.30, 0.25))
		_loft(leg, [[0.12, 0.10, 0.12, 0.0], [0.0, 0.20, 0.25, 0.0], [-0.30, 0.20, 0.25, -0.02], [-0.75, 0.13, 0.16, 0.0], [-1.08, 0.095, 0.11, 0.0], [-1.18, 0.125, 0.135, -0.02], [-1.27, 0.06, 0.07, 0.0]], hide)
		_tube(leg, [Vector3(s * 0.10, -0.95, -0.10), Vector3(s * 0.06, -1.18, -0.20), Vector3(s * 0.04, -1.30, -0.34)], [0.07, 0.06, 0.005], horn)
		var shin := _Undead._joint(leg, nm + "_shin", Vector3(0.0, -1.17, 0.0))
		_loft(shin, [[0.10, 0.06, 0.06, 0.0], [0.0, 0.11, 0.12, 0.0], [-0.28, 0.105, 0.15, 0.05], [-0.65, 0.062, 0.08, 0.02], [-1.02, 0.055, 0.062, 0.0], [-1.12, 0.085, 0.085, 0.0], [-1.18, 0.04, 0.04, 0.0]], hide)
		_tube(shin, [Vector3(0.0, -0.05, -0.10), Vector3(0.0, -0.4, -0.085), Vector3(0.0, -0.95, -0.05)], [0.02, 0.03, 0.015], bone)
		_tube(shin, [Vector3(0.0, -1.06, 0.05), Vector3(0.0, -1.02, 0.22), Vector3(0.0, -0.90, 0.36)], [0.05, 0.035, 0.004], horn)
		var foot := _Undead._joint(shin, nm + "_foot", Vector3(0.0, -1.12, 0.0))
		_loft(foot, [[0.05, 0.05, 0.05, 0.0], [0.0, 0.075, 0.08, 0.0], [-0.25, 0.07, 0.07, -0.02], [-0.36, 0.12, 0.13, -0.05], [-0.42, 0.11, 0.12, -0.05]], hide)
		for t in 3:
			var x := (float(t) - 1.0) * 0.13
			_tube(foot, [Vector3(x * 0.5, -0.33, -0.08), Vector3(x, -0.30, -0.26), Vector3(x * 1.35, -0.38, -0.42)], [0.065, 0.055, 0.04], hide)
			_tube(foot, [Vector3(x * 1.35, -0.36, -0.40), Vector3(x * 1.5, -0.34, -0.52), Vector3(x * 1.6, -0.42, -0.64)], [0.042, 0.032, 0.003], horn)
		o[nm + "_leg"] = leg
		o[nm + "_shin"] = shin
		o[nm + "_foot"] = foot

	var torso := _Undead._joint(visual, "torso", Vector3(0.0, 2.30, 0.25))
	o["torso"] = torso
	_loft(torso, [[-0.22, 0.10, 0.10, 0.02], [-0.10, 0.33, 0.22, 0.02], [0.08, 0.40, 0.25, 0.02], [0.24, 0.27, 0.18, 0.04], [0.42, 0.17, 0.14, 0.07], [0.72, 0.17, 0.14, 0.09], [0.86, 0.26, 0.15, 0.08]], hide)
	# Vertebrae showing through the starved waist, and spines up the back.
	for i in 5:
		_ball(torso, 0.075, Vector3(0.0, 0.26 + 0.12 * float(i), -0.06 - 0.008 * float(i)), bone, Vector3(1.25, 0.8, 0.9))
	for i in 7:
		var y := 0.35 + 0.22 * float(i)
		var ln := 0.20 + 0.16 * sin(PI * float(i) / 6.0)
		var zb := 0.18 + 0.20 * sin(PI * clampf(float(i) / 6.0, 0.0, 1.0))
		_tube(torso, [Vector3(0.0, y, zb), Vector3(0.0, y + 0.03, zb + ln * 0.6), Vector3(0.0, y + 0.13, zb + ln)], [0.07, 0.045, 0.004], horn)
	# Furnace heart, back shell, open ribs.
	_ball(torso, 0.30, Vector3(0.0, 1.17, -0.02), ember, Vector3(0.95, 1.25, 0.72))
	_put(torso, _HumanMesh.arc_plate("warden_back", 0.69, 1.31, [[0.0, 0.76, 0.30, 0.22, 0.05], [0.25, 0.95, 0.47, 0.32, 0.04], [0.6, 1.30, 0.55, 0.38, 0.03], [1.0, 1.66, 0.52, 0.33, 0.04]], 0.05, 26, true), hide)
	for i in 7:
		var y := 0.82 + 0.115 * float(i)
		var k := sin(PI * (0.22 + 0.62 * float(i) / 6.0))
		var rx := 0.22 + 0.33 * k
		var rz := 0.18 + 0.22 * k
		for sx in [-1.0, 1.0]:
			var pts: Array = []
			for q in 8:
				var a := lerpf(1.95, 0.13 if i > 1 else 0.55, float(q) / 7.0)
				pts.append(Vector3(float(sx) * sin(a) * rx, y - 0.10 * sin(PI * 0.5 * float(q) / 7.0), 0.03 - cos(a) * rz))
			_tube(torso, pts, [0.03, 0.036, 0.036, 0.034, 0.032, 0.030, 0.026, 0.020], bone, 7)
	_tube(torso, [Vector3(0.0, 0.86, -0.37), Vector3(0.0, 1.15, -0.41), Vector3(0.0, 1.50, -0.33)], [0.025, 0.045, 0.06], bone)
	# Shoulder girdle and neck root.
	_loft(torso, [[1.44, 0.30, 0.20, 0.03], [1.54, 0.62, 0.27, 0.03], [1.66, 0.76, 0.27, 0.03], [1.78, 0.50, 0.24, 0.02], [1.90, 0.20, 0.19, -0.02], [1.97, 0.08, 0.08, -0.03]], hide)
	for sx in [-1.0, 1.0]:
		var s := float(sx)
		_tube(torso, [Vector3(s * 0.62, 1.70, 0.02), Vector3(s * 0.78, 1.95, 0.08), Vector3(s * 0.80, 2.18, 0.20)], [0.12, 0.07, 0.004], horn)
		_tube(torso, [Vector3(s * 0.46, 1.74, 0.06), Vector3(s * 0.55, 1.93, 0.13), Vector3(s * 0.56, 2.07, 0.22)], [0.09, 0.05, 0.004], horn)
		# Light bleeding through cracks in the hide.
		_tube(torso, [Vector3(s * 0.16, 1.50, -0.225), Vector3(s * 0.30, 1.60, -0.240), Vector3(s * 0.38, 1.57, -0.235), Vector3(s * 0.56, 1.66, -0.185)], [0.006, 0.016, 0.012, 0.003], ember, 6)
	_put(torso, _Undead.rags(0.40, 0.26, 1.15, 13, 77), rag, Vector3(0.0, 0.10, 0.02))
	_put(torso, _Undead.rags(0.42, 0.28, 0.55, 11, 78), rag, Vector3(0.0, 0.13, 0.02))

	var neck := _Undead._joint(torso, "neck", Vector3(0.0, 1.82, -0.06))
	o["neck"] = neck
	_loft(neck, [[-0.12, 0.10, 0.10, 0.0], [0.0, 0.155, 0.165, 0.0], [0.25, 0.10, 0.115, 0.0], [0.48, 0.095, 0.11, 0.0], [0.58, 0.05, 0.06, 0.0]], hide)
	for i in 3:
		_ball(neck, 0.05, Vector3(0.0, 0.10 + 0.15 * float(i), 0.13), bone, Vector3(0.9, 0.8, 1.2))
	for sx in [-1.0, 1.0]:
		_tube(neck, [Vector3(float(sx) * 0.12, 0.0, -0.10), Vector3(float(sx) * 0.09, 0.25, -0.10), Vector3(float(sx) * 0.05, 0.46, -0.05)], [0.02, 0.026, 0.015], dark, 6)

	# Head: a long bat-like skull, all jaw.
	var head := _Undead._joint(neck, "head", Vector3(0.0, 0.52, -0.02))
	o["head"] = head
	var skull := _ball(head, 0.23, Vector3(0.0, 0.16, 0.0), hide, Vector3(0.88, 1.0, 1.18))
	skull.name = "Skull"
	_loft_z(head, [[-0.05, 0.185, 0.13], [0.16, 0.165, 0.115], [0.34, 0.12, 0.085], [0.47, 0.095, 0.062], [0.53, 0.04, 0.03]], Vector3(0.0, 0.10, 0.0), hide)
	for sx in [-1.0, 1.0]:
		var s := float(sx)
		_tube(head, [Vector3(s * 0.02, 0.26, -0.24), Vector3(s * 0.12, 0.27, -0.225), Vector3(s * 0.21, 0.20, -0.10)], [0.035, 0.055, 0.035], dark)
		_ball(head, 0.055, Vector3(s * 0.105, 0.185, -0.205), gore, Vector3(1.1, 0.8, 0.8))
		_ball(head, 0.034, Vector3(s * 0.108, 0.185, -0.235), eyes, Vector3(1.2, 0.75, 0.8))
		_ball(head, 0.018, Vector3(s * 0.035, 0.145, -0.505), gore, Vector3(0.8, 1.2, 1.0))
		# Horns sweep back, then up. The left one is snapped off.
		if s > 0.0:
			_tube(head, [Vector3(s * 0.13, 0.30, 0.0), Vector3(s * 0.30, 0.48, 0.10), Vector3(s * 0.40, 0.72, 0.30), Vector3(s * 0.34, 1.02, 0.42), Vector3(s * 0.22, 1.22, 0.36)], [0.085, 0.075, 0.058, 0.034, 0.003], horn, 10)
		else:
			_tube(head, [Vector3(s * 0.13, 0.30, 0.0), Vector3(s * 0.30, 0.48, 0.10), Vector3(s * 0.38, 0.62, 0.20), Vector3(s * 0.39, 0.66, 0.23)], [0.085, 0.075, 0.064, 0.02], horn, 10)
		_tube(head, [Vector3(s * 0.19, 0.16, 0.04), Vector3(s * 0.36, 0.24, 0.14), Vector3(s * 0.50, 0.38, 0.26)], [0.075, 0.05, 0.003], hide, 7).scale = Vector3(1.0, 1.0, 1.0)
		for i in 5:
			var z := -0.20 - 0.065 * float(i)
			var w := lerpf(0.115, 0.070, float(i) / 4.0)
			var tl := 0.13 if i == 4 else 0.075
			_tube(head, [Vector3(s * w, 0.045, z), Vector3(s * w * 1.02, 0.045 - tl * 0.6, z - 0.006), Vector3(s * w * 0.95, 0.045 - tl, z + 0.008)], [0.018, 0.013, 0.001], bone, 6)
	_ball(head, 0.10, Vector3(0.0, 0.03, -0.19), gore, Vector3(1.0, 0.6, 1.9))
	var jaw := _Undead._joint(head, "jaw", Vector3(0.0, 0.03, -0.02))
	o["jaw"] = jaw
	_loft_z(jaw, [[-0.02, 0.135, 0.05], [0.18, 0.125, 0.045], [0.36, 0.090, 0.036], [0.46, 0.03, 0.02]], Vector3(0.0, -0.05, 0.0), hide)
	for sx in [-1.0, 1.0]:
		for i in 4:
			var z := -0.20 - 0.07 * float(i)
			var w := lerpf(0.10, 0.06, float(i) / 3.0)
			_tube(jaw, [Vector3(float(sx) * w, -0.03, z), Vector3(float(sx) * w, 0.03, z), Vector3(float(sx) * w * 0.95, 0.065, z + 0.01)], [0.016, 0.012, 0.001], bone, 6)
	var throat := _ball(jaw, 0.07, Vector3(0.0, 0.0, -0.12), ember, Vector3(1.0, 0.45, 1.5))
	throat.name = "Throat"

	# Arms far too long for it, ending in hooked hands.
	for sd in [-1.0, 1.0]:
		var s := float(sd)
		var nm := "l" if s < 0.0 else "r"
		var arm := _Undead._joint(torso, nm + "_arm", Vector3(s * 0.72, 1.64, 0.02))
		_loft(arm, [[0.13, 0.05, 0.06, 0.0], [0.04, 0.16, 0.17, 0.0], [-0.15, 0.145, 0.155, 0.0], [-0.55, 0.095, 0.11, -0.01], [-1.02, 0.068, 0.075, 0.0], [-1.22, 0.095, 0.10, 0.0], [-1.32, 0.045, 0.05, 0.0]], hide)
		_tube(arm, [Vector3(0.0, -1.18, 0.07), Vector3(0.0, -1.20, 0.22), Vector3(0.0, -1.12, 0.36)], [0.055, 0.035, 0.003], horn)
		var fore := _Undead._joint(arm, nm + "_fore", Vector3(0.0, -1.22, 0.0))
		_loft(fore, [[0.08, 0.045, 0.05, 0.0], [0.0, 0.088, 0.095, 0.0], [-0.28, 0.098, 0.11, 0.0], [-0.80, 0.062, 0.062, 0.0], [-1.20, 0.056, 0.056, 0.0], [-1.30, 0.04, 0.04, 0.0]], hide)
		_tube(fore, [Vector3(s * 0.07, -0.25, -0.075), Vector3(s * 0.055, -0.6, -0.070), Vector3(s * 0.03, -0.85, -0.056), Vector3(s * 0.045, -1.1, -0.035)], [0.004, 0.015, 0.010, 0.003], ember, 6)
		# A broken manacle.
		var cuff := TorusMesh.new()
		cuff.inner_radius = 0.075
		cuff.outer_radius = 0.125
		cuff.material = horn
		_put(fore, cuff, horn, Vector3(0.0, -1.10, 0.0))
		for l in 4:
			var link := TorusMesh.new()
			link.inner_radius = 0.022
			link.outer_radius = 0.048
			var lk := _put(fore, link, horn, Vector3(s * 0.12, -1.16 - 0.075 * float(l), 0.0))
			lk.rotation = Vector3(PI * 0.5, PI * 0.5 * float(l % 2), 0.0)
		var hand := _Undead._joint(fore, nm + "_hand", Vector3(0.0, -1.28, 0.0))
		_loft(hand, [[0.05, 0.03, 0.04, 0.0], [0.0, 0.05, 0.075, 0.0], [-0.16, 0.05, 0.13, 0.0], [-0.26, 0.04, 0.12, 0.0]], hide)
		for f in 4:
			var z := -0.10 + 0.068 * float(f)
			_tube(hand, [Vector3(0.0, -0.22, z), Vector3(s * 0.05, -0.42, z * 1.35), Vector3(s * 0.01, -0.62, z * 1.55)], [0.038, 0.034, 0.026], hide, 7)
			_tube(hand, [Vector3(s * 0.01, -0.60, z * 1.55), Vector3(-s * 0.05, -0.74, z * 1.65), Vector3(-s * 0.16, -0.86, z * 1.65)], [0.030, 0.022, 0.002], horn, 7)
		_tube(hand, [Vector3(0.0, -0.06, -0.10), Vector3(-s * 0.06, -0.20, -0.21), Vector3(-s * 0.10, -0.36, -0.24)], [0.036, 0.03, 0.022], hide, 7)
		_tube(hand, [Vector3(-s * 0.10, -0.34, -0.24), Vector3(-s * 0.15, -0.44, -0.24), Vector3(-s * 0.23, -0.52, -0.22)], [0.024, 0.017, 0.002], horn, 7)
		o[nm + "_arm"] = arm
		o[nm + "_fore"] = fore
		o[nm + "_hand"] = hand

	for sd in [-1.0, 1.0]:
		var s := float(sd)
		var wing := _Undead._joint(torso, ("l" if s < 0.0 else "r") + "_wing", Vector3(s * 0.30, 1.52, 0.34))
		_wing(wing, s, hide, horn, membrane)
		o[("l" if s < 0.0 else "r") + "_wing"] = wing

	# Tail.
	var tail: Array[Node3D] = []
	var par: Node3D = torso
	for i in 7:
		var j := _Undead._joint(par, "tail%d" % i, Vector3(0.0, 0.0, 0.18) if i == 0 else Vector3(0.0, 0.0, 0.38))
		var r0 := 0.13 * (1.0 - float(i) / 7.6)
		var r1 := 0.13 * (1.0 - float(i + 1) / 7.6)
		_tube(j, [Vector3.ZERO, Vector3(0.0, 0.0, 0.2), Vector3(0.0, 0.0, 0.41)], [r0, (r0 + r1) * 0.5, r1], hide)
		if i > 0:
			_tube(j, [Vector3(0.0, r0 * 0.6, 0.05), Vector3(0.0, r0 + 0.07, 0.10), Vector3(0.0, r0 + 0.12, 0.20)], [0.03, 0.02, 0.002], horn, 6)
		if i == 6:
			_tube(j, [Vector3(0.0, 0.0, 0.38), Vector3(0.0, 0.05, 0.55), Vector3(0.0, 0.16, 0.74)], [0.05, 0.06, 0.003], horn)
		tail.append(j)
		par = j
	o["tail"] = tail

	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.45, 0.14)
	glow.light_energy = 0.0
	glow.omni_range = 9.0
	glow.position = Vector3(0.0, 1.15, -0.75)
	torso.add_child(glow)
	o["glow"] = glow
	return o


static func _put(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	return PropUtil.enemy_mesh(parent, mesh, mat, pos)


static func _tube(parent: Node3D, path: Array, radii: Array, mat: Material, segs: int = 9) -> MeshInstance3D:
	return _put(parent, _Undead.tube(path, radii, segs), mat)


static func _ball(parent: Node3D, r: float, pos: Vector3, mat: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 22
	m.rings = 12
	var mi := _put(parent, m, mat, pos)
	mi.scale = sc
	return mi


## Vertical limb: rows of [y, radius x, radius z, z offset], top to bottom or bottom to top.
static func _loft(parent: Node3D, rows: Array, mat: Material) -> void:
	var r := rows.duplicate()
	if float(r[0][0]) < float(r[r.size() - 1][0]):
		r.reverse()
	var st: Array = []
	for i in r.size():
		st.append([float(i) / float(r.size() - 1), r[i][0], r[i][1], r[i][2], r[i][3]])
	_put(parent, _HumanMesh._loft_elliptical_profile(st, 20, 0.02), mat)


## Snout-style loft along -z: rows of [distance forward, half width, half height].
static func _loft_z(parent: Node3D, rows: Array, at: Vector3, mat: Material) -> void:
	var st: Array = []
	for i in rows.size():
		st.append([float(i) / float(rows.size() - 1), -float(rows[i][0]), rows[i][1], rows[i][2], 0.0])
	# Loft runs down -y; tip it to run down -z.
	var mi := _put(parent, _HumanMesh._loft_elliptical_profile(st, 20, 0.0), mat, at)
	mi.rotation.x = PI * 0.5


## Tattered bat wing, built spread open in the joint's XY plane.
static func _wing(w: Node3D, s: float, hide: Material, horn: Material, membrane: Material) -> void:
	var elbow := Vector3(s * 0.95, 0.80, 0.0)
	var wrist := Vector3(s * 1.55, 2.05, 0.0)
	var tips: Array[Vector3] = [Vector3(s * 3.75, 1.70, 0.05), Vector3(s * 3.35, 0.05, 0.12), Vector3(s * 2.25, -1.15, 0.12), Vector3(s * 0.95, -1.55, 0.06)]
	_tube(w, [Vector3.ZERO, elbow * 0.5 + Vector3(0.0, 0.05, 0.0), elbow], [0.11, 0.08, 0.075], hide)
	_tube(w, [elbow, (elbow + wrist) * 0.5, wrist], [0.075, 0.055, 0.06], hide)
	_tube(w, [wrist, wrist + Vector3(s * 0.05, 0.22, 0.0), wrist + Vector3(s * -0.10, 0.44, 0.0)], [0.05, 0.035, 0.003], horn)
	for i in tips.size():
		var mid := wrist.lerp(tips[i], 0.5) + Vector3(s * 0.12, 0.14, 0.03)
		_tube(w, [wrist, mid, tips[i]], [0.05, 0.034, 0.008], hide, 7)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 if s > 0.0 else 9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sectors: Array = [[wrist, tips[0], wrist, tips[1]], [wrist, tips[1], wrist, tips[2]], [wrist, tips[2], wrist, tips[3]], [elbow, tips[3], Vector3.ZERO, Vector3(s * 0.05, -0.95, 0.0)]]
	for sec in sectors:
		var nu := 7
		var nv := 6
		var grid: Array = []
		for v in nv + 1:
			var fv := float(v) / float(nv)
			var row: Array = []
			var a: Vector3 = (sec[0] as Vector3).lerp(sec[2] as Vector3, fv)
			var b: Vector3 = (sec[1] as Vector3).lerp(sec[3] as Vector3, fv)
			var cut := 1.0 - 0.26 * sin(PI * fv) - (rng.randf_range(0.0, 0.12) if v > 0 and v < nv else 0.0)
			for u in nu + 1:
				var fu := float(u) / float(nu) * cut
				var p := a.lerp(b, fu)
				p += Vector3(s * 0.12, 0.14, 0.03) * sin(PI * fu) * (1.0 - fv if fv > 0.5 else 1.0) * 0.6
				p.z += 0.20 * sin(PI * fv) * fu
				row.append([p, Vector3(0.0, 0.0, 1.0), Vector2(fu, fv)])
			grid.append(row)
		for v in nv:
			for u in nu:
				# Moth-eaten towards the trailing edge.
				if u > 2 and rng.randf() < 0.10:
					continue
				_Undead._quad(st, grid[v][u], grid[v][u + 1], grid[v + 1][u + 1], grid[v + 1][u])
	st.generate_normals()
	_put(w, st.commit(), membrane)
