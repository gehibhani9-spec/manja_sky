extends Control

class_name MainMenu

@onready var btn_solo: Button = %BtnSolo
@onready var btn_multiplayer: Button = %BtnMultiplayer
@onready var btn_practice: Button = %BtnPractice
@onready var btn_customize: Button = %BtnCustomize
@onready var btn_settings: Button = %BtnSettings
@onready var rank_label: Label = %RankLabel
@onready var manja_selector: Node = %ManjaSelector
@onready var map_selector: Node = %MapSelector
@onready var kite_customizer: Node = %KiteCustomizer
@onready var settings_menu: Node = %SettingsMenu
@onready var sky_preview: Node = %SkyPreview

func _ready() -> void:
	btn_solo.pressed.connect(_on_solo_pressed)
	btn_multiplayer.pressed.connect(_on_multiplayer_pressed)
	btn_practice.pressed.connect(_on_practice_pressed)
	btn_customize.pressed.connect(_on_customize_pressed)
	btn_settings.pressed.connect(_on_settings_pressed)

	_update_rank_display()
	AudioManager.play_music("res://assets/audio/bgm_menu.ogg")

	# Start sky preview with default map
	sky_preview.call_deferred("set_map", "chandni_chowk")

func _update_rank_display() -> void:
	var rank_names = ["कांस्य", "रजत", "स्वर्ण", "प्लेटिनम", "हीरा", "मास्टर"]
	var rank_colors = [
		Color(0.8, 0.5, 0.2),   # Bronze
		Color(0.75, 0.75, 0.75), # Silver
		Color(1.0, 0.84, 0.0),   # Gold
		Color(0.0, 0.8, 1.0),    # Platinum
		Color(0.0, 1.0, 0.8),    # Diamond
		Color(1.0, 0.5, 1.0)     # Master
	]
	var rank = Skyward.player_rank
	rank_label.text = "रैंक: %s" % rank_names[clamp(rank, 0, 5)]
	rank_label.theme_override_colors["font_color"] = rank_colors[clamp(rank, 0, 5)]

func _on_solo_pressed() -> void:
	AudioManager.play_ui("click")
	map_selector.call_deferred("show_for_mode", "solo")

func _on_multiplayer_pressed() -> void:
	AudioManager.play_ui("click")
	map_selector.call_deferred("show_for_mode", "multiplayer")

func _on_practice_pressed() -> void:
	AudioManager.play_ui("click")
	map_selector.call_deferred("show_for_mode", "practice")

func _on_customize_pressed() -> void:
	AudioManager.play_ui("click")
	kite_customizer.call_deferred("show")

func _on_settings_pressed() -> void:
	AudioManager.play_ui("click")
	settings_menu.call_deferred("show")

func _on_map_selected(map_id: String) -> void:
	manja_selector.call_deferred("show_for_map", map_id)

func _on_manja_selected(manja_id: String) -> void:
	_start_game(Skyward.current_map_id, manja_id)

func _start_game(map_id: String, manja_id: String) -> void:
	Skyward.current_map_id = map_id
	Skyward.selected_manja_id = manja_id
	Skyward.match_mode = "solo"
	Skyward.is_multiplayer = false

	# Load battle scene
	get_tree().change_scene_to_file("res://scenes/Battle.tscn")

func _on_multiplayer_match_ready(map_id: String, manja_id: String, mode: String) -> void:
	Skyward.current_map_id = map_id
	Skyward.selected_manja_id = manja_id
	Skyward.match_mode = mode
	Skyward.is_multiplayer = true
	get_tree().change_scene_to_file("res://scenes/Battle.tscn")