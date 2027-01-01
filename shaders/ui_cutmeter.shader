shader_type canvas_item;

uniform float progress = 0.0;
uniform int swipes = 0;
uniform int max_swipes = 5;
uniform float time = 0.0;
uniform vec4 color_base = vec4(0.83, 0.54, 0.12, 1.0);
uniform vec4 color_fill = vec4(1.0, 0.2, 0.1, 1.0);

void fragment() {
	vec2 center = vec2(0.5);
	vec2 uv = UV - center;
	float angle = atan(uv.y, uv.x) + 3.14159;
	float dist = length(uv);

	// Ring geometry
	float ring_width = 0.15;
	float ring_alpha = smoothstep(0.5 - ring_width, 0.5, dist) * smoothstep(0.5 + ring_width, 0.5, dist);

	// Progress fill
	float progress_angle = progress * 6.28318;
	float fill_alpha = 0.0;
	if (angle < progress_angle) {
		fill_alpha = smoothstep(0.5 - ring_width, 0.5, dist) * smoothstep(0.5 + ring_width, 0.5, dist);
	}

	// Swipe markers
	float swipe_markers = 0.0;
	for (int i = 0; i < 12; i++) {
		float swipe_angle = float(i) * 0.5236; // 30 degrees
		float marker = smoothstep(0.02, 0.0, abs(angle - swipe_angle)) * ring_alpha;
		swipe_markers = max(swipe_markers, marker);
	}

	vec3 base_color = color_base.rgb;
	vec3 fill_color = color_fill.rgb;

	vec3 final_color = mix(base_color, fill_color, fill_alpha);
	float final_alpha = max(ring_alpha, fill_alpha) + swipe_markers * 0.5;

	// Pulse at high progress
	if (progress > 0.8) {
		float pulse = sin(time * 15.0) * 0.5 + 0.5;
		final_color = mix(final_color, vec3(1.0), pulse * 0.3);
	}

	COLOR = vec4(final_color, final_alpha * 0.9);
}