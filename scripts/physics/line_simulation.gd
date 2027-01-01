extends RefCounted

## GPU-accelerated line simulation using spring-damper chain
## 60 segments, manja-specific properties, real-time cutting detection

class_name LineSimulation

const SEGMENTS: int = 60
const SUBSTEPS: int = 4

# Line state (updated each frame)
var positions: Array[Vector3] = []
var velocities: Array[Vector3] = []
var tensions: Array[float] = []
var segment_length: float = 0.0
var total_length: float = 0.0

# Manja properties
var manja_type: Dictionary = {}
var cut_power: float = 0.7
var durability: float = 0.6
var stiffness: float = 0.65
var weight_per_meter: float = 1.8
var line_color: Color = Color(0.83, 0.54, 0.12)

# Health
var line_health: float = 1.0
var wear_per_cut: float = 0.0
var snap_threshold: float = 0.15

# Attachment points
var kite_attach: Vector3 = Vector3.ZERO
var hand_attach: Vector3 = Vector3.ZERO

# Wind interaction
var wind_field: Object = null

# Shader uniform buffer (for GPU rendering)
var shader_uniforms: Dictionary = {}

func init(manja_data: Dictionary, initial_length: float = 100.0) -> void:
	manja_type = manja_data
	cut_power = manja_data.cut_power
	durability = manja_data.durability
	stiffness = manja_data.stiffness
	weight_per_meter = manja_data.weight_per_meter
	line_color = Color(manja_data.color[0], manja_data.color[1], manja_data.color[2], manja_data.color[3])

	total_length = initial_length
	segment_length = total_length / SEGMENTS

	# Calculate wear per cut based on durability
	wear_per_cut = (1.0 - durability) * 0.15
	snap_threshold = 0.1 + durability * 0.2

	# Initialize straight line downward from kite
	positions.clear()
	velocities.clear()
	tensions.clear()

	for i in range(SEGMENTS + 1):
		var t = i / SEGMENTS
		positions.append(kite_attach + Vector3(0, -total_length * t, 0))
		velocities.append(Vector3.ZERO)
		tensions.append(0.0)

	_update_shader_uniforms()

func set_attachments(kite_pos: Vector3, hand_pos: Vector3) -> void:
	kite_attach = kite_pos
	hand_attach = hand_pos

func set_wind_field(wind: Object) -> void:
	wind_field = wind

func simulate(delta: float, line_out_speed: float, tension_input: float) -> void:
	var sub_dt = delta / SUBSTEPS

	for _ in range(SUBSTEPS):
		_simulate_step(sub_dt, line_out_speed, tension_input)

	_update_shader_uniforms()

func _simulate_step(dt: float, line_out_speed: float, tension_input: float) -> void:
	# Update hand position based on line out/in
	var hand_dir = (kite_attach - hand_attach).normalized()
	hand_attach += hand_dir * line_out_speed * dt

	# Constraint: fix hand position (index 0)
	positions[0] = hand_attach
	velocities[0] = Vector3.ZERO

	# Apply forces to all free segments (1 to SEGMENTS-1)
	for i in range(1, SEGMENTS):
		var pos = positions[i]
		var vel = velocities[i]

		# Gravity
		var force = Vector3(0, -9.81 * weight_per_meter * segment_length, 0)

		# Wind force
		if wind_field:
			var wind_vel = wind_field.get_wind_at(pos)
			var rel_wind = wind_vel - vel
			var wind_force = rel_wind * (0.5 * 1.225 * rel_wind.length() * 0.001 * segment_length)  # Drag on line
			force += wind_force

		# Aerodynamic drag (opposes velocity)
		force -= vel * (0.1 * weight_per_meter * segment_length)

		# Integrate
		vel += force * dt
		pos += vel * dt

		positions[i] = pos
		velocities[i] = vel

	# Constraint solve: maintain segment lengths (PBD-style)
	for _iter in range(4):
		# Kite end constraint (last segment attaches to kite bridle)
		positions[SEGMENTS] = kite_attach

		# Distance constraints
		for i in range(SEGMENTS):
			var p1 = positions[i]
			var p2 = positions[i + 1]
			var delta = p2 - p1
			var dist = delta.length()

			if dist > 0.001:
				var rest_len = segment_length
				# Stiffness increases with tension (non-linear)
				var t = tensions[i] if i < tensions.size() else 0.0
				var effective_stiffness = stiffness * (1.0 + t * 2.0)
				var correction = delta * ((dist - rest_len) / dist) * effective_stiffness * 0.5

				if i > 0:  # Not hand
					positions[i] += correction
				if i < SEGMENTS:  # Not kite
					positions[i + 1] -= correction

	# Compute tensions
	tensions.clear()
	for i in range(SEGMENTS):
		var p1 = positions[i]
		var p2 = positions[i + 1]
		var delta = p2 - p1
		var dist = delta.length()
		var stretch = max(0.0, dist - segment_length) / segment_length
		var tension = stretch * stiffness * 1000.0  # N
		tensions.append(tension)

	# Damp velocities
	for i in range(1, SEGMENTS):
		velocities[i] *= 0.98

	# Update hand velocity from position change
	if tensions.size() > 0:
		velocities[0] = (positions[1] - positions[0]) * (1.0 / dt) * 0.1

func apply_cut_damage(cut_position: float, opponent_cut_power: float) -> bool:
	"""
	cut_position: 0.0 (hand) to 1.0 (kite)
	Returns true if line snaps
	"""
	var segment_idx = int(cut_position * SEGMENTS)
	segment_idx = clamp(segment_idx, 0, SEGMENTS - 1)

	# Damage based on opponent's cut power vs our durability
	var damage = opponent_cut_power * (1.0 - durability) * 0.5
	line_health -= damage
	line_health = clamp(line_health, 0.0, 1.0)

	# Visual wear at cut point
	_update_shader_uniforms()

	return line_health <= snap_threshold

func snap_line() -> Array[Vector3]:
	"""Returns the two line halves for physics fallback"""
	var mid = SEGMENTS // 2
	var hand_half = positions[0:mid+1]
	var kite_half = positions[mid:SEGMENTS+1]
	line_health = 0.0
	return [hand_half, kite_half]

func get_tension_at(position: float) -> float:
	var idx = int(position * SEGMENTS)
	idx = clamp(idx, 0, tensions.size() - 1)
	return tensions[idx]

func get_max_tension() -> float:
	if tensions.is_empty():
		return 0.0
	return tensions.max()

func get_line_direction_at(position: float) -> Vector3:
	var idx = int(position * SEGMENTS)
	idx = clamp(idx, 0, SEGMENTS - 1)
	if idx < SEGMENTS:
		return (positions[idx + 1] - positions[idx]).normalized()
	return Vector3.DOWN

func check_intersection(other_line: "LineSimulation") -> Array[Dictionary]:
	"""Returns list of intersection points with parameters"""
	var intersections = []

	for i in range(SEGMENTS):
		var p1 = positions[i]
		var p2 = positions[i + 1]

		for j in range(other_line.SEGMENTS):
			var q1 = other_line.positions[j]
			var q2 = other_line.positions[j + 1]

			var result = _segment_intersect(p1, p2, q1, q2)
			if result:
				intersections.append({
					"position": result.point,
					"self_param": (i + result.t) / SEGMENTS,
					"other_param": (j + result.u) / other_line.SEGMENTS,
					"angle": result.angle
				})

	return intersections

func _segment_intersect(p1: Vector3, p2: Vector3, q1: Vector3, q2: Vector3) -> Dictionary:
	# 3D line segment intersection (closest approach)
	var u = p2 - p1
	var v = q2 - q1
	var w = p1 - q1

	var a = u.dot(u)
	var b = u.dot(v)
	var c = v.dot(v)
	var d = u.dot(w)
	var e = v.dot(w)

	var denom = a * c - b * b

	if abs(denom) < 0.0001:
		return null  # Parallel

	var t = (b * e - c * d) / denom
	var u_param = (a * e - b * d) / denom

	if t >= 0.0 and t <= 1.0 and u_param >= 0.0 and u_param <= 1.0:
		var pt1 = p1 + u * t
		var pt2 = q1 + v * u_param
		var mid = (pt1 + pt2) * 0.5
		var angle = acos(clamp(abs(u.normalized().dot(v.normalized())), 0.0, 1.0))
		return {"point": mid, "t": t, "u": u_param, "angle": angle}

	return null

func _update_shader_uniforms() -> void:
	shader_uniforms = {
		"positions": positions,
		"tensions": tensions,
		"health": line_health,
		"color": line_color,
		"transparency": manja_type.get("transparency", 0.0),
		"shimmer": manja_type.get("shimmer", false),
		"glow": manja_type.get("glow", false),
		"thickness": manja_type.get("visual_thickness", 1.0)
	}

func get_shader_uniforms() -> Dictionary:
	return shader_uniforms

func get_length() -> float:
	return total_length

func set_length(new_length: float) -> void:
	total_length = new_length
	segment_length = total_length / SEGMENTS