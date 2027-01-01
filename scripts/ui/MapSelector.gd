extends CanvasLayer

class_name MapSelector

@onready var map_grid: GridContainer = %MapGrid
@onready var btn_back: Button = %BtnBack

var current_mode: String = "solo"
var map_buttons: Array[Button] = []

func _ready() -> void:
	btn_back.pressed.connect(_on_back)

func show_for_mode(mode: String) -> void:
	current_mode = mode
	visible = true
	_populate_maps()

func _populate_maps() -> void:
	for child in map_grid.get_children():
		child.queue_free()
	map_buttons.clear()

	var maps_data = ResourceLoader.load("res://data/maps.tres")
	if not maps_data:
		return

	for m in maps_data.maps:
		var unlocked = m.unlock == "default" or m.unlock in Skyward.unlocked_maps
		var locked = not unlocked

		var btn = _create_map_button(m, locked)
		map_grid.add_child(btn)
		map_buttons.append(btn)

func _create_map_button(data: Dictionary, locked: bool) -> Button:
	var btn = Button.new()
	btn.custom_minimum_size = Vector2(300, 180)
	btn.set_meta("map_id", data.id)
	btn.disabled = locked

	var vbox = VBoxContainer.new()
	vbox.theme_override_constants["separation"] = 8

	# Preview image (placeholder - would be actual screenshot)
	var preview = TextureRect.new()
	preview.custom_minimum_size = Vector2(280, 100)
	preview.expand_mode = 2
	# preview.texture = load(data.preview_image)
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.15, 0.1, 0.15, 1)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	preview.add_theme_stylebox_override("normal", style)
	vbox.add_child(preview)

	# Name and region
	var name_box = HBoxContainer.new()
	name_box.theme_override_constants["separation"] = 10

	var name_label = Label.new()
	name_label.text = "%s (%s)" % [data.name, data.name_en]
	name_label.font_size = 18
	name_label.horizontal_alignment = 1
	name_label.v_size_flags = 2
	name_label.theme_override_colors["font_color"] = Color(1, 1, 1, locked ? 0.5 : 1)
	name_box.add_child(name_label)

	var region_label = Label.new()
	region_label.text = data.region
	region_label.font_size = 12
	region_label.horizontal_alignment = 2
	region_label.theme_override_colors["font_color"] = Color(1, 0.84, 0.0, locked ? 0.5 : 1)
	name_box.add_child(region_label)

	vbox.add_child(name_box)

	# Festival and time
	var info_label = Label.new()
	info_label.text = "त्योहार: %s  |  समय: %.1f:00" % [data.festival, data.time_of_day]
	info_label.font_size = 12
	info_label.horizontal_alignment = 1
	info_label.theme_override_colors["font_color"] = Color(1, 1, 1, 0.7)
	vbox.add_child(info_label)

	# Wind info
	var wind_label = Label.new()
	wind_label.text = "हवा: %.0f m/s  |  अशांति: %.0f%%  |  थर्मल: %.0f m/s" % [data.wind.base_speed, data.wind.turbulence * 100, data.wind.thermal_strength]
	wind_label.font_size = 11
	wind_label.horizontal_alignment = 1
	wind_label.theme_override_colors["font_color"] = Color(0.5, 0.8, 1, 0.8)
	vbox.add_child(wind_label)

	# Difficulty stars
	var diff_box = HBoxContainer.new()
	diff_box.theme_override_constants["separation"] = 2
	for i in range(5):
		var star = Label.new()
		star.text = i < data.difficulty ? "★" : "☆"
		star.font_size = 14
		star.theme_override_colors["font_color"] = Color(1, 0.84, 0.0, i < data.difficulty ? 1 : 0.3)
		diff_box.add_child(star)
	diff_box.horizontal_alignment = 1
	vbox.add_child(diff_box)

	# Lock overlay
	if locked:
		var lock_label = Label.new()
		lock_label.text = "🔒 %s" % _get_unlock_text(data.unlock)
		lock_label.font_size = 12
		lock_label.horizontal_alignment = 1
		lock_label.theme_override_colors["font_color"] = Color(1, 0.5, 0.3, 1)
		vbox.add_child(lock_label)

	btn.add_child(vbox)
	btn.pressed.connect(_on_map_selected.bind(data.id))

	return btn

func _get_unlock_text(condition: String) -> String:
	match condition:
		"default": return "उपलब्ध"
		"win_3_duels": return "3 द्वंद्व जीतें"
		"win_5_duels": return "5 द्वंद्व जीतें"
		"reach_silver": return "रजत रैंक"
		"reach_gold": return "स्वर्ण रैंक"
		"reach_platinum": return "प्लेटिनम रैंक"
		"reach_diamond": return "हीरा रैंक"
		"complete_tutorial": return "ट्यूटोरियल पूरा करें"
		_: return condition

func _on_map_selected(map_id: String) -> void:
	AudioManager.play_ui("click")
	emit_signal("map_selected", map_id)
	visible = false

func _on_back() -> void:
	AudioManager.play_ui("click")
	visible = false
	emit_signal("back_requested")

signal map_selected(map_id: String)
signal back_requested