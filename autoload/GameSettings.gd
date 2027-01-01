extends Resource

## Persistent settings resource

class_name GameSettings

@export var graphics_quality: int = 2
@export var vsync_enabled: bool = true
@export var target_fps: int = 60
@export var haptics_enabled: bool = true
@export var haptics_intensity: float = 1.0
@export var sound_volume: float = 0.8
@export var music_volume: float = 0.7
@export var language: String = "hi"
@export var control_scheme: String = "touch"  # touch, gamepad, hybrid
@export var left_handed: bool = false
@export var stick_sensitivity: float = 1.0
@export var saw_sensitivity: float = 1.0
@export var camera_distance: float = 15.0
@export var camera_fov: float = 75.0
@export var show_line_tension: bool = true
@export var show_wind_particles: bool = true
@export var show_other_players: bool = true
@export var show_ghost_lines: bool = true
@export var auto_reel_speed: float = 5.0
@export var vibration_on_cut: bool = true
@export var vibration_on_snap: bool = true
@export var vibration_on_cross: bool = true
@export var high_contrast_mode: bool = false
@export var colorblind_mode: String = "none"  # none, protanopia, deuteranopia, tritanopia
@export var reduce_motion: bool = false
@export var battery_saver: bool = false

func apply() -> void:
	# Apply graphics settings
	RenderingServer.set_default_clear_color(Color(0, 0, 0))

	if vsync_enabled:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	Engine.max_fps = target_fps if target_fps > 0 else 0

	# Quality presets
	match graphics_quality:
		0: _apply_low()
		1: _apply_medium()
		2: _apply_high()
		3: _apply_ultra()

	# Audio
	AudioManager.set_master_volume(sound_volume)
	AudioManager.set_music_volume(music_volume)

	# Input
	InputManager.stick_deadzone = 0.15 / stick_sensitivity

func _apply_low() -> void:
	RenderingServer.set_shader_quality(RenderingServer.SHADER_QUALITY_LOW)
	RenderingServer.set_use_occlusion_culling(false)
	ProjectSettings.set_setting("rendering/environment/ssao/enabled", false)
	ProjectSettings.set_setting("rendering/environment/volumetric_fog/enabled", false)
	ProjectSettings.set_setting("rendering/environment/bloom/enabled", false)
	ProjectSettings.set_setting("rendering/reflections/screen_space_reflection/enabled", false)
	ProjectSettings.set_setting("rendering/lights_and_shadows/directional_shadow/count", 1)
	ProjectSettings.set_setting("rendering/lights_and_shadows/shadow_atlas_size", 1024)

func _apply_medium() -> void:
	RenderingServer.set_shader_quality(RenderingServer.SHADER_QUALITY_MEDIUM)
	RenderingServer.set_use_occlusion_culling(true)
	ProjectSettings.set_setting("rendering/environment/ssao/enabled", true)
	ProjectSettings.set_setting("rendering/environment/ssao/quality", 1)
	ProjectSettings.set_setting("rendering/environment/volumetric_fog/enabled", true)
	ProjectSettings.set_setting("rendering/environment/volumetric_fog/voxel_size", 4.0)
	ProjectSettings.set_setting("rendering/environment/bloom/enabled", true)
	ProjectSettings.set_setting("rendering/reflections/screen_space_reflection/enabled", true)
	ProjectSettings.set_setting("rendering/lights_and_shadows/directional_shadow/count", 2)
	ProjectSettings.set_setting("rendering/lights_and_shadows/shadow_atlas_size", 2048)

func _apply_high() -> void:
	RenderingServer.set_shader_quality(RenderingServer.SHADER_QUALITY_HIGH)
	ProjectSettings.set_setting("rendering/environment/ssao/quality", 2)
	ProjectSettings.set_setting("rendering/environment/volumetric_fog/voxel_size", 2.0)
	ProjectSettings.set_setting("rendering/lights_and_shadows/directional_shadow/count", 4)
	ProjectSettings.set_setting("rendering/lights_and_shadows/shadow_atlas_size", 4096)

func _apply_ultra() -> void:
	RenderingServer.set_shader_quality(RenderingServer.SHADER_QUALITY_HIGH)
	ProjectSettings.set_setting("rendering/environment/ssao/quality", 3)
	ProjectSettings.set_setting("rendering/environment/volumetric_fog/voxel_size", 1.0)
	ProjectSettings.set_setting("rendering/lights_and_shadows/directional_shadow/count", 4)
	ProjectSettings.set_setting("rendering/lights_and_shadows/shadow_atlas_size", 8192)
	ProjectSettings.set_setting("rendering/texture_filter/anisotropic_filter_level", 16)

func save() -> void:
	var file = FileAccess.open("user://settings.cfg", FileAccess.WRITE)
	if file:
		var config = ConfigFile.new()
		var props = get_property_list()
		for p in props:
			config.set_value("settings", p.name, get(p.name))
		file.store_string(config.to_string())
		file.close()

func load() -> void:
	var file = FileAccess.open("user://settings.cfg", FileAccess.READ)
	if file:
		var config = ConfigFile.new()
		config.parse(file.get_as_text())
		file.close()
		var props = get_property_list()
		for p in props:
			if config.has_section_key("settings", p.name):
				set(p.name, config.get_value("settings", p.name))