shader_type spatial;

uniform vec4 paper : source_color = vec4(0.74, 0.69, 0.60, 1.0);
uniform vec4 stain : source_color = vec4(0.62, 0.56, 0.48, 1.0);
uniform vec4 ink : source_color = vec4(0.30, 0.33, 0.38, 1.0);

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = world.xz;
	float blot = noise(uv * 0.28);
	vec3 col = mix(paper.rgb, stain.rgb, smoothstep(0.4, 0.85, blot) * 0.4);
	col *= 0.96 + hash21(uv * 5.0) * 0.06;
	vec2 cell = fract(uv * 0.5);
	float seam = smoothstep(0.97, 0.995, cell.x) + smoothstep(0.97, 0.995, cell.y);
	col = mix(col, ink.rgb, clamp(seam, 0.0, 1.0) * 0.35);
	ALBEDO = col;
	ROUGHNESS = 0.93;
	METALLIC = 0.0;
}
