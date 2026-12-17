class_name EnemyTex
extends RefCounted

## Procedural PBR materials for the hostile soldiers: tonal camo ripstop, MOLLE
## nylon webbing, matte painted helmet / plate shells, moulded rubber and lens
## glass. Every texture is a small greyscale-ish detail map synthesised once on
## the CPU and tinted per material, and every material is cached by
## (kind, tint) so all enemies on screen share them (cheap to batch).
## Mapping is object-space triplanar, so the cached lofted meshes need no UVs.

static var _tex: Dictionary = {}
static var _mats: Dictionary = {}

const _SIZE := 256


## Tonal camouflage ripstop (combat shirt / trousers / boonie / ghillie).
static func camo(tint: Color, rough: float = 0.9) -> StandardMaterial3D:
	return _mat("camo", tint, rough, 0.0, 0.6, 2.6)


## Double-sided camo sheet (hat brims, ghillie drapes, scarf tails).
static func camo_sheet(tint: Color, rough: float = 0.92) -> StandardMaterial3D:
	var key := "sheet_%s" % tint.to_html(false)
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := (_mat("camo", tint, rough, 0.0, 0.85, 2.6)).duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


## Plain ripstop cloth, no camo blotches (scarves, slings, armbands).
static func cloth(tint: Color, rough: float = 0.9) -> StandardMaterial3D:
	return _mat("ripstop", tint, rough, 0.0, 0.7, 3.4)


## 500D nylon with horizontal MOLLE webbing rows (plate carriers, pouches, belts).
static func nylon(tint: Color, rough: float = 0.86) -> StandardMaterial3D:
	return _mat("nylon", tint, rough, 0.0, 1.0, 2.2)


## Plain cordura for pouches (no webbing rows, finer weave).
static func cordura(tint: Color, rough: float = 0.86) -> StandardMaterial3D:
	return _mat("cordura", tint, rough, 0.0, 0.8, 4.0)


## Matte painted polymer / composite shell (helmets, plates, kneepads, gun furniture).
static func shell(tint: Color, rough: float = 0.78, metal: float = 0.0) -> StandardMaterial3D:
	return _mat("shell", tint, rough, metal, 0.55, 3.0)


## Moulded rubber / leather (boots, gloves, soles, goggle frames).
static func rubber(tint: Color, rough: float = 0.84) -> StandardMaterial3D:
	return _mat("rubber", tint, rough, 0.0, 0.7, 5.0)


## Blued / parkerised steel (barrels, receivers).
static func steel(tint: Color, rough: float = 0.6, metal: float = 0.7) -> StandardMaterial3D:
	return _mat("shell", tint, rough, metal, 0.35, 4.0)


## Glossy tinted lens. Returned UNSHARED (callers recolour it at runtime).
static func lens(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.22
	m.metallic = 0.35
	m.metallic_specular = 0.8
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	return m


## Emissive accent (visor slits etc.).
static func glow(tint: Color, energy: float = 1.4) -> StandardMaterial3D:
	var key := "glow_%s_%.2f" % [tint.to_html(), energy]
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.5
	m.emission_enabled = true
	m.emission = tint
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


static func _mat(kind: String, tint: Color, rough: float, metal: float, normal_scale: float, uv_scale: float) -> StandardMaterial3D:
	var key := "%s_%s_%.2f_%.2f" % [kind, tint.to_html(false), rough, metal]
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var tex := _ensure(kind)
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = tex["albedo"] as Texture2D
	m.roughness = rough
	m.roughness_texture = tex["rough"] as Texture2D
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic = metal
	m.metallic_specular = 0.42 if metal < 0.2 else 0.6
	m.normal_enabled = true
	m.normal_texture = tex["normal"] as Texture2D
	m.normal_scale = normal_scale
	m.ao_enabled = true
	m.ao_texture = tex["ao"] as Texture2D
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.ao_light_affect = 0.5
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_triplanar_sharpness = 2.0
	m.uv1_scale = Vector3.ONE * uv_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m


static func _ensure(kind: String) -> Dictionary:
	if _tex.has(kind):
		return _tex[kind] as Dictionary
	var res: Dictionary
	match kind:
		"camo":
			res = _gen_cloth(true)
		"ripstop":
			res = _gen_cloth(false)
		"nylon":
			res = _gen_nylon(true)
		"cordura":
			res = _gen_nylon(false)
		"rubber":
			res = _gen_rubber()
		_:
			res = _gen_shell()
	_tex[kind] = res
	return res


static func _noise(seed_val: int, freq: float, octaves: int = 3, ntype := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> PackedByteArray:
	var fn := FastNoiseLite.new()
	fn.seed = seed_val
	fn.noise_type = ntype
	fn.frequency = freq
	fn.fractal_octaves = octaves
	return fn.get_seamless_image(_SIZE, _SIZE, false, false, 0.1, true).get_data()


static func _b(v: float) -> int:
	return clampi(int(v * 255.0 + 0.5), 0, 255)


static func _ss(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Ripstop: plain weave with a reinforcing grid every 6 px; optional tonal
## three-colour camo blotches (brownish / greenish / pale) that read as a real
## pattern once multiplied by the kit tint.
static func _gen_cloth(with_camo: bool) -> Dictionary:
	var w := _SIZE
	var total := w * w
	var n_a := _noise(811, 0.018, 3)
	var n_b := _noise(812, 0.024, 3)
	var n_c := _noise(813, 0.03, 2)
	var n_fold := _noise(814, 0.012, 2)
	var n_fuzz := _noise(815, 0.35, 1)
	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)
	for y in w:
		for x in w:
			var i := y * w + x
			var weave := 0.5 + 0.5 * (1.0 if ((x + y) & 1) == 0 else -1.0) * 0.4
			var grid := 1.0 if (x % 5 == 0 or y % 5 == 0) else 0.0
			var fold := float(n_fold[i]) / 255.0
			var fuzz := float(n_fuzz[i]) / 255.0
			var r := 1.0
			var g := 1.0
			var b := 1.0
			if with_camo:
				var a := float(n_a[i]) / 255.0
				var bb := float(n_b[i]) / 255.0
				var c := float(n_c[i]) / 255.0
				var dark := _ss(0.56, 0.62, a)
				var mid := _ss(0.58, 0.64, bb) * (1.0 - dark)
				var pale := _ss(0.62, 0.68, c) * (1.0 - dark) * (1.0 - mid)
				# Brown blotches, green-grey patches, pale highlights.
				r = 1.0 - dark * 0.30 - mid * 0.20 + pale * 0.14
				g = 1.0 - dark * 0.34 - mid * 0.10 + pale * 0.14
				b = 1.0 - dark * 0.36 - mid * 0.22 + pale * 0.10
			var shade := 0.86 + weave * 0.05 - grid * 0.02 + (fold - 0.5) * 0.10 + (fuzz - 0.5) * 0.04
			var o := i * 4
			albedo[o] = _b(r * shade)
			albedo[o + 1] = _b(g * shade)
			albedo[o + 2] = _b(b * shade)
			albedo[o + 3] = 255
			height[i] = _b(0.45 + weave * 0.10 + grid * 0.08 + (fold - 0.5) * 0.35)
			rough[i] = _b(0.92 - grid * 0.04 + (fuzz - 0.5) * 0.05)
	return _finish(albedo, height, rough, 2.2)


## Nylon: fine basket weave + (optionally) MOLLE rows: 25 mm webbing bands with
## stitched slots, which read as PALS webbing on carriers.
static func _gen_nylon(molle: bool) -> Dictionary:
	var w := _SIZE
	var total := w * w
	var n_dirt := _noise(821, 0.02, 3)
	var n_fuzz := _noise(822, 0.4, 1)
	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)
	# One texture tile = 256 px; 8 rows of webbing per tile.
	var row_h := 32
	for y in w:
		for x in w:
			var i := y * w + x
			var basket := 1.0 if (((x >> 1) + (y >> 1)) & 1) == 0 else 0.0
			var dirt := float(n_dirt[i]) / 255.0
			var fuzz := float(n_fuzz[i]) / 255.0
			var band := 0.0
			var edge := 0.0
			var stitch := 0.0
			if molle:
				var ry := y % row_h
				band = 1.0 if (ry >= 4 and ry < 20) else 0.0
				edge = 1.0 if (ry == 4 or ry == 19) else 0.0
				# Bar-tack stitch between slots every 38 px.
				var sx := x % 38
				stitch = band * (1.0 if sx < 3 else 0.0)
			var shade := 0.84 + basket * 0.05 + (dirt - 0.5) * 0.12 + (fuzz - 0.5) * 0.04 - edge * 0.25 + band * 0.04 - stitch * 0.10
			var o := i * 4
			albedo[o] = _b(shade)
			albedo[o + 1] = _b(shade)
			albedo[o + 2] = _b(shade * 0.98)
			albedo[o + 3] = 255
			height[i] = _b(0.40 + basket * 0.08 + band * 0.30 - edge * 0.20 - stitch * 0.12 + (dirt - 0.5) * 0.10)
			rough[i] = _b(0.84 + (1.0 - basket) * 0.04 + (fuzz - 0.5) * 0.06)
	return _finish(albedo, height, rough, 2.6)


## Painted polymer / composite: fine orange-peel grain, soft scuffs where paint
## is worn, slightly glossier in the worn spots.
static func _gen_shell() -> Dictionary:
	var w := _SIZE
	var total := w * w
	var n_grain := _noise(831, 0.45, 2)
	var n_scuff := _noise(832, 0.03, 4)
	var n_mottle := _noise(833, 0.01, 2)
	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)
	for i in total:
		var grain := float(n_grain[i]) / 255.0
		var scuff := _ss(0.66, 0.80, float(n_scuff[i]) / 255.0)
		var mottle := float(n_mottle[i]) / 255.0
		var shade := 0.90 + (grain - 0.5) * 0.05 + (mottle - 0.5) * 0.10 + scuff * 0.10
		var o := i * 4
		albedo[o] = _b(shade)
		albedo[o + 1] = _b(shade)
		albedo[o + 2] = _b(shade)
		albedo[o + 3] = 255
		height[i] = _b(0.5 + (grain - 0.5) * 0.25 - scuff * 0.08)
		rough[i] = _b(0.90 - scuff * 0.22 + (grain - 0.5) * 0.06)
	return _finish(albedo, height, rough, 1.4)


## Rubber / leather: pebbled grain with flex creases.
static func _gen_rubber() -> Dictionary:
	var w := _SIZE
	var total := w * w
	var fn := FastNoiseLite.new()
	fn.seed = 841
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.frequency = 0.16
	fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var n_cell := fn.get_seamless_image(w, w, false, false, 0.1, true).get_data()
	var n_crease := _noise(842, 0.03, 3)
	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)
	for i in total:
		var pebble := 1.0 - float(n_cell[i]) / 255.0
		var crease_n := float(n_crease[i]) / 255.0
		var crease := 1.0 - _ss(0.0, 0.06, absf(crease_n - 0.5))
		var shade := 0.86 + pebble * 0.08 - crease * 0.10 + (crease_n - 0.5) * 0.08
		var o := i * 4
		albedo[o] = _b(shade)
		albedo[o + 1] = _b(shade * 0.98)
		albedo[o + 2] = _b(shade * 0.96)
		albedo[o + 3] = 255
		height[i] = _b(0.4 + pebble * 0.35 - crease * 0.25)
		rough[i] = _b(0.9 - pebble * 0.08)
	return _finish(albedo, height, rough, 2.0)


static func _finish(albedo: PackedByteArray, height: PackedByteArray, rough: PackedByteArray, bump: float) -> Dictionary:
	var w := _SIZE
	var a_img := Image.create_from_data(w, w, false, Image.FORMAT_RGBA8, albedo)
	a_img.generate_mipmaps()
	var n_img := Image.create_from_data(w, w, false, Image.FORMAT_L8, height)
	n_img.bump_map_to_normal_map(bump)
	n_img.generate_mipmaps()
	var r_img := Image.create_from_data(w, w, false, Image.FORMAT_L8, rough)
	r_img.generate_mipmaps()
	var ao := PackedByteArray()
	ao.resize(height.size())
	for i in height.size():
		ao[i] = _b(0.72 + 0.28 * _ss(0.15, 0.6, float(height[i]) / 255.0))
	var ao_img := Image.create_from_data(w, w, false, Image.FORMAT_L8, ao)
	ao_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(a_img),
		"normal": ImageTexture.create_from_image(n_img),
		"rough": ImageTexture.create_from_image(r_img),
		"ao": ImageTexture.create_from_image(ao_img),
	}
