extends CanvasLayer

class_name BattleHUD

@onready var map_name: Label = %MapName
@onready var manja_name: Label = %ManjaName
@onready var timer_label: Label = %Timer
@onready var rank_icon: TextureRect = %RankIcon
@onready var tension_indicator: Node = %BottomLeft/TensionIndicator
@onready var cut_meter: Node = %BottomLeft/CutMeter
@onready var cut_count: Label = %BottomRight/CutCounter/CutCount
@onready var line_health_bar: ProgressBar = %BottomRight/LineHealth
@onready var altitude_label: Label = %BottomRight/Altitude
@onready var wind_arrow: TextureRect = %WindIndicator/WindArrow
@onready var wind_speed_label: Label = %WindIndicator/WindSpeed
@onready var xp_gain_label: Label = %XPGain
@onready var match_result: Panel = %MatchResult
@onready var btn_rematch: Button = %MatchResult/ResultContent/BtnRematch
@onready var btn_menu: Button = %MatchResult/ResultContent/BtnMenu
@onready var result_stats: GridContainer = %MatchResult/ResultContent/ResultStats

var cuts_made: int = 0
var player_kite: Node = null
var wind_field: WindField = null

func _ready() -> void:
	btn_rematch.pressed.connect(_on_rematch)
	btn_menu.pressed.connect(_on_menu)

func set_match_mode(mode: String) -> void:
	# Adjust HUD for mode
	pass

func set_map_name(name: String) -> void:
	map_name.text = name

func set_manja_name(name: String) -> void:
	manja_name.text = name

func update_timer(seconds: float) -> void:
	var mins = int(seconds / 60)
	var secs = int(seconds) % 60
	timer_label.text = "%02d:%02d" % [mins, secs]

	if seconds < 60:
		timer_label.theme_override_colors["font_color"] = Color(1, 0.3, 0.2, 1)
		# Pulse animation
		var tween = create_tween()
		tween.set_loops()
		tween.tween_property(timer_label, "theme_override_colors/font_color:a", 0.5, 0.5)
		tween.tween_property(timer_label, "theme_override_colors/font_color:a", 1.0, 0.5)

func add_cut_event(cutter_id: int, victim_id: int) -> void:
	if cutter_id == player_kite.get_instance_id():
		cuts_made += 1
		cut_count.text = "काट: %d" % cuts_made

		# Animate
		var tween = create_tween()
		tween.tween_property(cut_count, "scale:x", 1.5, 0.1)
		tween.tween_property(cut_count, "scale:y", 1.5, 0.1)
		tween.tween_property(cut_count, "scale:x", 1.0, 0.1)
		tween.tween_property(cut_count, "scale:y", 1.0, 0.1)

func show_xp_gain(amount: int) -> void:
	xp_gain_label.text = "+%d XP" % amount
	xp_gain_label.visible = true
	xp_gain_label.scale = Vector2(0.5, 0.5)

	var tween = create_tween()
	tween.tween_property(xp_gain_label, "scale:x", 1.2, 0.2).set_trans(Tween.TRANS_BACK)
	tween.tween_property(xp_gain_label, "scale:y", 1.2, 0.2).set_trans(Tween.TRANS_BACK)
	tween.tween_property(xp_gain_label, "position:y", xp_gain_label.position.y - 50, 1.0)
	tween.tween_property(xp_gain_label, "modulate:a", 0.0, 0.5).set_delay(0.5)
	tween.tween_callback(xp_gain_label.hide.bind())

func update_line_health(health: float) -> void:
	line_health_bar.value = health

	if health > 0.6:
		line_health_bar.theme_override_styles["fill"].bg_color = Color(0.2, 1, 0.3, 1)
	elif health > 0.3:
		line_health_bar.theme_override_styles["fill"].bg_color = Color(1, 0.8, 0.1, 1)
	else:
		line_health_bar.theme_override_styles["fill"].bg_color = Color(1, 0.2, 0.1, 1)

func update_altitude(meters: float) -> void:
	altitude_label.text = "ऊंचाई: %dm" % int(meters)

func update_wind_indicator(wind: Vector3) -> void:
	var speed = wind.length()
	wind_speed_label.text = "%.1f m/s" % speed

	# Rotate arrow to wind direction (horizontal)
	if speed > 0.1:
		var dir = Vector2(wind.x, wind.z).normalized()
		var angle = atan2(dir.x, -dir.y)  # North = 0
		wind_arrow.rotation = angle

func show_match_result(result: Dictionary) -> void:
	match_result.visible = true

	# Clear existing stats
	for child in result_stats.get_children():
		child.queue_free()

	# Add stats
	_add_stat_row("काट किए", str(result.cuts_made))
	_add_stat_row("जीवन समय", "%dm %ds" % [int(result.survival_time / 60), int(result.survival_time) % 60])
	_add_stat_row("XP प्राप्त", str(result.xp_gained))

	if result.won:
		result_stats.add_child(_create_stat_label("जीत!", Color(0.2, 1, 0.3)))
	else:
		result_stats.add_child(_create_stat_label("हार", Color(1, 0.3, 0.2)))

	# Animate entrance
	match_result.scale = Vector2(0.8, 0.8)
	match_result.modulate = Color(1, 1, 1, 0)
	var tween = create_tween()
	tween.tween_property(match_result, "scale:x", 1.0, 0.3).set_trans(Tween.TRANS_BACK)
	tween.tween_property(match_result, "scale:y", 1.0, 0.3).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(match_result, "modulate:a", 1.0, 0.3)

func _add_stat_row(label: String, value: String) -> void:
	var l = Label.new()
	l.text = label
	l.font_size = 16
	l.horizontal_alignment = 1
	l.theme_override_colors["font_color"] = Color(1, 1, 1, 0.7)
	result_stats.add_child(l)

	var v = Label.new()
	v.text = value
	v.font_size = 18
	v.horizontal_alignment = 2
	v.theme_override_colors["font_color"] = Color(1, 0.84, 0.0, 1)
	result_stats.add_child(v)

func _create_stat_label(text: String, color: Color) -> Label:
	var l = Label.new()
	l.text = text
	l.font_size = 24
	l.horizontal_alignment = 1
	l.theme_override_colors["font_color"] = color
	return l

func _on_rematch() -> void:
	AudioManager.play_ui("click")
	get_tree().reload_current_scene()

func _on_menu() -> void:
	AudioManager.play_ui("click")
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")