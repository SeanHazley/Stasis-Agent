extends RefCounted

## Shared mesh helpers and body builder for the tomb's dead (zombies, and parts of the Warden).

const _HumanMesh := preload("res://scripts/human_mesh.gd")
const _TexGen := preload("res://scripts/tex_gen.gd")
const _EnemyTex := preload("res://scripts/enemy_tex.gd")

static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}

const SKINS: Array[Color] = [
	Color(0.44, 0.50, 0.38), Color(0.50, 0.49, 0.44), Color(0.36, 0.43, 0.40), Color(0.52, 0.45, 0.36),
]
const RAGS: Array[Color] = [
	Color(0.27, 0.23, 0.18), Color(0.20, 0.21, 0.24), Color(0.31, 0.17, 0.14), Color(0.35, 0.33, 0.27),
]


## Tapered tube along a path; radii match the points.
static func tube(path: Array, radii: Array, segs: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := path.size()
	var side := Vector3.ZERO
	var rings: Array = []
	for i in n:
		var a: Vector3 = path[maxi(i - 1, 0)]
		var b: Vector3 = path[mini(i + 1, n - 1)]
		var t := (b - a).normalized()
		if side == Vector3.ZERO:
			side = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT)
		side = (side - t * side.dot(t)).normalized()
		var up := t.cross(side)
		var ring: Array = []
		for k in segs + 1:
			var ang := TAU * float(k) / float(segs)
			var nrm := side * cos(ang) + up * sin(ang)
			ring.append([(path[i] as Vector3) + nrm * float(radii[i]), nrm, Vector2(float(k) / float(segs), float(i) / float(n - 1))])
		rings.append(ring)
	for i in n - 1:
		for k in segs:
			_quad(st, rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k])
	return st.commit()


static func _quad(st: SurfaceTool, a: Array, b: Array, c: Array, d: Array) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)


## Front faces wind clockwise: flip any triangle that disagrees with its normals.
static func _tri(st: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	var g := ((b[0] as Vector3) - (a[0] as Vector3)).cross((c[0] as Vector3) - (a[0] as Vector3))
	var order := [a, c, b] if g.dot(a[1] as Vector3) > 0.0 else [a, b, c]
	for v in order:
		st.set_normal(v[1] as Vector3)
		st.set_uv(v[2] as Vector2)
		st.add_vertex(v[0] as Vector3)


## Torn cloth hanging from a ring at y 0: strips of uneven length.
static func rags(rx: float, rz: float, length: float, strips: int, sd: int) -> ArrayMesh:
	var key := "rags_%.2f_%.2f_%.2f_%d_%d" % [rx, rz, length, strips, sd]
	if _meshes.has(key):
		return _meshes[key] as ArrayMesh
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in strips:
		var a0 := TAU * float(i) / float(strips)
		var a1 := TAU * (float(i) + 1.12) / float(strips)
		var ln := length * rng.randf_range(0.45, 1.0)
		var flare := rng.randf_range(1.05, 1.28)
		var taper := rng.randf_range(0.25, 0.7)
		var prev: Array = []
		for r in 4:
			var v := float(r) / 3.0
			var am := (a0 + a1) * 0.5
			var half := (a1 - a0) * 0.5 * lerpf(1.0, taper, v * v)
			var k := lerpf(1.0, flare, v)
			var row: Array = []
			for s in [-1.0, 1.0]:
				var ang := am + half * float(s)
				var nrm := Vector3(sin(ang), 0.15, cos(ang)).normalized()
				row.append([Vector3(sin(ang) * rx * k, -ln * v + (rng.randf_range(-0.05, 0.03) if r == 3 else 0.0), cos(ang) * rz * k), nrm, Vector2(float(s) * 0.5 + 0.5, v)])
			if not prev.is_empty():
				_quad(st, prev[0], prev[1], row[1], row[0])
			prev = row
	var m := st.commit()
	_meshes[key] = m
	return m


static func cached_tube(key: String, path: Array, radii: Array, segs: int = 8) -> ArrayMesh:
	if not _meshes.has(key):
		_meshes[key] = tube(path, radii, segs)
	return _meshes[key] as ArrayMesh


static func flesh(tint: Color) -> StandardMaterial3D:
	var key := "flesh_" + tint.to_html()
	if not _mats.has(key):
		var m := (_TexGen.human_skin(tint) as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.roughness = 0.82
		_mats[key] = m
	return _mats[key] as StandardMaterial3D


static func rag_mat(tint: Color) -> StandardMaterial3D:
	var key := "rag_" + tint.to_html()
	if not _mats.has(key):
		var m := (_EnemyTex.cloth(tint, 0.95)).duplicate() as StandardMaterial3D
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key] as StandardMaterial3D


static func plain(key: String, col: Color, rough: float = 0.85) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		_mats[key] = m
	return _mats[key] as StandardMaterial3D


## Rotten human on the same joint layout as the soldiers, so walk and death animation carry over.
static func build_zombie(visual: Node3D, ghoul: bool) -> Dictionary:
	var skin_i := randi() % SKINS.size()
	var skin_col: Color = SKINS[skin_i]
	if ghoul:
		skin_col = Color(0.58, 0.55, 0.52)
	var skin := flesh(skin_col)
	var rag := rag_mat(RAGS[randi() % RAGS.size()])
	var bone := plain("bone", Color(0.70, 0.64, 0.50))
	var dark := plain("gore", Color(0.10, 0.035, 0.03), 0.55)
	var thin := 0.80 if ghoul else 0.90
	var out := {}
	for sd in [-1.0, 1.0]:
		var s := float(sd)
		var nm := "Left" if s < 0.0 else "Right"
		var leg := _joint(visual, nm + "Leg", Vector3(s * 0.10, 0.86, 0.0))
		PropUtil.enemy_mesh(leg, _HumanMesh.thigh(20, thin), skin if ghoul else rag)
		var shin := _joint(leg, nm + "Shin", Vector3(0.0, -0.41, 0.0))
		var sp: Dictionary = _HumanMesh.shin_and_kneepad(20, thin * 0.86)
		PropUtil.enemy_mesh(shin, sp.shin, skin)
		if not ghoul:
			PropUtil.enemy_mesh(shin, rags(0.066, 0.072, 0.24, 7, 11 + int(s)), rag, Vector3(0.0, 0.03, 0.0))
		PropUtil.enemy_block(shin, Vector3(0.075, 0.06, 0.20), Vector3(0.0, -0.412, -0.045), skin, 0.022, 0.018)
		for t in 4:
			PropUtil.enemy_block(shin, Vector3(0.016, 0.022, 0.045), Vector3(-0.027 + 0.018 * float(t), -0.425, -0.155), skin, 0.006, 0.006)
		out[nm.to_lower() + "_leg"] = leg
		out[nm.to_lower() + "_shin"] = shin

	var torso := _joint(visual, "Torso", Vector3(0.0, 0.98, 0.0))
	var tm := PropUtil.enemy_mesh(torso, _HumanMesh.human_torso(28, false), skin)
	tm.scale = Vector3(0.93, 1.0, 0.86 if ghoul else 0.92)
	# Torn-open side: gore behind bare ribs.
	var wound := SphereMesh.new()
	wound.radius = 0.095
	wound.height = 0.19
	var wmi := PropUtil.enemy_mesh(torso, wound, dark, Vector3(-0.062, 0.235, -0.062))
	wmi.scale = Vector3(1.0, 1.25, 0.72)
	for i in 5:
		var y := 0.15 + float(i) * 0.042
		var rx := 0.150 + 0.004 * float(i)
		var pts: Array = []
		for k in 6:
			var a := lerpf(0.12, 1.55, float(k) / 5.0)
			pts.append(Vector3(-sin(a) * rx, y + 0.018 * float(k) / 5.0, -cos(a) * 0.137))
		PropUtil.enemy_mesh(torso, cached_tube("zrib_%d" % i, pts, [0.006, 0.009, 0.009, 0.009, 0.008, 0.006], 6), bone)
	PropUtil.enemy_mesh(torso, rags(0.150, 0.118, 0.34, 11, 5), rag, Vector3(0.0, 0.03, 0.0))
	if not ghoul:
		# What is left of a burial shroud over the shoulders.
		PropUtil.enemy_mesh(torso, rags(0.172, 0.118, 0.30, 10, 23), rag, Vector3(0.0, 0.415, 0.0))
		PropUtil.enemy_mesh(torso, _HumanMesh.enemy_gaiter(1.0), rag)

	for sd in [-1.0, 1.0]:
		var s := float(sd)
		var nm := "Left" if s < 0.0 else "Right"
		var arm := _joint(torso, nm + "Arm", Vector3(s * 0.185, 0.375, 0.0))
		var um := PropUtil.enemy_mesh(arm, _HumanMesh.upper_arm(20, false), skin)
		um.scale = Vector3(0.84, 1.0, 0.84)
		if not ghoul:
			PropUtil.enemy_mesh(arm, rags(0.060, 0.064, 0.20, 6, 31 + int(s)), rag, Vector3(0.0, 0.0, 0.0))
		var fore := _joint(arm, nm + "Forearm", Vector3(0.0, -0.27, 0.0))
		var fm := PropUtil.enemy_mesh(fore, _HumanMesh.forearm(20, false), skin)
		fm.scale = Vector3(0.84, 1.0, 0.84)
		_hand(fore, Vector3(0.0, -0.245, 0.0), skin, bone)
		out[nm.to_lower() + "_arm"] = arm
		out[nm.to_lower() + "_forearm"] = fore

	var head := _joint(visual, "Head", Vector3(0.0, 1.60, -0.015))
	var fkey := "face_" + skin_col.to_html()
	if not _mats.has(fkey):
		_mats[fkey] = _TexGen.human_face(skin_col)
	PropUtil.enemy_mesh(head, _HumanMesh.head_and_neck(28), _mats[fkey] as Material)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(0.62, 1.0, 0.72)
	var socket := SphereMesh.new()
	socket.radius = 0.020
	socket.height = 0.034
	var eye := SphereMesh.new()
	eye.radius = 0.0095
	eye.height = 0.019
	for sx in [-1.0, 1.0]:
		PropUtil.enemy_mesh(head, socket, dark, Vector3(float(sx) * 0.034, 0.040, -0.083), Vector3.ZERO, "", false)
		PropUtil.enemy_mesh(head, eye, eye_mat, Vector3(float(sx) * 0.034, 0.040, -0.099), Vector3.ZERO, "", false)
	# Slack jaw.
	var maw := SphereMesh.new()
	maw.radius = 0.030
	maw.height = 0.06
	var mm := PropUtil.enemy_mesh(head, maw, dark, Vector3(0.0, -0.052, -0.080), Vector3.ZERO, "", false)
	mm.scale = Vector3(1.0, 1.05, 0.75)
	for i in 6:
		for row in [-1.0, 1.0]:
			if (i * 3 + int(row)) % 5 == 0:
				continue
			PropUtil.enemy_block(head, Vector3(0.0065, 0.012, 0.006), Vector3(-0.0185 + 0.0074 * float(i), -0.052 + 0.021 * float(row), -0.099), bone, 0.002, 0.002)
	if not ghoul and randf() < 0.7:
		PropUtil.enemy_mesh(head, rags(0.088, 0.104, 0.19, 9, 41), plain("hair", Color(0.13, 0.12, 0.10), 0.95), Vector3(0.0, 0.098, 0.022), Vector3(-26.0, 0.0, 0.0))
	out["torso"] = torso
	out["head"] = head
	out["visor_mat"] = eye_mat
	return out


static func _hand(fore: Node3D, at: Vector3, skin: Material, nail: Material) -> void:
	PropUtil.enemy_block(fore, Vector3(0.030, 0.085, 0.072), at + Vector3(0.0, -0.04, 0.0), skin, 0.012, 0.012)
	for f in 4:
		var z := -0.028 + 0.019 * float(f)
		var ln := 0.082 - 0.008 * absf(float(f) - 1.4)
		var key := "zfinger_%d" % f
		PropUtil.enemy_mesh(fore, cached_tube(key, [Vector3(0.0, 0.0, 0.0), Vector3(0.004, -ln * 0.5, -0.004), Vector3(0.002, -ln, -0.024)], [0.0095, 0.0085, 0.006], 7), skin, at + Vector3(0.0, -0.075, z))
		PropUtil.enemy_mesh(fore, cached_tube("znail", [Vector3.ZERO, Vector3(0.0, -0.016, -0.010), Vector3(0.0, -0.024, -0.024)], [0.006, 0.004, 0.0005], 6), nail, at + Vector3(0.002, -0.075 - ln, z - 0.024))
	PropUtil.enemy_mesh(fore, cached_tube("zthumb", [Vector3.ZERO, Vector3(0.0, -0.035, -0.022), Vector3(0.0, -0.062, -0.030)], [0.011, 0.009, 0.005], 7), skin, at + Vector3(0.0, -0.022, -0.034))


static func _joint(parent: Node3D, nm: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = pos
	parent.add_child(n)
	return n
