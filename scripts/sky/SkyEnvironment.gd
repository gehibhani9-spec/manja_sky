extends WorldEnvironment

class_name SkyEnvironment

@onready var sky_shader: ShaderMaterial = %Sky/material
@onready var directional_light: DirectionalLight3D = %DirectionalLight3D
@onready var volumetric_fog: VolumetricFog = %VolumetricFog

var current_map: Dictionary = {}
var time_of_day: float = 12.0
var time_speed: float = 0.0  # Real-time progression (0 = static)
var sun_angle: float = 0.5
var exposure: float = 1.0

func _ready() -> void:
	_update_sky_params()

func apply_map(map_data: Dictionary) -> void:
	current_map = map_data
	time_of_day = map_data.time_of_day
	_update_sky_params()

	# Apply volumetric fog settings per map
	volumetric_fog.density = lerp(0.05, 0.3, map_data.wind.turbulence)
	volumetric_fog.albedo = _get_fog_color(map_data.sky_preset)
	volumetric_fog.emission = _get_fog_emission(map_data.sky_preset)

	# Load HDR skybox if available
	if map_data.has("skybox_hdr"):
		var hdr = load(map_data.skybox_hdr)
		if hdr:
			# Would use PanoramaSky in practice
			pass

func _update_sky_params() -> void:
	# Calculate sun direction from time
	var hour = time_of_day
	sun_angle = (hour - 6.0) / 24.0  # 6am = 0, 6pm = 0.5
	sun_angle = fposmod(sun_angle, 1.0)

	var sun_altitude = sin(sun_angle * TAU) * PI/2
	var sun_azimuth = cos(sun_angle * TAU) * PI

	var sun_dir = Vector3(
		cos(sun_altitude) * sin(sun_azimuth),
		sin(sun_altitude),
		cos(sun_altitude) * cos(sun_azimuth)
	)

	sky_shader.set_shader_parameter("sun_direction", sun_dir)
	sky_shader.set_shader_parameter("sun_angle", sun_angle)
	sky_shader.set_shader_parameter("time", Time.get_ticks_msec() / 1000.0)

	directional_light.global_rotation = Vector3(-sun_altitude, sun_azimuth, 0)
	directional_light.light_color = _get_sun_color(sun_altitude)
	directional_light.light_energy = max(0.1, sin(sun_altitude) * 3.0 + 0.5)

	# Moon opposite sun
	var moon_dir = -sun_dir
	sky_shader.set_shader_parameter("moon_direction", moon_dir)

	# Exposure based on time
	if sun_altitude > 0:
		exposure = 1.0
	else:
		exposure = 0.3 + 0.7 * (1.0 + sin(sun_altitude * 2.0)) * 0.5
	sky_shader.set_shader_parameter("exposure", exposure)

	# Turbidity from map
	sky_shader.set_shader_parameter("turbidity", current_map.wind.turbulence * 5.0 + 1.5)

func _process(delta: float) -> void:
	if time_speed > 0:
		time_of_day += time_speed * delta / 3600.0  # Hours per second
		time_of_day = fposmod(time_of_day, 24.0)
		_update_sky_params()

func _get_sun_color(altitude: float) -> Color:
	if altitude > 0.3:
		return Color(1.0, 0.95, 0.85)
	elif altitude > 0:
		return Color(1.0, 0.7, 0.4)
	elif altitude > -0.2:
		return Color(1.0, 0.5, 0.2)
	else:
		return Color(0.3, 0.3, 0.5)

func _get_fog_color(preset: String) -> Color:
	match preset:
		"sankranti_haze": return Color(0.9, 0.7, 0.5)
		"uttarayan_sunset": return Color(1.0, 0.6, 0.3)
		"mumbai_golden_hour": return Color(0.8, 0.6, 0.7)
		"saurashtra_noon": return Color(0.95, 0.9, 0.85)
		"kashmir_morning": return Color(0.7, 0.8, 0.9)
		"kutch_moonlight": return Color(0.2, 0.2, 0.3)
		"delhi_winter_fog": return Color(0.6, 0.6, 0.7)
		"bhutan_alpine": return Color(0.8, 0.9, 1.0)
		_: return Color(0.8, 0.8, 0.9)

func _get_fog_emission(preset: String) -> Color:
	match preset:
		"sankranti_haze": return Color(0.1, 0.05, 0.02)
		"uttarayan_sunset": return Color(0.15, 0.08, 0.03)
		"kutch_moonlight": return Color(0.02, 0.02, 0.05)
		_: return Color(0.05, 0.03, 0.01)