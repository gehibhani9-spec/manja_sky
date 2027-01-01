extends Node

## Touch + Gamepad input abstraction for kite controls

class_name InputManager

# Virtual joystick state
var left_stick: Vector2 = Vector2.ZERO
var right_stick: Vector2 = Vector2.ZERO
var left_stick_active: bool = false
var right_stick_active: bool = false

# Buttons
var line_out_pressed: bool = false
var line_in_pressed: bool = false
var brake_pressed: bool = false
var saw_gesture_active: bool = false
var saw_gesture_start: Vector2 = Vector2.ZERO
var saw_gesture_current: Vector2 = Vector2.ZERO
var saw_gesture_direction: Vector2 = Vector2.ZERO

# Touch tracking
var touches: Dictionary = {}

# Deadzones
@export var stick_deadzone: float = 0.15
@export var saw_min_distance: float = 30.0  # pixels
@export var saw_angle_threshold: float = 0.7  # cos(45°) - must be perpendicular to line

signal saw_gesture_started(direction: Vector2)
signal saw_gesture_updated(progress: float)
signal saw_gesture_ended(success: bool, direction: Vector2)
signal line_out_changed(value: float)
signal line_in_changed(value: float)
signal brake_changed(pressed: bool)
signal photo_mode_toggled

func _ready() -> void:
	# Touch emulation for desktop testing
	if not OS.has_feature("touchscreen"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	# Touch handling
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)
	elif event is InputEventKey:
		_handle_key(event)
	elif event is InputEventJoypadMotion:
		_handle_joypad_motion(event)
	elif event is InputEventJoypadButton:
		_handle_joypad_button(event)

func _handle_touch(event: InputEventScreenTouch) -> void:
	var idx = event.index
	var pos = event.position

	if event.pressed:
		touches[idx] = {"start": pos, "current": pos, "time": Time.get_ticks_msec()}
		_classify_touch(idx, pos)
	else:
		_end_touch(idx)

func _handle_drag(event: InputEventScreenDrag) -> void:
	var idx = event.index
	if idx in touches:
		touches[idx]["current"] = event.position
		_update_touch(idx)

func _classify_touch(idx: int, pos: Vector2) -> void:
	var screen_size = get_viewport_rect().size
	var left_zone = Rect2(0, 0, screen_size.x * 0.5, screen_size.y)
	var right_zone = Rect2(screen_size.x * 0.5, 0, screen_size.x * 0.5, screen_size.y)

	# Bottom areas for controls
	var bottom_height = screen_size.y * 0.4
	var left_control = Rect2(0, screen_size.y - bottom_height, screen_size.x * 0.5, bottom_height)
	var right_control = Rect2(screen_size.x * 0.5, screen_size.y - bottom_height, screen_size.x * 0.5, bottom_height)

	if left_zone.has_point(pos) and not right_control.has_point(pos):
		left_stick_active = true
		touches[idx]["type"] = "left_stick"
		touches[idx]["center"] = pos
	elif right_control.has_point(pos):
		# Check sub-zones
		var rel_x = (pos.x - right_control.position.x) / right_control.size.x
		var rel_y = (pos.y - right_control.position.y) / right_control.size.y

		if rel_y < 0.3:  # Top of right zone = line slider
			touches[idx]["type"] = "line_slider"
			touches[idx]["start_y"] = pos.y
		elif rel_x < 0.5:  # Left = brake
			touches[idx]["type"] = "brake"
			brake_pressed = true
			emit_signal("brake_changed", true)
		else:  # Right = saw gesture area
			touches[idx]["type"] = "saw"
			saw_gesture_active = true
			saw_gesture_start = pos
			saw_gesture_current = pos
			emit_signal("saw_gesture_started", Vector2.ZERO)

func _update_touch(idx: int) -> void:
	var touch = touches[idx]
	var ttype = touch.get("type", "")

	match ttype:
		"left_stick":
			var delta = touch["current"] - touch["center"]
			var max_r = get_viewport_rect().size.y * 0.15
			left_stick = clamp(delta.length(), 0, max_r) / max_r * delta.normalized()
			if left_stick.length() < stick_deadzone:
				left_stick = Vector2.ZERO

		"line_slider":
			var delta_y = touch["start_y"] - touch["current"].y
			var normalized = clamp(delta_y / 200.0, -1.0, 1.0)
			if normalized > 0.1:
				line_out_pressed = true
				line_in_pressed = false
				emit_signal("line_out_changed", normalized)
			elif normalized < -0.1:
				line_in_pressed = true
				line_out_pressed = false
				emit_signal("line_in_changed", -normalized)
			else:
				line_out_pressed = false
				line_in_pressed = false

		"saw":
			saw_gesture_current = touch["current"]
			var gesture_vec = saw_gesture_current - saw_gesture_start
			var dist = gesture_vec.length()
			if dist > saw_min_distance:
				saw_gesture_direction = gesture_vec.normalized()
				var progress = min(dist / 150.0, 1.0)
				emit_signal("saw_gesture_updated", progress)

		_:
			pass

func _end_touch(idx: int) -> void:
	if idx not in touches:
		return

	var touch = touches[idx]
	var ttype = touch.get("type", "")

	match ttype:
		"left_stick":
			left_stick_active = false
			left_stick = Vector2.ZERO
		"line_slider":
			line_out_pressed = false
			line_in_pressed = false
			emit_signal("line_out_changed", 0)
			emit_signal("line_in_changed", 0)
		"brake":
			brake_pressed = false
			emit_signal("brake_changed", false)
		"saw":
			saw_gesture_active = false
			var success = false
			var dir = Vector2.ZERO
			if saw_gesture_direction.length() > 0:
				var dist = (saw_gesture_current - saw_gesture_start).length()
				if dist > saw_min_distance:
					success = true
					dir = saw_gesture_direction
			emit_signal("saw_gesture_ended", success, dir)
			saw_gesture_direction = Vector2.ZERO

	touches.erase(idx)

func _handle_key(event: InputEventKey) -> void:
	if event.pressed:
		match event.keycode:
			KEY_W: line_out_pressed = true; emit_signal("line_out_changed", 1.0)
			KEY_S: line_in_pressed = true; emit_signal("line_in_changed", 1.0)
			KEY_SHIFT: brake_pressed = true; emit_signal("brake_changed", true)
			KEY_SPACE:
				saw_gesture_active = true
				saw_gesture_start = Vector2(0, 0)
				saw_gesture_current = Vector2(1, 0)  # Mock rightward swipe
				saw_gesture_direction = Vector2(1, 0)
				emit_signal("saw_gesture_started", Vector2(1, 0))
				emit_signal("saw_gesture_updated", 1.0)
				emit_signal("saw_gesture_ended", true, Vector2(1, 0))
			KEY_P: emit_signal("photo_mode_toggled")
	else:
		match event.keycode:
			KEY_W: line_out_pressed = false; emit_signal("line_out_changed", 0)
			KEY_S: line_in_pressed = false; emit_signal("line_in_changed", 0)
			KEY_SHIFT: brake_pressed = false; emit_signal("brake_changed", false)

func _handle_joypad_motion(event: InputEventJoypadMotion) -> void:
	match event.axis:
		0: left_stick.x = event.axis_value
		1: left_stick.y = event.axis_value
		2: right_stick.x = event.axis_value
		3: right_stick.y = event.axis_value

	if left_stick.length() < stick_deadzone:
		left_stick = Vector2.ZERO
	if right_stick.length() < stick_deadzone:
		right_stick = Vector2.ZERO

func _handle_joypad_button(event: InputEventJoypadButton) -> void:
	if event.pressed:
		match event.button_index:
			11:  # DPad Up / Right shoulder
				line_out_pressed = true; emit_signal("line_out_changed", 1.0)
			12:  # DPad Down
				line_in_pressed = true; emit_signal("line_in_changed", 1.0)
			13:  # Left shoulder = brake
				brake_pressed = true; emit_signal("brake_changed", true)
			1:  # B / Circle = saw
				saw_gesture_active = true
				saw_gesture_start = Vector2(0, 0)
				saw_gesture_current = Vector2(1, 0)
				saw_gesture_direction = Vector2(1, 0)
				emit_signal("saw_gesture_started", Vector2(1, 0))
				emit_signal("saw_gesture_updated", 1.0)
				emit_signal("saw_gesture_ended", true, Vector2(1, 0))
	else:
		match event.button_index:
			11: line_out_pressed = false; emit_signal("line_out_changed", 0)
			12: line_in_pressed = false; emit_signal("line_in_changed", 0)
			13: brake_pressed = false; emit_signal("brake_changed", false)

func get_fly_input() -> Vector3:
	"""Convert left stick to 3D flight input (forward/right/up)"""
	return Vector3(left_stick.x, 0, -left_stick.y).normalized() * left_stick.length()

func get_tension_input() -> float:
	"""Return -1 to 1 for line in/out"""
	var val = 0.0
	if line_out_pressed:
		val += 1.0
	if line_in_pressed:
		val -= 1.0
	return val

func get_brake_input() -> bool:
	return brake_pressed

func get_saw_direction() -> Vector2:
	return saw_gesture_direction