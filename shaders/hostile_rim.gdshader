shader_type spatial;
// Additive fresnel rim drawn over hostile operatives so they read against
// dark set dressing. The rim grows with distance so far targets still pop.
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 rim_color : source_color = vec4(1.0, 0.42, 0.22, 1.0);
uniform float near_strength = 0.12;
uniform float far_strength = 0.60;
uniform float rim_power = 3.2;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	float dist = length(VERTEX);
	float k = mix(near_strength, far_strength, smoothstep(6.0, 28.0, dist));
	ALBEDO = rim_color.rgb * rim * k;
}
