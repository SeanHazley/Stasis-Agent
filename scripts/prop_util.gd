class_name PropUtil
extends RefCounted

## Noir instrument palette with TexGen procedural PBR textures & HumanMesh anatomy.
const PAPER := Color(0.32, 0.34, 0.37)
const INK := Color(0.14, 0.16, 0.19)
const DUST := Color(0.38, 0.33, 0.28)
const STEEL := Color(0.22, 0.24, 0.27)
const BRUSHED_STEEL := Color(0.34, 0.37, 0.41)
const BRASS := Color(0.52, 0.43, 0.26)
const GRIP := Color(0.24, 0.18, 0.14)
const COAT := Color(0.19, 0.21, 0.25)
const SKIN := Color(0.78, 0.62, 0.52)
const HELMET := Color(0.28, 0.31, 0.35)
const VISOR := Color(0.08, 0.10, 0.13)
const CLOTH_ROUGH := 0.88
const METAL_ROUGH := 0.75
const METAL := 0.45

const _TexGen := preload("res://scripts/tex_gen.gd")
const _HumanMesh := preload("res://scripts/human_mesh.gd")
const _EnemyTex := preload("res://scripts/enemy_tex.gd")
static var _ecyl_cache: Dictionary = {}
const _RunConfig := preload("res://scripts/run_config.gd")


static func finish(color: Color, rough: float = CLOTH_ROUGH, metal: float = 0.0) -> StandardMaterial3D:
	var r := maxf(rough, 0.72)
	var mat: StandardMaterial3D
	if metal >= 0.38:
		mat = _TexGen.gunmetal(color, r, metal)
	elif metal > 0.12:
		mat = _TexGen.armor(color, r, metal)
	else:
		mat = _TexGen.fabric(color, r)
	mat.metallic = metal
	mat.roughness = r
	mat.emission_enabled = false
	mat.emission = Color.BLACK
	mat.emission_energy_multiplier = 0.0
	return mat


static func concrete_material(color: Color, _scale_uv: float = 0.22) -> StandardMaterial3D:
	return _TexGen.concrete_floor(color)


static func crate_material(color: Color) -> StandardMaterial3D:
	return _TexGen.wood_crate(color)


static func material(color: Color, roughness: float, metallic: float, emissive: bool = false, emission: Color = Color.BLACK, energy: float = 1.0) -> StandardMaterial3D:
	var mat := finish(color, maxf(roughness, 0.72), metallic)
	if emissive:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = minf(energy, 0.35)
	return mat


static func _mesh_inst(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if not node_name.is_empty():
		mi.name = node_name
	if mat:
		# Body meshes are cached and shared: if another figure already painted this one
		# a different colour, paint a copy instead of recolouring them.
		var existing := mesh.surface_get_material(0)
		if existing != null and existing != mat:
			mesh = mesh.duplicate() as Mesh
		mesh.surface_set_material(0, mat)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, roughness: float = CLOTH_ROUGH, metallic: float = 0.0, emissive: bool = false, emission: Color = Color.BLACK, energy: float = 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := material(color, roughness, metallic, emissive, emission, energy)
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


static func sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, roughness: float = CLOTH_ROUGH, metallic: float = 0.0, emissive: bool = false, emission: Color = Color.BLACK, energy: float = 0.0) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 32
	mesh.rings = 16
	mesh.material = material(color, roughness, metallic, emissive, emission, energy)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


static func capsule(parent: Node3D, radius: float, mid_height: float, pos: Vector3, color: Color, roughness: float = CLOTH_ROUGH, metallic: float = 0.0) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = mid_height
	mesh.radial_segments = 24
	mesh.rings = 8
	mesh.material = finish(color, roughness, minf(metallic, 0.18))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


static func cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, roughness: float = METAL_ROUGH, metallic: float = METAL) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 28
	mesh.rings = 1
	mesh.material = finish(color, roughness, metallic)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


## Cylinder height is along local +Y. Rotated +90° on X so the shaft runs along local -Z.
static func barrel(parent: Node3D, radius: float, length: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := cylinder(parent, radius, length, pos, color, METAL_ROUGH, METAL)
	mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	return mi


static func wash_material(color: Color, _paint_seed: float = 0.0, _rim: float = 0.0) -> StandardMaterial3D:
	return finish(color)


static func wash_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, _paint_seed: float = 0.0) -> MeshInstance3D:
	return box(parent, size, pos, color)


static func wash_sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, _paint_seed: float = 0.0) -> MeshInstance3D:
	return sphere(parent, radius, pos, color)


static func wash_capsule(parent: Node3D, radius: float, mid_height: float, pos: Vector3, color: Color, _paint_seed: float = 0.0) -> MeshInstance3D:
	return capsule(parent, radius, mid_height, pos, color)


static func _gun_part(parent: Node3D, size: Vector3, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _gun_barrel(parent: Node3D, radius: float, length: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 28
	mesh.rings = 1
	mesh.material = _TexGen.gunmetal(color, METAL_ROUGH, METAL)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	parent.add_child(mi)
	return mi


## Builds any of the buyable guns or story melee weapons with TexGen finishes.
static func build_weapon(parent: Node3D, weapon_id: String) -> Node3D:
	match weapon_id:
		"smg":
			return _build_smg(parent)
		"shotgun":
			return _build_shotgun(parent)
		"magnum":
			return _build_magnum(parent)
		"rifle":
			return _build_rifle(parent)
		"coilgun":
			return _build_coilgun(parent)
		_:
			return pistol(parent, STEEL)


## 1. 92FS Service Pistol
static func pistol(parent: Node3D, _accent: Color = STEEL) -> Node3D:
	var gun := Node3D.new()
	gun.name = "Gun"
	parent.add_child(gun)
	var grip := _gun_part(gun, Vector3(0.040, 0.115, 0.048), Vector3(0.0, -0.058, 0.028), _TexGen.leather(GRIP, 0.86))
	grip.rotation_degrees = Vector3(16.0, 0.0, 0.0)
	_gun_part(gun, Vector3(0.036, 0.024, 0.16), Vector3(0.0, 0.002, -0.02), _TexGen.gunmetal(STEEL.darkened(0.1), METAL_ROUGH, METAL))
	_gun_part(gun, Vector3(0.040, 0.034, 0.185), Vector3(0.0, 0.026, -0.025), _TexGen.gunmetal(BRUSHED_STEEL, METAL_ROUGH, 0.55))
	_gun_part(gun, Vector3(0.016, 0.022, 0.045), Vector3(0.0, -0.022, -0.015), _TexGen.gunmetal(STEEL, METAL_ROUGH, METAL))
	_gun_part(gun, Vector3(0.012, 0.014, 0.012), Vector3(0.0, 0.048, -0.105), _TexGen.gunmetal(BRASS, METAL_ROUGH, 0.58))
	_gun_part(gun, Vector3(0.024, 0.014, 0.014), Vector3(0.0, 0.048, 0.055), _TexGen.gunmetal(STEEL, METAL_ROUGH, METAL))
	var barrel_length := 0.12
	var barrel_center := Vector3(0.0, 0.022, -0.155)
	_gun_barrel(gun, 0.011, barrel_length, barrel_center, STEEL.lightened(0.08))
	# Threaded subsonic suppressor can: the 92FS-SD is silent.
	var can_length := 0.165
	var can_center := barrel_center + Vector3(0.0, 0.0, -barrel_length * 0.5 - can_length * 0.5 + 0.01)
	_gun_barrel(gun, 0.0175, can_length, can_center, STEEL.darkened(0.35))
	_gun_barrel(gun, 0.0185, 0.012, can_center + Vector3(0.0, 0.0, can_length * 0.5 - 0.006), STEEL.darkened(0.2))
	_gun_barrel(gun, 0.0185, 0.012, can_center + Vector3(0.0, 0.0, -can_length * 0.5 + 0.006), STEEL.darkened(0.2))
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	gun.add_child(muzzle)
	muzzle.position = can_center + Vector3(0.0, 0.0, -can_length * 0.5 - 0.01)
	return gun


## 2. VX-9 Tactical SMG
static func _build_smg(parent: Node3D) -> Node3D:
	var gun := Node3D.new()
	gun.name = "Gun"
	parent.add_child(gun)
	var grip := _gun_part(gun, Vector3(0.040, 0.115, 0.048), Vector3(0.0, -0.058, 0.02), _TexGen.leather(GRIP, 0.86))
	grip.rotation_degrees = Vector3(14.0, 0.0, 0.0)
	_gun_part(gun, Vector3(0.050, 0.066, 0.24), Vector3(0.0, 0.022, -0.04), _TexGen.gunmetal(STEEL, METAL_ROUGH, METAL))
	_gun_part(gun, Vector3(0.032, 0.044, 0.12), Vector3(0.0, 0.015, 0.12), _TexGen.armor(STEEL.darkened(0.15), 0.78, 0.32))
	_gun_part(gun, Vector3(0.032, 0.16, 0.038), Vector3(0.0, -0.075, -0.085), _TexGen.gunmetal(BRUSHED_STEEL.darkened(0.1), METAL_ROUGH, METAL))
	_gun_part(gun, Vector3(0.036, 0.035, 0.065), Vector3(0.0, 0.07, -0.02), _TexGen.gunmetal(STEEL.darkened(0.1), METAL_ROUGH, METAL))
	var barrel_length := 0.18
	var barrel_center := Vector3(0.0, 0.022, -0.23)
	_gun_barrel(gun, 0.019, barrel_length, barrel_center, STEEL.darkened(0.12))
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	gun.add_child(muzzle)
	muzzle.position = barrel_center + Vector3(0.0, 0.0, -barrel_length * 0.5 - 0.02)
	return gun


## 3. M590 Breacher 12G Combat Shotgun
static func _build_shotgun(parent: Node3D) -> Node3D:
	var gun := Node3D.new()
	gun.name = "Gun"
	parent.add_child(gun)
	var grip := _gun_part(gun, Vector3(0.042, 0.12, 0.052), Vector3(0.0, -0.06, 0.04), _TexGen.leather(GRIP, 0.88))
	grip.rotation_degrees = Vector3(18.0, 0.0, 0.0)
	_gun_part(gun, Vector3(0.054, 0.066, 0.26), Vector3(0.0, 0.022, -0.04), _TexGen.gunmetal(STEEL, METAL_ROUGH, METAL))
	_gun_part(gun, Vector3(0.044, 0.082, 0.18), Vector3(0.0, -0.005, 0.16), _TexGen.leather(GRIP.darkened(0.12), 0.86))
	_gun_part(gun, Vector3(0.056, 0.050, 0.17), Vector3(0.0, 0.0, -0.24), _TexGen.leather(GRIP, 0.88))
	_gun_part(gun, Vector3(0.032, 0.028, 0.26), Vector3(0.0, 0.004, -0.27), _TexGen.gunmetal(STEEL.darkened(0.08), METAL_ROUGH, METAL))
	var barrel_length := 0.34
	var barrel_center := Vector3(0.0, 0.036, -0.32)
	_gun_barrel(gun, 0.016, barrel_length, barrel_center, BRUSHED_STEEL)
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	gun.add_child(muzzle)
	muzzle.position = barrel_center + Vector3(0.0, 0.0, -barrel_length * 0.5 - 0.02)
	return gun


## 4. Blackhawk .50 Magnum Hand Cannon
static func _build_magnum(parent: Node3D) -> Node3D:
	var gun := Node3D.new()
	gun.name = "Gun"
	parent.add_child(gun)
	var grip := _gun_part(gun, Vector3(0.044, 0.125, 0.052), Vector3(0.0, -0.065, 0.035), _TexGen.leather(GRIP.darkened(0.15), 0.86))
	grip.rotation_degrees = Vector3(18.0, 0.0, 0.0)
	_gun_part(gun, Vector3(0.044, 0.060, 0.14), Vector3(0.0, 0.022, -0.01), _TexGen.gunmetal(BRUSHED_STEEL.lightened(0.08), METAL_ROUGH, 0.58))
	_gun_part(gun, Vector3(0.060, 0.060, 0.075), Vector3(0.0, 0.024, -0.015), _TexGen.gunmetal(BRASS, METAL_ROUGH, 0.54))
	_gun_part(gun, Vector3(0.036, 0.050, 0.22), Vector3(0.0, 0.032, -0.16), _TexGen.gunmetal(BRUSHED_STEEL.lightened(0.1), METAL_ROUGH, 0.58))
	var barrel_length := 0.22
	var barrel_center := Vector3(0.0, 0.028, -0.19)
	_gun_barrel(gun, 0.015, barrel_length, barrel_center, BRUSHED_STEEL.lightened(0.12))
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	gun.add_child(muzzle)
	muzzle.position = barrel_center + Vector3(0.0, 0.0, -barrel_length * 0.5 - 0.02)
	return gun


## 5. SR-25 Valkyrie Marksman Rifle
static func _build_rifle(parent: Node3D) -> Node3D:
	var gun := Node3D.new()
	gun.name = "Gun"
	parent.add_child(gun)
	var grip := _gun_part(gun, Vector3(0.040, 0.115, 0.048), Vector3(0.0, -0.058, 0.03), _TexGen.leather(GRIP, 0.88))
	grip.rotation_degrees = Vector3(15.0, 0.0, 0.0)
	_gun_part(gun, Vector3(0.050, 0.064, 0.30), Vector3(0.0, 0.024, -0.06), _TexGen.gunmetal(STEEL, METAL_ROUGH, METAL))
	_gun_part(gun, Vector3(0.042, 0.076, 0.20), Vector3(0.0, 0.008, 0.17), _TexGen.armor(STEEL.darkened(0.12), 0.82, 0.25))
	_gun_part(gun, Vector3(0.034, 0.12, 0.066), Vector3(0.0, -0.055, -0.09), _TexGen.gunmetal(STEEL.darkened(0.08), METAL_ROUGH, METAL))
	_gun_part(gun, Vector3(0.046, 0.050, 0.22), Vector3(0.0, 0.024, -0.28), _TexGen.gunmetal(BRUSHED_STEEL.darkened(0.06), METAL_ROUGH, METAL))
	_gun_part(gun, Vector3(0.040, 0.042, 0.18), Vector3(0.0, 0.078, -0.05), _TexGen.gunmetal(STEEL.darkened(0.15), METAL_ROUGH, METAL))
	var barrel_length := 0.38
	var barrel_center := Vector3(0.0, 0.024, -0.38)
	_gun_barrel(gun, 0.013, barrel_length, barrel_center, BRUSHED_STEEL)
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	gun.add_child(muzzle)
	muzzle.position = barrel_center + Vector3(0.0, 0.0, -barrel_length * 0.5 - 0.02)
	return gun


## 6. Vanta Coil Carbine (Bio-Gel Railgun)
static func _build_coilgun(parent: Node3D) -> Node3D:
	var gun := Node3D.new()
	gun.name = "Gun"
	parent.add_child(gun)
	var grip := _gun_part(gun, Vector3(0.042, 0.12, 0.050), Vector3(0.0, -0.060, 0.03), _TexGen.leather(GRIP, 0.88))
	grip.rotation_degrees = Vector3(14.0, 0.0, 0.0)
	_gun_part(gun, Vector3(0.054, 0.072, 0.32), Vector3(0.0, 0.026, -0.05), _TexGen.gunmetal(STEEL.darkened(0.1), METAL_ROUGH, METAL))
	_gun_part(gun, Vector3(0.062, 0.054, 0.18), Vector3(0.0, 0.028, -0.24), _TexGen.gunmetal(BRASS, METAL_ROUGH, 0.56))
	var core_mat := _TexGen.armor(Color(0.18, 0.52, 0.55), 0.76, 0.35).duplicate() as StandardMaterial3D
	core_mat.emission_enabled = true
	core_mat.emission = Color(0.15, 0.65, 0.68)
	core_mat.emission_energy_multiplier = 0.28
	_gun_part(gun, Vector3(0.064, 0.040, 0.12), Vector3(0.0, 0.028, -0.10), core_mat)
	var barrel_length := 0.34
	var barrel_center := Vector3(0.0, 0.028, -0.34)
	_gun_barrel(gun, 0.016, barrel_length, barrel_center, BRUSHED_STEEL.lightened(0.08))
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	gun.add_child(muzzle)
	muzzle.position = barrel_center + Vector3(0.0, 0.0, -barrel_length * 0.5 - 0.02)
	return gun


## Enemy carbine: AR-pattern rifle built from bevelled parts (anodised upper /
## lower, polymer furniture, curved magazine, free-float handguard, red-dot,
## muzzle brake). Barrel along local -Z; grip near (0,-0.04,0.04) and forend
## near (0,-0.01,-0.15) for the arm IK.
static func carbine(parent: Node3D, _accent: Color = STEEL) -> Node3D:
	var gun := Node3D.new()
	gun.name = "Gun"
	parent.add_child(gun)
	var recv := _EnemyTex.shell(Color(0.11, 0.11, 0.12), 0.62, 0.35)
	var poly := _EnemyTex.shell(Color(0.13, 0.125, 0.12), 0.8)
	var steel_m := _EnemyTex.steel(Color(0.16, 0.16, 0.17))
	# Upper / lower receiver + top rail.
	enemy_block(gun, Vector3(0.034, 0.040, 0.20), Vector3(0.0, 0.024, 0.0), recv, 0.008, 0.004)
	enemy_block(gun, Vector3(0.030, 0.034, 0.15), Vector3(0.0, -0.010, 0.015), recv, 0.006, 0.004)
	enemy_block(gun, Vector3(0.020, 0.010, 0.36), Vector3(0.0, 0.048, -0.07), recv, 0.003, 0.002)
	# Free-float handguard.
	enemy_block(gun, Vector3(0.040, 0.044, 0.20), Vector3(0.0, 0.021, -0.20), recv, 0.012, 0.006)
	# Curved 30-rd magazine (two segments) + pistol grip + trigger guard.
	enemy_block(gun, Vector3(0.022, 0.075, 0.034), Vector3(0.0, -0.060, -0.040), poly, 0.006, 0.004, Vector3(-6.0, 0.0, 0.0))
	enemy_block(gun, Vector3(0.022, 0.060, 0.033), Vector3(0.0, -0.118, -0.052), poly, 0.006, 0.005, Vector3(-18.0, 0.0, 0.0))
	enemy_block(gun, Vector3(0.026, 0.085, 0.034), Vector3(0.0, -0.058, 0.060), poly, 0.010, 0.006, Vector3(20.0, 0.0, 0.0))
	enemy_block(gun, Vector3(0.010, 0.006, 0.050), Vector3(0.0, -0.040, 0.018), recv, 0.002, 0.002)
	# Buffer tube + adjustable stock + rubber butt pad.
	enemy_cyl(gun, 0.013, 0.12, Vector3(0.0, 0.010, 0.145), steel_m)
	enemy_block(gun, Vector3(0.034, 0.062, 0.10), Vector3(0.0, -0.002, 0.225), poly, 0.012, 0.008)
	enemy_block(gun, Vector3(0.036, 0.078, 0.014), Vector3(0.0, -0.008, 0.280), _EnemyTex.rubber(Color(0.08, 0.08, 0.08)), 0.010, 0.004)
	# Red-dot optic on a riser.
	enemy_block(gun, Vector3(0.022, 0.014, 0.040), Vector3(0.0, 0.058, -0.005), recv, 0.004, 0.002)
	enemy_cyl(gun, 0.016, 0.050, Vector3(0.0, 0.080, -0.005), recv, 18)
	enemy_cyl(gun, 0.0125, 0.004, Vector3(0.0, 0.080, -0.031), _EnemyTex.glow(Color(0.30, 0.07, 0.05), 0.35), 18)
	# Barrel, gas block, muzzle brake.
	var barrel_length := 0.12
	var barrel_center := Vector3(0.0, 0.021, -0.36)
	enemy_cyl(gun, 0.0085, barrel_length, barrel_center, steel_m)
	enemy_cyl(gun, 0.013, 0.045, barrel_center + Vector3(0.0, 0.0, -barrel_length * 0.5 - 0.02), steel_m)
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	gun.add_child(muzzle)
	muzzle.position = barrel_center + Vector3(0.0, 0.0, -barrel_length * 0.5 - 0.045)
	return gun


## Enemy-kit instancing helpers: cached mesh + shared material via material_override
## (keeps the cached lofted meshes shared across every soldier).
static func enemy_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, role: String = "", shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if not role.is_empty():
		mi.set_meta("kit_role", role)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Bevelled block with extents `size` (x, y, z); long axis may be any of them.
static func enemy_block(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rc: float = 0.008, rv: float = 0.005, rot_deg: Vector3 = Vector3.ZERO, role: String = "") -> MeshInstance3D:
	# Lofted along whichever axis is longest so the corner radius wraps the short sides.
	if size.z >= size.y and size.z >= size.x:
		var mi := enemy_mesh(parent, _HumanMesh.rounded_block(Vector3(size.x, size.z, size.y), rc, rv), mat, pos, Vector3.ZERO, role, size.length() > 0.08)
		mi.basis = Basis.from_euler(rot_deg * (PI / 180.0)) * Basis(Vector3.RIGHT, PI * 0.5)
		return mi
	return enemy_mesh(parent, _HumanMesh.rounded_block(size, rc, rv), mat, pos, rot_deg, role, size.length() > 0.08)


## Cylinder lying along local Z (barrels, scopes, canisters when rotated).
static func enemy_cyl(parent: Node3D, radius: float, length: float, pos: Vector3, mat: Material, segs: int = 16, rot_deg: Vector3 = Vector3(90.0, 0.0, 0.0), role: String = "") -> MeshInstance3D:
	var key := "ecyl_%.4f_%.4f_%d" % [radius, length, segs]
	var mesh: CylinderMesh
	if _ecyl_cache.has(key):
		mesh = _ecyl_cache[key] as CylinderMesh
	else:
		mesh = CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = length
		mesh.radial_segments = segs
		mesh.rings = 1
		_ecyl_cache[key] = mesh
	return enemy_mesh(parent, mesh, mat, pos, rot_deg, role, radius > 0.02 or length > 0.15)


## Builds one articulated leg (hip -> thigh -> knee/shin -> kneepad -> combat boot).
static func _build_leg(parent: Node3D, node_name: String, shin_name: String, pos: Vector3, pants_col: Color, pad_col: Color, boot_col: Color, bulk: float) -> Dictionary:
	var leg := Node3D.new()
	leg.name = node_name
	leg.position = pos
	parent.add_child(leg)
	_mesh_inst(leg, _HumanMesh.thigh(24, bulk), _TexGen.fabric(pants_col, 0.88))

	var shin := Node3D.new()
	shin.name = shin_name
	shin.position = Vector3(0.0, -0.41, 0.0)
	leg.add_child(shin)
	var shin_parts: Dictionary = _HumanMesh.shin_and_kneepad(24, bulk)
	_mesh_inst(shin, shin_parts.shin, _TexGen.fabric(pants_col.darkened(0.08), 0.88))
	_mesh_inst(shin, shin_parts.kneepad, _TexGen.armor(pad_col, 0.78, 0.28))

	var boot_parts: Dictionary = _HumanMesh.combat_boot(24)
	_mesh_inst(shin, boot_parts.boot, _TexGen.leather(boot_col, 0.78))
	_mesh_inst(shin, boot_parts.sole, _TexGen.leather(boot_col.darkened(0.28), 0.90))
	return {"leg": leg, "shin": shin}


## Builds one articulated arm (shoulder -> upper arm -> elbow/forearm -> sculpted gloved hand).
static func _build_arm(parent: Node3D, node_name: String, forearm_name: String, pos: Vector3, is_right: bool, sleeve_col: Color, glove_col: Color, coat_sleeve: bool) -> Dictionary:
	var arm := Node3D.new()
	arm.name = node_name
	arm.position = pos
	parent.add_child(arm)
	_mesh_inst(arm, _HumanMesh.upper_arm(24, coat_sleeve), _TexGen.fabric(sleeve_col, 0.86))

	var fore := Node3D.new()
	fore.name = forearm_name
	fore.position = Vector3(0.0, -0.27, 0.0)
	arm.add_child(fore)
	_mesh_inst(fore, _HumanMesh.forearm(24, coat_sleeve), _TexGen.fabric(sleeve_col.darkened(0.06), 0.86))
	_mesh_inst(fore, _HumanMesh.gloved_hand(is_right, 24), _TexGen.leather(glove_col, 0.78), Vector3(0.0, -0.235, 0.0))
	return {"arm": arm, "forearm": fore}


## Analytical 2-bone arm IK solver in `arm.get_parent()` space (limbs point along local -Y).
static func pose_arm_ik(arm: Node3D, forearm: Node3D, target_in_parent: Vector3, elbow_pole: Vector3, upper_len: float = 0.27, lower_len: float = 0.295) -> void:
	if arm == null or forearm == null:
		return
	var shoulder := arm.position
	var to_target := target_in_parent - shoulder
	var raw_len := to_target.length()
	if raw_len < 0.01:
		return
	var dir := to_target / raw_len
	var dist := clampf(raw_len, 0.08, upper_len + lower_len - 0.012)
	var cos_a := clampf((upper_len * upper_len + dist * dist - lower_len * lower_len) / (2.0 * upper_len * dist), -1.0, 1.0)
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))

	var bend_dir := elbow_pole - dir * elbow_pole.dot(dir)
	if bend_dir.length_squared() < 0.0001:
		bend_dir = Vector3.DOWN - dir * Vector3.DOWN.dot(dir)
	if bend_dir.length_squared() < 0.0001:
		bend_dir = Vector3.BACK
	bend_dir = bend_dir.normalized()

	var u_dir := (dir * cos_a + bend_dir * sin_a).normalized()
	var arm_y := -u_dir
	var arm_x := bend_dir.cross(u_dir)
	if arm_x.length_squared() < 0.0001:
		arm_x = Vector3.RIGHT
	arm_x = arm_x.normalized()
	var arm_z := arm_x.cross(arm_y).normalized()
	arm_x = arm_y.cross(arm_z).normalized()
	var arm_basis := Basis(arm_x, arm_y, arm_z)
	arm.transform.basis = arm_basis

	var elbow := shoulder + u_dir * upper_len
	var f_world := (target_in_parent - elbow)
	if f_world.length_squared() < 0.0001:
		return
	var f_local := (arm_basis.inverse() * f_world).normalized()
	var fore_y := -f_local
	var fore_z := Vector3.RIGHT.cross(fore_y)
	if fore_z.length_squared() < 0.0001:
		fore_z = Vector3.BACK
	fore_z = fore_z.normalized()
	var fore_x := fore_y.cross(fore_z).normalized()
	fore_z = fore_x.cross(fore_y).normalized()
	forearm.transform.basis = Basis(fore_x, fore_y, fore_z)


## Sculpted, anatomically human noir operative avatar for the player (supports live customization).
static func build_player_body(body: Node3D, weapon_id: String = "pistol", custom: Dictionary = {}) -> Dictionary:
	if custom.is_empty():
		custom = _RunConfig.get_customization()
	var coat: Color = custom.get("coat_color", COAT)
	var trim_col: Color = custom.get("trim_color", Color(0.48, 0.14, 0.14))
	var skin_col: Color = custom.get("skin_color", SKIN)
	var hair_style: String = str(custom.get("hair_style", "swept"))
	var hair_col: Color = custom.get("hair_color", Color(0.10, 0.11, 0.14))
	var headgear: String = str(custom.get("headgear", "none"))
	var outfit_style: String = str(custom.get("outfit_style", "trenchcoat"))

	var pants := coat.darkened(0.32).lerp(Color(0.16, 0.18, 0.22), 0.65)
	var vest := Color(0.24, 0.26, 0.31)
	var boot_col := Color(0.14, 0.13, 0.12)
	var lining_col := trim_col.darkened(0.32)

	# Articulated Left & Right Legs (thigh -> knee/shin -> combat boot)
	var l_leg_d := _build_leg(body, "LeftLeg", "LeftShin", Vector3(-0.095, 0.86, 0.0), pants, vest, boot_col, 1.0)
	var r_leg_d := _build_leg(body, "RightLeg", "RightShin", Vector3(0.095, 0.86, 0.0), pants, vest, boot_col, 1.0)

	# Pelvis & Organically Pleated Flared Coat Skirt (omitted for short Field Jacket)
	var pelvis := Node3D.new()
	pelvis.name = "Pelvis"
	pelvis.position = Vector3(0.0, 0.88, 0.0)
	body.add_child(pelvis)
	var belt_parts: Dictionary = _HumanMesh.waist_belt(28, 0.154, 0.106)
	_mesh_inst(pelvis, belt_parts.strap, _TexGen.leather(boot_col, 0.78), Vector3(0.0, 0.075, 0.0))
	_mesh_inst(pelvis, belt_parts.buckle, _TexGen.gunmetal(BRASS, 0.74, 0.55), Vector3(0.0, 0.075, 0.0))

	var coat_tail := Node3D.new()
	coat_tail.name = "CoatTail"
	coat_tail.position = Vector3(0.0, 0.06, 0.0)
	pelvis.add_child(coat_tail)
	if outfit_style != "jacket":
		var skirt_parts: Dictionary = _HumanMesh.coat_skirt(32)
		_mesh_inst(coat_tail, skirt_parts.outer, _TexGen.fabric(coat, 0.86))
		_mesh_inst(coat_tail, skirt_parts.inner, _TexGen.fabric(lining_col, 0.88))

	# Upper Torso: Tailored Trenchcoat / Field Jacket / Armored Enforcer
	var torso := Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0.0, 0.98, 0.0)
	body.add_child(torso)
	_mesh_inst(torso, _HumanMesh.human_torso(32, outfit_style != "enforcer"), _TexGen.fabric(coat, 0.85))
	if outfit_style == "enforcer":
		_mesh_inst(torso, _HumanMesh.enemy_plate_carrier(32), _TexGen.armor(vest, 0.76, 0.36))
		_mesh_inst(torso, _HumanMesh.enemy_collar_guard(24), _TexGen.armor(coat.darkened(0.12), 0.76, 0.34))
		var pouch_mesh := _HumanMesh.rounded_pouch(Vector3(0.064, 0.11, 0.040), 24)
		for i in 3:
			_mesh_inst(torso, pouch_mesh, _TexGen.fabric(trim_col.darkened(0.20), 0.86), Vector3(-0.078 + float(i) * 0.078, 0.14, -0.132))
	else:
		_mesh_inst(torso, _HumanMesh.player_chest_vest(28), _TexGen.armor(vest, 0.78, 0.28))
		var collar_parts: Dictionary = _HumanMesh.storm_collar(28)
		_mesh_inst(torso, collar_parts.outer, _TexGen.fabric(coat.darkened(0.08), 0.86))
		_mesh_inst(torso, collar_parts.inner, _TexGen.fabric(trim_col, 0.86))
		_mesh_inst(torso, _HumanMesh.coat_lapel(-1.0), _TexGen.fabric(trim_col, 0.86))
		_mesh_inst(torso, _HumanMesh.coat_lapel(1.0), _TexGen.fabric(trim_col, 0.86))

	# Articulated Left & Right Arms (children of Torso, tucked cleanly into sloped shoulder sockets)
	var l_arm_d := _build_arm(torso, "LeftArm", "LeftForearm", Vector3(-0.195, 0.375, 0.0), false, coat, boot_col, outfit_style != "enforcer")
	var r_arm_d := _build_arm(torso, "RightArm", "RightForearm", Vector3(0.195, 0.375, 0.0), true, coat, boot_col, outfit_style != "enforcer")
	if outfit_style == "enforcer":
		_mesh_inst(l_arm_d.arm, _HumanMesh.enemy_pauldron(-1.0, 24), _TexGen.armor(vest, 0.76, 0.36))
		_mesh_inst(r_arm_d.arm, _HumanMesh.enemy_pauldron(1.0, 24), _TexGen.armor(vest, 0.76, 0.36))

	# Sculpted Human Head, Hair, and Headgear (attached to Torso neck)
	var head_node := Node3D.new()
	head_node.name = "Head"
	head_node.position = Vector3(0.0, 0.62, -0.015)
	torso.add_child(head_node)
	_mesh_inst(head_node, _HumanMesh.head_and_neck(32), _TexGen.human_face(skin_col))
	if headgear != "helmet":
		var hair_mat := _TexGen.human_hair(hair_col)
		if hair_style == "swept":
			_mesh_inst(head_node, _HumanMesh.swept_hair(28), hair_mat)
		elif hair_style == "short":
			_mesh_inst(head_node, _HumanMesh.short_hair(28), hair_mat)
		elif hair_style == "long":
			_mesh_inst(head_node, _HumanMesh.long_hair(28), hair_mat)
	if headgear == "shades":
		build_sunglasses(head_node)
	elif headgear == "mask":
		_mesh_inst(head_node, _HumanMesh.half_mask(24), _TexGen.armor(Color(0.14, 0.16, 0.19).lerp(trim_col, 0.18), 0.78, 0.24))
	elif headgear == "helmet":
		_mesh_inst(head_node, _HumanMesh.tactical_helmet(32), _TexGen.armor(coat.darkened(0.12).lerp(HELMET, 0.45), 0.76, 0.38))
		_mesh_inst(head_node, _HumanMesh.curved_visor(24), _TexGen.armor(VISOR, 0.72, 0.45))

	# Weapon attached directly at `Body/Gun` (preserving exact path for `style_checks.gd`)
	var gun := build_weapon(body, weapon_id)
	gun.position = Vector3(0.24, 1.24, -0.34)
	var grip_in_torso := torso.transform.affine_inverse() * (gun.transform * Vector3(0.0, -0.05, 0.03))
	pose_arm_ik(r_arm_d.arm, r_arm_d.forearm, grip_in_torso, Vector3(0.42, -0.85, 0.45))

	return {
		"left_leg": l_leg_d.leg,
		"right_leg": r_leg_d.leg,
		"left_shin": l_leg_d.shin,
		"right_shin": r_leg_d.shin,
		"pelvis": pelvis,
		"torso": torso,
		"coat_tail": coat_tail,
		"left_arm": l_arm_d.arm,
		"right_arm": r_arm_d.arm,
		"left_forearm": l_arm_d.forearm,
		"right_forearm": r_arm_d.forearm,
		"head": head_node,
		"gun": gun,
	}


## Sculpted, anatomically human in-game 3D model for Director Sand (Mission Director).
## Built on the exact same HumanMesh + TexGen pipeline as Nocturne for 1:1 visual parity.
static func build_director_sand_body(body: Node3D) -> Dictionary:
	var coat := Color(0.14, 0.15, 0.18)
	var lapel_col := Color(0.19, 0.21, 0.25)
	var trim_gold := Color(0.64, 0.49, 0.22)
	var shirt_col := Color(0.21, 0.23, 0.27)
	var tie_col := Color(0.10, 0.11, 0.14)
	var pants := Color(0.12, 0.13, 0.16)
	var boot_col := Color(0.11, 0.11, 0.12)
	var lining_col := Color(0.28, 0.21, 0.14)
	var skin_col := Color(0.76, 0.60, 0.50)
	var hair_col := Color(0.42, 0.44, 0.48)

	# Articulated Legs
	var l_leg_d := _build_leg(body, "LeftLeg", "LeftShin", Vector3(-0.098, 0.86, 0.0), pants, coat, boot_col, 1.03)
	var r_leg_d := _build_leg(body, "RightLeg", "RightShin", Vector3(0.098, 0.86, 0.0), pants, coat, boot_col, 1.03)

	# Pelvis, Belt & Long Tailored Director Overcoat Skirt
	var pelvis := Node3D.new()
	pelvis.name = "Pelvis"
	pelvis.position = Vector3(0.0, 0.88, 0.0)
	body.add_child(pelvis)
	var belt_parts: Dictionary = _HumanMesh.waist_belt(28, 0.156, 0.108)
	_mesh_inst(pelvis, belt_parts.strap, _TexGen.leather(boot_col, 0.78), Vector3(0.0, 0.075, 0.0))
	_mesh_inst(pelvis, belt_parts.buckle, _TexGen.gunmetal(BRASS, 0.74, 0.56), Vector3(0.0, 0.075, 0.0))

	var coat_tail := Node3D.new()
	coat_tail.name = "CoatTail"
	coat_tail.position = Vector3(0.0, 0.06, 0.0)
	pelvis.add_child(coat_tail)
	var skirt_parts: Dictionary = _HumanMesh.coat_skirt(32)
	_mesh_inst(coat_tail, skirt_parts.outer, _TexGen.fabric(coat, 0.86))
	_mesh_inst(coat_tail, skirt_parts.inner, _TexGen.fabric(lining_col, 0.88))

	# Upper Torso: Obsidian Director Overcoat + Slate Suit Vest + Necktie + Brass Pin
	var torso := Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0.0, 0.98, 0.0)
	body.add_child(torso)
	_mesh_inst(torso, _HumanMesh.human_torso(32, true), _TexGen.fabric(coat, 0.85))
	_mesh_inst(torso, _HumanMesh.player_chest_vest(28), _TexGen.fabric(shirt_col, 0.86))

	var collar_parts: Dictionary = _HumanMesh.storm_collar(28)
	_mesh_inst(torso, collar_parts.outer, _TexGen.fabric(coat.darkened(0.06), 0.86))
	_mesh_inst(torso, collar_parts.inner, _TexGen.fabric(trim_gold, 0.82))
	_mesh_inst(torso, _HumanMesh.coat_lapel(-1.0), _TexGen.fabric(lapel_col, 0.84))
	_mesh_inst(torso, _HumanMesh.coat_lapel(1.0), _TexGen.fabric(lapel_col, 0.84))

	# Dark silk necktie + burnished brass tie clip + gilded Director lapel shield pin
	var tie_mat := _TexGen.fabric(tie_col, 0.82)
	var brass_mat := _TexGen.gunmetal(BRASS, 0.74, 0.56)
	var tie_knot := _box_mesh(torso, Vector3(0.036, 0.034, 0.018), Vector3(0.0, 0.405, -0.116), tie_mat)
	tie_knot.name = "TieKnot"
	var tie_blade := _box_mesh(torso, Vector3(0.028, 0.19, 0.012), Vector3(0.0, 0.300, -0.128), tie_mat)
	tie_blade.name = "TieBlade"
	var tie_clip := _box_mesh(torso, Vector3(0.034, 0.008, 0.014), Vector3(0.0, 0.315, -0.132), brass_mat)
	tie_clip.name = "TieClip"

	# Left-lapel gilded brass Director emblem pin (clearly visible on lapel front)
	var pin := _box_mesh(torso, Vector3(0.024, 0.024, 0.008), Vector3(-0.072, 0.320, -0.128), brass_mat)
	pin.name = "DirectorPin"
	pin.rotation_degrees = Vector3(-4.0, -18.0, 45.0)

	# Shoulder epaulettes with brass studs
	for sx in [-1.0, 1.0]:
		var ep := _box_mesh(torso, Vector3(0.095, 0.014, 0.040), Vector3(sx * 0.145, 0.432, 0.0), _TexGen.fabric(lapel_col, 0.84))
		ep.rotation_degrees = Vector3(0.0, 0.0, sx * -14.0)
		var stud := _cyl_mesh(torso, 0.008, 0.008, 0.010, Vector3(sx * 0.112, 0.443, 0.0), brass_mat)
		stud.rotation_degrees = Vector3(0.0, 0.0, sx * -14.0)

	# Articulated Arms posed cleanly & authoritatively at sides
	var l_arm_d := _build_arm(torso, "LeftArm", "LeftForearm", Vector3(-0.198, 0.375, 0.0), false, coat, boot_col, true)
	var r_arm_d := _build_arm(torso, "RightArm", "RightForearm", Vector3(0.198, 0.375, 0.0), true, coat, boot_col, true)
	(l_arm_d.arm as Node3D).rotation_degrees = Vector3(4.0, 0.0, -7.0)
	(l_arm_d.forearm as Node3D).rotation_degrees = Vector3(-14.0, 0.0, 4.0)
	(r_arm_d.arm as Node3D).rotation_degrees = Vector3(4.0, 0.0, 7.0)
	(r_arm_d.forearm as Node3D).rotation_degrees = Vector3(-14.0, 0.0, -4.0)

	# Sculpted Head: Weathered skin, silver-slate swept hair, rectangular brass spectacles, comms earpiece
	var head_node := Node3D.new()
	head_node.name = "Head"
	head_node.position = Vector3(0.0, 0.62, -0.015)
	torso.add_child(head_node)
	_mesh_inst(head_node, _HumanMesh.head_and_neck(32), _TexGen.human_face(skin_col))
	_mesh_inst(head_node, _HumanMesh.swept_hair(28), _TexGen.human_hair(hair_col))

	# Rectangular gold-rimmed smoked-amber Director spectacles (distinct from Nocturne's round shades)
	var spec_node := Node3D.new()
	spec_node.name = "DirectorSpectacles"
	head_node.add_child(spec_node)
	var spec_lens := StandardMaterial3D.new()
	spec_lens.albedo_color = Color(0.12, 0.09, 0.05, 0.78)
	spec_lens.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spec_lens.roughness = 0.72
	spec_lens.metallic = 0.35
	spec_lens.rim_enabled = true
	spec_lens.rim = 0.7
	for sx in [-1.0, 1.0]:
		var lp := Vector3(sx * 0.036, 0.027, -0.102)
		var lrot := Vector3(-2.0, sx * -14.0, 0.0)
		var frame := _box_mesh(spec_node, Vector3(0.056, 0.024, 0.005), lp + Vector3(0.0, 0.0, 0.002), brass_mat)
		frame.rotation_degrees = lrot
		var lens := _box_mesh(spec_node, Vector3(0.050, 0.019, 0.004), lp, spec_lens)
		lens.rotation_degrees = lrot
		var arm_g := _box_mesh(spec_node, Vector3(0.004, 0.004, 0.106), Vector3(sx * 0.074, 0.030, -0.046), brass_mat)
		arm_g.rotation_degrees = Vector3(0.0, sx * 9.0, 0.0)
	_box_mesh(spec_node, Vector3(0.020, 0.004, 0.006), Vector3(0.0, 0.031, -0.108), brass_mat)

	# Tactical comms earpiece on his left ear (-X, visible when facing left in portrait)
	var ear_mat := _TexGen.gunmetal(Color(0.10, 0.11, 0.14), 0.74, 0.45)
	var led_mat := finish(Color(0.95, 0.74, 0.32), 0.72, 0.1)
	led_mat.emission_enabled = true
	led_mat.emission = Color(0.95, 0.74, 0.32)
	led_mat.emission_energy_multiplier = 1.8
	var earpiece := Node3D.new()
	earpiece.name = "CommsEarpiece"
	head_node.add_child(earpiece)
	var ear_body := _box_mesh(earpiece, Vector3(0.014, 0.030, 0.020), Vector3(-0.085, 0.006, 0.014), ear_mat)
	ear_body.rotation_degrees = Vector3(8.0, 0.0, -4.0)
	var boom := _box_mesh(earpiece, Vector3(0.006, 0.006, 0.050), Vector3(-0.081, -0.018, -0.018), ear_mat)
	boom.rotation_degrees = Vector3(-16.0, 14.0, 0.0)
	_box_mesh(earpiece, Vector3(0.005, 0.007, 0.005), Vector3(-0.092, 0.012, 0.010), led_mat)

	return {
		"left_leg": l_leg_d.leg,
		"right_leg": r_leg_d.leg,
		"left_shin": l_leg_d.shin,
		"right_shin": r_leg_d.shin,
		"pelvis": pelvis,
		"torso": torso,
		"coat_tail": coat_tail,
		"left_arm": l_arm_d.arm,
		"right_arm": r_arm_d.arm,
		"left_forearm": l_arm_d.forearm,
		"right_forearm": r_arm_d.forearm,
		"head": head_node,
	}


static func _box_mesh(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = sz
	m.material = mat
	mi.mesh = m
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _cyl_mesh(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = 24
	m.material = mat
	mi.mesh = m
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _sphere_mesh(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 32
	m.rings = 16
	m.material = mat
	mi.mesh = m
	mi.position = pos
	parent.add_child(mi)
	return mi


## Sculpted, anatomically human armored syndicate operative for enemies.
## Slim noir sunglasses: two narrow oval mirror lenses, each wrapped in its own
## thin black rim, a fine bridge and temple arms. Sized to the sculpted head
## (eye line y=0.026, face z=-0.095).
static func build_sunglasses(head: Node3D) -> Node3D:
	var glasses := Node3D.new()
	glasses.name = "Sunglasses"
	head.add_child(glasses)
	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color(0.015, 0.02, 0.03)
	lens_mat.metallic = 0.95
	lens_mat.metallic_specular = 1.0
	lens_mat.roughness = 0.72  # house style: matte; the rim gives the mirror sheen
	lens_mat.rim_enabled = true
	lens_mat.rim = 0.8
	lens_mat.rim_tint = 0.7
	lens_mat.clearcoat_enabled = true
	lens_mat.clearcoat = 1.0
	lens_mat.clearcoat_roughness = 0.0
	var frame_mat := finish(Color(0.02, 0.02, 0.025), 0.72, 0.3)
	var glint_mat := finish(Color(0.85, 0.90, 1.0), 0.72, 0.0)
	glint_mat.emission_enabled = true
	glint_mat.emission = Color(0.75, 0.82, 0.95)
	glint_mat.emission_energy_multiplier = 0.9
	var oval := SphereMesh.new()
	oval.radius = 0.028
	oval.height = 0.056
	oval.radial_segments = 32
	oval.rings = 16
	for sx in [-1.0, 1.0]:
		var pos := Vector3(sx * 0.036, 0.027, -0.100)
		var rot := Vector3(-3.0, sx * -16.0, sx * -4.0)
		# Rim: a slightly larger, thinner oval sitting just behind the lens.
		var rim := MeshInstance3D.new()
		rim.name = "Rim"
		rim.mesh = oval
		rim.material_override = frame_mat
		rim.position = pos + Vector3(0.0, 0.0, 0.002)
		rim.rotation_degrees = rot
		rim.scale = Vector3(1.10, 0.52, 0.13)
		glasses.add_child(rim)
		var lens := MeshInstance3D.new()
		lens.name = "Lens"
		lens.mesh = oval
		lens.material_override = lens_mat
		lens.position = pos
		lens.rotation_degrees = rot
		lens.scale = Vector3(1.02, 0.40, 0.15)
		glasses.add_child(lens)
		# Mirror glint: a small bright streak high on the outer side of each lens.
		var glint := MeshInstance3D.new()
		glint.name = "Glint"
		glint.mesh = oval
		glint.material_override = glint_mat
		glint.position = pos + Vector3(sx * 0.010, 0.004, -0.0045)
		glint.rotation_degrees = rot + Vector3(0.0, 0.0, sx * 12.0)
		glint.scale = Vector3(0.30, 0.085, 0.03)
		glasses.add_child(glint)
		var arm := MeshInstance3D.new()
		arm.name = "Temple"
		var arm_box := BoxMesh.new()
		arm_box.size = Vector3(0.0035, 0.005, 0.104)
		arm.mesh = arm_box
		arm.material_override = frame_mat
		# Angled from the lens's outer edge back over the ear.
		arm.position = Vector3(sx * 0.075, 0.030, -0.045)
		arm.rotation_degrees = Vector3(0.0, sx * 10.0, 0.0)
		glasses.add_child(arm)
	var bridge := MeshInstance3D.new()
	bridge.name = "Bridge"
	var bridge_box := BoxMesh.new()
	bridge_box.size = Vector3(0.018, 0.004, 0.006)
	bridge.mesh = bridge_box
	bridge.material_override = frame_mat
	bridge.position = Vector3(0.0, 0.031, -0.108)
	glasses.add_child(bridge)
	for c in glasses.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return glasses


## Muted, warm field palettes (coyote / olive / khaki): they separate from the
## cool blue-grey environment sets without the toy-like saturated cloth.
const ENEMY_PALETTES: Array = [
	{"shirt": Color(0.40, 0.35, 0.27), "pants": Color(0.37, 0.32, 0.25), "carrier": Color(0.34, 0.29, 0.21), "pouch": Color(0.32, 0.27, 0.20), "helmet": Color(0.36, 0.31, 0.24), "boots": Color(0.27, 0.21, 0.15), "gloves": Color(0.16, 0.14, 0.12), "belt": Color(0.20, 0.18, 0.15), "pad": Color(0.15, 0.14, 0.13)},
	{"shirt": Color(0.29, 0.30, 0.22), "pants": Color(0.27, 0.28, 0.21), "carrier": Color(0.25, 0.26, 0.19), "pouch": Color(0.23, 0.24, 0.18), "helmet": Color(0.26, 0.27, 0.20), "boots": Color(0.13, 0.12, 0.11), "gloves": Color(0.13, 0.13, 0.12), "belt": Color(0.17, 0.17, 0.14), "pad": Color(0.14, 0.14, 0.13)},
	{"shirt": Color(0.42, 0.34, 0.26), "pants": Color(0.30, 0.27, 0.22), "carrier": Color(0.29, 0.25, 0.19), "pouch": Color(0.27, 0.23, 0.18), "helmet": Color(0.31, 0.27, 0.21), "boots": Color(0.20, 0.15, 0.11), "gloves": Color(0.15, 0.13, 0.11), "belt": Color(0.16, 0.14, 0.12), "pad": Color(0.14, 0.13, 0.12)},
]


## Material for one recolourable piece of enemy kit (see `kit_role` meta).
static var _merge_cache: Dictionary = {}
static var _fmt_cache: Dictionary = {}


## Vertex-format bitmask of a single-surface triangle mesh (-1 if it can't be merged).
static func _mesh_format(mesh: Mesh) -> int:
	var id := mesh.get_instance_id()
	if _fmt_cache.has(id):
		return int(_fmt_cache[id])
	var fmt := -1
	if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		fmt = -1
	else:
		var arrays := mesh.surface_get_arrays(0)
		fmt = 0
		for i in arrays.size():
			if arrays[i] != null:
				fmt |= 1 << i
	_fmt_cache[id] = fmt
	return fmt


## Folds each joint's kit pieces into one mesh per material, so a guard costs a few dozen
## draw calls and transform updates instead of hundreds. Only plain, visible, single-surface
## pieces with no children are merged (sub-joints, the hand grenade and the muzzle stay
## separate), and only pieces with identical vertex formats share a mesh. Results are cached
## by their exact piece list, so reinforcements of the same look reuse them.
static func merge_enemy_meshes(root: Node3D) -> int:
	var parents: Array[Node] = [root]
	for n in root.find_children("*", "Node3D", true, false):
		if not (n is MeshInstance3D):
			parents.append(n)
	var removed := 0
	for par in parents:
		removed += _merge_children(par as Node3D)
	return removed


static func _merge_children(parent: Node3D) -> int:
	var groups: Dictionary = {}
	for c in parent.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.get_child_count() > 0 or not mi.visible or mi.mesh == null:
			continue
		if mi.material_override == null or mi.mesh.get_surface_count() != 1:
			continue
		var fmt := _mesh_format(mi.mesh)
		if fmt < 0:
			continue
		var key := "%d|%d|%d|%s" % [mi.material_override.get_instance_id(), mi.cast_shadow, fmt, str(mi.get_meta("kit_role", ""))]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(mi)
	var removed := 0
	for key in groups:
		var arr: Array = groups[key]
		if arr.size() < 2:
			continue
		var sig := str(key)
		for m in arr:
			var mi := m as MeshInstance3D
			sig += "|%d:%s" % [mi.mesh.get_instance_id(), str(mi.transform)]
		var merged: ArrayMesh = _merge_cache.get(sig)
		if merged == null:
			var st := SurfaceTool.new()
			for m in arr:
				var mi := m as MeshInstance3D
				st.append_from(mi.mesh, 0, mi.transform)
			merged = st.commit()
			_merge_cache[sig] = merged
		var first := arr[0] as MeshInstance3D
		var out := MeshInstance3D.new()
		out.name = "Kit"
		out.mesh = merged
		out.material_override = first.material_override
		out.cast_shadow = first.cast_shadow
		var role := str(first.get_meta("kit_role", ""))
		if not role.is_empty():
			out.set_meta("kit_role", role)
		parent.add_child(out)
		for m in arr:
			parent.remove_child(m)
			(m as Node).queue_free()
			removed += 1
		removed -= 1
	return removed


static func enemy_kit_material(role: String, col: Color) -> StandardMaterial3D:
	match role:
		"shirt", "pants":
			return _EnemyTex.camo(col)
		"carrier", "belt":
			return _EnemyTex.nylon(col)
		"pouch":
			return _EnemyTex.cordura(col)
		"helmet":
			return _EnemyTex.shell(col, 0.82)
		_:
			return _EnemyTex.rubber(col)


## Enemy leg: baggy ripstop trouser thigh with a cargo pocket, knee pad, shin,
## laced combat boot on a lugged sole.
static func _build_enemy_leg(parent: Node3D, node_name: String, shin_name: String, pos: Vector3, side: float, pal: Dictionary) -> Dictionary:
	var leg := Node3D.new()
	leg.name = node_name
	leg.position = pos
	parent.add_child(leg)
	var pants := enemy_kit_material("pants", pal.pants)
	enemy_mesh(leg, _HumanMesh.thigh(24, 1.10), pants, Vector3.ZERO, Vector3.ZERO, "pants")
	# Cargo pocket + flap on the outer thigh.
	enemy_block(leg, Vector3(0.026, 0.105, 0.086), Vector3(side * 0.083, -0.205, -0.004), pants, 0.012, 0.010, Vector3(0.0, 0.0, side * 4.0), "pants")
	enemy_block(leg, Vector3(0.030, 0.026, 0.090), Vector3(side * 0.085, -0.150, -0.004), pants, 0.012, 0.008, Vector3(0.0, 0.0, side * 4.0), "pants")

	var shin := Node3D.new()
	shin.name = shin_name
	shin.position = Vector3(0.0, -0.41, 0.0)
	leg.add_child(shin)
	var shin_parts: Dictionary = _HumanMesh.shin_and_kneepad(24, 1.10)
	enemy_mesh(shin, shin_parts.shin, pants, Vector3.ZERO, Vector3.ZERO, "pants")
	enemy_mesh(shin, shin_parts.kneepad, enemy_kit_material("pad", pal.pad), Vector3.ZERO, Vector3.ZERO, "pad")
	var boot_parts: Dictionary = _HumanMesh.combat_boot(24)
	enemy_mesh(shin, boot_parts.boot, enemy_kit_material("boots", pal.boots), Vector3.ZERO, Vector3.ZERO, "boots")
	enemy_mesh(shin, boot_parts.sole, _EnemyTex.rubber(Color(0.09, 0.085, 0.08)), Vector3.ZERO, Vector3.ZERO)
	return {"leg": leg, "shin": shin}


## Enemy arm: combat-shirt sleeve with a velcro patch, forearm cuff, glove.
static func _build_enemy_arm(parent: Node3D, node_name: String, forearm_name: String, pos: Vector3, is_right: bool, pal: Dictionary) -> Dictionary:
	var arm := Node3D.new()
	arm.name = node_name
	arm.position = pos
	parent.add_child(arm)
	var shirt := enemy_kit_material("shirt", pal.shirt)
	var side := 1.0 if is_right else -1.0
	enemy_mesh(arm, _HumanMesh.upper_arm(24, true), shirt, Vector3.ZERO, Vector3.ZERO, "shirt")
	# Sleeve pocket / patch panel on the outer shoulder.
	enemy_block(arm, Vector3(0.012, 0.070, 0.064), Vector3(side * 0.054, -0.085, -0.002), enemy_kit_material("pouch", pal.pouch), 0.008, 0.005, Vector3(0.0, 0.0, side * -6.0), "pouch")

	var fore := Node3D.new()
	fore.name = forearm_name
	fore.position = Vector3(0.0, -0.27, 0.0)
	arm.add_child(fore)
	enemy_mesh(fore, _HumanMesh.forearm(24, true), shirt, Vector3.ZERO, Vector3.ZERO, "shirt")
	enemy_mesh(fore, _HumanMesh.gloved_hand(is_right, 24), enemy_kit_material("gloves", pal.gloves), Vector3(0.0, -0.235, 0.0), Vector3.ZERO, "gloves")
	return {"arm": arm, "forearm": fore}


static func build_enemy_body(visual: Node3D) -> Dictionary:
	var pal: Dictionary = ENEMY_PALETTES[randi() % ENEMY_PALETTES.size()]
	var skin_tones: Array[Color] = [
		Color(0.76, 0.61, 0.52),
		Color(0.68, 0.52, 0.43),
		Color(0.82, 0.68, 0.59),
		Color(0.55, 0.40, 0.31),
	]
	var skin_col: Color = skin_tones[randi() % skin_tones.size()]

	# Legs: trousers, knee pads, boots.
	var l_leg_d := _build_enemy_leg(visual, "LeftLeg", "LeftShin", Vector3(-0.10, 0.86, 0.0), -1.0, pal)
	var r_leg_d := _build_enemy_leg(visual, "RightLeg", "RightShin", Vector3(0.10, 0.86, 0.0), 1.0, pal)

	# Torso: combat shirt, plate carrier with shoulder straps, mock collar, battle belt.
	var torso := Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0.0, 0.98, 0.0)
	visual.add_child(torso)
	var shirt := enemy_kit_material("shirt", pal.shirt)
	var carrier := enemy_kit_material("carrier", pal.carrier)
	var pouch := enemy_kit_material("pouch", pal.pouch)
	var belt := enemy_kit_material("belt", pal.belt)
	var hardware := _EnemyTex.shell(Color(0.12, 0.12, 0.12), 0.7, 0.2)
	enemy_mesh(torso, _HumanMesh.human_torso(32, false), shirt, Vector3.ZERO, Vector3.ZERO, "shirt")
	enemy_mesh(torso, _HumanMesh.enemy_gaiter(1.0), shirt, Vector3.ZERO, Vector3.ZERO, "shirt")
	enemy_mesh(torso, _HumanMesh.enemy_carrier(32), carrier, Vector3.ZERO, Vector3.ZERO, "carrier")
	for sd in [-1.0, 1.0]:
		var s := float(sd)
		var path: Array = [
			Vector3(s * 0.086, 0.372, -0.122),
			Vector3(s * 0.092, 0.428, -0.098),
			Vector3(s * 0.097, 0.468, -0.050),
			Vector3(s * 0.099, 0.481, 0.000),
			Vector3(s * 0.096, 0.466, 0.052),
			Vector3(s * 0.091, 0.424, 0.100),
			Vector3(s * 0.086, 0.372, 0.124),
		]
		enemy_mesh(torso, _HumanMesh.sweep_band("e_strap_%d" % int(s), path, Vector3.RIGHT, 0.028, 0.0065), carrier, Vector3.ZERO, Vector3.ZERO, "carrier")
	# Front: three rifle-mag pouches with flaps, admin pouch on the chest.
	for i in 3:
		var px := -0.068 + float(i) * 0.068
		enemy_block(torso, Vector3(0.060, 0.092, 0.034), Vector3(px, 0.112, -0.137), pouch, 0.010, 0.007, Vector3.ZERO, "pouch")
		enemy_block(torso, Vector3(0.063, 0.022, 0.038), Vector3(px, 0.162, -0.139), pouch, 0.010, 0.007, Vector3(-6.0, 0.0, 0.0), "pouch")
	enemy_block(torso, Vector3(0.140, 0.070, 0.020), Vector3(0.0, 0.290, -0.150), pouch, 0.012, 0.007, Vector3(-4.0, 0.0, 0.0), "pouch")
	# Back: zip-on hydration panel; left side radio pouch with whip antenna.
	enemy_block(torso, Vector3(0.200, 0.230, 0.030), Vector3(0.0, 0.215, 0.150), pouch, 0.022, 0.010, Vector3.ZERO, "pouch")
	enemy_block(torso, Vector3(0.042, 0.110, 0.060), Vector3(-0.186, 0.150, 0.040), pouch, 0.012, 0.008, Vector3.ZERO, "pouch")
	enemy_cyl(torso, 0.0035, 0.30, Vector3(-0.192, 0.345, 0.058), hardware, 6, Vector3(-8.0, 0.0, -6.0))
	# Battle belt with cobra buckle, hip pouches and a dump pouch.
	var belt_parts: Dictionary = _HumanMesh.waist_belt(28, 0.150, 0.104)
	enemy_mesh(torso, belt_parts.strap, belt, Vector3(0.0, -0.02, 0.0), Vector3.ZERO, "belt")
	enemy_block(torso, Vector3(0.050, 0.034, 0.016), Vector3(0.0, -0.02, -0.120), hardware, 0.006, 0.004)
	enemy_block(torso, Vector3(0.040, 0.070, 0.050), Vector3(-0.170, -0.050, -0.040), pouch, 0.010, 0.007, Vector3(0.0, 20.0, 0.0), "pouch")
	enemy_block(torso, Vector3(0.090, 0.085, 0.055), Vector3(0.115, -0.070, 0.115), pouch, 0.020, 0.012, Vector3(0.0, -30.0, 0.0), "pouch")

	# Arms.
	var l_arm_d := _build_enemy_arm(torso, "LeftArm", "LeftForearm", Vector3(-0.195, 0.375, 0.0), false, pal)
	var r_arm_d := _build_enemy_arm(torso, "RightArm", "RightForearm", Vector3(0.195, 0.375, 0.0), true, pal)

	# Head directly under Visual (`Visual/Head`): face, high-cut helmet with rails,
	# NVG shroud and battery pack, ballistic goggles.
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 1.60, -0.015)
	visual.add_child(head)
	_mesh_inst(head, _HumanMesh.head_and_neck(32), _TexGen.human_face(skin_col))
	# Everything helmet-mounted lives under `Head/Helmet` so a kind can swap it out.
	var helm := Node3D.new()
	helm.name = "Helmet"
	head.add_child(helm)
	var helmet := enemy_kit_material("helmet", pal.helmet)
	enemy_mesh(helm, _HumanMesh.enemy_helmet(36), helmet, Vector3.ZERO, Vector3.ZERO, "helmet")
	for sd in [-1.0, 1.0]:
		var s := float(sd)
		enemy_block(helm, Vector3(0.009, 0.020, 0.070), Vector3(s * 0.112, 0.068, 0.006), helmet, 0.004, 0.003, Vector3(0.0, 0.0, s * -14.0), "helmet")
	enemy_block(helm, Vector3(0.046, 0.030, 0.014), Vector3(0.0, 0.130, -0.094), hardware, 0.008, 0.005, Vector3(45.0, 0.0, 0.0))
	enemy_block(helm, Vector3(0.064, 0.036, 0.022), Vector3(0.0, 0.074, 0.136), pouch, 0.010, 0.006, Vector3(-22.0, 0.0, 0.0), "pouch")

	# Dedicated per-enemy lens material for visor telegraphing / time-stop colours.
	var visor_mat := _EnemyTex.lens(VISOR)
	var goggles: Dictionary = _HumanMesh.enemy_goggles(20)
	enemy_mesh(head, goggles.frame, _EnemyTex.rubber(Color(0.07, 0.07, 0.07)), Vector3.ZERO, Vector3.ZERO, "", false)
	enemy_mesh(head, goggles.lens, visor_mat, Vector3.ZERO, Vector3.ZERO, "", false)
	enemy_mesh(head, _HumanMesh.arc_plate("goggle_strap", 0.655, 1.345, [[0.0, 0.044, 0.091, 0.106, 0.004], [1.0, 0.028, 0.091, 0.106, 0.004]], 0.004, 24, true), _EnemyTex.rubber(Color(0.07, 0.07, 0.07)), Vector3.ZERO, Vector3.ZERO, "", false)

	# Enemy carbine directly under Visual (`Visual/Gun`)
	var rifle := carbine(visual)
	rifle.position = Vector3(0.19, 1.22, -0.29)
	var r_grip := torso.transform.affine_inverse() * (rifle.transform * Vector3(0.0, -0.04, 0.04))
	var l_forend := torso.transform.affine_inverse() * (rifle.transform * Vector3(0.0, -0.01, -0.15))
	pose_arm_ik(r_arm_d.arm, r_arm_d.forearm, r_grip, Vector3(0.45, -0.85, 0.45))
	pose_arm_ik(l_arm_d.arm, l_arm_d.forearm, l_forend, Vector3(-0.45, -0.85, 0.45))

	var muzzle_point := rifle.get_node("Muzzle") as Marker3D
	return {
		"left_leg": l_leg_d.leg,
		"right_leg": r_leg_d.leg,
		"left_shin": l_leg_d.shin,
		"right_shin": r_leg_d.shin,
		"torso": torso,
		"left_arm": l_arm_d.arm,
		"right_arm": r_arm_d.arm,
		"left_forearm": l_arm_d.forearm,
		"right_forearm": r_arm_d.forearm,
		"head": head,
		"visor_mat": visor_mat,
		"rifle": rifle,
		"muzzle": muzzle_point,
	}
