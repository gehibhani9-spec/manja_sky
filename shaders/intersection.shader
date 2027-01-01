shader_type spatial;
render_mode depth_draw_alpha, cull_disabled, blend_add, shadows_disabled;

uniform float time = 0.0;
uniform float angle = 1.0;
uniform float intensity = 1.0;

void fragment() {
	// Pulsing cross at intersection point
	float pulse = sin(time * 8.0) * 0.5 + 0.5;

	// Angle-based brightness (perpendicular = brighter)
	float angle_factor = sin(angle); // 1.0 at 90 degrees

	// Radial gradient
	float dist = length(UV - vec2(0.5));
	float alpha = smoothstep(0.5, 0.0, dist) * pulse * angle_factor * intensity;

	// Color: white-hot at center, orange at edges
	vec3 color = mix(vec3(1.0, 0.5, 0.1), vec3(1.0, 1.0, 0.9), pulse);

	ALBEDO = color;
	ALPHA = alpha;
	EMISSION = color * alpha * 2.0;
}