extends Node3D

class_name IntersectionFX

@onready var cross_marker: MeshInstance3D = %CrossMarker
@onready var cross_particles: GPUParticles3D = %CrossParticles

func _ready() -> void:
	hide_intersection()

func show_intersection(position: Vector3, angle: float) -> void:
	global_position = position
	visible = true
	cross_marker.visible = true

	var mat = cross_marker.material_override
	if mat:
		mat.set_shader_parameter("angle", angle)
		mat.set_shader_parameter("intensity", 1.0)

	# Face camera
	var cam = get_viewport().get_camera_3d()
	if cam:
		look_at(cam.global_position, Vector3.UP)
		rotate_y(PI)

	# Pulse particles occasionally
	if randf() < 0.3:
		cross_particles.emitting = true
		cross_particles.restart()

func hide_intersection() -> void:
	cross_marker.visible = false
	cross_particles.emitting = false
	visible = false

func set_intensity(value: float) -> void:
	var mat = cross_marker.material_override
	if mat:
		mat.set_shader_parameter("intensity", value)