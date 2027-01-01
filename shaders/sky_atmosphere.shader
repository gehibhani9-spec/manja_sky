shader_type sky;

uniform sampler2D sky_lut;
uniform sampler3D scattering_texture;
uniform float time = 0.0;
uniform float sun_angle = 0.0; // 0-1, 0.25 = noon
uniform vec3 sun_direction = vec3(0, 1, 0);
uniform vec3 moon_direction = vec3(0, -1, 0);
uniform float exposure = 1.0;
uniform float turbidity = 2.0;
uniform float ground_albedo = 0.3;

uniform vec3 rayleigh = vec3(5.8, 13.5, 33.1); // Scattering coefficients
uniform vec3 mie = vec3(21.0);
uniform float mie_anisotropy = 0.76;

uniform bool stars_enabled = true;
uniform sampler2D star_texture;
uniform float star_brightness = 1.0;

void fragment() {
	vec3 view_dir = normalize(EYEDIR);
	float cos_sun = max(dot(view_dir, sun_direction), 0.0);
	float cos_moon = max(dot(view_dir, moon_direction), 0.0);

	// Time of day color
	vec3 sky_color = vec3(0.0);

	// Sun disk
	float sun_size = 0.005;
	float sun_intensity = pow(cos_sun, 1.0 / sun_size) * 10000.0;
	sky_color += vec3(1.0, 0.9, 0.7) * sun_intensity * 0.0001;

	// Atmospheric scattering (simplified Nishita)
	float altitude = max(view_dir.y, -0.2);
	float density = exp(-altitude * 0.1);

	// Rayleigh scattering (blue sky)
	vec3 rayleigh_color = rayleigh * density * (1.0 + cos_sun * cos_sun) * 0.5;
	sky_color += rayleigh_color * (1.0 - exp(-turbidity * 0.5));

	// Mie scattering (haze/horizon glow)
	float mie_phase = (1.0 - mie_anisotropy * mie_anisotropy) / pow(1.0 + mie_anisotropy * mie_anisotropy - 2.0 * mie_anisotropy * cos_sun, 1.5);
	vec3 mie_color = mie * density * mie_phase * 0.001;
	sky_color += mie_color * turbidity;

	// Sunrise/sunset colors
	float sun_height = sun_direction.y;
	if (sun_height < 0.2) {
		float sunset_factor = 1.0 - smoothstep(-0.1, 0.2, sun_height);
		vec3 sunset_color = vec3(1.0, 0.4, 0.1) * sunset_factor * density * 2.0;
		sky_color += sunset_color;
	}

	// Night sky
	if (sun_height < -0.05) {
		float night_factor = 1.0 - smoothstep(-0.05, -0.2, sun_height);
		sky_color *= (1.0 - night_factor);
		sky_color += vec3(0.01, 0.01, 0.03) * night_factor;

		// Moon
		float moon_intensity = pow(cos_moon, 1.0 / 0.01) * 100.0;
		sky_color += vec3(0.9, 0.9, 1.0) * moon_intensity * 0.0001 * night_factor;

		// Stars
		if (stars_enabled) {
			vec2 star_uv = vec2(atan(view_dir.x, view_dir.z) * 0.159 + 0.5, asin(view_dir.y) * 0.318 + 0.5);
			vec3 stars = texture(star_texture, star_uv * 10.0).rgb;
			sky_color += stars * star_brightness * night_factor;
		}
	}

	// Clouds (procedural)
	float cloud_noise = noise(view_dir.xz * 0.01 + time * 0.001);
	cloud_noise = smoothstep(0.6, 0.8, cloud_noise);
	vec3 cloud_color = mix(vec3(0.8, 0.7, 0.6), vec3(1.0, 0.9, 0.8), max(dot(view_dir, sun_direction), 0.0));
	sky_color += cloud_color * cloud_noise * density * 0.5 * (1.0 - night_factor);

	// Exposure and tonemap
	sky_color *= exposure;
	sky_color = sky_color / (sky_color + vec3(1.0)); // Reinhard
	sky_color = pow(sky_color, vec3(1.0 / 2.2)); // Gamma

	COLOR = vec4(sky_color, 1.0);
}

float noise(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 53.539))) * 43758.5453);
}