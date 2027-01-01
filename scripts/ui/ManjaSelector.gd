extends CanvasLayer

class_name ManjaSelector

@onready var manja_container: VBoxContainer = %ManjaList/ManjaContainer
@onready var btn_pure: Button = %BtnPureFlight
@onready var btn_manja: Button = %BtnManjaMode
@onready var btn_confirm: Button = %BtnConfirm
@onready var btn_back: Button = %BtnBack

var selected_manja: String = ""
var selected_mode: String = "manja"  # pure, manja
var current_map: String = ""
var manja_buttons: Array[Button] = []

func _ready() -> void:
	btn_pure.toggled.connect(_on_mode_toggled.bind("pure"))
	btn_manja.toggled.connect(_on_mode_toggled.bind("manja"))
	btn_confirm.pressed.connect(_on_confirm)
	btn_back.pressed.connect(_on_back)

	# Ensure one mode is selected
	btn_manja.button_group = ButtonGroup.new()
	btn_pure.button_group = btn_manja.button_group

func show_for_map(map_id: String) -> void:
	current_map = map_id
	visible = true
	_populate_manja_list()
	_update_confirm_button()

func _populate_manja_list() -> void:
	# Clear existing
	for child in manja_container.get_children():
		child.queue_free()
	manja_buttons.clear()

	var manja_data = ResourceLoader.load("res://data/manja_presets.tres")
	if not manja_data:
		return

	for m in manja_data.manja_types:
		if m.id not in Skyward.unlocked_manja:
			continue

		# Check map recommendation
		var map_data = _get_map_data(current_map)
		var recommended = map_data and m.id in map_data.recommended_manja

		var btn = _create_manja_button(m, recommended)
		manja_container.add_child(btn)
		manja_buttons.append(btn)

	# Select first by default
	if manja_buttons.size() > 0 and selected_manja == "":
		_select_manja(manja_buttons[0].get_meta("manja_id"))

func _create_manja_button(data: Dictionary, recommended: bool) -> Button:
	var btn = Button.new()
	btn.custom_minimum_size = Vector2(0, 80)
	btn.set_meta("manja_id", data.id)

	var hbox = HBoxContainer.new()
	hbox.theme_override_constants["separation"] = 15

	# Color indicator
	var color_rect = ColorRect.new()
	color_rect.custom_minimum_size = Vector2(60, 60)
	var color = Color(data.color[0], data.color[1], data.color[2], data.color[3])
	color_rect.color = color
	# Add border
	var style = StyleBoxFlat.new()
	style.border_width = 2
	style.border_color = Color(1, 1, 1, 0.5)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	color_rect.add_theme_stylebox_override("normal", style)
	hbox.add_child(color_rect)

	# Info
	var vbox = VBoxContainer.new()
	vbox.theme_override_constants["separation"] = 4

	var name_label = Label.new()
	name_label.text = "%s (%s)" % [data.name, data.name_en]
	name_label.font_size = 18
	name_label.theme_override_colors["font_color"] = Color(1, 1, 1, 1)
	vbox.add_child(name_label)

	var desc_label = Label.new()
	desc_label.text = data.description
	desc_label.font_size = 12
	desc_label.theme_override_colors["font_color"] = Color(1, 1, 1, 0.7)
	desc_label.autowrap_mode = 1
	vbox.add_child(desc_label)

	# Stats bar
	var stats = HBoxContainer.new()
	stats.theme_override_constants["separation"] = 10

	stats.add_child(_create_stat("काट", data.cut_power, Color(1, 0.3, 0.2)))
	stats.add_child(_create_stat("टिकाऊ", data.durability, Color(0.2, 1, 0.3)))
	stats.add_child(_create_stat("कठोर", data.stiffness, Color(1, 0.7, 0.2)))
	stats.add_child(_create_stat("वज़न", 1.0 - min(data.weight_per_meter / 3.0, 1.0), Color(0.5, 0.8, 1)))

	vbox.add_child(stats)
	hbox.add_child(vbox)

	# Recommended badge
	if recommended:
		var badge = Label.new()
		bade.text = "अनुशंसित"
		badge.font_size = 12
		badge.theme_override_colors["font_color"] = Color(1, 0.84, 0.0, 1)
		badge.add_theme_constant_override("outline_size", 2)
		hbox.add_child(badge)

	btn.add_child(hbox)
	btn.pressed.connect(_on_manja_selected.bind(data.id))

	return btn

func _create_stat(label: String, value: float, color: Color) -> Control:
	var container = VBoxContainer.new()
	var l = Label.new()
	l.text = label
	l.font_size = 10
	l.horizontal_alignment = 1
	l.theme_override_colors["font_color"] = color
	container.add_child(l)

	var bar = ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 1
	bar.value = value
	bar.custom_minimum_size = Vector2(60, 8)
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.5)
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	bar.add_theme_stylebox_override("background", style)
	var fill_style = StyleBoxFlat.new()
	fill_style.bg_color = color
	fill_style.corner_radius_top_left = 4
	fill_style.corner_radius_top_right = 4
	fill_style.corner_radius_bottom_left = 4
	fill_style.corner_radius_bottom_right = 4
	bar.add_theme_stylebox_override("fill", fill_style)
	container.add_child(bar)

	return container

func _on_manja_selected(manja_id: String) -> void:
	_select_manja(manja_id)

func _select_manja(manja_id: String) -> void:
	selected_manja = manja_id
	for btn in manja_buttons:
		var is_selected = btn.get_meta("manja_id") == manja_id
		var style = StyleBoxFlat.new()
		if is_selected:
			style.border_width = 3
			style.border_color = Color(1, 0.84, 0.0, 1)
		else:
			style.border_width = 1
			style.border_color = Color(0.3, 0.3, 0.3, 1)
		style.corner_radius_top_left = 8
		style.corner_radius_top_right = 8
		style.corner_radius_bottom_left = 8
		style.corner_radius_bottom_right = 8
		btn.add_theme_stylebox_override("normal", style)
	_audio_click()

	_update_confirm_button()

func _on_mode_toggled(mode: String, pressed: bool) -> void:
	if pressed:
		selected_mode = mode
		_audio_click()

func _on_confirm() -> void:
	if selected_manja == "":
		return
	_audio_click()
	emit_signal("manja_selected", selected_manja)
	visible = false

func _on_back() -> void:
	_audio_click()
	visible = false
	emit_signal("back_requested")

func _update_confirm_button() -> void:
	btn_confirm.disabled = selected_manja == ""

func _get_map_data(map_id: String) -> Dictionary:
	var maps = ResourceLoader.load("res://data/maps.tres")
	if maps:
		for m in maps.maps:
			if m.id == map_id:
				return m
	return null

func _audio_click() -> void:
	AudioManager.play_ui("click")

signal manja_selected(manja_id: String)
signal back_requested