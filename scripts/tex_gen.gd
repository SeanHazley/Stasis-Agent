class_name TexGen
extends RefCounted

## Synchronous procedural PBR texture & material generator (Godot 4.8 GL Compatibility).
## All textures are synthesized once on CPU via FastNoiseLite + PackedByteArray +
## Image.bump_map_to_normal_map + ImageTexture.create_from_image and cached statically.

const MIN_ROUGH := 0.72

static var _cache: Dictionary = {}


static func concrete_floor(tint: Color = Color(0.32, 0.35, 0.39)) -> StandardMaterial3D:
	var tex := _ensure_concrete_floor()
	var mat := _make_mat(tint, 0.88, 0.04, tex, 0.96, 0.38)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
	return mat


static func concrete_wall(tint: Color = Color(0.30, 0.33, 0.37)) -> StandardMaterial3D:
	var tex := _ensure_concrete_wall()
	var mat := _make_mat(tint, 0.90, 0.03, tex, 0.88, 0.30)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(0.24, 0.24, 0.24)
	return mat


static func corrugated_steel(tint: Color = Color(0.24, 0.32, 0.38)) -> StandardMaterial3D:
	var tex := _ensure_corrugated_steel()
	var mat := _make_mat(tint, 0.78, 0.45, tex, 1.12, 0.56, 0.22, 0.45)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(0.50, 0.50, 0.50)
	return mat


static func wood_crate(tint: Color = Color(0.46, 0.38, 0.29)) -> StandardMaterial3D:
	var tex := _ensure_wood_crate()
	var mat := _make_mat(tint, 0.86, 0.04, tex, 0.95, 0.30)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(0.85, 0.85, 0.85)
	return mat


static func fabric(tint: Color, rough: float = 0.86) -> StandardMaterial3D:
	var tex := _ensure_fabric()
	var mat := _make_mat(tint, rough, 0.02, tex, 0.74, 0.24, 0.36, 0.48)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(3.2, 3.2, 3.2)
	return mat


static func leather(tint: Color, rough: float = 0.76) -> StandardMaterial3D:
	var tex := _ensure_leather()
	var mat := _make_mat(tint, rough, 0.05, tex, 0.82, 0.42, 0.32, 0.44)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(3.2, 3.2, 3.2)
	return mat


static func armor(tint: Color, rough: float = 0.75, metal: float = 0.34) -> StandardMaterial3D:
	var tex := _ensure_armor()
	var mat := _make_mat(tint, rough, metal, tex, 0.78, 0.48, 0.38, 0.52)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(3.0, 3.0, 3.0)
	return mat


static func gunmetal(tint: Color = Color(0.26, 0.29, 0.33), rough: float = 0.74, metal: float = 0.52) -> StandardMaterial3D:
	var tex := _ensure_gunmetal()
	var mat := _make_mat(tint, rough, metal, tex, 0.68, 0.58, 0.34, 0.46)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(4.0, 4.0, 4.0)
	return mat


static func gothic_stone(tint: Color = Color(0.42, 0.39, 0.36)) -> StandardMaterial3D:
	var tex := _ensure_gothic_stone()
	var mat := _make_mat(tint, 0.88, 0.02, tex, 1.08, 0.32)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(0.32, 0.32, 0.32)
	return mat


static func weathered_wood(tint: Color = Color(0.36, 0.27, 0.20)) -> StandardMaterial3D:
	var tex := _ensure_weathered_wood()
	var mat := _make_mat(tint, 0.87, 0.03, tex, 0.98, 0.28)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(0.48, 0.48, 0.48)
	return mat


static func human_skin(tint: Color = Color(0.76, 0.61, 0.52)) -> StandardMaterial3D:
	var tex := _ensure_human_skin()
	var mat := _make_mat(tint, 0.75, 0.0, tex, 0.38, 0.34, 0.28, 0.62)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = false
	mat.uv1_scale = Vector3(3.5, 3.5, 3.5)
	return mat


static func human_face(skin_tint: Color = Color(0.76, 0.61, 0.52)) -> StandardMaterial3D:
	var tex := _ensure_human_face()
	var mat := _make_mat(skin_tint, 0.75, 0.0, tex, 0.48, 0.34, 0.28, 0.62)
	mat.uv1_triplanar = false
	mat.uv1_scale = Vector3.ONE
	return mat


static func human_hair(tint: Color = Color(0.10, 0.11, 0.13)) -> StandardMaterial3D:
	var tex := _ensure_human_hair()
	var mat := _make_mat(tint, 0.74, 0.06, tex, 0.78, 0.48, 0.38, 0.55)
	mat.uv1_triplanar = false
	mat.uv1_scale = Vector3(1.5, 1.0, 1.0)
	return mat


static func _make_mat(
	tint: Color,
	rough: float,
	metal: float,
	tex: Dictionary,
	normal_scale: float,
	spec: float,
	rim_val: float = 0.0,
	rim_tint_val: float = 0.45
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	# Trilinear + anisotropic: keeps floors and walls sharp at grazing angles instead of
	# smearing into the lowest mip.
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_color = tint
	mat.albedo_texture = tex["albedo"] as Texture2D
	mat.roughness = maxf(rough, MIN_ROUGH)
	if tex.has("rough"):
		mat.roughness_texture = tex["rough"] as Texture2D
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	if tex.has("ao"):
		mat.ao_enabled = true
		mat.ao_texture = tex["ao"] as Texture2D
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.ao_light_affect = 0.62
	mat.metallic = metal
	mat.metallic_specular = spec
	mat.normal_enabled = true
	mat.normal_texture = tex["normal"] as Texture2D
	mat.normal_scale = normal_scale
	if rim_val > 0.01:
		mat.rim_enabled = true
		mat.rim = rim_val
		mat.rim_tint = rim_tint_val
	mat.emission_enabled = false
	mat.emission = Color.BLACK
	mat.emission_energy_multiplier = 0.0
	return mat


static func _noise(
	seed_val: int,
	noise_type: FastNoiseLite.NoiseType,
	freq: float,
	octaves: int = 3,
	gain: float = 0.5
) -> FastNoiseLite:
	var fn := FastNoiseLite.new()
	fn.seed = seed_val
	fn.noise_type = noise_type
	fn.frequency = freq
	fn.fractal_octaves = octaves
	fn.fractal_gain = gain
	return fn


static func _noise_bytes(fn: FastNoiseLite, w: int, h: int, seamless: bool = true) -> PackedByteArray:
	var img: Image
	if seamless:
		img = fn.get_seamless_image(w, h, false, false, 0.1, true)
	else:
		img = fn.get_image(w, h, false, false, true)
	return img.get_data()


static func _get_brush_field(w: int, h: int) -> PackedByteArray:
	var key := "brush_%dx%d" % [w, h]
	if _cache.has(key):
		return _cache[key] as PackedByteArray
	var bw := maxi(16, w >> 2)
	var brush := _noise_bytes(_noise(4041, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.08, 3), bw, h)
	_cache[key] = brush
	return brush


static func apply_painterly_brushwork(
	w: int,
	h: int,
	albedo_bytes: PackedByteArray,
	height_bytes: PackedByteArray,
	strength: float = 1.0
) -> Dictionary:
	if strength <= 0.001:
		return {"albedo": albedo_bytes, "height": height_bytes}
	var s := clampf(strength, 0.0, 1.5)
	var bw := maxi(16, w >> 2)
	var brush_bytes := _get_brush_field(w, h)
	var a_out := albedo_bytes.duplicate()
	var h_out := height_bytes.duplicate()

	for y in h:
		var row := y * w
		var brow := y * bw
		var brow2 := ((y + (h >> 1)) % h) * bw
		for x in w:
			var idx := row + x
			var o := idx * 4
			var sx := mini(bw - 1, int(float((x + (y >> 1)) % w) * float(bw) / float(w)))
			var sx2 := mini(bw - 1, int(float(posmod(x + h - 1 - (y >> 1), w)) * float(bw) / float(w)))
			var brush_main := float(brush_bytes[brow + sx]) / 255.0 - 0.5
			var brush_cross := float(brush_bytes[brow2 + sx2]) / 255.0 - 0.5
			var brush := brush_main * 0.74 + brush_cross * 0.26

			var r := float(a_out[o]) / 255.0
			var g := float(a_out[o + 1]) / 255.0
			var b := float(a_out[o + 2]) / 255.0
			var luma := r * 0.299 + g * 0.587 + b * 0.114

			# Subtle tonal plane faceting + directional brush-stroke luminance modulation
			var q_luma := roundf(luma * 9.0) / 9.0
			var target_scale := lerpf(1.0, q_luma / maxf(luma, 0.04), 0.22 * s)
			var stroke_mod := 1.0 + brush * (0.14 * s)
			var gain := target_scale * stroke_mod
			r *= gain
			g *= gain
			b *= gain

			# Warm-ochre highlight / cool Prussian-slate crevice pigment temperature shift
			var hi := _smoothstep(0.52, 0.94, luma) * (0.052 * s)
			r += hi
			g += hi * 0.52
			b -= hi * 0.72

			var lo := (1.0 - _smoothstep(0.10, 0.52, luma)) * (0.046 * s)
			r -= lo * 0.72
			g += lo * 0.16
			b += lo * 0.92

			a_out[o] = _b(clampf(r, 0.06, 1.0))
			a_out[o + 1] = _b(clampf(g, 0.06, 1.0))
			a_out[o + 2] = _b(clampf(b, 0.06, 1.0))

			# Impasto brushstroke ridges fed into bump-to-normal generation
			var hv := float(h_out[idx]) / 255.0 + brush * (0.16 * s)
			h_out[idx] = _b(clampf(hv, 0.02, 1.0))

	return {"albedo": a_out, "height": h_out}


static func _finalize_textures(
	w: int,
	h: int,
	albedo_bytes: PackedByteArray,
	height_bytes: PackedByteArray,
	bump_strength: float,
	rough_bytes: PackedByteArray = PackedByteArray(),
	painterly_strength: float = 1.0
) -> Dictionary:
	var painted := apply_painterly_brushwork(w, h, albedo_bytes, height_bytes, painterly_strength)
	var h_bytes: PackedByteArray = painted["height"] as PackedByteArray
	var a_img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, painted["albedo"] as PackedByteArray)
	a_img.generate_mipmaps()
	var n_img := Image.create_from_data(w, h, false, Image.FORMAT_L8, h_bytes)
	n_img.bump_map_to_normal_map(bump_strength)
	n_img.generate_mipmaps()
	# Derive baked cavity Ambient Occlusion map from height map for deep crevice contrast
	var ao_bytes := PackedByteArray()
	ao_bytes.resize(h_bytes.size())
	for i in h_bytes.size():
		var hv := float(h_bytes[i]) / 255.0
		var ao_v := 0.42 + 0.58 * _smoothstep(0.06, 0.72, hv)
		ao_bytes[i] = _b(ao_v)
	var ao_img := Image.create_from_data(w, h, false, Image.FORMAT_L8, ao_bytes)
	ao_img.generate_mipmaps()
	var out := {
		"albedo": ImageTexture.create_from_image(a_img),
		"normal": ImageTexture.create_from_image(n_img),
		"ao": ImageTexture.create_from_image(ao_img),
	}
	if not rough_bytes.is_empty():
		var r_img := Image.create_from_data(w, h, false, Image.FORMAT_L8, rough_bytes)
		r_img.generate_mipmaps()
		out["rough"] = ImageTexture.create_from_image(r_img)
	return out


static func _b(v: float) -> int:
	return clampi(int(v * 255.0 + 0.5), 0, 255)


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _ensure_concrete_floor() -> Dictionary:
	if _cache.has("concrete_floor"):
		return _cache["concrete_floor"] as Dictionary
	var w := 512
	var h := 512
	var total := w * h
	var n_macro := _noise_bytes(_noise(101, FastNoiseLite.TYPE_PERLIN, 0.016, 4), w, h)
	var n_grain := _noise_bytes(_noise(102, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.085, 3), w, h)
	var n_speck := _noise_bytes(_noise(103, FastNoiseLite.TYPE_CELLULAR, 0.22, 2), w, h)
	var n_scuff := _noise_bytes(_noise(104, FastNoiseLite.TYPE_PERLIN, 0.011, 2), w, h)
	var fn_crack := _noise(105, FastNoiseLite.TYPE_PERLIN, 0.026, 3)
	var n_crack := _noise_bytes(fn_crack, w, h)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)

	for y in h:
		var row := y * w
		var qy := y >> 8
		var ly := y & 255
		var dy := ly if ly < 128 else 256 - ly
		for x in w:
			var idx := row + x
			var qx := x >> 8
			var lx := x & 255
			var dx := lx if lx < 128 else 256 - lx
			var edge := dx if dx < dy else dy

			var macro := float(n_macro[idx]) / 255.0
			var grain := float(n_grain[idx]) / 255.0
			var speck := float(n_speck[idx]) / 255.0
			var scuff := float(n_scuff[idx]) / 255.0
			var crack_v := absf(float(n_crack[idx]) / 255.0 - 0.5) * 2.0

			var slab_shift := (((qx * 3 + qy * 5) & 3) - 1.5) * 0.028
			var shade := 0.83 + macro * 0.15 + (grain - 0.5) * 0.11 + slab_shift
			var h_val := 0.62 + macro * 0.16 + grain * 0.14
			var r_val := 0.90 + (grain - 0.5) * 0.08

			# Aggregate mineral flecks & weathered pitting
			if speck > 0.82:
				shade += 0.08
				h_val += 0.07
			elif speck < 0.15:
				shade -= 0.10
				h_val -= 0.16
				r_val += 0.06

			# Fine hairline settlement cracks across slabs
			if crack_v < 0.030 and macro < 0.48:
				var crack_m := 1.0 - _smoothstep(0.010, 0.030, crack_v)
				shade *= lerpf(1.0, 0.80, crack_m)
				h_val -= crack_m * 0.12
				r_val = minf(1.0, r_val + crack_m * 0.08)

			# Worn boot/tire scuff bands & oil-dampened sheen patches
			var scuff_band := _smoothstep(0.58, 0.84, scuff) * (0.72 + 0.28 * sin(float(x) * 0.024 + float(y) * 0.018))
			if scuff_band > 0.01:
				shade -= scuff_band * 0.15
				r_val -= scuff_band * 0.16

			# Crisp double-beveled slab expansion grooves with chipped lip highlight
			var chip := (grain - 0.5) * 1.6
			var ef := float(edge) + chip
			if ef <= 2.4:
				shade *= 0.40
				h_val = 0.07
				r_val = 1.0
			elif ef <= 7.2:
				var bevel := _smoothstep(2.4, 7.2, ef)
				var lip := sin(bevel * PI) * 0.07
				shade *= lerpf(0.54, 1.05, bevel) + lip
				h_val = lerpf(0.13, h_val, bevel) + lip * 0.4
				r_val = lerpf(0.98, r_val, bevel)

			var o := idx * 4
			albedo[o] = _b(shade * 0.98)
			albedo[o + 1] = _b(shade * 0.99)
			albedo[o + 2] = _b(shade)
			albedo[o + 3] = 255
			height[idx] = _b(clampf(h_val, 0.02, 1.0))
			rough[idx] = _b(clampf(r_val, 0.74, 1.0))

	var res := _finalize_textures(w, h, albedo, height, 4.8, rough)
	_cache["concrete_floor"] = res
	return res


static func _ensure_concrete_wall() -> Dictionary:
	if _cache.has("concrete_wall"):
		return _cache["concrete_wall"] as Dictionary
	var w := 512
	var h := 512
	var total := w * h
	var n_macro := _noise_bytes(_noise(201, FastNoiseLite.TYPE_PERLIN, 0.019, 4), w, h)
	var n_pores := _noise_bytes(_noise(202, FastNoiseLite.TYPE_CELLULAR, 0.16, 2), w, h)
	# Vertically stretched grime streaks via 512x64 seamless noise
	var n_streak := _noise_bytes(_noise(203, FastNoiseLite.TYPE_PERLIN, 0.075, 3), w, 64)
	# Horizontal shuttering board imprint via 64x512 noise
	var n_form := _noise_bytes(_noise(204, FastNoiseLite.TYPE_PERLIN, 0.095, 2), 64, h)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)

	for y in h:
		var row := y * w
		var srow := (y >> 3) * w
		var frow := y * 64
		var py := y & 127
		var ey := py if py < 64 else 128 - py
		var cy := absf(float(py) - 64.0)
		for x in w:
			var idx := row + x
			var px := x & 255
			var ex := px if px < 128 else 256 - px

			var macro := float(n_macro[idx]) / 255.0
			var pore := float(n_pores[idx]) / 255.0
			var streak := float(n_streak[srow + x]) / 255.0
			var form_grain := float(n_form[frow + (x >> 3)]) / 255.0

			var shade := 0.85 + macro * 0.12 + (form_grain - 0.5) * 0.06
			var h_val := 0.64 + macro * 0.16 + (form_grain - 0.5) * 0.07
			var r_val := 0.91 + (macro - 0.5) * 0.08

			# Air-pocket bug holes
			if pore < 0.18:
				var pit := _smoothstep(0.18, 0.04, pore)
				shade -= pit * 0.16
				h_val -= pit * 0.26
				r_val += pit * 0.06

			# Vertical weathering grime & mineral efflorescence beneath seams
			var seam_drip := exp(-float(py) * 0.032) * 0.58 + exp(-float(128 - py) * 0.032) * 0.26
			var grime := _smoothstep(0.42, 0.84, streak) * (0.28 + seam_drip * 0.58)
			shade *= (1.0 - grime * 0.28)
			r_val = minf(1.0, r_val + grime * 0.06)

			# Formwork horizontal & vertical panel seams with chiseled bevel
			var seam_e := ex if ex < ey else ey
			var seam_jit := float(seam_e) + (form_grain - 0.5) * 1.1
			if seam_jit <= 2.2:
				shade *= 0.44
				h_val = 0.09
				r_val = 1.0
			elif seam_jit <= 6.0:
				var bev := _smoothstep(2.2, 6.0, seam_jit)
				shade *= lerpf(0.60, 1.04, bev)
				h_val = lerpf(0.16, h_val, bev)

			# Tie-rod dimples (2 per 256x128 poured panel) with faint rust weep
			var cx1 := absf(float(px) - 64.0)
			var cx2 := absf(float(px) - 192.0)
			var cx := cx1 if cx1 < cx2 else cx2
			var d_tie := sqrt(cx * cx + cy * cy)
			if d_tie < 9.5:
				var cone := 1.0 - _smoothstep(2.0, 9.5, d_tie)
				h_val -= cone * 0.44
				shade *= (1.0 - cone * 0.36)
				r_val = 0.98

			var tint_r := shade * 0.99
			var tint_g := shade * 0.99
			var tint_b := shade
			if grime > 0.35:
				tint_g *= 0.985
				tint_b *= 0.96

			var o := idx * 4
			albedo[o] = _b(tint_r)
			albedo[o + 1] = _b(tint_g)
			albedo[o + 2] = _b(tint_b)
			albedo[o + 3] = 255
			height[idx] = _b(clampf(h_val, 0.02, 1.0))
			rough[idx] = _b(clampf(r_val, 0.78, 1.0))

	var res := _finalize_textures(w, h, albedo, height, 4.4, rough)
	_cache["concrete_wall"] = res
	return res


static func _ensure_corrugated_steel() -> Dictionary:
	if _cache.has("corrugated_steel"):
		return _cache["corrugated_steel"] as Dictionary
	var w := 256
	var h := 256
	var total := w * h
	var n_wear := _noise_bytes(_noise(301, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.055, 4), w, h)
	# Vertically stretched rust/rain streaks via 256x64 noise
	var n_rust := _noise_bytes(_noise(302, FastNoiseLite.TYPE_PERLIN, 0.09, 3), w, 64)
	var n_scratch := _noise_bytes(_noise(303, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.16, 2), w, h)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)

	for y in h:
		var row := y * w
		var rrow := (y >> 2) * w
		var seam_y := absf(float(y & 127) - 4.0)
		for x in w:
			var idx := row + x
			var phase := (float(x) / float(w)) * TAU * 8.0
			# Trapezoidal-sinusoidal container corrugation
			var rib := clampf(sin(phase) * 1.45, -1.0, 1.0) * 0.5 + 0.5
			var flank := absf(cos(phase))
			var wear := float(n_wear[idx]) / 255.0
			var rust_n := float(n_rust[rrow + x]) / 255.0
			var scratch := float(n_scratch[idx]) / 255.0

			var h_val := 0.14 + rib * 0.72 + (wear - 0.5) * 0.06
			# Ambient crease darkening in corrugation troughs
			var ao := lerpf(0.72, 1.02, _smoothstep(0.05, 0.78, rib))
			var col_r := (0.89 + wear * 0.09 + flank * 0.03) * ao
			var col_g := (0.89 + wear * 0.09 + flank * 0.03) * ao
			var col_b := (0.91 + wear * 0.09 + flank * 0.03) * ao
			var r_val := lerpf(0.93, 0.79, rib)

			# Horizontal overlap seam & stamped rivets every 32px
			if seam_y < 2.2:
				var sm := 1.0 - seam_y / 2.2
				col_r *= lerpf(1.0, 0.62, sm)
				col_g *= lerpf(1.0, 0.62, sm)
				col_b *= lerpf(1.0, 0.64, sm)
				h_val -= sm * 0.16
			var rx := absf(float(x & 31) - 16.0)
			var ry := absf(float(y & 127) - 12.0)
			var d_riv := sqrt(rx * rx + ry * ry)
			if d_riv < 3.6:
				var dome := 1.0 - _smoothstep(0.8, 3.6, d_riv)
				col_r += dome * 0.09
				col_g += dome * 0.09
				col_b += dome * 0.10
				h_val += dome * 0.18
				r_val = lerpf(r_val, 0.74, dome)

			# Scratched bare-steel paint edges on exposed corrugation ribs
			var edge_mask := _smoothstep(0.66, 0.94, rib) * _smoothstep(0.60, 0.82, scratch)
			if edge_mask > 0.02:
				col_r = lerpf(col_r, 1.00, edge_mask * 0.84)
				col_g = lerpf(col_g, 1.00, edge_mask * 0.84)
				col_b = lerpf(col_b, 1.00, edge_mask * 0.84)
				r_val = lerpf(r_val, 0.72, edge_mask)
				h_val += edge_mask * 0.06

			# Vertical rust & grime streaks in troughs and beneath rivets
			var rust_mask := _smoothstep(0.62, 0.88, rust_n * 0.78 + (1.0 - rib) * 0.25)
			if rust_mask > 0.02:
				col_r = lerpf(col_r, 0.88, rust_mask * 0.50)
				col_g = lerpf(col_g, 0.70, rust_mask * 0.58)
				col_b = lerpf(col_b, 0.61, rust_mask * 0.64)
				r_val = lerpf(r_val, 0.99, rust_mask)
				h_val -= rust_mask * 0.05

			var o := idx * 4
			albedo[o] = _b(clampf(col_r, 0.05, 1.0))
			albedo[o + 1] = _b(clampf(col_g, 0.05, 1.0))
			albedo[o + 2] = _b(clampf(col_b, 0.05, 1.0))
			albedo[o + 3] = 255
			height[idx] = _b(clampf(h_val, 0.02, 1.0))
			rough[idx] = _b(clampf(r_val, 0.72, 1.0))

	var res := _finalize_textures(w, h, albedo, height, 8.0, rough)
	_cache["corrugated_steel"] = res
	return res


static func _ensure_wood_crate() -> Dictionary:
	if _cache.has("wood_crate"):
		return _cache["wood_crate"] as Dictionary
	var w := 256
	var h := 256
	var total := w * h
	# Horizontally stretched grain via 64x256 seamless noise
	var n_grain := _noise_bytes(_noise(401, FastNoiseLite.TYPE_PERLIN, 0.09, 3), 64, h)
	var n_knot := _noise_bytes(_noise(402, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.035, 3), w, h)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)

	for y in h:
		var row := y * w
		var plank := y >> 6
		var ly := y & 63
		var x_off := (plank * 17) & 63
		var edge_y := ly if ly < 32 else 64 - ly
		for x in w:
			var idx := row + x
			var gx := ((x >> 2) + x_off) & 63
			var grain := float(n_grain[y * 64 + gx]) / 255.0
			var knot := float(n_knot[idx]) / 255.0

			# Growth-ring fiber lines along horizontal planks
			var ring := sin(float(ly) * 0.55 + knot * 7.5 + grain * 4.0) * 0.5 + 0.5
			var plank_var := (float((plank * 7) % 4) - 1.5) * 0.05
			var shade := 0.83 + grain * 0.15 + ring * 0.10 + plank_var
			var h_val := 0.58 + grain * 0.16 + ring * 0.13
			var r_val := 0.90 + (1.0 - ring) * 0.07

			# Dark horizontal plank seams with chamfered splintered bevel
			if edge_y <= 2:
				shade *= 0.34
				h_val = 0.07
				r_val = 1.0
			elif edge_y <= 6:
				var bev := _smoothstep(2.0, 6.0, float(edge_y))
				var lip := sin(bev * PI) * 0.07
				shade *= lerpf(0.52, 1.02, bev) + lip
				h_val = lerpf(0.13, h_val, bev) + lip * 0.3

			# Heavy iron bolt heads near left & right crate battens with washer collar
			var bx := absf(float(x) - 22.0)
			var bx2 := absf(float(x) - 234.0)
			var dbx := bx if bx < bx2 else bx2
			var dby := absf(float(ly) - 32.0)
			var d_bolt := sqrt(dbx * dbx + dby * dby)
			if d_bolt < 7.2:
				if d_bolt > 5.0:
					shade *= 0.48
					h_val -= 0.14
				else:
					var dome := sqrt(maxf(0.0, 1.0 - (d_bolt / 5.0) * (d_bolt / 5.0)))
					shade = 0.42 + dome * 0.30
					h_val = 0.72 + dome * 0.27
					r_val = 0.75

			var o := idx * 4
			albedo[o] = _b(clampf(shade, 0.04, 1.0))
			albedo[o + 1] = _b(clampf(shade * 0.97, 0.04, 1.0))
			albedo[o + 2] = _b(clampf(shade * 0.91, 0.04, 1.0))
			albedo[o + 3] = 255
			height[idx] = _b(clampf(h_val, 0.02, 1.0))
			rough[idx] = _b(clampf(r_val, 0.75, 1.0))

	var res := _finalize_textures(w, h, albedo, height, 4.8, rough)
	_cache["wood_crate"] = res
	return res


static func _ensure_fabric() -> Dictionary:
	if _cache.has("fabric"):
		return _cache["fabric"] as Dictionary
	var w := 256
	var h := 256
	var total := w * h
	var n_fold := _noise_bytes(_noise(501, FastNoiseLite.TYPE_PERLIN, 0.035, 3), w, h)
	var n_fuzz := _noise_bytes(_noise(502, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.24, 2), w, h)
	var n_slub := _noise_bytes(_noise(503, FastNoiseLite.TYPE_PERLIN, 0.14, 2), 32, h)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)

	for y in h:
		var row := y * w
		var srow := y * 32
		var ty := y >> 1
		var sub_y := sin((float(y & 1) + 0.5) * PI * 0.5)
		for x in w:
			var idx := row + x
			var tx := x >> 1
			var sub_x := sin((float(x & 1) + 0.5) * PI * 0.5)
			var twill := (tx + ty) & 3
			var weave := 0.0
			if twill < 2:
				weave = 0.74 + sub_x * 0.26
			else:
				weave = 0.38 + sub_y * 0.24

			var fold := float(n_fold[idx]) / 255.0
			var fuzz := float(n_fuzz[idx]) / 255.0
			var slub := float(n_slub[srow + (x >> 3)]) / 255.0
			var shade := 0.82 + weave * 0.15 + (fold - 0.5) * 0.10 + (fuzz - 0.5) * 0.05 + (slub - 0.5) * 0.04
			var h_val := 0.32 + weave * 0.46 + (fold - 0.5) * 0.16 + (slub - 0.5) * 0.08
			var r_val := 0.89 + (1.0 - weave) * 0.09

			var o := idx * 4
			albedo[o] = _b(clampf(shade, 0.05, 1.0))
			albedo[o + 1] = _b(clampf(shade, 0.05, 1.0))
			albedo[o + 2] = _b(clampf(shade, 0.05, 1.0))
			albedo[o + 3] = 255
			height[idx] = _b(clampf(h_val, 0.02, 1.0))
			rough[idx] = _b(clampf(r_val, 0.80, 1.0))

	var res := _finalize_textures(w, h, albedo, height, 3.2, rough)
	_cache["fabric"] = res
	return res


static func _ensure_leather() -> Dictionary:
	if _cache.has("leather"):
		return _cache["leather"] as Dictionary
	var w := 256
	var h := 256
	var total := w * h
	var fn_cell := _noise(601, FastNoiseLite.TYPE_CELLULAR, 0.14, 2)
	fn_cell.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var n_cell := _noise_bytes(fn_cell, w, h)
	var n_crease := _noise_bytes(_noise(602, FastNoiseLite.TYPE_PERLIN, 0.042, 3), w, h)
	var n_wear := _noise_bytes(_noise(603, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.085, 2), w, h)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)

	for y in h:
		var row := y * w
		for x in w:
			var idx := row + x
			var pebble := 1.0 - clampf(float(n_cell[idx]) / 255.0, 0.0, 1.0)
			var dome := pow(pebble, 0.62)
			var crease := float(n_crease[idx]) / 255.0
			var wear := float(n_wear[idx]) / 255.0
			var flex_line := 1.0 - _smoothstep(0.02, 0.10, absf(crease - 0.5) * 2.0)

			var shade := 0.77 + dome * 0.20 + (wear - 0.5) * 0.09 + flex_line * 0.06
			var h_val := 0.25 + dome * 0.58 + (crease - 0.5) * 0.14 - flex_line * 0.16
			var r_val := lerpf(1.0, 0.82, dome) - flex_line * 0.05

			var o := idx * 4
			albedo[o] = _b(clampf(shade, 0.05, 1.0))
			albedo[o + 1] = _b(clampf(shade * 0.985, 0.05, 1.0))
			albedo[o + 2] = _b(clampf(shade * 0.965, 0.05, 1.0))
			albedo[o + 3] = 255
			height[idx] = _b(clampf(h_val, 0.02, 1.0))
			rough[idx] = _b(clampf(r_val, 0.76, 1.0))

	var res := _finalize_textures(w, h, albedo, height, 4.0, rough)
	_cache["leather"] = res
	return res


static func _ensure_armor() -> Dictionary:
	if _cache.has("armor"):
		return _cache["armor"] as Dictionary
	var w := 256
	var h := 256
	var total := w * h
	var n_scuff := _noise_bytes(_noise(701, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.06, 3), w, h)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)

	# Tileable 16x16 hexagonal ballistic kevlar weave cell with micro-bevel
	var cell_w := 16.0
	var cell_h := 16.0
	for y in h:
		var row := y * w
		for x in w:
			var idx := row + x
			var px := float(x) / cell_w
			var py := float(y) / cell_h
			var shift := 0.5 if int(floor(py)) % 2 == 1 else 0.0
			var fx := absf(fposmod(px + shift, 1.0) - 0.5) * 2.0
			var fy := absf(fposmod(py, 1.0) - 0.5) * 2.0
			var hex_d := maxf(fx * 0.866 + fy * 0.5, fy)
			var cell_face := 1.0 - _smoothstep(0.70, 0.96, hex_d)
			var bevel_rim := _smoothstep(0.62, 0.76, hex_d) * (1.0 - _smoothstep(0.76, 0.92, hex_d))

			# Micro carbon cross-weave inside each ballistic hex
			var micro := 1.0 if ((x ^ y) & 2) == 0 else 0.86
			var scuff := float(n_scuff[idx]) / 255.0
			var wear_glint := _smoothstep(0.64, 0.86, scuff) * bevel_rim

			var shade := (0.72 + cell_face * 0.24) * (0.93 + micro * 0.07) + (scuff - 0.5) * 0.08 + wear_glint * 0.09
			var h_val := 0.20 + cell_face * 0.66 + (micro - 0.9) * 0.22
			var r_val := lerpf(0.98, 0.82, cell_face) - wear_glint * 0.08

			var o := idx * 4
			albedo[o] = _b(clampf(shade, 0.05, 1.0))
			albedo[o + 1] = _b(clampf(shade, 0.05, 1.0))
			albedo[o + 2] = _b(clampf(shade * 1.01, 0.05, 1.0))
			albedo[o + 3] = 255
			height[idx] = _b(clampf(h_val, 0.02, 1.0))
			rough[idx] = _b(clampf(r_val, 0.74, 1.0))

	var res := _finalize_textures(w, h, albedo, height, 4.0, rough)
	_cache["armor"] = res
	return res


static func _ensure_gunmetal() -> Dictionary:
	if _cache.has("gunmetal"):
		return _cache["gunmetal"] as Dictionary
	var w := 256
	var h := 256
	var total := w * h
	# Directional brushed steel via horizontally compressed 32x256 seamless noise
	var n_brush := _noise_bytes(_noise(801, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.16, 3), 32, h)
	var n_patina := _noise_bytes(_noise(802, FastNoiseLite.TYPE_PERLIN, 0.04, 3), w, h)
	var n_nick := _noise_bytes(_noise(803, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.18, 2), w, h)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)

	for y in h:
		var row := y * w
		var brow := y * 32
		for x in w:
			var idx := row + x
			var brush := float(n_brush[brow + (x >> 3)]) / 255.0
			var patina := float(n_patina[idx]) / 255.0
			var nick := float(n_nick[idx]) / 255.0
			var glint := _smoothstep(0.76, 0.94, nick) * 0.09
			var shade := 0.80 + brush * 0.16 + (patina - 0.5) * 0.10 + glint
			var h_val := 0.38 + brush * 0.46 + (patina - 0.5) * 0.12 - glint * 0.4
			var r_val := 0.85 + (1.0 - brush) * 0.12 - glint * 0.6

			var o := idx * 4
			albedo[o] = _b(clampf(shade * 0.975, 0.05, 1.0))
			albedo[o + 1] = _b(clampf(shade * 0.988, 0.05, 1.0))
			albedo[o + 2] = _b(clampf(shade * 1.015, 0.05, 1.0))
			albedo[o + 3] = 255
			height[idx] = _b(clampf(h_val, 0.02, 1.0))
			rough[idx] = _b(clampf(r_val, 0.74, 1.0))

	var res := _finalize_textures(w, h, albedo, height, 3.2, rough)
	_cache["gunmetal"] = res
	return res


static func _ensure_gothic_stone() -> Dictionary:
	if _cache.has("gothic_stone"):
		return _cache["gothic_stone"] as Dictionary
	var w := 256
	var h := 256
	var total := w * h
	var n_macro := _noise_bytes(_noise(1201, FastNoiseLite.TYPE_PERLIN, 0.032, 4), w, h)
	var n_chisel := _noise_bytes(_noise(1202, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.14, 3), w, h)
	var n_pits := _noise_bytes(_noise(1203, FastNoiseLite.TYPE_CELLULAR, 0.18, 2), w, h)
	var n_soot := _noise_bytes(_noise(1204, FastNoiseLite.TYPE_PERLIN, 0.065, 3), w, 64)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)

	# Running-bond coursed ashlar gothic masonry (4 courses x 64px)
	for y in h:
		var row := y * w
		var srow := (y >> 2) * w
		var course := y >> 6
		var ly := y & 63
		var ey := ly if ly < 32 else 64 - ly
		var stag := 64 if (course & 1) == 1 else 0
		for x in w:
			var idx := row + x
			var sx := (x + stag) & 255
			var block_col := sx >> 7
			var lx := sx & 127
			var ex := lx if lx < 64 else 128 - lx
			var edge := ex if ex < ey else ey

			var macro := float(n_macro[idx]) / 255.0
			var chisel := float(n_chisel[idx]) / 255.0
			var pit := float(n_pits[idx]) / 255.0
			var soot := float(n_soot[srow + x]) / 255.0

			var block_hash := ((course * 5 + block_col * 7) & 3) - 1.5
			var block_shift := float(block_hash) * 0.035
			var chisel_line := sin(float(x) * 0.35 + float(y) * 0.18 + chisel * 4.2) * 0.5 + 0.5

			var shade := 0.80 + macro * 0.16 + (chisel - 0.5) * 0.10 + chisel_line * 0.05 + block_shift
			var h_val := 0.62 + macro * 0.18 + chisel_line * 0.09
			var r_val := 0.89 + (1.0 - chisel_line) * 0.07

			# Stone mineral pitting & weathered crevices
			if pit < 0.18:
				var p_m := _smoothstep(0.18, 0.04, pit)
				shade -= p_m * 0.16
				h_val -= p_m * 0.24
				r_val += p_m * 0.06

			# Soot & damp moss-slate drip beneath course mortar lines
			var course_drip := exp(-float(ly) * 0.055) * 0.65 + exp(-float(64 - ly) * 0.065) * 0.30
			var grime := _smoothstep(0.42, 0.85, soot) * (0.24 + course_drip * 0.62)
			shade *= (1.0 - grime * 0.30)
			r_val = minf(1.0, r_val + grime * 0.06)

			# Deep recessed mortar joints & chiseled stone edge bevels
			var edge_jit := float(edge) + (chisel - 0.5) * 1.8
			if edge_jit <= 2.6:
				shade *= 0.38
				h_val = 0.06
				r_val = 1.0
			elif edge_jit <= 7.2:
				var bevel := _smoothstep(2.6, 7.2, edge_jit)
				var lip := sin(bevel * PI) * 0.08
				shade *= lerpf(0.52, 1.05, bevel) + lip
				h_val = lerpf(0.14, h_val, bevel) + lip * 0.4
				r_val = lerpf(0.98, r_val, bevel)

			var col_r := shade * 1.01
			var col_g := shade * 0.99
			var col_b := shade * 0.96
			if grime > 0.35:
				col_r *= 0.96
				col_g *= 1.01
				col_b *= 0.97

			var o := idx * 4
			albedo[o] = _b(clampf(col_r, 0.05, 1.0))
			albedo[o + 1] = _b(clampf(col_g, 0.05, 1.0))
			albedo[o + 2] = _b(clampf(col_b, 0.05, 1.0))
			albedo[o + 3] = 255
			height[idx] = _b(clampf(h_val, 0.02, 1.0))
			rough[idx] = _b(clampf(r_val, 0.78, 1.0))

	var res := _finalize_textures(w, h, albedo, height, 5.2, rough, 1.05)
	_cache["gothic_stone"] = res
	return res


static func _ensure_weathered_wood() -> Dictionary:
	if _cache.has("weathered_wood"):
		return _cache["weathered_wood"] as Dictionary
	var w := 256
	var h := 256
	var total := w * h
	var n_grain := _noise_bytes(_noise(1301, FastNoiseLite.TYPE_PERLIN, 0.11, 3), 64, h)
	var n_knot := _noise_bytes(_noise(1302, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.042, 3), w, h)
	var n_bleach := _noise_bytes(_noise(1303, FastNoiseLite.TYPE_PERLIN, 0.028, 3), w, h)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)

	# 4 weathered timber planks with staggered butt-joints and forged nails
	for y in h:
		var row := y * w
		var plank := y >> 6
		var ly := y & 63
		var edge_y := ly if ly < 32 else 64 - ly
		var x_off := (plank * 23) & 63
		var butt_x := (plank * 79 + 48) & 255
		for x in w:
			var idx := row + x
			var gx := ((x >> 2) + x_off) & 63
			var grain := float(n_grain[y * 64 + gx]) / 255.0
			var knot := float(n_knot[idx]) / 255.0
			var bleach := float(n_bleach[idx]) / 255.0

			var ring := sin(float(ly) * 0.62 + knot * 8.0 + grain * 4.5) * 0.5 + 0.5
			var split := 1.0 - _smoothstep(0.02, 0.08, absf(grain - 0.5) * 2.0)
			var plank_var := (float((plank * 5 + 1) & 3) - 1.5) * 0.045

			var shade := 0.80 + grain * 0.15 + ring * 0.10 + plank_var - split * 0.20
			var h_val := 0.54 + grain * 0.16 + ring * 0.14 - split * 0.28
			var r_val := 0.89 + (1.0 - ring) * 0.08 + split * 0.04

			# Sun-bleached silvered grain ridges
			var silver := _smoothstep(0.58, 0.84, bleach) * _smoothstep(0.55, 0.90, ring) * 0.14
			shade += silver * 0.65

			# Staggered butt joint + horizontal plank seam bevels
			var dx_butt := absi(((x - butt_x + 128) & 255) - 128)
			var seam_d := float(edge_y if edge_y < dx_butt else dx_butt) + (grain - 0.5) * 1.2
			if seam_d <= 2.0:
				shade *= 0.34
				h_val = 0.06
				r_val = 1.0
			elif seam_d <= 5.5:
				var bev := _smoothstep(2.0, 5.5, seam_d)
				shade *= lerpf(0.50, 1.03, bev)
				h_val = lerpf(0.12, h_val, bev)

			# Forged square-cut iron nail heads near butt joint (2 per plank)
			var nail_x := float(((x - butt_x + 128) & 255) - 128)
			var ny1 := absf(float(ly) - 18.0)
			var ny2 := absf(float(ly) - 46.0)
			var dny := ny1 if ny1 < ny2 else ny2
			var dnx := absf(absf(nail_x) - 12.0)
			var d_nail := maxf(dnx, dny)
			if d_nail < 3.5:
				var cap := 1.0 - _smoothstep(1.5, 3.5, d_nail)
				shade = lerpf(shade, 0.36, cap * 0.85)
				h_val = lerpf(h_val, 0.82, cap)
				r_val = lerpf(r_val, 0.78, cap)

			var col_r := shade * (1.00 - silver * 0.15)
			var col_g := shade * (0.97 + silver * 0.05)
			var col_b := shade * (0.91 + silver * 0.25)

			var o := idx * 4
			albedo[o] = _b(clampf(col_r, 0.04, 1.0))
			albedo[o + 1] = _b(clampf(col_g, 0.04, 1.0))
			albedo[o + 2] = _b(clampf(col_b, 0.04, 1.0))
			albedo[o + 3] = 255
			height[idx] = _b(clampf(h_val, 0.02, 1.0))
			rough[idx] = _b(clampf(r_val, 0.76, 1.0))

	var res := _finalize_textures(w, h, albedo, height, 5.0, rough, 1.05)
	_cache["weathered_wood"] = res
	return res


static func _ensure_human_skin() -> Dictionary:
	if _cache.has("human_skin"):
		return _cache["human_skin"] as Dictionary
	var w := 256
	var h := 256
	var total := w * h
	var n_tone := _noise_bytes(_noise(901, FastNoiseLite.TYPE_PERLIN, 0.04, 3), w, h)
	var n_pore := _noise_bytes(_noise(902, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.24, 2), w, h)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)

	for y in h:
		var row := y * w
		for x in w:
			var idx := row + x
			var tone := float(n_tone[idx]) / 255.0
			var pore := float(n_pore[idx]) / 255.0
			var shade := 0.90 + tone * 0.08 + (pore - 0.5) * 0.05
			var h_val := 0.48 + pore * 0.34 + (tone - 0.5) * 0.12

			var o := idx * 4
			albedo[o] = _b(shade)
			albedo[o + 1] = _b(shade * 0.96)
			albedo[o + 2] = _b(shade * 0.94)
			albedo[o + 3] = 255
			height[idx] = _b(h_val)

	var res := _finalize_textures(w, h, albedo, height, 1.8)
	_cache["human_skin"] = res
	return res


static func _ensure_human_face() -> Dictionary:
	if _cache.has("human_face"):
		return _cache["human_face"] as Dictionary
	var w := 256
	var h := 256
	var total := w * h
	var n_pore := _noise_bytes(_noise(1001, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.28, 2), w, h)
	var n_stubble := _noise_bytes(_noise(1002, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.55, 2), w, h)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)

	for y in h:
		var v := (float(y) + 0.5) / float(h)
		var row := y * w
		for x in w:
			var u := (float(x) + 0.5) / float(w)
			var idx := row + x
			var pore := float(n_pore[idx]) / 255.0
			var stubble_n := float(n_stubble[idx]) / 255.0

			var du := u - 0.5
			var adu := absf(du)

			var r := 0.94 + (pore - 0.5) * 0.03
			var g := 0.92 + (pore - 0.5) * 0.03
			var b := 0.91 + (pore - 0.5) * 0.03
			var h_val := 0.50 + (pore - 0.5) * 0.14

			# Soft temple & back-of-head wrap shading
			var side_ao := _smoothstep(0.18, 0.44, adu) * 0.09
			r -= side_ao
			g -= side_ao
			b -= side_ao * 0.9

			# Forehead & brow bone highlight
			var forehead := exp(-pow(du / 0.11, 2.0) - pow((v - 0.22) / 0.075, 2.0))
			r += forehead * 0.05
			g += forehead * 0.045
			b += forehead * 0.04
			h_val += forehead * 0.10

			# Tapered arched eyebrows (v ~ 0.30, |u - 0.5| in 0.032..0.112)
			var brow_t := clampf((adu - 0.032) / 0.080, 0.0, 1.0)
			var brow_arch_v := 0.304 - sin(brow_t * PI) * 0.014
			var brow_thick := lerpf(0.011, 0.005, brow_t)
			var brow_mask := exp(-pow((adu - 0.068) / 0.042, 4.0) - pow((v - brow_arch_v) / brow_thick, 2.0))
			if brow_mask > 0.02:
				var brow_hair := brow_mask * (0.82 + 0.18 * pore)
				r = lerpf(r, 0.24, brow_hair * 0.72)
				g = lerpf(g, 0.21, brow_hair * 0.74)
				b = lerpf(b, 0.20, brow_hair * 0.76)
				h_val += brow_hair * 0.12

			# Subtle brow-socket shadow (concentrated above eyes, gentle below)
			var ex := (adu - 0.066) / 0.042
			var ey := (v - 0.366) / 0.032
			var socket_d := sqrt(ex * ex + ey * ey)
			if socket_d < 1.3:
				var socket_ao := (1.0 - _smoothstep(0.25, 1.3, socket_d)) * 0.16
				r -= socket_ao
				g -= socket_ao * 1.05
				b -= socket_ao * 1.02
				h_val -= socket_ao * 0.35

			# Natural almond eyes, upper lash contour, iris & pupil
			var eye_x := (adu - 0.066) / 0.030
			var eye_y := (v - 0.382) / 0.016
			var eye_d := sqrt(eye_x * eye_x + eye_y * eye_y)
			if eye_d < 1.0:
				var eye_fill := 1.0 - _smoothstep(0.58, 1.0, eye_d)
				r = lerpf(r, 0.96, eye_fill * 0.88)
				g = lerpf(g, 0.95, eye_fill * 0.88)
				b = lerpf(b, 0.93, eye_fill * 0.88)
				h_val += eye_fill * 0.06
				var iris_d := sqrt(pow((adu - 0.066) / 0.013, 2.0) + pow((v - 0.382) / 0.013, 2.0))
				if iris_d < 1.0:
					var iris := 1.0 - _smoothstep(0.68, 1.0, iris_d)
					r = lerpf(r, 0.24, iris * 0.92)
					g = lerpf(g, 0.32, iris * 0.92)
					b = lerpf(b, 0.38, iris * 0.92)
					var pupil_d := iris_d / 0.50
					if pupil_d < 1.0:
						var pupil := 1.0 - _smoothstep(0.55, 1.0, pupil_d)
						r = lerpf(r, 0.09, pupil * 0.95)
						g = lerpf(g, 0.10, pupil * 0.95)
						b = lerpf(b, 0.12, pupil * 0.95)
			# Upper eyelid crease & lash shadow
			var lash_v := 0.367 + pow((adu - 0.066) / 0.032, 2.0) * 0.012
			var lash := exp(-pow((adu - 0.066) / 0.029, 4.0) - pow((v - lash_v) / 0.0045, 2.0))
			r = lerpf(r, 0.20, lash * 0.70)
			g = lerpf(g, 0.17, lash * 0.72)
			b = lerpf(b, 0.16, lash * 0.74)
			var lower_lid := exp(-pow((adu - 0.066) / 0.026, 4.0) - pow((v - 0.397) / 0.0035, 2.0))
			r -= lower_lid * 0.08
			g -= lower_lid * 0.09
			b -= lower_lid * 0.08

			# Nose bridge highlight & soft side contour
			var nose_ridge := exp(-pow(du / 0.015, 2.0) - pow((v - 0.47) / 0.10, 2.0))
			r += nose_ridge * 0.065
			g += nose_ridge * 0.055
			b += nose_ridge * 0.045
			h_val += nose_ridge * 0.18

			var nose_side := exp(-pow((adu - 0.028) / 0.018, 2.0) - pow((v - 0.49) / 0.085, 2.0))
			r -= nose_side * 0.095
			g -= nose_side * 0.10
			b -= nose_side * 0.095

			# Nostril & nasal tip underside shadow (v ~ 0.56)
			var nostril := exp(-pow((adu - 0.016) / 0.009, 2.0) - pow((v - 0.556) / 0.009, 2.0))
			var tip_ao := exp(-pow(du / 0.026, 2.0) - pow((v - 0.568) / 0.012, 2.0)) * 0.12
			r -= nostril * 0.26 + tip_ao
			g -= nostril * 0.28 + tip_ao
			b -= nostril * 0.27 + tip_ao

			# Cheekbone warm flush & subtle contour hollow
			var cheek_hi := exp(-pow((adu - 0.095) / 0.050, 2.0) - pow((v - 0.49) / 0.048, 2.0))
			r += cheek_hi * 0.06
			g += cheek_hi * 0.025
			b += cheek_hi * 0.015
			var cheek_hollow := exp(-pow((adu - 0.108) / 0.048, 2.0) - pow((v - 0.59) / 0.058, 2.0))
			r -= cheek_hollow * 0.07
			g -= cheek_hollow * 0.075
			b -= cheek_hollow * 0.07

			# Philtrum & tapered natural lips (v ~ 0.68)
			var philtrum := exp(-pow(du / 0.008, 2.0) - pow((v - 0.625) / 0.026, 2.0))
			r -= philtrum * 0.07
			g -= philtrum * 0.075
			b -= philtrum * 0.07

			var lip_curve_h := lerpf(0.020, 0.004, clampf(adu / 0.056, 0.0, 1.0))
			var lip_area := exp(-pow(du / 0.052, 4.0) - pow((v - 0.682) / lip_curve_h, 2.0))
			if lip_area > 0.02:
				r = lerpf(r, 0.88, lip_area * 0.52)
				g = lerpf(g, 0.68, lip_area * 0.62)
				b = lerpf(b, 0.66, lip_area * 0.62)
				h_val += lip_area * 0.10
			var lip_part := exp(-pow(adu / 0.046, 3.0) - pow((v - 0.682) / 0.0045, 2.0))
			r = lerpf(r, 0.34, lip_part * 0.68)
			g = lerpf(g, 0.26, lip_part * 0.72)
			b = lerpf(b, 0.25, lip_part * 0.72)
			h_val -= lip_part * 0.14

			# Chin highlight, gentle 5-o'clock stubble & jawline neck shadow
			var chin_hi := exp(-pow(du / 0.036, 2.0) - pow((v - 0.79) / 0.034, 2.0))
			r += chin_hi * 0.05
			g += chin_hi * 0.045
			b += chin_hi * 0.04
			h_val += chin_hi * 0.12

			var stubble_zone := _smoothstep(0.60, 0.72, v) * (1.0 - _smoothstep(0.84, 0.94, v)) * (1.0 - _smoothstep(0.11, 0.20, adu))
			if stubble_zone > 0.02:
				var beard := stubble_zone * (0.45 + 0.55 * stubble_n) * 0.075
				r -= beard * 1.02
				g -= beard * 1.00
				b -= beard * 0.95

			var jaw_shadow := _smoothstep(0.85, 0.99, v) * 0.20
			r -= jaw_shadow
			g -= jaw_shadow
			b -= jaw_shadow * 0.95

			var o := idx * 4
			albedo[o] = _b(clampf(r, 0.08, 1.0))
			albedo[o + 1] = _b(clampf(g, 0.08, 1.0))
			albedo[o + 2] = _b(clampf(b, 0.08, 1.0))
			albedo[o + 3] = 255
			height[idx] = _b(clampf(h_val, 0.05, 1.0))

	var res := _finalize_textures(w, h, albedo, height, 2.4, PackedByteArray(), 0.30)
	_cache["human_face"] = res
	return res


static func _ensure_human_hair() -> Dictionary:
	if _cache.has("human_hair"):
		return _cache["human_hair"] as Dictionary
	var w := 256
	var h := 256
	var total := w * h
	# Vertical directional hair strands via 256x32 noise stretched along V
	var n_strand := _noise_bytes(_noise(1101, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.22, 3), w, 32)
	var n_clump := _noise_bytes(_noise(1102, FastNoiseLite.TYPE_PERLIN, 0.05, 2), w, 64)

	var albedo := PackedByteArray()
	albedo.resize(total * 4)
	var height := PackedByteArray()
	height.resize(total)
	var rough := PackedByteArray()
	rough.resize(total)

	for y in h:
		var row := y * w
		var srow := (y >> 3) * w
		var crow := (y >> 2) * w
		for x in w:
			var idx := row + x
			var strand := float(n_strand[srow + x]) / 255.0
			var clump := float(n_clump[crow + x]) / 255.0
			var fine := sin(float(x) * 1.35 + clump * 4.5) * 0.5 + 0.5
			var lock_val := strand * 0.55 + fine * 0.30 + clump * 0.15

			var shade := 0.64 + lock_val * 0.36
			var h_val := 0.25 + lock_val * 0.65
			var r_val := lerpf(0.95, 0.78, lock_val)

			var o := idx * 4
			albedo[o] = _b(shade)
			albedo[o + 1] = _b(shade)
			albedo[o + 2] = _b(shade * 1.02)
			albedo[o + 3] = 255
			height[idx] = _b(h_val)
			rough[idx] = _b(clampf(r_val, 0.72, 1.0))

	var res := _finalize_textures(w, h, albedo, height, 3.8, rough)
	_cache["human_hair"] = res
	return res
