extends CanvasLayer

class_name TensionIndicator

@onready var fill: ProgressBar = %TensionBar/Fill
@onready var label: Label = %TensionBar/Label

func _ready() -> void:
	fill.value = 0.0

func set_tension(value: float) -> void:
	fill.value = clamp(value, 0.0, 1.0)

	# Color based on tension
	if value < 0.2:
		fill.theme_override_styles["fill"].bg_color = Color(0.3, 0.6, 1, 1)  # Blue - slack
	elif value < 0.5:
		fill.theme_override_styles["fill"].bg_color = Color(0.2, 0.9, 0.3, 1)  # Green - good
	elif value < 0.8:
		fill.theme_override_styles["fill"].bg_color = Color(1, 0.8, 0.1, 1)  # Yellow - high
	else:
		fill.theme_override_styles["fill"].bg_color = Color(1, 0.2, 0.1, 1)  # Red - critical

	# Pulse animation at high tension
	if value > 0.8:
		var tween = create_tween()
		tween.set_loops()
		tween.tween_property(fill.theme_override_styles["fill"], "bg_color:a", 0.5, 0.3)
		tween.tween_property(fill.theme_override_styles["fill"], "bg_color:a", 1.0, 0.3)