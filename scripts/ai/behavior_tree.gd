extends RefCounted

## Behavior tree for AI kite opponents

class_name AIBehaviorTree

# Blackboard (shared state)
var blackboard: Dictionary = {
	"target": null,
	"target_line": null,
	"my_line": null,
	"my_kite": null,
	"wind_field": null,
	"manja": {},
	"personality": "",
	"aggression": 0.5,
	"skill": 0.5,
	"preferred_altitude": 100.0,
	"attack_cooldown": 0.0,
	"last_cross_time": 0.0,
	"cross_count": 0,
	"evade_until": 0.0,
	"position_score": 0.0
}

# Behavior tree nodes
var root: BTNode = null

func init(personality: String, manja_data: Dictionary, wind: WindField, kite: Node3D, line: LineSimulation) -> void:
	blackboard.personality = personality
	blackboard.manja = manja_data
	blackboard.wind_field = wind
	blackboard.my_kite = kite
	blackboard.my_line = line

	# Set personality params
	_apply_personality(personality)

	# Build tree
	root = _build_tree()

func _apply_personality(personality: String) -> void:
	match personality:
		"novice":
			blackboard.aggression = 0.3
			blackboard.skill = 0.2
			blackboard.preferred_altitude = 80.0
		"patangbaaz":
			blackboard.aggression = 0.6
			blackboard.skill = 0.5
			blackboard.preferred_altitude = 120.0
		"dheel_master":
			blackboard.aggression = 0.4
			blackboard.skill = 0.7
			blackboard.preferred_altitude = 150.0
		"kheench_specialist":
			blackboard.aggression = 0.8
			blackboard.skill = 0.6
			blackboard.preferred_altitude = 180.0
		"cheater":
			blackboard.aggression = 0.9
			blackboard.skill = 0.4
			blackboard.preferred_altitude = 100.0
		"ustad":
			blackboard.aggression = 0.7
			blackboard.skill = 0.9
			blackboard.preferred_altitude = 200.0
		_:
			blackboard.aggression = 0.5
			blackboard.skill = 0.5

func _build_tree() -> BTNode:
	# Root selector
	return BTSelector.new([
		# Emergency: line about to snap
		BTCondition.new("line_health_low", _evade_action),

		# Attack: good cross opportunity
		BTSequence.new([
			BTCondition.new("can_attack", null),
			BTAction.new("position_for_cross"),
			BTAction.new("execute_saw"),
		]),

		# Maintain altitude
		BTAction.new("maintain_altitude"),

		# Seek thermal
		BTCondition.new("thermal_available", BTAction.new("climb_thermal")),

		# Default: patrol / circle
		BTAction.new("patrol")
	])

func tick(delta: float) -> Dictionary:
	# Update blackboard
	_update_blackboard(delta)

	# Execute tree
	var result = root.tick(blackboard, delta)

	# Return control outputs
	return {
		"fly_input": blackboard.get("fly_input", Vector3.ZERO),
		"tension_input": blackboard.get("tension_input", 0.0),
		"brake": blackboard.get("brake", false),
		"saw_input": blackboard.get("saw_input", Vector2.ZERO),
		"line_out": blackboard.get("line_out", 0.0)
	}

func _update_blackboard(delta: float) -> void:
	var kite = blackboard.my_kite
	var line = blackboard.my_line
	var wind = blackboard.wind_field

	if not kite or not line:
		return

	# Line health
	blackboard.line_health_low = line.line_health < 0.3

	# Find best target
	blackboard.target = _find_best_target()
	if blackboard.target:
		blackboard.target_line = blackboard.target.get("line")
		blackboard.cross_opportunity = _evaluate_cross_opportunity(blackboard.target_line)

	# Wind info at kite position
	blackboard.wind_at_kite = wind.get_wind_at(kite.global_position)

	# Altitude error
	blackboard.altitude_error = blackboard.preferred_altitude - kite.global_position.y

	# Cooldowns
	if blackboard.attack_cooldown > 0:
		blackboard.attack_cooldown -= delta

	# Position scoring (height advantage, upwind, etc.)
	blackboard.position_score = _calculate_position_score()

# --- Conditions ---

func _condition_line_health_low(bb: Dictionary) -> bool:
	return bb.get("line_health_low", false)

func _condition_can_attack(bb: Dictionary) -> bool:
	if bb.attack_cooldown > 0:
		return false
	if not bb.target:
		return false
	if not bb.cross_opportunity:
		return false
	if bb.my_line.manja_type.cut_power <= 0:
		return false
	return true

func _condition_thermal_available(bb: Dictionary) -> bool:
	if bb.altitude_error > 20:  # Need to climb
		var wind = bb.wind_at_kite
		return wind.y > 2.0  # Updraft
	return false

# --- Actions ---

func _action_evade(bb: Dictionary, delta: float) -> BTStatus:
	# Dive and reel in to reduce tension
	bb.fly_input = Vector3(0, -1, 0)
	bb.tension_input = -1.0
	bb.brake = true
	bb.evade_until = Time.get_ticks_msec() / 1000.0 + 3.0
	return BTStatus.SUCCESS

func _action_position_for_cross(bb: Dictionary, delta: float) -> BTStatus:
	var target_line = bb.target_line
	var my_kite = bb.my_kite
	var my_line = bb.my_line

	if not target_line:
		return BTStatus.FAILURE

	# Calculate intercept course
	var cross_point = _predict_cross_point(my_kite.global_position, my_line, target_line)
	if cross_point:
		var to_target = (cross_point - my_kite.global_position).normalized()
		bb.fly_input = to_target

		# Adjust altitude for optimal cross angle
		var height_diff = cross_point.y - my_kite.global_position.y
		if abs(height_diff) > 5:
			bb.tension_input = sign(height_diff) * 0.5

		return BTStatus.RUNNING

	return BTStatus.FAILURE

func _action_execute_saw(bb: Dictionary, delta: float) -> BTStatus:
	# Check if lines are crossing
	var intersections = bb.my_line.check_intersection(bb.target_line)
	if intersections.is_empty():
		return BTStatus.FAILURE

	var best = intersections[0]
	if best.angle < 0.3:  # Too parallel
		return BTStatus.FAILURE

	# Initiate saw
	bb.saw_input = Vector2(1, 0)  # Simplified - actual direction from intersection
	bb.attack_cooldown = 5.0 / bb.skill  # Skilled AI attacks faster
	bb.last_cross_time = Time.get_ticks_msec() / 1000.0
	bb.cross_count += 1

	return BTStatus.SUCCESS

func _action_maintain_altitude(bb: Dictionary, delta: float) -> BTStatus:
	var error = bb.altitude_error

	if abs(error) > 10:
		bb.fly_input.y = clamp(error * 0.02, -1, 1)
		bb.tension_input = clamp(error * 0.01, -0.5, 0.5)
	else:
		# Gentle circle at altitude
		var time = Time.get_ticks_msec() / 1000.0
		bb.fly_input = Vector3(sin(time * 0.3), 0, cos(time * 0.3)).normalized() * 0.3

	return BTStatus.RUNNING

func _action_climb_thermal(bb: Dictionary, delta: float) -> BTStatus:
	bb.fly_input = Vector3(0, 1, 0)
	bb.tension_input = 0.3  # Feed line in thermal
	return BTStatus.RUNNING

func _action_patrol(bb: Dictionary, delta: float) -> BTStatus:
	# Circle at preferred radius
	var time = Time.get_ticks_msec() / 1000.0
	var radius = 50 + bb.aggression * 100
	bb.fly_input = Vector3(sin(time * 0.2), 0, cos(time * 0.2)).normalized() * 0.4
	bb.fly_input.y = sin(time * 0.1) * 0.2  # Gentle altitude variation
	return BTStatus.RUNNING

# --- Helpers ---

func _find_best_target() -> Dictionary:
	# In real implementation, iterate over all opponent kites
	# Return the one with best vulnerability/position
	return null  # Placeholder

func _evaluate_cross_opportunity(target_line: LineSimulation) -> bool:
	var my_line = blackboard.my_line
	var intersections = my_line.check_intersection(target_line)

	for inter in intersections:
		# Good cross angle
		if inter.angle > 0.5:
			# We have tension advantage
			var my_tension = my_line.get_tension_at(inter.self_param)
			var their_tension = target_line.get_tension_at(inter.other_param)
			if my_tension > their_tension * 0.8:
				return true
	return false

func _predict_cross_point(my_pos: Vector3, my_line: LineSimulation, target_line: LineSimulation) -> Vector3:
	# Simplified: target a point ahead of target kite
	var target_kite = blackboard.target.get("kite")
	if target_kite:
		var target_vel = target_kite.get("velocity", Vector3.ZERO)
		return target_kite.global_position + target_vel * 2.0
	return Vector3.ZERO

func _calculate_position_score() -> float:
	var score = 0.0
	var kite = blackboard.my_kite
	var wind = blackboard.wind_at_kite

	# Height advantage
	score += (kite.global_position.y / 200.0) * 0.3

	# Upwind position
	var wind_dir = wind.normalized()
	var to_center = -kite.global_position
	if to_center.dot(wind_dir) > 0:
		score += 0.2

	# Line tension
	score += min(blackboard.my_line.get_max_tension() / 200.0, 1.0) * 0.2

	return score

# --- BT Node Classes ---

class BTNode:
	var children: Array[BTNode] = []

	func tick(bb: Dictionary, delta: float) -> BTStatus:
		return BTStatus.FAILURE

class BTSelector(BTNode):
	func tick(bb: Dictionary, delta: float) -> BTStatus:
		for child in children:
			var result = child.tick(bb, delta)
			if result != BTStatus.FAILURE:
				return result
		return BTStatus.FAILURE

class BTSequence(BTNode):
	func tick(bb: Dictionary, delta: float) -> BTStatus:
		for child in children:
			var result = child.tick(bb, delta)
			if result == BTStatus.FAILURE:
				return BTStatus.FAILURE
			if result == BTStatus.RUNNING:
				return BTStatus.RUNNING
		return BTStatus.SUCCESS

class BTAction(BTNode):
	var action_func: Callable

	func _init(func: Callable):
		action_func = func

	func tick(bb: Dictionary, delta: float) -> BTStatus:
		if action_func:
			return action_func.call(bb, delta)
		return BTStatus.SUCCESS

class BTCondition(BTNode):
	var condition_func: Callable
	var pass_node: BTNode
	var fail_node: BTNode = null

	func _init(condition: String, pass_action: BTNode):
		condition_func = callable(_condition_dispatcher.bind(condition))
		pass_node = pass_action

	func tick(bb: Dictionary, delta: float) -> BTStatus:
		var cond = condition_func.call(bb)
		if cond:
			if pass_node:
				return pass_node.tick(bb, delta)
			return BTStatus.SUCCESS
		return BTStatus.FAILURE

func _condition_dispatcher(condition: String, bb: Dictionary) -> bool:
	match condition:
		"line_health_low": return _condition_line_health_low(bb)
		"can_attack": return _condition_can_attack(bb)
		"thermal_available": return _condition_thermal_available(bb)
		_: return false

enum BTStatus { SUCCESS, FAILURE, RUNNING }