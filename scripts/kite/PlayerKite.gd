extends CharacterBody3D

## Player kite controller with full physics, line simulation, and combat

class_name PlayerKite

# Components
@onready var kite_mesh: MeshInstance3D = %KiteMesh
@onready var line_renderer: Node = %LineRenderer
@onready var intersection_fx: Node = %IntersectionFX
@onready var tension_indicator: Node = %TensionIndicator
@onready var cut_meter: Node = %CutMeter
@onready var tail_particles: GPUParticles3D = %Tail
@onready var bridle_points: Node3D = %BridlePoints
@onready var line_attach: Marker3D = %LineAttach

# Physics
var aerodynamics: KiteAerodynamics = KiteAerodynamics.new()
var line_sim: LineSimulation = LineSimulation.new()
var saw_system: SawSystem = SawSystem.new()

# State
var current_manja: Dictionary = {}
var line_out_length: float = 50.0
var max_line_length: float = 300.0
var min_line_length: float = 10.0
var line_out_speed: float = 15.0  # m/s

var velocity: Vector3 = Vector3.ZERO
var angular_velocity: Vector3 = Vector3.ZERO
var wind_field: WindField = null

# Combat
var current_opponent: Node = null
var active_intersection: Dictionary = null
var is_sawing: bool = false
var line_health: float = 1.0

# Input
var fly_input: Vector3 = Vector3.ZERO
var tension_input: float = 0.0
var brake_input: bool = false
var saw_input: Vector2 = Vector2.ZERO

# Camera
@export var camera_distance: float = 15.0
@export var camera_height: float = 5.0
@export var camera_smoothness: float = 10.0

# Haptics/Sound
var last_tension_haptic: float = 0.0

func _ready() -> void:
	_setup_manja()
	_setup_line()
	_setup_signals()
	_setup_camera()

	# Load kite model
	_load_kite_model()

func _setup_manja() -> void:
	var manja_id = Skyward.selected_manja_id
	current_manja = Skyward.get_manja(manja_id)
	line_sim.init(current_manja, line_out_length)

func _setup_line() -> void:
	line_sim.set_attachments(line_attach.global_position, Vector3.ZERO)  # Hand pos updated each frame
	line_renderer.call_deferred("set_line_simulation", line_sim)

func _setup_signals() -> void:
	InputManager.saw_gesture_started.connect(_on_saw_started)
	InputManager.saw_gesture_updated.connect(_on_saw_updated)
	InputManager.saw_gesture_ended.connect(_on_saw_ended)
	InputManager.line_out_changed.connect(_on_line_out)
	InputManager.line_in_changed.connect(_on_line_in)
	InputManager.brake_changed.connect(_on_brake)
	InputManager.photo_mode_toggled.connect(_toggle_photo_mode)

	SawSystem.saw_completed.connect(_on_saw_completed)
	SawSystem.saw_cancelled.connect(_on_saw_cancelled)

	CuttingLogic.cut_occurred.connect(_on_cut_occurred)
	CuttingLogic.kite_falling.connect(_on_kite_falling)

func _setup_camera() -> void:
	# Camera handled by SpringArm3D in scene
	pass

func _load_kite_model() -> void:
	# Load GLTF kite model based on equipped parts
	var kite_data = GameSettings.get_kite_loadout()
	var model_path = "res://assets/kites/%s/%s.glb" % [kite_data.frame, kite_data.sail]
	var scene = ResourceLoader.load(model_path)
	if scene:
		var instance = scene.instantiate()
		kite_mesh.add_child(instance)
		# Apply PBR textures
		_apply_kite_textures(instance, kite_data)

func _apply_kite_textures(kite_node: Node, kite_data: Dictionary) -> void:
	# Apply albedo, normal, roughness, metallic textures
	# Based on frame material (bamboo/carbon) and sail material (paper/nylon/ripstop)
	pass

func _physics_process(delta: float) -> void:
	_update_wind()
	_simulate_physics(delta)
	_simulate_line(delta)
	_update_saw(delta)
	_check_intersections()
	_update_visuals(delta)
	_update_camera(delta)
	_update_haptics(delta)

	move_and_slide()

func _update_wind() -> void:
	if not wind_field:
		wind_field = get_tree().root.get_node("Battle/WindField")
	if wind_field:
		wind_field.update(get_physics_process_delta_time())

func _simulate_physics(delta: float) -> void:
	# Get wind at kite position
	var wind_vel = wind_field.get_wind_at(global_position) if wind_field else Vector3.ZERO

	# Line tension force at bridle
	var line_tension = _compute_line_tension()

	# Aerodynamic forces
	var forces = aerodynamics.compute_forces(wind_vel, global_transform, line_tension, delta)

	# Player input force
	var input_force = _compute_input_force(delta)

	# Total force
	var total_force = forces.lift + forces.drag + forces.tail_drag + input_force
	var total_moment = forces.moment

	# Integrate linear motion
	var mass = 0.15  # kg (light kite)
	velocity += total_force / mass * delta
	velocity *= 0.99  # Air drag damping

	# Integrate angular motion
	var inertia = Vector3(0.01, 0.02, 0.01)
	angular_velocity += total_moment / inertia * delta
	angular_velocity *= 0.95

	# Apply to transform
	global_position += velocity * delta
	rotate(angular_velocity * delta)

	# Keep upright-ish (kites naturally stabilize)
	var up = global_transform.basis.get_column(1)
	var target_up = Vector3.UP
	var correction = up.cross(target_up) * 2.0
	angular_velocity += correction * delta

func _compute_line_tension() -> Vector3:
	# Tension pulls from bridle center toward hand
	var hand_pos = _get_hand_position()
	var to_hand = (hand_pos - line_attach.global_position).normalized()
	var tension_mag = line_sim.get_tension_at(0.0)  # At hand
	return to_hand * tension_mag

func _compute_input_force(delta: float) -> Vector3:
	var force = Vector3.ZERO
	var basis = global_transform.basis

	# Fly input: translate to kite-relative forces
	# Forward/back = pitch, Left/right = roll/yaw
	var forward = -basis.get_column(2)
	var right = basis.get_column(0)
	var up = basis.get_column(1)

	force += forward * fly_input.z * 50.0  # Pitch
	force += right * fly_input.x * 30.0    # Roll/Yaw
	force += up * fly_input.y * 20.0       # Direct lift assist

	# Brake: increase drag, reduce speed
	if brake_input:
		force -= velocity * 10.0

	return force

func _simulate_line(delta: float) -> void:
	var hand_pos = _get_hand_position()
	line_sim.set_attachments(line_attach.global_position, hand_pos)
	line_sim.simulate(delta, line_out_speed * tension_input, tension_input)

	# Update line renderer
	line_renderer.call_deferred("update_line", line_sim.get_shader_uniforms())

	# Line out/in
	if tension_input > 0 and line_out_length < max_line_length:
		line_out_length += line_out_speed * tension_input * delta
	elif tension_input < 0 and line_out_length > min_line_length:
		line_out_length += line_out_speed * tension_input * delta  # tension_input is negative

	line_sim.set_length(line_out_length)

func _update_saw(delta: float) -> void:
	saw_system.update_saw(saw_input, delta)

func _check_intersections() -> void:
	# Get all other lines from CuttingLogic
	var intersections = CuttingLogic.check_all_intersections()

	for inter in intersections:
		if inter.line_a_owner == get_instance_id() or inter.line_b_owner == get_instance_id():
			active_intersection = inter
			intersection_fx.call_deferred("show_intersection", inter.position, inter.angle)
			break
	else:
		active_intersection = null
		intersection_fx.call_deferred("hide_intersection")

func _update_visuals(delta: float) -> void:
	# Tail particles follow wind
	if tail_particles:
		var wind = wind_field.get_wind_at(global_position) if wind_field else Vector3.ZERO
		tail_particles.process_material.gravity = Vector3(0, -2, 0) - wind * 0.1

	# Tension indicator
	var max_tension = line_sim.get_max_tension()
	tension_indicator.call_deferred("set_tension", max_tension / 200.0)

	# Cut meter
	cut_meter.call_deferred("set_progress", saw_system.get_progress())

func _update_camera(delta: float) -> void:
	# Camera follows kite with spring arm (handled by SpringArm3D)
	pass

func _update_haptics(delta: float) -> void:
	if not GameSettings.haptics_enabled:
		return

	var tension = line_sim.get_max_tension()
	var now = Time.get_ticks_msec() / 1000.0

	# Haptic feedback at tension thresholds
	if tension > 100 and now - last_tension_haptic > 1.0:
		Input.vibrate_handheld(50, 0.3 * GameSettings.haptics_intensity)
		last_tension_haptic = now

func _get_hand_position() -> Vector3:
	# Hand position: slightly below and behind camera
	var cam = get_viewport().get_camera_3d()
	if cam:
		return cam.global_position - cam.global_transform.basis.get_column(2) * 2.0 - Vector3(0, 1.5, 0)
	return global_position - Vector3(0, 20, 0)

# --- Input Callbacks ---

func _on_saw_started(direction: Vector2) -> void:
	if active_intersection and current_manja.cut_power > 0:
		var my_line = line_sim
		var opp_line = _get_opponent_line(active_intersection)

		if opp_line and my_line.get_tension_at(active_intersection.self_param) > 50:
			var success = saw_system.start_saw(my_line, opp_line, active_intersection, current_manja, _get_opponent_manja(active_intersection))
			if success:
				is_sawing = true
				saw_input = direction

func _on_saw_updated(progress: float) -> void:
	pass  # Visual handled by cut_meter

func _on_saw_ended(success: bool, direction: Vector2) -> void:
	is_sawing = false
	saw_input = Vector2.ZERO

	if success and active_intersection:
		CuttingLogic.resolve_cut(
			_get_line_index(line_sim),
			_get_opponent_line_index(active_intersection),
			active_intersection.other_param,
			saw_system
		)

func _on_saw_completed(success: bool, cut_position: float) -> void:
	pass  # Handled in _on_saw_ended

func _on_saw_cancelled() -> void:
	is_sawing = false
	saw_input = Vector2.ZERO

func _on_line_out(value: float) -> void:
	tension_input = value

func _on_line_in(value: float) -> void:
	tension_input = -value

func _on_brake(pressed: bool) -> void:
	brake_input = pressed

func _toggle_photo_mode() -> void:
	get_tree().root.get_node("Battle").call_deferred("toggle_photo_mode")

# --- Combat Callbacks ---

func _on_cut_occurred(cutter_id: int, victim_id: int, position: Vector3, cutter_manja: String, victim_manja: String) -> void:
	if victim_id == get_instance_id():
		# We were cut!
		_on_our_kite_cut(position, cutter_manja)
	elif cutter_id == get_instance_id():
		# We cut someone!
		_on_we_cut(position, victim_manja)

func _on_our_kite_cut(position: Vector3, cutter_manja: String) -> void:
	# Kite falls - physics ragdoll
	set_physics_process(false)
	set_process(false)

	# Detach line
	line_sim.snap_line()

	# Fall with physics
	var rigid = RigidBody3D.new()
	rigid.global_position = global_position
	rigid.global_transform = global_transform
	rigid.linear_velocity = velocity
	rigid.angular_velocity = angular_velocity
	var mesh_copy = kite_mesh.duplicate(true)
	rigid.add_child(mesh_copy)
	get_tree().root.get_node("Battle").add_child(rigid)

	# Cleanup
	queue_free()

func _on_we_cut(position: Vector3, victim_manja: String) -> void:
	# Award XP
	Skyward.add_xp(200)
	# Visual feedback
	AudioManager.play_ui("kat")
	Input.vibrate_handheld(100, GameSettings.haptics_intensity)

func _on_kite_falling(kite_id: int, position: Vector3) -> void:
	# Attempt catch
	if _can_catch(position):
		# Catch logic
		pass

func _can_catch(position: Vector3) -> bool:
	return (position - global_position).length() < 5.0

# --- Helpers ---

func _get_opponent_line(intersection: Dictionary) -> LineSimulation:
	# Find the line simulation for the opponent
	var lines = CuttingLogic.lines
	for line in lines:
		if line.get_meta("owner_id") != get_instance_id():
			return line
	return null

func _get_opponent_manja(intersection: Dictionary) -> Dictionary:
	var opp_line = _get_opponent_line(intersection)
	return opp_line.manja_type if opp_line else {}

func _get_line_index(line: LineSimulation) -> int:
	return CuttingLogic.lines.find(line)

func _get_opponent_line_index(intersection: Dictionary) -> int:
	var opp_line = _get_opponent_line(intersection)
	return _get_line_index(opp_line)

func apply_damage(amount: float) -> void:
	line_health -= amount
	line_health = clamp(line_health, 0.0, 1.0)
	line_sim.line_health = line_health

func die() -> void:
	_on_our_kite_cut(global_position, "unknown")