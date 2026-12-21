class_name CitySkyline
extends RefCounted

## Night-time city that surrounds Mission 01's tower: a thousand-odd lit office and
## apartment blocks, street grids glowing far below, rooftop gear and aviation beacons.
##
## Everything is drawn in a handful of MultiMeshes with one shared window shader, so the
## whole skyline costs a few draw calls. Windows come from world position in the shader
## (no textures, no UV stretching), so they stay the same size on every building.

const _WINDOW_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Single boxes use these; MultiMesh instances pass the same values in their colour:
// r = seed, g = share of windows lit, b = facade tone, a = window warmth.
uniform bool use_instance_color = false;
uniform float seed = 0.37;
uniform float lit_share = 0.38;
uniform float tone = 0.4;
uniform float warmth = 0.6;
uniform float bay = 3.0;
uniform float floor_h = 3.6;
uniform float glow = 1.7;

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 icol;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	icol = use_instance_color ? COLOR : vec4(seed, lit_share, tone, warmth);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 facade = mix(vec3(0.045, 0.05, 0.065), vec3(0.12, 0.11, 0.115), icol.b);
	ROUGHNESS = 0.82;
	if (abs(wnorm.y) > 0.5) {
		ALBEDO = facade * 0.75;
	} else {
		float u = abs(wnorm.x) > 0.5 ? wpos.z : wpos.x;
		float v = wpos.y;
		vec2 cell = vec2(floor(u / bay), floor(v / floor_h));
		vec2 f = vec2(fract(u / bay), fract(v / floor_h));
		float win = step(0.16, f.x) * step(f.x, 0.84) * step(0.24, f.y) * step(f.y, 0.80);
		vec2 key = cell + vec2(icol.r * 97.0, icol.r * 41.0) + wnorm.xz * 17.0;
		float lit = step(hash(key), icol.g);
		float warm_pick = step(hash(key * 1.7 + 3.1), icol.a);
		vec3 wc = mix(vec3(0.62, 0.78, 1.0), vec3(1.0, 0.74, 0.44), warm_pick);
		float dim = 0.35 + 0.65 * hash(key * 3.3 + 7.0);
		// Far away the grid is finer than a pixel: fade it to its average glow so it doesn't shimmer.
		float fw = max(fwidth(u / bay), fwidth(v / floor_h));
		float detail = clamp(1.6 - fw * 2.2, 0.0, 1.0);
		vec3 near_em = wc * win * lit * dim * glow;
		vec3 far_em = wc * icol.g * 0.24 * glow;
		// Facade texture: a slab line at each floor, a fin every few bays, and panels that
		// vary a little in tone so walls don't read as flat paint.
		float slab = 1.0 - step(0.07, f.y);
		float fin = 1.0 - step(0.05, fract(u / (bay * 4.0)));
		float panel = hash(floor(vec2(u / (bay * 2.0), v / (floor_h * 3.0))) + icol.r * 13.0);
		facade *= 0.82 + panel * 0.36;
		facade = mix(facade, facade * 1.9 + vec3(0.03), max(slab, fin) * detail);
		ALBEDO = mix(facade, vec3(0.02, 0.025, 0.04), win * detail);
		EMISSION = mix(far_em, near_em, detail);
	}
}
"""

const _GROUND_SHADER := """
shader_type spatial;
render_mode unshaded;

// Dark city floor seen from the tower: blocks of black with orange sodium street grids
// and the odd bright avenue.
uniform float block = 32.0;
uniform float road = 7.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 g = w.xz / block;
	vec2 c = floor(g);
	vec2 f = fract(g) * block;
	float rx = 1.0 - step(road, f.x);
	float rz = 1.0 - step(road, f.y);
	float is_road = max(rx, rz);
	// Lamps every 10 m along each road, and headlights/taillights here and there.
	float lamp_x = rx * step(abs(fract(w.z / 10.0) - 0.5), 0.06) * step(abs(f.x - road * 0.5), road * 0.42);
	float lamp_z = rz * step(abs(fract(w.x / 10.0) - 0.5), 0.06) * step(abs(f.y - road * 0.5), road * 0.42);
	float avenue = step(0.82, hash(vec2(c.x, 0.0))) * rx + step(0.82, hash(vec2(0.0, c.y))) * rz;
	vec3 col = vec3(0.012, 0.013, 0.02);
	col += is_road * vec3(0.10, 0.055, 0.025);
	col += (lamp_x + lamp_z) * vec3(0.55, 0.32, 0.12);
	col += min(avenue, 1.0) * vec3(0.25, 0.16, 0.08);
	// Lit plazas and parking lots inside some blocks.
	col += (1.0 - is_road) * step(0.93, hash(c + 0.5)) * vec3(0.08, 0.09, 0.11);
	float fw = fwidth(w.x / block);
	float fade = clamp(1.0 - fw * 3.0, 0.25, 1.0);
	ALBEDO = col * fade + vec3(0.06, 0.04, 0.03) * (1.0 - fade);
}
"""

static var _window_shader: Shader = null


## A window material for single boxes (the gala tower, the hero spires).
static func window_material(seed_v: float, lit: float, tone_v: float = 0.4, warm: float = 0.6, glow_v: float = 1.7) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader()
	m.set_shader_parameter("seed", seed_v)
	m.set_shader_parameter("lit_share", lit)
	m.set_shader_parameter("tone", tone_v)
	m.set_shader_parameter("warmth", warm)
	m.set_shader_parameter("glow", glow_v)
	return m


static func _shader() -> Shader:
	if _window_shader == null:
		_window_shader = Shader.new()
		_window_shader.code = _WINDOW_SHADER
	return _window_shader


## Builds the whole city under `parent`. The tower stands on x -16..16, z -175..140;
## `keep_clear` rectangles (x0, z0, x1, z1) stay empty for the tower and the street blocks.
static func build(parent: Node3D, street_y: float, keep_clear: Array[Rect2]) -> Node3D:
	var city := Node3D.new()
	city.name = "CitySkyline"
	parent.add_child(city)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5C1EE7

	var towers: Array[Dictionary] = []
	var step := 30.0
	var gx := -480.0
	while gx <= 480.0:
		var gz := -560.0
		while gz <= 560.0:
			gz += step
			var cx := gx + rng.randf_range(-6.0, 6.0)
			var cz := gz + rng.randf_range(-6.0, 6.0)
			var w := rng.randf_range(12.0, 22.0)
			var d := rng.randf_range(12.0, 22.0)
			var foot := Rect2(cx - w * 0.5 - 2.0, cz - d * 0.5 - 2.0, w + 4.0, d + 4.0)
			var blocked := false
			for r in keep_clear:
				if r.intersects(foot):
					blocked = true
					break
			if blocked:
				continue
			var dist := Vector2(cx, cz).length()
			# Mostly mid-rise below the gala floor, thinning out with distance, with a
			# scatter of towers that climb past it.
			var h := rng.randf_range(18.0, 70.0)
			var roll := rng.randf()
			if roll < 0.16:
				h = rng.randf_range(80.0, 130.0)
			elif roll < 0.24:
				h = rng.randf_range(130.0, 210.0)
			if dist > 380.0:
				h *= 0.75
			towers.append({"x": cx, "z": cz, "w": w, "d": d, "h": h,
				"seed": rng.randf(), "lit": rng.randf_range(0.18, 0.52),
				"tone": rng.randf(), "warm": rng.randf_range(0.35, 0.85)})
		gx += step

	# Bodies, set-back upper tiers on tall ones, and rooftop plant boxes.
	var bodies: Array[Transform3D] = []
	var body_cols: Array[Color] = []
	var roof_boxes: Array[Transform3D] = []
	var beacons: Array[Vector3] = []
	var crowns: Array[Transform3D] = []
	for t in towers:
		var x: float = t["x"]
		var z: float = t["z"]
		var w: float = t["w"]
		var d: float = t["d"]
		var h: float = t["h"]
		var col := Color(float(t["seed"]), float(t["lit"]), float(t["tone"]), float(t["warm"]))
		bodies.append(Transform3D(Basis.from_scale(Vector3(w, h, d)), Vector3(x, street_y + h * 0.5, z)))
		body_cols.append(col)
		var top := street_y + h
		if h > 70.0:
			var h2 := h * rng.randf_range(0.12, 0.25)
			var s2 := rng.randf_range(0.62, 0.8)
			bodies.append(Transform3D(Basis.from_scale(Vector3(w * s2, h2, d * s2)), Vector3(x, top + h2 * 0.5, z)))
			body_cols.append(col)
			top += h2
			crowns.append(Transform3D(Basis.from_scale(Vector3(w * s2 + 0.4, 0.5, d * s2 + 0.4)), Vector3(x, top - 1.2, z)))
		if h > 110.0:
			beacons.append(Vector3(x, top + 6.0, z))
		for k in rng.randi_range(1, 3):
			var bw := rng.randf_range(2.0, 5.0)
			var bd := rng.randf_range(2.0, 5.0)
			var bh := rng.randf_range(1.2, 3.2)
			var ox := rng.randf_range(-w * 0.3, w * 0.3)
			var oz := rng.randf_range(-d * 0.3, d * 0.3)
			roof_boxes.append(Transform3D(Basis.from_scale(Vector3(bw, bh, bd)), Vector3(x + ox, top + bh * 0.5, z + oz)))

	var box := BoxMesh.new()
	box.size = Vector3.ONE

	var win_mat := ShaderMaterial.new()
	win_mat.shader = _shader()
	win_mat.set_shader_parameter("use_instance_color", true)
	_multimesh(city, "Buildings", box, win_mat, bodies, body_cols)

	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.07, 0.075, 0.085)
	roof_mat.roughness = 0.85
	_multimesh(city, "RoofGear", box, roof_mat, roof_boxes, [])

	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.1, 0.1, 0.1)
	crown_mat.emission_enabled = true
	crown_mat.emission = Color(1.0, 0.78, 0.45)
	crown_mat.emission_energy_multiplier = 1.1
	crown_mat.roughness = 0.8
	_multimesh(city, "CrownBands", box, crown_mat, crowns, [])

	var beacon_mesh := SphereMesh.new()
	beacon_mesh.radius = 0.9
	beacon_mesh.height = 1.8
	beacon_mesh.radial_segments = 8
	beacon_mesh.rings = 4
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_mat.albedo_color = Color(1.0, 0.12, 0.08)
	var bx: Array[Transform3D] = []
	for b in beacons:
		bx.append(Transform3D(Basis.IDENTITY, b))
	_multimesh(city, "Beacons", beacon_mesh, beacon_mat, bx, [])

	# City floor with its street grid, far below.
	var ground := MeshInstance3D.new()
	ground.name = "StreetGrid"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1400.0, 1400.0)
	ground.mesh = plane
	var gm := ShaderMaterial.new()
	var gs := Shader.new()
	gs.code = _GROUND_SHADER
	gm.shader = gs
	ground.material_override = gm
	ground.position = Vector3(0.0, street_y - 0.6, 0.0)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.add_child(ground)
	return city


static func _multimesh(parent: Node3D, nm: String, mesh: Mesh, mat: Material, xf: Array[Transform3D], cols: Array) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if mm.use_colors:
			mm.set_instance_color(i, cols[i] as Color)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
