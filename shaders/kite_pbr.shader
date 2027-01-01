shader_type spatial;
render_mode depth_draw_opaque, shadows_enabled;

uniform sampler2D albedo_texture;
uniform sampler2D normal_texture;
uniform sampler2D roughness_texture;
uniform sampler2D metallic_texture;
uniform sampler2D ao_texture;
uniform sampler2D emission_texture;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float roughness_value : hint_range(0, 1) = 0.7;
uniform float metallic_value : hint_range(0, 1) = 0.0;
uniform float ao_value : hint_range(0, 1) = 1.0;
uniform vec3 emission_color = vec3(0.0);
uniform float emission_strength : hint_range(0, 10) = 0.0;
uniform bool use_textures = true;

uniform float wind_speed = 0.0;
uniform float time = 0.0;
uniform vec3 wind_direction = vec3(1, 0, 0);

varying vec3 world_normal;
varying vec3 world_pos;
varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;

	// Wind vertex animation for fabric flutter
	if (wind_speed > 0.5) {
		float flutter = sin(world_pos.x * 0.5 + time * wind_speed * 2.0) *
					   cos(world_pos.z * 0.5 + time * wind_speed * 1.5) *
					   wind_speed * 0.02;
		VERTEX += NORMAL * flutter;
		world_normal = (MODEL_MATRIX * vec4(NORMAL + vec3(flutter * 0.1, 0, flutter * 0.1), 0.0)).xyz;
	}
}

void fragment() {
	vec3 albedo = albedo_color.rgb;
	float roughness = roughness_value;
	float metallic = metallic_value;
	float ao = ao_value;
	vec3 emission = emission_color * emission_strength;

	if (use_textures) {
		vec4 tex_albedo = texture(albedo_texture, v_uv);
		albedo *= tex_albedo.rgb;
		// Alpha test for cutouts (bamboo frame holes)
		if (tex_albedo.a < 0.1) {
			discard;
		}

		vec3 tex_normal = texture(normal_texture, v_uv).rgb * 2.0 - 1.0;
		world_normal = normalize(mat3(TANGENT, BITANGENT, NORMAL) * tex_normal);

		roughness = texture(roughness_texture, v_uv).r;
		metallic = texture(metallic_texture, v_uv).r;
		ao = texture(ao_texture, v_uv).r;
		emission += texture(emission_texture, v_uv).rgb * emission_strength;
	}

	// Subtle dirt/wear based on altitude/time
	float wear = max(0.0, 1.0 - world_pos.y / 500.0) * 0.1;
	albedo *= (1.0 - wear);

	ALBEDO = albedo;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	AO = ao;
	EMISSION = emission;
	NORMAL = world_normal;
}

void light() {
	// Standard PBR lighting
	DIFFUSE_LIGHT = vec3(0.0);
	SPECULAR_LIGHT = vec3(0.0);

	// Custom rim lighting for backlit kite
	float rim = pow(1.0 - max(dot(NORMAL, normalize(VIEW)), 0.0), 3.0);
	RIM = albedo_color.rgb * rim * 0.3 * (1.0 - metallic);
}