extends Node

## Singleton: Global game state, wind seed, manja registry, match management

class_name Skyward

## Wind
@export var wind_seed: int = 0
@export var current_map_id: String = "chandni_chowk"

## Manja Registry
var manja_registry: Dictionary = {}
var selected_manja_id: String = "manja_70"

## Match State
enum MatchState { MENU, LOBBY, LOADING, PLAYING, PAUSED, RESULT }
var match_state: MatchState = MatchState.MENU
var match_mode: String = "duel"  # duel, free_sky, team_cut, wave_defense, practice
var is_multiplayer: bool = false
var match_id: String = ""
var players: Array[Dictionary] = []
var local_player_id: int = -1

## Progression
var player_rank: int = 0  # 0=Bronze, 1=Silver, 2=Gold, 3=Platinum, 4=Diamond, 5=Master
var player_xp: int = 0
var unlocked_manja: Array[String] = ["saddi", "manja_70"]
var unlocked_maps: Array[String] = ["chandni_chowk", "lodhi_gardens"]
var unlocked_kite_parts: Dictionary = {}

## Settings
var graphics_quality: int = 2  # 0=Low, 1=Medium, 2=High, 3=Ultra
var haptics_enabled: bool = true
var sound_volume: float = 0.8
var music_volume: float = 0.7
var language: String = "hi"  # hi, en, gu, mr

func _ready() -> void:
	_load_manja_registry()
	_load_progression()
	randomize()
	wind_seed = randi()

func _load_manja_registry() -> void:
	var file = FileAccess.open("res://data/manja_presets.tres", FileAccess.READ)
	if file:
		var res = ResourceLoader.load("res://data/manja_presets.tres")
		if res:
			for m in res.manja_types:
				manja_registry[m.id] = m

func _load_progression() -> void:
	var save_file = FileAccess.open("user://progression.save", FileAccess.READ)
	if save_file:
		var data = JSON.parse_string(save_file.get_as_text())
		if data:
			player_rank = data.player_rank ?? 0
			player_xp = data.player_xp ?? 0
			unlocked_manja = data.unlocked_manja ?? ["saddi", "manja_70"]
			unlocked_maps = data.unlocked_maps ?? ["chandni_chowk", "lodhi_gardens"]
			unlocked_kite_parts = data.unlocked_kite_parts ?? {}
		save_file.close()

func save_progression() -> void:
	var data = {
		"player_rank": player_rank,
		"player_xp": player_xp,
		"unlocked_manja": unlocked_manja,
		"unlocked_maps": unlocked_maps,
		"unlocked_kite_parts": unlocked_kite_parts
	}
	var save_file = FileAccess.open("user://progression.save", FileAccess.WRITE)
	if save_file:
		save_file.store_string(JSON.stringify(data))
		save_file.close()

func get_manja(id: String) -> Dictionary:
	return manja_registry.get(id, manja_registry["manja_70"])

func select_manja(id: String) -> bool:
	if id in unlocked_manja:
		selected_manja_id = id
		return true
	return false

func unlock_manja(id: String) -> void:
	if id not in unlocked_manja:
		unlocked_manja.append(id)
		save_progression()
		emit_signal("manja_unlocked", id)

func unlock_map(id: String) -> void:
	if id not in unlocked_maps:
		unlocked_maps.append(id)
		save_progression()
		emit_signal("map_unlocked", id)

func add_xp(amount: int) -> void:
	player_xp += amount
	_check_rank_up()
	save_progression()

func _check_rank_up() -> void:
	var thresholds = [0, 1000, 3000, 7000, 15000, 30000, 60000]
	for i in range(thresholds.size()):
		if player_xp >= thresholds[i] and player_rank < i:
			player_rank = i
			emit_signal("rank_up", i)
			_apply_rank_rewards(i)

func _apply_rank_rewards(rank: int) -> void:
	match rank:
		1: unlock_manja("china_30")   # Silver
		2: unlock_manja("manja_9")    # Gold
		3: unlock_manja("manja_12")   # Platinum
		4: unlock_manja("bareilly")   # Diamond
		5: unlock_manja("china_full") # Master (secret)
		_:
	pass

signal manja_unlocked(id: String)
signal map_unlocked(id: String)
signal rank_up(rank: int)