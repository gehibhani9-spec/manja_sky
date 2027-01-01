extends RefCounted

## Realistic kite aerodynamics — lift, drag, stability from bridle geometry

class_name KiteAerodynamics

# Air density at sea level (kg/m³)
const RHO: float = 1.225

# Kite geometry (typical Indian fighter kite - patang)
@export var sail_area: float = 0.36      # m² (60cm x 60cm)
@export var wingspan: float = 0.6         # m
@export var aspect_ratio: float = 1.0     # Square-ish
@export var bridle_points: Array[Vector3] = [
	Vector3(-0.15, 0.02, -0.15),  # Front-left
	Vector3(0.15, 0.02, -0.15),   # Front-right
	Vector3(-0.15, 0.02, 0.15),   # Rear-left
	Vector3(0.15, 0.02, 0.15)     # Rear-right
]
@export var cg_offset: Vector3 = Vector3(0, -0.05, 0.02)  # Center of gravity below bridle
@export var tail_drag_area: float = 0.02    # Tail adds drag at rear
@export var tail_lever_arm: float = 1.5     # Tail distance from CG (m)

# Aerodynamic coefficients (NACA 0012-ish flat plate approximations)
@export var cl_alpha: float = 5.5       # Lift curve slope per radian
@export var cl_max: float = 1.3         # Max lift coefficient
@export var cd0: float = 0.02           # Zero-lift drag
@export var cd_alpha_factor: float = 0.4 # Drag rise with AoA
@export var cm_alpha: float = -0.8      # Pitching moment slope (stable if negative)

# Dynamic state
var velocity: Vector3 = Vector3.ZERO
var angular_velocity: Vector3 = Vector3.ZERO
var angle_of_attack: float = 0.0
var sideslip_angle: float = 0.0
var airspeed: float = 0.0
var lift: Vector3 = Vector3.ZERO
var drag: Vector3 = Vector3.ZERO
var moment: Vector3 = Vector3.ZERO

func compute_forces(wind_velocity: Vector3, kite_transform: Transform3D, line_tension: Vector3, delta: float) -> Dictionary:
	# Relative wind = wind - kite_velocity
	var rel_wind = wind_velocity - velocity
	airspeed = rel_wind.length()

	if airspeed < 0.1:
		return {"lift": Vector3.ZERO, "drag": Vector3.ZERO, "moment": Vector3.ZERO, "airspeed": 0.0}

	# Kite forward direction (where nose points)
	var kite_forward = -kite_transform.basis.get_column(2)  # -Z = forward
	var kite_up = kite_transform.basis.get_column(1)         # Y = up
	var kite_right = kite_transform.basis.get_column(0)      # X = right

	# Angle of attack: angle between forward and relative wind in vertical plane
	var wind_horizontal = Vector3(rel_wind.x, 0, rel_wind.z)
	var wind_vertical = Vector3(0, rel_wind.y, 0)

	if wind_horizontal.length() > 0.01:
		angle_of_attack = atan2(-rel_wind.y, wind_horizontal.length())
	else:
		angle_of_attack = -sign(rel_wind.y) * PI/2

	# Sideslip: angle between forward and wind in horizontal plane
	if wind_horizontal.length() > 0.01:
		var forward_horizontal = Vector3(kite_forward.x, 0, kite_forward.z).normalized()
		var wind_dir_horizontal = wind_horizontal.normalized()
		sideslip_angle = atan2(forward_horizontal.cross(wind_dir_horizontal).y, forward_horizontal.dot(wind_dir_horizontal))
	else:
		sideslip_angle = 0.0

	# Clamp AoA to realistic range
	var aoa_clamped = clamp(angle_of_attack, -PI/2, PI/2)

	# Lift coefficient
	var cl = cl_alpha * aoa_clamped
	cl = clamp(cl, -cl_max, cl_max)

	# Drag coefficient (parabolic drag polar)
	var cd = cd0 + cd_alpha_factor * cl * cl

	# Dynamic pressure
	var q = 0.5 * RHO * airspeed * airspeed

	# Lift force: perpendicular to relative wind, in plane of kite
	var wind_dir = rel_wind.normalized()
	var lift_dir = kite_up - wind_dir * wind_dir.dot(kite_up)
	if lift_dir.length() > 0.001:
		lift_dir = lift_dir.normalized()
	else:
		lift_dir = kite_up

	lift = lift_dir * q * sail_area * cl

	# Drag force: opposite to relative wind
	drag = -wind_dir * q * sail_area * cd

	# Tail drag (stabilizing)
	var tail_drag = -wind_dir * q * tail_drag_area * 1.2

	# Total aerodynamic force
	var aero_force = lift + drag + tail_drag

	# Moment from aerodynamic center offset + line tension
	# Line tension acts at bridle point (average of 4 points)
	var bridle_center = Vector3.ZERO
	for p in bridle_points:
		bridle_center += p
	bridle_center /= 4.0
	bridle_center = kite_transform * bridle_center

	var cg_world = kite_transform * cg_offset

	# Moment from aero forces (act at quarter-chord ~ 25% back from leading edge)
	var ac_offset = kite_transform.basis * Vector3(0, 0, -0.08)  # Behind CG
	var ac_world = kite_transform.origin + ac_offset
	var moment_aero = (ac_world - cg_world).cross(aero_force)

	# Moment from line tension
	var moment_line = (bridle_center - cg_world).cross(line_tension)

	# Moment from tail drag
	var tail_pos = cg_world - kite_transform.basis.get_column(2) * tail_lever_arm
	var moment_tail = (tail_pos - cg_world).cross(tail_drag)

	# Pitching moment from camber
	var moment_pitch = kite_right * q * sail_area * wingspan * cm_alpha * aoa_clamped

	moment = moment_aero + moment_line + moment_tail + moment_pitch

	# Damping moments
	var pitch_damping = -kite_right * angular_velocity.y * 0.5 * airspeed
	var yaw_damping = -kite_up * angular_velocity.x * 0.3 * airspeed
	var roll_damping = -kite_forward * angular_velocity.z * 0.4 * airspeed
	moment += pitch_damping + yaw_damping + roll_damping

	return {
		"lift": lift,
		"drag": drag,
		"tail_drag": tail_drag,
		"moment": moment,
		"airspeed": airspeed,
		"aoa": angle_of_attack,
		"sideslip": sideslip_angle,
		"cl": cl,
		"cd": cd,
		"q": q,
		"wind_dir": wind_dir,
		"lift_dir": lift_dir
	}

func get_stability_info() -> Dictionary:
	return {
		"static_margin": 0.15,  # CG ahead of aerodynamic center
		"dihedral_effect": 0.08, # Roll stability from bridle
		"weathercock_stability": 0.12 # Yaw stability
	}