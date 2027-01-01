extends CharacterBody3D

## Remote kite - interpolated from network state, with ghost line

class_name RemoteKite

@onready var kite_mesh: MeshInstance3D = %KiteMesh
@onready var line_renderer: Node = %LineRenderer
@onready var ghost_line_renderer: Node = %GhostLineRenderer
@onready var intersection_fx: Node = %IntersectionFX
@onready var tension_indicator: Node = %TensionIndicator
@onready var tail_particles: GPUParticles3D = %Tail
@onready var name_label: Label3D = %NameLabel
@onready var line_attach: Marker3D = %LineAttach

# Network state
var target_position: Vector3 = Vector3.ZERO
var target_rotation: Quaternion = Quaternion.IDENTITY
var target_velocity: Vector3 = Vector3.ZERO
var target_angular_velocity: Vector3 = Vector3.ZERO
var target_line_positions: Array[Vector3] = []
var target_line_tensions: Array[float] = []
var target_line_health: float = 1.0
var target_manja_id: String = "manja_70"

# Interpolation
var position_lerp: float = 15.0
var rotation_lerp: float = 20.0
var line_lerp: float = 10.0

# Local simulation for visual smoothing
var line_sim: LineSimulation = LineSimulation.new()
var last_update_time: float = 0.0

# Owner info
var owner_id: int = -1
var owner_name: String = ""
var is_ghost: bool = false

func _ready() -> void:
	line_sim.init(Skyward.get_manja(target_manja_id), 100.0)
	line_renderer.call_deferred("set_line_simulation", line_sim)
	ghost_line_renderer.call_deferred("set_line_simulation", line_sim)
	ghost_line_renderer.call_deferred("set_ghost_mode", true)

	name_label.text = owner_name
	name_label.visible = !is_ghost

func set_owner(id: int, name: String, ghost: bool = false) -> void:
	owner_id = id
	owner_name = name
	is_ghost = ghost
	name_label.text = name
	name_label.visible = !ghost

	if ghost:
		set_physics_process(false)
		line_renderer.visible = false
		ghost_line_renderer.visible = true
		kite_mesh.material_override.set_shader_parameter("albedo_color", Color(1, 1, 1, 0.5))

func update_state(state: Dictionary) -> void:
	var now = Time.get_ticks_msec() / 1000.0
	var dt = now - last_update_time
	last_update_time = now

	target_position = state.position
	target_rotation = Quaternion(state.rotation)
	target_velocity = state.velocity
	target_angular_velocity = state.angular_velocity

	if state.has("line_positions"):
		target_line_positions = state.line_positions
	if state.has("line_tensions"):
		target_line_tensions = state.line_tensions
	if state.has("line_health"):
		target_line_health = state.line_health
	if state.has("manja_id"):
		target_manja_id = state.manja_id

	# Update local line sim for visual interpolation
	if target_line_positions.size() > 0:
		line_sim.positions = target_line_positions
		line_sim.tensions = target_line_tensions
		line_sim.line_health = target_line_health
		line_renderer.call_deferred("update_line", line_sim.get_shader_uniforms())

func _physics_process(delta: float) -> void:
	if is_ghost:
		return

	# Interpolate position
	global_position = global_position.lerp(target_position, position_lerp * delta)

	# Interpolate rotation
	var current_rot = global_transform.basis.get_rotation_quaternion()
	global_transform.basis = Basis(current_rot.slerp(target_rotation, rotation_lerp * delta))

	# Update velocity for prediction
	velocity = target_velocity
	angular_velocity = target_angular_velocity

	move_and_slide()

	# Update line renderer
	line_renderer.call_deferred("update_line", line_sim.get_shader_uniforms())

	# Tension indicator
	tension_indicator.call_deferred("set_tension", line_sim.get_max_tension() / 200.0)

	# Billboard name label
	var cam = get_viewport().get_camera_3d()
	if cam:
		name_label.look_at(cam.global_position, Vector3.UP)
		name_label.rotate_y(PI)

func set_line_data(positions: Array[Vector3], tensions: Array[float], health: float) -> void:
	target_line_positions = positions
	target_line_tensions = tensions
	target_line_health = health

func apply_cut_damage(param: float, cut_power: float) -> bool:
	return line_sim.apply_cut_damage(param, cut_power)

func snap_line() -> void:
	line_sim.snap_line()
	# Kite falls
	set_physics_process(false)
	queue_free()