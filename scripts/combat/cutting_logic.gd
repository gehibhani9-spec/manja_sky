extends RefCounted

## Cutting resolution, line intersection detection, and cut effects

class_name CuttingLogic

# Active lines in the match
var lines: Array[LineSimulation] = []
var kite_bodies: Array[Node3D] = []

# Cut events
signal cut_occurred(cutter_id: int, victim_id: int, position: Vector3, cutter_manja: String, victim_manja: String)
signal line_snapped(line_id: int, position: Vector3)
signal kite_falling(kite_id: int, position: Vector3)

func register_line(line: LineSimulation, kite_body: Node3D, owner_id: int) -> int:
	var idx = lines.size()
	lines.append(line)
	kite_bodies.append(kite_body)
	# Store owner_id in line metadata
	line.set_meta("owner_id", owner_id)
	return idx

func unregister_line(line: LineSimulation) -> void:
	var idx = lines.find(line)
	if idx >= 0:
		lines.remove_at(idx)
		kite_bodies.remove_at(idx)

func check_all_intersections() -> Array[Dictionary]:
	var intersections = []

	for i in range(lines.size()):
		for j in range(i + 1, lines.size()):
			var line_a = lines[i]
			var line_b = lines[j]

			var results = line_a.check_intersection(line_b)
			for result in results:
				result.line_a_idx = i
				result.line_b_idx = j
				result.line_a_owner = line_a.get_meta("owner_id")
				result.line_b_owner = line_b.get_meta("owner_id")
				intersections.append(result)

	return intersections

func resolve_cut(cutter_line_idx: int, victim_line_idx: int, intersection_param: float, saw_system: SawSystem) -> bool:
	var cutter_line = lines[cutter_line_idx]
	var victim_line = lines[victim_line_idx]

	var cutter_manja = cutter_line.manja_type
	var victim_manja = victim_line.manja_type

	# Victim takes damage
	var snapped = victim_line.apply_cut_damage(intersection_param, cutter_manja.cut_power)

	# Cutter also takes some wear (mutual damage)
	var cutter_snapped = cutter_line.apply_cut_damage(
		intersection_param,
		victim_manja.cut_power * 0.3  # Reduced counter-damage
	)

	# Emit cut event
	emit_signal("cut_occurred",
		cutter_line.get_meta("owner_id"),
		victim_line.get_meta("owner_id"),
		victim_line.positions[int(intersection_param * victim_line.SEGMENTS)],
		cutter_manja.id,
		victim_manja.id
	)

	# Visual/audio feedback
	_spawn_cut_effect(victim_line, intersection_param, cutter_manja, victim_manja)

	if snapped:
		_handle_line_snap(victim_line_idx, victim_line, intersection_param)

	if cutter_snapped:
		_handle_line_snap(cutter_line_idx, cutter_line, intersection_param)

	return snapped

func _handle_line_snap(line_idx: int, line: LineSimulation, snap_param: float) -> void:
	var snap_pos = line.positions[int(snap_param * line.SEGMENTS)]

	emit_signal("line_snapped", line.get_meta("owner_id"), snap_pos)

	# Kite starts falling
	var kite = kite_bodies[line_idx]
	emit_signal("kite_falling", line.get_meta("owner_id"), kite.global_position)

	# Split line physics
	var halves = line.snap_line()
	_spawn_falling_line_halves(halves, snap_pos)

	# Remove from active lines
	lines.remove_at(line_idx)
	kite_bodies.remove_at(line_idx)

func _spawn_cut_effect(victim_line: LineSimulation, param: float, cutter_manja: Dictionary, victim_manja: Dictionary) -> void:
	var idx = int(param * victim_line.SEGMENTS)
	var pos = victim_line.positions[idx]

	# Particle burst
	var particles = GPUParticles3D.new()
	particles.emitting = true
	particles.amount = 30
	particles.lifetime = 0.5
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.spread = PI
	particles.initial_velocity = 5.0
	particles.gravity = Vector3(0, -2, 0)
	particles.scale = 0.3
	particles.scale_curve = Curve.new()
	particles.scale_curve.add_point(0, 1)
	particles.scale_curve.add_point(1, 0)

	# Color based on victim manja
	var color = Color(victim_manja.color[0], victim_manja.color[1], victim_manja.color[2])
	particles.color = color
	particles.color_ramp = Gradient.new()
	var grad = Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color.r, color.g, color.b, 0))
	particles.color_ramp = grad

	get_tree().root.get_node("Battle").add_child(particles)
	particles.global_position = pos

	# Cut flash shader pulse
	# Handled via shader uniform on line

	# Sound
	AudioManager.play_manja_sound(cutter_manja.id, "cut")

func _spawn_falling_line_halves(halves: Array[Array[Vector3]], snap_pos: Vector3) -> void:
	for half in halves:
		var line_mesh = _create_line_mesh(half)
		var rigid = RigidBody3D.new()
		rigid.global_position = snap_pos
		rigid.add_child(line_mesh)
		rigid.mass = half.size() * 0.01
		rigid.apply_impulse(Vector3(randf_range(-2, 2), 1, randf_range(-2, 2)), Vector3.ZERO)
		get_tree().root.get_node("Battle").add_child(rigid)

		# Cleanup after 10 seconds
		get_tree().create_timer(10).timeout.connect(rigid.queue_free.bind())

func _create_line_mesh(points: Array[Vector3]) -> MeshInstance3D:
	var mesh = MeshInstance3D.new()
	var array_mesh = ArrayMesh.new()
	var arrays = []
	arrays.resize(ArrayMesh.ARRAY_MAX)
	arrays[ArrayMesh.ARRAY_VERTEX] = PackedVector3Array(points)
	array_mesh.surfaces_append_array(PrimitiveType.LINE_STRIP, arrays)
	mesh.mesh = array_mesh
	return mesh

# Catch mechanic
func attempt_catch(catcher_line: LineSimulation, falling_kite: Node3D) -> bool:
	# Check if catcher line is near falling kite
	var kite_pos = falling_kite.global_position
	var min_dist = INF
	var catch_param = 0.0

	for i in range(catcher_line.SEGMENTS):
		var seg_pos = catcher_line.positions[i]
		var dist = (seg_pos - kite_pos).length()
		if dist < min_dist:
			min_dist = dist
			catch_param = i / catcher_line.SEGMENTS

	if min_dist < 3.0:  # Catch radius
		# Attach kite to line at catch point
		_attach_kite_to_line(falling_kite, catcher_line, catch_param)
		AudioManager.play_ui("catch")
		return true

	return false

func _attach_kite_to_line(kite: Node3D, line: LineSimulation, param: float) -> void:
	# Reel in animation
	var tween = get_tree().create_tween()
	var idx = int(param * line.SEGMENTS)
	var target_pos = line.positions[0]  # Hand position

	tween.tween_property(kite, "global_position", target_pos, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_on_catch_complete.bind(kite, line))

func _on_catch_complete(kite: Node3D, line: LineSimulation) -> void:
	# Kite caught - award bonus
	Skyward.add_xp(500)
	# Respawn kite for catcher
	emit_signal("kite_caught", line.get_meta("owner_id"), kite)