extends RefCounted

## Dresses the plain gun bodies from PropUtil: small machined details on every gun, plus the
## parts fitted on the loadout screen (muzzle, magazine, sight, handling, finish).
## Barrels run along local -Z; the grip hangs at the origin.

const _TexGen := preload("res://scripts/tex_gen.gd")

const DARK := Color(0.11, 0.12, 0.135)
const MID := Color(0.17, 0.185, 0.21)
const RUBBER := Color(0.095, 0.095, 0.10)

## tip: barrel end. r: barrel radius. rail: top surface (y) and centre (z) for sights.
## mag: magazine centre, size and lean. guard: trigger guard centre. under: forend underside.
const SHAPE := {
	"pistol": {"tip": Vector3(0, 0.022, -0.215), "r": 0.011, "rail": Vector2(0.043, 0.015), "mag": Vector3(0, -0.118, 0.045), "mag_size": Vector3(0.030, 0.014, 0.040), "lean": -16.0, "guard": Vector3(0, -0.020, -0.026), "under": Vector3(0, -0.012, -0.075), "body_w": 0.040},
	"magnum": {"tip": Vector3(0, 0.028, -0.30), "r": 0.015, "rail": Vector2(0.057, -0.10), "mag": Vector3(0, -0.13, 0.056), "mag_size": Vector3(0.034, 0.014, 0.044), "lean": -18.0, "guard": Vector3(0, -0.020, -0.022), "under": Vector3(0, 0.006, -0.17), "body_w": 0.044},
	"smg": {"tip": Vector3(0, 0.022, -0.32), "r": 0.019, "rail": Vector2(0.066, -0.05), "mag": Vector3(0, -0.150, -0.085), "mag_size": Vector3(0.031, 0.030, 0.037), "lean": 0.0, "guard": Vector3(0, -0.024, -0.034), "under": Vector3(0, -0.011, -0.145), "body_w": 0.050},
	"shotgun": {"tip": Vector3(0, 0.036, -0.49), "r": 0.016, "rail": Vector2(0.055, -0.04), "mag": Vector3(0, 0.004, -0.40), "mag_size": Vector3(0.026, 0.026, 0.05), "lean": 0.0, "guard": Vector3(0, -0.024, -0.012), "under": Vector3(0, -0.025, -0.25), "body_w": 0.054},
	"rifle": {"tip": Vector3(0, 0.024, -0.57), "r": 0.013, "rail": Vector2(0.068, -0.05), "mag": Vector3(0, -0.112, -0.093), "mag_size": Vector3(0.034, 0.012, 0.066), "lean": 0.0, "guard": Vector3(0, -0.024, -0.024), "under": Vector3(0, -0.001, -0.30), "body_w": 0.050},
	"coilgun": {"tip": Vector3(0, 0.028, -0.51), "r": 0.016, "rail": Vector2(0.062, -0.03), "mag": Vector3(0, -0.060, -0.10), "mag_size": Vector3(0.036, 0.095, 0.060), "lean": 8.0, "guard": Vector3(0, -0.026, -0.020), "under": Vector3(0, 0.001, -0.24), "body_w": 0.054},
}


static func dress(gun: Node3D, weapon_id: String, fit: Dictionary) -> void:
	if not SHAPE.has(weapon_id):
		return
	var sh: Dictionary = SHAPE[weapon_id]
	var dark := _TexGen.gunmetal(DARK, 0.75, 0.45)
	var mid := _TexGen.gunmetal(MID, 0.75, 0.45)
	var rubber := _TexGen.armor(RUBBER, 0.88, 0.05)
	_details(gun, weapon_id, sh, dark, mid, rubber)
	var finish: Dictionary = WeaponCatalog.PARTS.get(WeaponCatalog.part_in(weapon_id, "finish", fit), {})
	if finish.has("tint"):
		_tint(gun, finish["tint"] as Color)
	_magazine(gun, weapon_id, sh, WeaponCatalog.part_in(weapon_id, "mag", fit), dark, mid)
	_sight(gun, weapon_id, sh, WeaponCatalog.part_in(weapon_id, "sight", fit), dark, mid)
	_handling(gun, sh, WeaponCatalog.part_in(weapon_id, "grip", fit), dark, rubber)
	_muzzle(gun, sh, WeaponCatalog.part_in(weapon_id, "muzzle", fit), dark, mid)
	_fine_grain(gun)


## The shared metal and leather textures are sized for bodies and walls; on something this
## small the grain has to be much finer or steel reads as wood.
static func _fine_grain(gun: Node3D) -> void:
	for c in gun.get_children():
		if c is MeshInstance3D:
			var mat := (c as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
			if mat and mat.uv1_triplanar and mat.uv1_scale.x < 10.0:
				mat.uv1_scale *= 5.0
				mat.normal_scale *= 0.5


static func _box(gun: Node3D, size: Vector3, pos: Vector3, mat: Material, pitch := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees.x = pitch
	gun.add_child(mi)
	return mi


## A cylinder along the barrel (or upright).
static func _tube(gun: Node3D, r: float, length: float, pos: Vector3, mat: Material, upright := false, r2 := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r if r2 < 0.0 else r2
	mesh.height = length
	mesh.radial_segments = 28
	mesh.rings = 1
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	if not upright:
		mi.rotation_degrees.x = -90.0
	gun.add_child(mi)
	return mi


static func _glow(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.8
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


static func _tint(gun: Node3D, tint: Color) -> void:
	for c in gun.get_children():
		if not (c is MeshInstance3D):
			continue
		var mat := (c as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
		# Metal only: grips, stocks and glowing parts keep their own look.
		if mat == null or mat.metallic < 0.4 or mat.emission_enabled:
			continue
		var shade := clampf(mat.albedo_color.get_luminance() / 0.24, 0.75, 1.12)
		(c as MeshInstance3D).mesh.surface_set_material(0, _TexGen.gunmetal(Color(tint.r * shade, tint.g * shade, tint.b * shade), 0.75, 0.45))


static func _rail(gun: Node3D, y: float, z0: float, z1: float, w: float, mat: Material) -> void:
	_box(gun, Vector3(w, 0.005, absf(z1 - z0)), Vector3(0.0, y, (z0 + z1) * 0.5), mat)
	var n := int(absf(z1 - z0) / 0.018)
	for i in n:
		_box(gun, Vector3(w, 0.005, 0.009), Vector3(0.0, y + 0.0045, minf(z0, z1) + 0.009 + 0.018 * float(i)), mat)


static func _details(gun: Node3D, wid: String, sh: Dictionary, dark: Material, mid: Material, rubber: Material) -> void:
	# Trigger and guard.
	var g: Vector3 = sh["guard"]
	_box(gun, Vector3(0.009, 0.005, 0.056), g + Vector3(0.0, -0.018, 0.0), dark)
	_box(gun, Vector3(0.009, 0.024, 0.005), g + Vector3(0.0, -0.008, -0.027), dark, -12.0)
	_box(gun, Vector3(0.006, 0.020, 0.006), g + Vector3(0.0, -0.004, 0.004), mid, 16.0)
	var hw := float(sh["body_w"]) * 0.5
	match wid:
		"pistol":
			for i in 5:
				for s: float in [-1.0, 1.0]:
					_box(gun, Vector3(0.0025, 0.024, 0.0035), Vector3(s * 0.0205, 0.027, 0.030 + 0.008 * float(i)), dark, 8.0)
			_box(gun, Vector3(0.003, 0.013, 0.036), Vector3(0.0196, 0.034, -0.045), dark)
			_box(gun, Vector3(0.032, 0.018, 0.010), Vector3(0.0, 0.030, 0.071), mid, -14.0)
			_box(gun, Vector3(0.030, 0.010, 0.060), Vector3(0.0, -0.008, -0.078), mid)
			for s: float in [-1.0, 1.0]:
				_box(gun, Vector3(0.004, 0.078, 0.036), Vector3(s * 0.0205, -0.056, 0.029), rubber, -16.0)
		"magnum":
			_box(gun, Vector3(0.012, 0.010, 0.20), Vector3(0.0, 0.060, -0.165), mid)
			_box(gun, Vector3(0.006, 0.016, 0.018), Vector3(0.0, 0.070, -0.255), dark, 24.0)
			_box(gun, Vector3(0.010, 0.026, 0.014), Vector3(0.0, 0.054, 0.066), dark, 28.0)
			_tube(gun, 0.008, 0.14, Vector3(0.0, 0.004, -0.15), dark)
		"smg":
			_rail(gun, 0.0675, -0.135, 0.035, 0.022, dark)
			for i in 5:
				for s: float in [-1.0, 1.0]:
					_box(gun, Vector3(0.003, 0.014, 0.010), Vector3(s * 0.0185, 0.022, -0.175 - 0.022 * float(i)), dark)
			_box(gun, Vector3(0.003, 0.018, 0.050), Vector3(hw, 0.034, -0.040), dark)
			_box(gun, Vector3(0.018, 0.010, 0.016), Vector3(-hw, 0.044, -0.10), dark)
			_box(gun, Vector3(0.036, 0.074, 0.016), Vector3(0.0, 0.002, 0.186), rubber)
			_box(gun, Vector3(0.036, 0.034, 0.046), Vector3(0.0, -0.022, -0.085), mid)
			_box(gun, Vector3(0.030, 0.016, 0.080), Vector3(0.0, -0.010, -0.19), rubber)
			_box(gun, Vector3(0.008, 0.020, 0.008), Vector3(0.0, 0.050, -0.305), dark)
		"shotgun":
			_tube(gun, 0.0125, 0.30, Vector3(0.0, 0.004, -0.29), mid)
			for i in 7:
				_box(gun, Vector3(0.059, 0.044, 0.007), Vector3(0.0, -0.001, -0.175 - 0.021 * float(i)), rubber)
			_box(gun, Vector3(0.003, 0.022, 0.062), Vector3(hw, 0.028, -0.045), dark)
			_box(gun, Vector3(0.046, 0.090, 0.014), Vector3(0.0, -0.006, 0.256), rubber)
			_tube(gun, 0.004, 0.008, Vector3(0.0, 0.056, -0.478), _TexGen.gunmetal(Color(0.62, 0.50, 0.28), 0.75, 0.5), true)
			_rail(gun, 0.0555, -0.12, 0.04, 0.020, dark)
			for i in 4:
				_tube(gun, 0.0085, 0.042, Vector3(-hw - 0.007, 0.022, 0.030 - 0.022 * float(i)), _TexGen.armor(Color(0.42, 0.10, 0.08), 0.8, 0.2), true)
		"rifle":
			_rail(gun, 0.0685, -0.38, 0.06, 0.022, dark)
			for i in 6:
				for s: float in [-1.0, 1.0]:
					_box(gun, Vector3(0.003, 0.016, 0.020), Vector3(s * 0.0232, 0.026, -0.195 - 0.032 * float(i)), dark)
			_box(gun, Vector3(0.003, 0.018, 0.058), Vector3(hw, 0.034, -0.055), dark)
			_box(gun, Vector3(0.036, 0.030, 0.10), Vector3(0.0, 0.052, 0.17), mid)
			_box(gun, Vector3(0.044, 0.094, 0.016), Vector3(0.0, 0.004, 0.276), rubber)
			_tube(gun, 0.017, 0.05, Vector3(0.0, 0.024, -0.40), mid)
			_box(gun, Vector3(0.010, 0.026, 0.010), Vector3(0.0, 0.050, -0.44), dark)
		"coilgun":
			var cyan := _glow(Color(0.20, 0.75, 0.80), 0.9)
			for i in 6:
				_tube(gun, 0.026, 0.010, Vector3(0.0, 0.028, -0.345 - 0.026 * float(i)), _TexGen.gunmetal(Color(0.46, 0.30, 0.17), 0.75, 0.5))
			for s: float in [-1.0, 1.0]:
				_box(gun, Vector3(0.003, 0.006, 0.15), Vector3(s * 0.0318, 0.040, -0.24), cyan)
				_box(gun, Vector3(0.012, 0.012, 0.20), Vector3(s * 0.020, 0.054, -0.40), mid)
			_box(gun, Vector3(0.040, 0.070, 0.13), Vector3(0.0, 0.012, 0.165), mid)
			_box(gun, Vector3(0.042, 0.092, 0.014), Vector3(0.0, 0.004, 0.236), rubber)
			_rail(gun, 0.0625, -0.13, 0.09, 0.022, dark)


static func _magazine(gun: Node3D, wid: String, sh: Dictionary, part: String, dark: Material, mid: Material) -> void:
	var at: Vector3 = sh["mag"]
	var sz: Vector3 = sh["mag_size"]
	var lean := float(sh["lean"])
	if wid == "magnum":
		_cylinder(gun, part, dark)
		return
	if wid == "shotgun":
		# The shotgun feeds from the tube under its barrel.
		_tube(gun, 0.0145, 0.018, Vector3(0.0, 0.004, -0.447 if part != "ext" else -0.505), mid)
		if part == "ext":
			_tube(gun, 0.0125, 0.075, Vector3(0.0, 0.004, -0.465), mid)
		elif part == "fast":
			for i in 4:
				_tube(gun, 0.0085, 0.042, Vector3(0.036, 0.018, 0.090 - 0.021 * float(i)), _TexGen.armor(Color(0.42, 0.10, 0.08), 0.8, 0.2), true)
		elif part == "ap":
			_tube(gun, 0.0155, 0.008, Vector3(0.0, 0.004, -0.425), _TexGen.gunmetal(Color(0.60, 0.46, 0.22), 0.75, 0.5))
		return
	_box(gun, sz, at, mid, lean)
	var down := Vector3(0.0, -1.0, 0.0).rotated(Vector3.RIGHT, deg_to_rad(lean))
	var foot := at + down * (sz.y * 0.5)
	match part:
		"ext":
			_box(gun, Vector3(sz.x * 0.98, 0.050, sz.z * 0.98), foot + down * 0.025, mid, lean)
			_box(gun, Vector3(sz.x * 1.2, 0.009, sz.z * 1.14), foot + down * 0.054, dark, lean)
		"fast":
			_box(gun, Vector3(sz.x * 1.2, 0.010, sz.z * 1.14), foot + down * 0.005, dark, lean)
			for s: float in [-1.0, 1.0]:
				_box(gun, Vector3(0.004, 0.024, sz.z * 0.5), foot + down * 0.020 + Vector3(s * sz.x * 0.42, 0.0, 0.0), dark, lean)
			_box(gun, Vector3(sz.x * 0.95, 0.004, sz.z * 0.5), foot + down * 0.031, dark, lean)
		"ap":
			_box(gun, Vector3(sz.x * 1.2, 0.010, sz.z * 1.14), foot + down * 0.005, dark, lean)
			_box(gun, Vector3(sz.x * 1.24, 0.005, sz.z * 1.18), foot + down * -0.004, _TexGen.gunmetal(Color(0.60, 0.46, 0.22), 0.75, 0.5), lean)
		_:
			_box(gun, Vector3(sz.x * 1.14, 0.007, sz.z * 1.1), foot + down * 0.003, dark, lean)


## The revolver's cylinder: longer when extended, with a brass star or speed ring otherwise.
static func _cylinder(gun: Node3D, part: String, dark: Material) -> void:
	var brass := _TexGen.gunmetal(Color(0.52, 0.43, 0.26), 0.75, 0.5)
	var length := 0.082 if part != "ext" else 0.104
	var at := Vector3(0.0, 0.022, -0.030)
	_tube(gun, 0.032, length, at, brass)
	for i in 6:
		var a := TAU * (float(i) + 0.5) / 6.0
		_tube(gun, 0.0065, length * 0.72, at + Vector3(cos(a) * 0.0305, sin(a) * 0.0305, -length * 0.15), dark)
	if part == "fast":
		_tube(gun, 0.0345, 0.010, at + Vector3(0.0, 0.0, length * 0.5 - 0.004), dark)
	elif part == "ap":
		for dz: float in [-0.5, 0.5]:
			_tube(gun, 0.0335, 0.006, at + Vector3(0.0, 0.0, length * dz * 0.92), _TexGen.gunmetal(Color(0.60, 0.46, 0.22), 0.75, 0.5))


static func _sight(gun: Node3D, wid: String, sh: Dictionary, part: String, dark: Material, mid: Material) -> void:
	var rail: Vector2 = sh["rail"]
	var y := rail.x + 0.006
	var z := rail.y
	match part:
		"dot":
			_box(gun, Vector3(0.026, 0.008, 0.044), Vector3(0.0, y + 0.004, z), dark)
			for s: float in [-1.0, 1.0]:
				_box(gun, Vector3(0.004, 0.030, 0.012), Vector3(s * 0.0135, y + 0.021, z - 0.012), dark)
			_box(gun, Vector3(0.031, 0.004, 0.012), Vector3(0.0, y + 0.036, z - 0.012), dark)
			_box(gun, Vector3(0.022, 0.012, 0.014), Vector3(0.0, y + 0.012, z + 0.012), dark)
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.95, 0.35, 0.22, 0.28)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.roughness = 0.7
			_box(gun, Vector3(0.023, 0.026, 0.0015), Vector3(0.0, y + 0.021, z - 0.012), glass)
			_box(gun, Vector3(0.003, 0.003, 0.002), Vector3(0.0, y + 0.021, z - 0.011), _glow(Color(1.0, 0.16, 0.08), 2.4))
		"scope":
			for dz: float in [-0.032, 0.032]:
				_box(gun, Vector3(0.024, 0.018, 0.012), Vector3(0.0, y + 0.007, z + dz), dark)
				_tube(gun, 0.0165, 0.010, Vector3(0.0, y + 0.026, z + dz), dark)
			_tube(gun, 0.0135, 0.15, Vector3(0.0, y + 0.026, z), mid)
			_tube(gun, 0.022, 0.046, Vector3(0.0, y + 0.026, z - 0.092), mid)
			_tube(gun, 0.0135, 0.022, Vector3(0.0, y + 0.026, z - 0.060), mid, false, 0.022)
			_tube(gun, 0.0180, 0.034, Vector3(0.0, y + 0.026, z + 0.088), mid)
			_tube(gun, 0.0075, 0.016, Vector3(0.0, y + 0.044, z), dark, true)
			_box(gun, Vector3(0.014, 0.012, 0.012), Vector3(0.018, y + 0.026, z), dark)
			_tube(gun, 0.0195, 0.002, Vector3(0.0, y + 0.026, z - 0.1155), _glow(Color(0.16, 0.34, 0.46), 0.5))
		_:
			# Iron sights: a rear notch and a front post.
			if wid == "pistol" or wid == "magnum":
				return
			for s: float in [-1.0, 1.0]:
				_box(gun, Vector3(0.004, 0.014, 0.007), Vector3(s * 0.008, y + 0.009, z + 0.075), dark)
			_box(gun, Vector3(0.020, 0.005, 0.009), Vector3(0.0, y + 0.002, z + 0.075), dark)


static func _handling(gun: Node3D, sh: Dictionary, part: String, dark: Material, rubber: Material) -> void:
	match part:
		"stipple":
			for i in 4:
				_box(gun, Vector3(0.0465, 0.008, 0.052), Vector3(0.0, -0.028 - 0.018 * float(i), 0.022 + 0.0055 * float(i)), rubber, -16.0)
		"vert":
			var u: Vector3 = sh["under"]
			_box(gun, Vector3(0.026, 0.008, 0.044), u + Vector3(0.0, -0.004, 0.0), dark)
			_tube(gun, 0.0145, 0.076, u + Vector3(0.0, -0.045, 0.0), rubber, true, 0.0165)
			_tube(gun, 0.0175, 0.007, u + Vector3(0.0, -0.085, 0.0), dark, true)
		"trigger":
			var g: Vector3 = sh["guard"]
			_box(gun, Vector3(0.008, 0.022, 0.005), g + Vector3(0.0, -0.004, -0.002), _TexGen.gunmetal(Color(0.62, 0.48, 0.22), 0.75, 0.5), 4.0)
			var side := float(sh["body_w"]) * 0.5 + 0.001
			for s: float in [-1.0, 1.0]:
				_tube(gun, 0.004, 0.003, Vector3(s * side, 0.004, 0.005), _TexGen.gunmetal(Color(0.62, 0.48, 0.22), 0.75, 0.5)).rotation_degrees = Vector3(0.0, 0.0, 90.0)


static func _muzzle(gun: Node3D, sh: Dictionary, part: String, dark: Material, mid: Material) -> void:
	var tip: Vector3 = sh["tip"]
	var r := float(sh["r"])
	var reach := 0.0
	match part:
		"supp_std", "supp":
			var cr := maxf(r * 1.6, 0.0175)
			var cl := 0.155 if part == "supp_std" else 0.19
			_tube(gun, cr, cl, tip + Vector3(0.0, 0.0, 0.01 - cl * 0.5), dark)
			for dz: float in [0.004, -cl + 0.016]:
				_tube(gun, cr + 0.0012, 0.012, tip + Vector3(0.0, 0.0, dz), mid)
			_tube(gun, r * 0.75, 0.002, tip + Vector3(0.0, 0.0, 0.0095 - cl), _TexGen.gunmetal(Color(0.03, 0.03, 0.03), 0.9, 0.4))
			reach = cl - 0.01
		"comp":
			var w := maxf(r * 2.7, 0.034)
			_box(gun, Vector3(w, w, 0.058), tip + Vector3(0.0, 0.0, -0.022), dark)
			for i in 3:
				_box(gun, Vector3(w * 1.04, w * 0.34, 0.007), tip + Vector3(0.0, w * 0.22, -0.006 - 0.015 * float(i)), mid)
			reach = 0.052
		"long":
			_tube(gun, r, 0.09, tip + Vector3(0.0, 0.0, -0.045), mid)
			_tube(gun, r * 1.35, 0.018, tip + Vector3(0.0, 0.0, -0.083), dark)
			reach = 0.092
		"choke":
			_tube(gun, r * 1.32, 0.060, tip + Vector3(0.0, 0.0, -0.024), dark, false, r * 1.15)
			for i in 3:
				_tube(gun, r * 1.42, 0.005, tip + Vector3(0.0, 0.0, -0.010 - 0.014 * float(i)), mid)
			reach = 0.054
		_:
			_tube(gun, r * 1.22, 0.014, tip + Vector3(0.0, 0.0, 0.005), dark)
	var m := gun.get_node_or_null("Muzzle") as Node3D
	if m:
		m.position = tip + Vector3(0.0, 0.0, -reach - 0.015)
