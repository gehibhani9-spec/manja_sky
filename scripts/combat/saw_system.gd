extends RefCounted

## Saw gesture detection, cut meter, and cutting resolution

class_name SawSystem

# Saw state
var is_sawing: bool = false
var saw_start_time: float = 0.0
var saw_progress: float = 0.0  # 0 to 1
var saw_direction: Vector2 = Vector2.ZERO
var saw_target_line: LineSimulation = null
var saw_intersection_param: float = 0.0
var saw_rhythm_ticks: int = 0
var last_swipe_time: float = 0.0
var swipe_count: int = 0

# Manja references
var my_manja: Dictionary = {}
var opponent_manja: Dictionary = {}

# Cut requirements
var swipes_needed: int = 5
var max_saw_time: float = 3.0
var rhythm_window: float = 0.5  # seconds between swipes for bonus

# Haptics
var haptic_profile: String = "sharp"

signal saw_started(intersection_point: Vector3)
signal saw_progress_changed(progress: float)
signal saw_rhythm_hit(perfect: bool)
signal saw_completed(success: bool, cut_position: float)
signal saw_cancelled()

func start_saw(my_line: LineSimulation, opponent_line: LineSimulation, intersection: Dictionary, my_manja_data: Dictionary, opp_manja_data: Dictionary) -> bool:
	if is_sawing:
		return false

	# Check if we have cutting manja
	if my_manja_data.cut_power <= 0:
		return false

	# Check tension requirement
	var tension = my_line.get_tension_at(intersection.self_param)
	if tension < 50.0:  # Minimum tension to cut
		return false

	is_sawing = true
	saw_start_time = Time.get_ticks_msec() / 1000.0
	saw_progress = 0.0
	saw_target_line = opponent_line
	saw_intersection_param = intersection.other_param
	my_manja = my_manja_data
	opponent_manja = opp_manja_data

	# Calculate required swipes based on both manjas
	var base_swipes = my_manja_data.cut_swipes_needed
	var opp_durability = opp_manja_data.durability
	swipes_needed = max(1, int(base_swipes * (1.0 + (1.0 - opp_durability) * 0.5)))

	swipe_count = 0
	saw_rhythm_ticks = 0
	last_swipe_time = 0.0

	emit_signal("saw_started", intersection.position)
	return true

func update_saw(swipe_input: Vector2, delta: float) -> void:
	if not is_sawing:
		return

	var now = Time.get_ticks_msec() / 1000.0

	# Check timeout
	if now - saw_start_time > max_saw_time:
		_end_saw(false)
		return

	# Process swipe gesture
	if swipe_input.length() > 0:
		_process_swipe(swipe_input, now)

	# Decay progress over time
	saw_progress = max(0.0, saw_progress - delta * 0.15)

	emit_signal("saw_progress_changed", saw_progress)

	# Check completion
	if saw_progress >= 1.0:
		_end_saw(true)

func _process_swipe(swipe: Vector2, now: float) -> void:
	# Check if swipe is perpendicular to line (good technique)
	var line_dir = saw_target_line.get_line_direction_at(saw_intersection_param)
	var line_dir_2d = Vector2(line_dir.x, line_dir.z).normalized()
	var swipe_dir = swipe.normalized()

	var perpendicularity = abs(line_dir_2d.dot(Vector2(-swipe_dir.y, swipe_dir.x)))

	if perpendicularity > 0.5:  # At least 45 degrees from parallel
		swipe_count += 1

		# Rhythm bonus
		var time_since_last = now - last_swipe_time
		var perfect = false
		if last_swipe_time > 0 and time_since_last < rhythm_window:
			perfect = true
			saw_rhythm_ticks += 1
			saw_progress += 0.25  # Bonus progress
		else:
			saw_progress += 0.15  # Base progress

		last_swipe_time = now
		emit_signal("saw_rhythm_hit", perfect)

		# Haptic feedback
		if perfect:
			_trigger_haptic("rhythm")
		else:
			_trigger_haptic("swipe")

		# Audio
		_trigger_saw_sound(perfect)

		# Limit progress per swipe
		saw_progress = min(saw_progress, 1.0)

func _end_saw(success: bool) -> void:
	var cut_pos = saw_intersection_param if success else -1.0
	is_sawing = false
	saw_target_line = null
	emit_signal("saw_completed", success, cut_pos)

	if success:
		_trigger_haptic("cut")
		AudioManager.play_ui("kat")
	else:
		_trigger_haptic("fail")
		AudioManager.play_ui("error")

func cancel_saw() -> void:
	if is_sawing:
		is_sawing = false
		saw_target_line = null
		emit_signal("saw_cancelled")

func get_progress() -> float:
	return saw_progress

func get_swipes_remaining() -> int:
	return max(0, swipes_needed - swipe_count)

func _trigger_haptic(type: String) -> void:
	if not GameSettings.haptics_enabled:
		return

	match type:
		"swipe":
			# Light tick
			Input.vibrate_handheld(50, 0.3 * GameSettings.haptics_intensity)
		"rhythm":
			# Double tap
			Input.vibrate_handheld(30, 0.5 * GameSettings.haptics_intensity)
			await get_tree().create_timer(0.05).timeout
			Input.vibrate_handheld(30, 0.5 * GameSettings.haptics_intensity)
		"cut":
			# Strong sharp
			Input.vibrate_handheld(100, 1.0 * GameSettings.haptics_intensity)
		"fail":
			# Double buzz
			Input.vibrate_handheld(80, 0.4 * GameSettings.haptics_intensity)
			await get_tree().create_timer(0.1).timeout
			Input.vibrate_handheld(80, 0.4 * GameSettings.haptics_intensity)

func _trigger_saw_sound(perfect: bool) -> void:
	var profile = my_manja.get("sound_profile", "manja_70")
	if perfect:
		AudioManager.play_manja_sound(profile, "saw", 0.02)
	else:
		AudioManager.play_manja_sound(profile, "saw", 0.08)