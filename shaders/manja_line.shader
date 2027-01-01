shader_type spatial;
render_mode depth_draw_opaque, cull_disabled, shadows_disabled;

uniform sampler2D noise_texture;
uniform float time;
uniform float line_health : hint_range(0, 1) = 1.0;
uniform vec4 base_color : source_color = vec4(0.83, 0.54, 0.12, 1.0);
uniform float transparency : hint_range(0, 1) = 0.0;
uniform bool shimmer = false;
uniform bool glow = false;
uniform bool iridescent = false;
uniform float thickness : hint_range(0.1, 3.0) = 1.0;
uniform vec3 tension_color_high = vec3(1.0, 0.2, 0.1);
uniform vec3 tension_color_low = vec3(0.3, 0.6, 1.0);
uniform float wear_amount : hint_range(0, 1) = 0.0;

varying vec3 world_pos;
varying float v_tension;
varying float v_param;
varying vec3 v_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_param = UV.y; // 0 at hand, 1 at kite

	// Calculate tension-based color
	v_tension = UV.x; // Will be set via instance buffer

	// Line thickness variation (thicker near kite)
	float thick = thickness * (0.7 + 0.3 * v_param);

	// Billboards to camera
	vec3 to_camera = normalize(CAMERA_POSITION - world_pos);
	vec3 tangent = normalize(dUV_dY.xyz);
	vec3 bitangent = normalize(cross(tangent, to_camera));

	VERTEX.xy = VERTEX.xy * thick;
	MODEL_MATRIX[0].xyz = bitangent * thick;
	MODEL_MATRIX[1].xyz = tangent;
	MODEL_MATRIX[2].xyz = to_camera;

	v_normal = bitangent;
}

void fragment() {
	// Base color with wear
	vec3 color = base_color.rgb * (1.0 - wear_amount * 0.3);

	// Tension visualization
	vec3 tension_color = mix(tension_color_low, tension_color_high, smoothstep(0.3, 0.9, v_tension));
	color = mix(color, tension_color, v_tension * 0.5);

	// Health-based wear
	color *= line_health;
	float alpha = base_color.a * line_health;

	// Transparency (for nylon lines)
	alpha *= (1.0 - transparency);

	// Shimmer effect (glass particles in cotton manja)
	if (shimmer) {
		float shimmer_noise = texture(noise_texture, world_pos.xz * 0.1 + time * 0.5).r;
		float shimmer_intensity = smoothstep(0.7, 1.0, shimmer_noise) * (1.0 - v_param * 0.5);
		color += vec3(shimmer_intensity) * 0.3 * line_health;
	}

	// Iridescence (for banned Chinese nylon)
	if (iridescent) {
		float iridescence = sin(world_pos.y * 2.0 + time * 3.0) * 0.5 + 0.5;
		iridescence *= sin(dot(world_pos.xz, vec2(1.3, 0.7)) * 10.0 + time) * 0.5 + 0.5;
		color += vec3(iridescence * 0.4, iridescence * 0.2, iridescence * 0.6) * (1.0 - line_health * 0.5);
	}

	// Glow (for Bareilly Gold)
	if (glow) {
		float glow_intensity = 1.0 - v_param * 0.3;
		color += base_color.rgb * glow_intensity * 0.4 * sin(time * 5.0) * 0.5 + 0.5;
		alpha = min(1.0, alpha + glow_intensity * 0.2);
	}

	// Fresnel for edge highlight
	float fresnel = pow(1.0 - abs(dot(normalize(VIEW), v_normal)), 3.0);
	color += vec3(fresnel) * 0.1 * line_health;

	// Cut flash effect (triggered via uniform)
	// Handled externally by modulating wear_amount

	ALBEDO = color;
	ALPHA = alpha;

	// Emission for glow/iridescent
	if (glow || iridescent) {
		EMISSION = color * 0.3;
	}

	// Roughness/metallic for PBR
	ROUGHNESS = mix(0.9, 0.3, transparency); // Nylon = smoother
	METALLIC = float(glow) * 0.5;
}

void light() {
	// Custom lighting for line transparency
	DIFFUSE_LIGHT = vec3(0.0);
	SPECULAR_LIGHT = vec3(0.0);

	if (glow || iridescent) {
		// Self-illuminated
		DIFFUSE_LIGHT = ALBEDO * 0.5;
	}
}