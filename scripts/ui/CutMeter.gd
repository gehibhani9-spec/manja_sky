extends CanvasLayer

class_name CutMeter

@onready var meter_container: Control = %MeterContainer
@onready var meter_ring: ShaderMaterial = %MeterContainer/MeterRing
@onready var swipe_count_label: Label = %MeterContainer/SwipeCount
@onready var perfect_flash: ColorRect = %MeterContainer/PerfectFlash

var max_swipes: int = 5

func _ready() -> void:
	visible = false
	meter_ring.set_shader_parameter("max_swipes", max_swipes)

func set_progress(progress: float) -> void:
	if progress <= 0:
		visible = false
		return

	visible = true
	meter_ring.set_shader_parameter("progress", progress)
	meter_ring.set_shader_parameter("time", Time.get_ticks_msec() / 1000.0)

def set_swipes(current: int, max_s: int) -> void:
	max_swipes = max_s
	meter_ring.set_shader_parameter("max_swipes", max_s)
	meter_ring.set_shader_parameter("swipes", current)
	swipe_count_label.text = "काटें: %d / %d" % [current, max_s]

func flash_perfect() -> void:
	var tween = create_tween()
	perfect_flash.color = Color(1, 1, 1, 0.5)
	tween.tween_property(perfect_flash, "color:a", 0.0, 0.2)

func show() -> void:
	visible = true

func hide() -> void:
	visible = false