extends Node3D

## Main battle scene controller - manages match, spawns, map, wind, network

class_name Battle

@onready var world_env: Node = %WorldEnvironment
@onready var wind_field_node: Node = %WindField
@onready var cutting_logic: CuttingLogic = %CuttingLogic
@onready var player_kite: Node = %PlayerKite
@onready var opponents_node: Node3D = %Opponents
@onready var effects_node: Node3D = %Effects
@onready var hud: Node = %HUD
@onready var photo_mode: Node = %PhotoMode
@onready var pause_menu: Node = %PauseMenu

# Match state
var map_data: Dictionary = {}
var match_mode: String = "solo"
var is_multiplayer: bool = false
var match_timer: float = 0.0
var match_duration: float = 300.0  # 5 minutes

# AI opponents
var ai_opponents: Array[Node] = []
var ai_spawn_timer: float = 0.0
var max_ai: int = 3

# Network
var network_match_id: String = ""
var remote_players: Dictionary = {}

func _ready() -> void:
	_load_map()
	_init_wind_field()
	_init_player()
	_init_opponents()
	_init_cutting_logic()
	_init_hud()
	_init_network()

	AudioManager.play_music(map_data.music)
	AudioManager.play_ambience(Skyward.current_map_id)

	# Start match
	match_timer = match_duration
	hud.call_deferred("set_match_mode", match_mode)

func _load_map() -> void:
	var maps = ResourceLoader.load("res://data/maps.tres")
	if maps:
		for m in maps.maps:
			if m.id == Skyward.current_map_id:
				map_data = m
				break

	# Apply map to world environment
	world_env.call_deferred("apply_map", map_data)

	# Load map geometry
	_load_map_geometry()

func _load_map_geometry() -> void:
	# Load GLTF map scene
	var map_path = "res://assets/maps/%s/map.glb" % Skyward.current_map_id
	var scene = ResourceLoader.load(map_path)
	if scene:
		var instance = scene.instantiate()
		add_child(instance)
		instance.name = "MapGeometry"

func _init_wind_field() -> void:
	var wind_field = WindField.new()
	wind_field.init(map_data, Skyward.wind_seed)
	wind_field_node.add_child(wind_field)

	# Make globally accessible
	get_tree().root.set("WindField", wind_field)

func _init_player() -> void:
	player_kite.call_deferred("set_wind_field", wind_field_node.get_child(0))
	player_kite.call_deferred("set_manja", Skyward.selected_manja_id)

	# Register with cutting logic
	var line_sim = player_kite.get("line_sim")
	if line_sim:
		cutting_logic.register_line(line_sim, player_kite, player_kite.get_instance_id())

func _init_opponents() -> void:
	if match_mode == "practice":
		# Spawn dummy kites for practice
		_spawn_practice_dummies()
	elif match_mode == "solo":
		# Spawn AI opponents based on rank
		_spawn_ai_opponents()
	elif is_multiplayer:
		# Remote players handled via network
		pass

func _spawn_ai_opponents() -> void:
	var archetypes = AIArchetype.archetypes
	var available = AIArchetype.get_for_rank(Skyward.player_rank)
	var boss = AIArchetype.get_boss_for_rank(Skyward.player_rank)

	for i in range(min(max_ai, available.size())):
		var arch_id = available[i]
		if i == max_ai - 1 and boss in available:
			arch_id = boss

		var arch = archetypes[arch_id]
		_spawn_ai(arch, i)

func _spawn_ai(arch: Dictionary, index: int) -> void:
	var ai_scene = ResourceLoader.load("res://scenes/kites/AIOpponent.tscn")
	if not ai_scene:
		return

	var ai = ai_scene.instantiate()
	ai.name = "AI_%s_%d" % [arch.id, index]
	opponents_node.add_child(ai)

	# Position around player
	var angle = (index / max_ai) * TAU
	var radius = 50.0 + randf_range(-10, 10)
	var pos = player_kite.global_position + Vector3(cos(angle), 0, sin(angle)) * radius
	pos.y = arch.preferred_altitude + randf_range(-20, 20)
	ai.global_position = pos

	# Initialize AI
	ai.call_deferred("init", arch, wind_field_node.get_child(0), player_kite)
	ai_opponents.append(ai)

	# Register line
	var line_sim = ai.get("line_sim")
	if line_sim:
		cutting_logic.register_line(line_sim, ai, ai.get_instance_id())

func _spawn_practice_dummies() -> void:
	# Static kites for cutting practice
	for i in range(5):
		var dummy_scene = ResourceLoader.load("res://scenes/kites/PracticeDummy.tscn")
		if dummy_scene:
			var dummy = dummy_scene.instantiate()
			dummy.name = "Dummy_%d" % i
			opponents_node.add_child(dummy)

			var angle = (i / 5.0) * TAU
			var radius = 30.0
			var pos = player_kite.global_position + Vector3(cos(angle), 0, sin(angle)) * radius
			pos.y = 100.0
			dummy.global_position = pos

			var line_sim = dummy.get("line_sim")
			if line_sim:
				cutting_logic.register_line(line_sim, dummy, dummy.get_instance_id())

func _init_cutting_logic() -> void:
	cutting_logic.cut_occurred.connect(_on_cut_occurred)
	cutting_logic.kite_falling.connect(_on_kite_falling)
	cutting_logic.line_snapped.connect(_on_line_snapped)

func _init_hud() -> void:
	hud.call_deferred("set_map_name", map_data.name)
	hud.call_deferred("set_manja_name", Skyward.get_manja(Skyward.selected_manja_id).name)

func _init_network() -> void:
	if is_multiplayer:
		NetworkManager.match_joined.connect(_on_match_joined)
		NetworkManager.player_joined.connect(_on_player_joined)
		NetworkManager.player_left.connect(_on_player_left)
		NetworkManager.match_state_received.connect(_on_match_state)

		# Join or create match
		NetworkManager.find_match(match_mode)

func _physics_process(delta: float) -> void:
	match_timer -= delta
	hud.call_deferred("update_timer", match_timer)

	if match_timer <= 0:
		_end_match()

	# AI spawn management for solo
	if match_mode == "solo" and ai_opponents.size() < max_ai:
		ai_spawn_timer += delta
		if ai_spawn_timer > 10.0:
			_spawn_ai_opponents()
			ai_spawn_timer = 0.0

	# Update wind field
	var wind_field = wind_field_node.get_child(0)
	if wind_field:
		wind_field.update(delta)

	# Network input send
	if is_multiplayer:
		_send_network_input()

func _send_network_input() -> void:
	var input_data = {
		"position": player_kite.global_position,
		"rotation": player_kite.global_transform.basis.get_rotation_quaternion(),
		"velocity": player_kite.get("velocity", Vector3.ZERO),
		"angular_velocity": player_kite.get("angular_velocity", Vector3.ZERO),
		"line_positions": player_kite.get("line_sim").positions,
		"line_tensions": player_kite.get("line_sim").tensions,
		"line_health": player_kite.get("line_sim").line_health,
		"manja_id": Skyward.selected_manja_id,
		"frame": Engine.get_physics_frames()
	}
	NetworkManager.send_input(input_data)

# --- Network Callbacks ---

func _on_match_joined(match_data: Dictionary) -> void:
	network_match_id = match_data.match_id
	# Spawn remote players
	for presence in match_data.presences:
		if presence.user_id != NetworkManager.session.user_id:
			_spawn_remote_player(presence)

func _on_player_joined(presence: Dictionary) -> void:
	_spawn_remote_player(presence)

func _on_player_left(presence: Dictionary) -> void:
	var id = presence.user_id
	if id in remote_players:
		remote_players[id].queue_free()
		remote_players.erase(id)

func _on_match_state(state: Dictionary) -> void:
	# Update remote players
	for id, player_state in state.players:
		if id in remote_players:
			remote_players[id].call_deferred("update_state", player_state)

func _spawn_remote_player(presence: Dictionary) -> void:
	var remote_scene = ResourceLoader.load("res://scenes/kites/RemoteKite.tscn")
	if not remote_scene:
		return

	var remote = remote_scene.instantiate()
	remote.name = "Remote_%s" % presence.user_id
	add_child(remote)
	remote.call_deferred("set_owner", presence.user_id, presence.username)
	remote_players[presence.user_id] = remote

	# Register line
	var line_sim = remote.get("line_sim")
	if line_sim:
		cutting_logic.register_line(line_sim, remote, presence.user_id)

# --- Combat Callbacks ---

func _on_cut_occurred(cutter_id: int, victim_id: int, position: Vector3, cutter_manja: String, victim_manja: String) -> void:
	# Visual effect
	_spawn_cut_effect(position, cutter_manja, victim_manja)

	# HUD update
	hud.call_deferred("add_cut_event", cutter_id, victim_id)

	# XP award
	if cutter_id == player_kite.get_instance_id():
		Skyward.add_xp(200)
		hud.call_deferred("show_xp_gain", 200)

func _on_kite_falling(kite_id: int, position: Vector3) -> void:
	# Spawn falling kite effect
	var fall_scene = ResourceLoader.load("res://scenes/effects/KiteFall.tscn")
	if fall_scene:
		var fall = fall_scene.instantiate()
		fall.global_position = position
		effects_node.add_child(fall)

	# Check if player's kite fell
	if kite_id == player_kite.get_instance_id():
		_on_player_defeated()

func _on_line_snapped(line_id: int, position: Vector3) -> void:
	# Line snap effect
	var snap_scene = ResourceLoader.load("res://scenes/effects/LineSnap.tscn")
	if snap_scene:
		var snap = snap_scene.instantiate()
		snap.global_position = position
		effects_node.add_child(snap)

func _on_player_defeated() -> void:
	# Respawn after delay
	get_tree().create_timer(3.0).timeout.connect(_respawn_player)

func _respawn_player() -> void:
	# Reset player kite
	player_kite.global_position = Vector3(0, 100, 0)
	player_kite.set_physics_process(true)
	player_kite.set_process(true)

	# Re-init line
	var line_sim = player_kite.get("line_sim")
	if line_sim:
		line_sim.init(Skyward.get_manja(Skyward.selected_manja_id), 50.0)
		cutting_logic.register_line(line_sim, player_kite, player_kite.get_instance_id())

	hud.call_deferred("show_respawn")

func _spawn_cut_effect(position: Vector3, cutter_manja: String, victim_manja: String) -> void:
	var effect_scene = ResourceLoader.load("res://scenes/effects/CutEffect.tscn")
	if effect_scene:
		var effect = effect_scene.instantiate()
		effect.global_position = position
		effect.call_deferred("setup", cutter_manja, victim_manja)
		effects_node.add_child(effect)

# --- Match End ---

func _end_match() -> void:
	# Calculate results
	var result = _calculate_result()
	hud.call_deferred("show_match_result", result)

	# Save progression
	Skyward.save_progression()

	# Return to menu after delay
	get_tree().create_timer(5.0).timeout.connect(_return_to_menu)

func _calculate_result() -> Dictionary:
	# Simplified - would count cuts, survival time, etc.
	return {
		"won": true,
		"cuts_made": 0,
		"survival_time": match_duration - match_timer,
		"xp_gained": 500
	}

func _return_to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

# --- Pause/Photo Mode ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_toggle_pause()
		elif event.keycode == KEY_P:
			_toggle_photo_mode()

func _toggle_pause() -> void:
	pause_menu.visible = not pause_menu.visible
	get_tree().paused = pause_menu.visible

func _toggle_photo_mode() -> void:
	photo_mode.call_deferred("toggle")