// Stasis Agent post pass: painterly smoothing, ink edges, film grade and
// the temporal / collapse grades driven by the HUD.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

uniform float painterly_strength : hint_range(0.0, 1.0) = 0.22;
uniform float brush_radius : hint_range(1.0, 4.0) = 1.25;
uniform float edge_strength : hint_range(0.0, 1.0) = 0.24;
uniform float canvas_strength : hint_range(0.0, 0.2) = 0.016;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.28;
uniform float detail_protection : hint_range(0.0, 1.0) = 0.94;
uniform float halation_strength : hint_range(0.0, 0.5) = 0.11;
uniform float sharp_strength : hint_range(0.0, 1.0) = 0.08;
// Contrast-adaptive sharpening (AMD CAS style): strong on soft detail, gentle on hard edges.
uniform float cas_sharpness : hint_range(0.0, 1.0) = 0.45;
// Wide-radius local contrast ("clarity") lift, luma only.
uniform float clarity : hint_range(0.0, 1.0) = 0.16;
// 0..1: temporal grade while time is slowed or stopped (cyan shadows, brass highlights).
uniform float chrono : hint_range(0.0, 1.0) = 0.0;
// 0..1: drains colour when the operative falls.
uniform float collapse : hint_range(0.0, 1.0) = 0.0;
// Execute: the world drains to bone-white noir; only blood-reds survive.
uniform float execute : hint_range(0.0, 1.0) = 0.0;

float luma3(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void eval_quadrant(
	vec2 uv,
	vec2 axis_u,
	vec2 axis_v,
	vec2 dir,
	out vec3 mean_col,
	out float variance
) {
	vec2 du = axis_u * dir.x;
	vec2 dv = axis_v * dir.y;
	vec3 c0 = texture(screen_texture, uv + du * 0.36 + dv * 0.36).rgb;
	vec3 c1 = texture(screen_texture, uv + du * 0.96 + dv * 0.36).rgb;
	vec3 c2 = texture(screen_texture, uv + du * 0.36 + dv * 0.96).rgb;
	vec3 c3 = texture(screen_texture, uv + du * 0.96 + dv * 0.96).rgb;

	mean_col = (c0 + c1 + c2 + c3) * 0.25;

	vec3 d0 = c0 - mean_col;
	vec3 d1 = c1 - mean_col;
	vec3 d2 = c2 - mean_col;
	vec3 d3 = c3 - mean_col;
	variance = (dot(d0, d0) + dot(d1, d1) + dot(d2, d2) + dot(d3, d3)) * 0.25;
}

void fragment() {
	vec3 base_col = texture(screen_texture, SCREEN_UV).rgb;

	// 1. Luminance + Chromatic Edge & Fine-Detail Detection (4-tap cross)
	vec2 e_px = SCREEN_PIXEL_SIZE;
	vec3 col_l = texture(screen_texture, SCREEN_UV - vec2(e_px.x, 0.0)).rgb;
	vec3 col_r = texture(screen_texture, SCREEN_UV + vec2(e_px.x, 0.0)).rgb;
	vec3 col_u = texture(screen_texture, SCREEN_UV - vec2(0.0, e_px.y)).rgb;
	vec3 col_d = texture(screen_texture, SCREEN_UV + vec2(0.0, e_px.y)).rgb;

	vec3 gx = col_r - col_l;
	vec3 gy = col_d - col_u;
	float l_gx = luma3(gx);
	float l_gy = luma3(gy);
	float luma_edge = length(vec2(l_gx, l_gy));
	vec3 c_gx = gx - vec3(l_gx);
	vec3 c_gy = gy - vec3(l_gy);
	float chroma_edge = length(c_gx) + length(c_gy);
	float combined_edge = luma_edge + chroma_edge * 0.42;

	vec3 avg4 = (col_l + col_r + col_u + col_d) * 0.25;
	float laplacian = length(base_col - avg4);

	// 1b. Contrast-adaptive sharpen on the raw frame. The amount scales down where the
	//     local neighbourhood already spans a wide range, so edges never ring or halo.
	vec3 mn = min(base_col, min(min(col_l, col_r), min(col_u, col_d)));
	vec3 mx = max(base_col, max(max(col_l, col_r), max(col_u, col_d)));
	vec3 amp = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, vec3(1e-4)), 0.0, 1.0));
	vec3 cas_w = amp * -mix(0.125, 0.2, cas_sharpness);
	vec3 cas_col = clamp(
		(base_col + (col_l + col_r + col_u + col_d) * cas_w) / (1.0 + 4.0 * cas_w),
		0.0, 1.0
	);
	base_col = mix(base_col, cas_col, step(0.001, cas_sharpness));

	// 2. Contour-Aligned Anisotropic Kuwahara Oil-Brush Filter (16 taps, smooth variance weighting)
	vec2 grad = vec2(l_gx, l_gy);
	float grad_len = length(grad);
	vec2 default_dir = vec2(0.832, 0.555);
	vec2 contour_tan = grad_len > 0.006 ? (vec2(-grad.y, grad.x) / grad_len) : default_dir;
	if (dot(contour_tan, default_dir) < 0.0) {
		contour_tan = -contour_tan;
	}
	vec2 brush_dir = normalize(mix(default_dir, contour_tan, smoothstep(0.015, 0.14, grad_len)));
	vec2 brush_perp = vec2(-brush_dir.y, brush_dir.x);

	vec2 px = SCREEN_PIXEL_SIZE * brush_radius;
	vec2 axis_u = brush_dir * px * 1.28;
	vec2 axis_v = brush_perp * px * 0.78;

	vec3 m0;
	vec3 m1;
	vec3 m2;
	vec3 m3;
	float v0;
	float v1;
	float v2;
	float v3;

	eval_quadrant(SCREEN_UV, axis_u, axis_v, vec2(-1.0, -1.0), m0, v0);
	eval_quadrant(SCREEN_UV, axis_u, axis_v, vec2(1.0, -1.0), m1, v1);
	eval_quadrant(SCREEN_UV, axis_u, axis_v, vec2(-1.0, 1.0), m2, v2);
	eval_quadrant(SCREEN_UV, axis_u, axis_v, vec2(1.0, 1.0), m3, v3);

	float min_v = min(min(v0, v1), min(v2, v3));
	float w0 = exp(-clamp((v0 - min_v) * 64.0, 0.0, 12.0));
	float w1 = exp(-clamp((v1 - min_v) * 64.0, 0.0, 12.0));
	float w2 = exp(-clamp((v2 - min_v) * 64.0, 0.0, 12.0));
	float w3 = exp(-clamp((v3 - min_v) * 64.0, 0.0, 12.0));
	vec3 kuwahara_col = (m0 * w0 + m1 * w1 + m2 * w2 + m3 * w3) / (w0 + w1 + w2 + w3);

	// Preserve crisp micro-details (eyes, sights, skylines, edges) while keeping smooth painted planes
	float detail_mask = clamp(
		smoothstep(0.035, 0.15, laplacian) * 0.84 +
		smoothstep(0.014, 0.065, min_v) * 0.48,
		0.0,
		0.96
	) * detail_protection;
	float eff_painterly = painterly_strength * (1.0 - detail_mask);
	vec3 col = mix(base_col, kuwahara_col, eff_painterly);

	// Local contrast lift: compare against a wide (~7px) diagonal blur and push luma away
	// from it, mid-tones only, so forms separate from flat haze without crushing ends.
	if (clarity > 0.001) {
		vec2 wpx = SCREEN_PIXEL_SIZE * 7.0;
		vec3 wide = (
			texture(screen_texture, SCREEN_UV + vec2(wpx.x, wpx.y)).rgb +
			texture(screen_texture, SCREEN_UV + vec2(-wpx.x, wpx.y)).rgb +
			texture(screen_texture, SCREEN_UV + vec2(wpx.x, -wpx.y)).rgb +
			texture(screen_texture, SCREEN_UV + vec2(-wpx.x, -wpx.y)).rgb +
			avg4 * 2.0
		) / 6.0;
		float lc = luma3(col);
		float ld = clamp(lc - luma3(wide), -0.18, 0.18);
		float mid_w = smoothstep(0.02, 0.22, lc) * (1.0 - smoothstep(0.72, 0.98, lc));
		col *= 1.0 + (ld * clarity * 2.2 * mid_w) / max(lc, 0.05);
	}

	// Subtle unsharp-mask crispness on fine details so normals & silhouettes pop cleanly
	vec3 sharp_delta = base_col - avg4;
	col += sharp_delta * (sharp_strength * (0.35 + 0.65 * detail_mask));

	// 3. Delicate Charcoal-Sepia Architectural Ink Crease Accents
	float base_luma = luma3(col);
	float ink_tone_mask = 1.0 - smoothstep(0.80, 1.0, base_luma) * 0.45;
	float ink = smoothstep(0.12, 0.38, combined_edge) * edge_strength * ink_tone_mask;
	vec3 ink_col = col * 0.16 + vec3(0.036, 0.032, 0.036);
	col = mix(col, ink_col, ink);

	// 4. Warm Highlight Halation + Deep Cinema Shadow-Highlight Harmony
	vec3 halation_src = (m0 + m1 + m2 + m3) * 0.25;
	float h_luma = luma3(halation_src);
	float halation_mask = smoothstep(0.56, 0.96, h_luma);
	col += halation_src * vec3(1.06, 0.88, 0.60) * (halation_mask * halation_strength);

	float luma = luma3(col);
	float shadow_mask = 1.0 - smoothstep(0.03, 0.46, luma);
	col = mix(col, col * vec3(0.86, 0.96, 1.12) + vec3(0.006, 0.018, 0.032), shadow_mask * 0.42);
	col *= mix(vec3(1.0), vec3(1.05, 1.00, 0.91), smoothstep(0.45, 0.95, luma));
	// Crisp filmic contrast curve preserving darks & highlights
	vec3 s_col = clamp(col, 0.0, 1.0);
	col = mix(col, s_col * s_col * (3.0 - 2.0 * s_col), 0.22);

	// 5. Organic Film / Fine Paper Micro-Grain (zero grid moire in open skies)
	float grain = (hash12(floor(FRAGCOORD.xy)) - 0.5) * 2.0;
	float mid_mask = smoothstep(0.05, 0.24, luma) * (1.0 - smoothstep(0.78, 0.98, luma));
	col += vec3(grain * canvas_strength * mid_mask);

	// 6. Temporal grade: split-tone toward cyan shadows / brass highlights with a
	//    slight radial colour fringe, so slowed time reads at a glance.
	if (chrono > 0.001) {
		vec2 rad = (SCREEN_UV - vec2(0.5)) * 0.006 * chrono;
		float fr = texture(screen_texture, SCREEN_UV + rad).r;
		float fb = texture(screen_texture, SCREEN_UV - rad).b;
		col.r = mix(col.r, fr, 0.5 * chrono);
		col.b = mix(col.b, fb, 0.5 * chrono);
		float gl = luma3(col);
		vec3 tone = mix(vec3(0.03, 0.10, 0.15), vec3(0.62, 0.90, 1.00), smoothstep(0.0, 0.7, gl));
		tone = mix(tone, vec3(1.00, 0.86, 0.58), smoothstep(0.62, 1.0, gl));
		col = mix(col, tone * (0.55 + gl * 0.7), 0.58 * chrono);
	}
	if (execute > 0.001) {
		float el = luma3(col);
		float redness = clamp((col.r - max(col.g, col.b)) * 4.0, 0.0, 1.0);
		vec3 mono = vec3(pow(el, 1.2)) * vec3(1.0, 0.95, 0.90) * 1.12;
		vec3 keep = col * vec3(1.35, 0.50, 0.45);
		col = mix(col, mix(mono, keep, redness), execute);
	}
	if (collapse > 0.001) {
		float cl = luma3(col);
		col = mix(col, vec3(cl) * vec3(0.92, 0.88, 0.84) * 0.62, 0.85 * collapse);
	}

	// 7. Smooth Cinema Vignette
	vec2 centered = SCREEN_UV - vec2(0.5);
	float vig_dist = dot(centered, centered) * 2.15;
	float vig = clamp(vig_dist * (vignette_strength + chrono * 0.22 + collapse * 0.35 + execute * 0.40), 0.0, 0.78);
	col *= (1.0 - vig);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
