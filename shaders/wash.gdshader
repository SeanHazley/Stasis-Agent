shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 wash : source_color = vec4(0.55, 0.62, 0.74, 1.0);
uniform vec4 ink : source_color = vec4(0.09, 0.11, 0.18, 1.0);
uniform vec4 paper : source_color = vec4(0.90, 0.86, 0.76, 1.0);
uniform float seed = 0.0;
uniform float rim_strength = 0.82;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 p = world + vec3(seed, seed * 0.37, seed * 1.7);
	float blot = value_noise(p * 1.35);
	float stain = value_noise(p * 0.55 + 4.0);
	float grain = hash31(world * 28.0);
	vec3 pigment = mix(wash.rgb, paper.rgb, smoothstep(0.28, 0.78, blot) * 0.55);
	pigment = mix(pigment, wash.rgb * vec3(0.72, 0.78, 0.9), stain * 0.28);
	pigment *= 0.93 + grain * 0.1;
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, 1.15);
	vec3 inked = mix(pigment, ink.rgb, smoothstep(0.08, 0.9, rim) * rim_strength);
	// A thin cool edge inside the ink line, like a printed highlight.
	inked = mix(inked, vec3(0.65, 0.86, 0.95), smoothstep(0.45, 0.85, rim) * 0.22);
	ALBEDO = inked;
	ROUGHNESS = mix(0.78, 0.55, rim);
	METALLIC = 0.04;
	EMISSION = wash.rgb * rim * 0.08;
}
