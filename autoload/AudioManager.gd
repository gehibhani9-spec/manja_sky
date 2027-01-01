extends Node

## Centralized audio with manja-specific sounds

class_name AudioManager

@export var master_volume: float = 1.0
@export var sfx_volume: float = 1.0
@export var music_volume: float = 0.7

var music_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var current_music: String = ""
var music_fade_tween: Tween

# Manja-specific sound mappings
var manja_sounds: Dictionary = {
	"saddi": {
		"pull": "res://assets/audio/manja/pull_saddi.ogg",
		"cut": "",
		"snap": "res://assets/audio/manja/snap_cotton.ogg",
		"hum": "res://assets/audio/manja/hum_saddi.ogg"
	},
	"manja_70": {
		"pull": "res://assets/audio/manja/pull_70.ogg",
		"cut": "res://assets/audio/manja/cut_70.ogg",
		"snap": "res://assets/audio/manja/snap_70.ogg",
		"hum": "res://assets/audio/manja/hum_70.ogg",
		"saw": "res://assets/audio/manja/saw_70.ogg"
	},
	"manja_9": {
		"pull": "res://assets/audio/manja/pull_9cord.ogg",
		"cut": "res://assets/audio/manja/cut_9cord.ogg",
		"snap": "res://assets/audio/manja/snap_9cord.ogg",
		"hum": "res://assets/audio/manja/hum_9cord.ogg",
		"saw": "res://assets/audio/manja/saw_9cord.ogg"
	},
	"manja_12": {
		"pull": "res://assets/audio/manja/pull_12cord.ogg",
		"cut": "res://assets/audio/manja/cut_12cord.ogg",
		"snap": "res://assets/audio/manja/snap_12cord.ogg",
		"hum": "res://assets/audio/manja/hum_12cord.ogg",
		"saw": "res://assets/audio/manja/saw_12cord.ogg"
	},
	"china_30": {
		"pull": "res://assets/audio/manja/pull_china30.ogg",
		"cut": "res://assets/audio/manja/cut_china30.ogg",
		"snap": "res://assets/audio/manja/snap_china30.ogg",
		"hum": "res://assets/audio/manja/hum_china30.ogg",
		"saw": "res://assets/audio/manja/saw_china30.ogg"
	},
	"china_full": {
		"pull": "res://assets/audio/manja/pull_chinafull.ogg",
		"cut": "res://assets/audio/manja/cut_chinafull.ogg",
		"snap": "res://assets/audio/manja/snap_chinafull.ogg",
		"hum": "res://assets/audio/manja/hum_chinafull.ogg",
		"saw": "res://assets/audio/manja/saw_chinafull.ogg"
	},
	"bareilly": {
		"pull": "res://assets/audio/manja/pull_bareilly.ogg",
		"cut": "res://assets/audio/manja/cut_bareilly.ogg",
		"snap": "res://assets/audio/manja/snap_bareilly.ogg",
		"hum": "res://assets/audio/manja/hum_bareilly.ogg",
		"saw": "res://assets/audio/manja/saw_bareilly.ogg"
	}
}

# UI sounds
var ui_sounds: Dictionary = {
	"click": "res://assets/audio/ui/click.ogg",
	"hover": "res://assets/audio/ui/hover.ogg",
	"unlock": "res://assets/audio/ui/unlock.ogg",
	"error": "res://assets/audio/ui/error.ogg",
	"match_start": "res://assets/audio/ui/match_start.ogg",
	"match_end_win": "res://assets/audio/ui/win.ogg",
	"match_end_lose": "res://assets/audio/ui/lose.ogg",
	"kat": "res://assets/audio/ui/kat.ogg",
	"catch": "res://assets/audio/ui/catch.ogg"
}

# Ambience per map
var map_ambience: Dictionary = {
	"chandni_chowk": "res://assets/audio/ambience/delhi_crowd.ogg",
	"sabarmati": "res://assets/audio/ambience/ahmedabad_river.ogg",
	"marine_drive": "res://assets/audio/ambience/mumbai_sea.ogg",
	"rajkot_rooftops": "res://assets/audio/ambience/rajkot_rooftop.ogg",
	"dal_lake": "res://assets/audio/ambience/kashmir_lake.ogg",
	"rann_of_kutch": "res://assets/audio/ambience/kutch_wind.ogg",
	"lodhi_gardens": "res://assets/audio/ambience/delhi_garden.ogg",
	"paro_valley": "res://assets/audio/ambience/bhutan_valley.ogg"
}

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	music_player.bus = "Music"

	# Pre-create SFX players (pool)
	for i in range(16):
		var p = AudioStreamPlayer.new()
		add_child(p)
		p.bus = "SFX"
		sfx_players.append(p)

func play_music(track_path: String, fade_time: float = 2.0) -> void:
	if current_music == track_path:
		return

	if music_player.playing:
		if music_fade_tween:
			music_fade_tween.kill()
		music_fade_tween = create_tween()
		music_fade_tween.tween_property(music_player, "volume_db", -80, fade_time)
		music_fade_tween.tween_callback(_switch_music.bind(track_path, fade_time))
	else:
		_switch_music(track_path, fade_time)

func _switch_music(track_path: String, fade_time: float) -> void:
	var stream = load(track_path)
	if stream:
		music_player.stream = stream
		music_player.volume_db = -80
		music_player.play()
		current_music = track_path
		music_fade_tween = create_tween()
		music_fade_tween.tween_property(music_player, "volume_db", linear_to_db(music_volume), fade_time)

func stop_music(fade_time: float = 1.0) -> void:
	if music_fade_tween:
		music_fade_tween.kill()
	music_fade_tween = create_tween()
	music_fade_tween.tween_property(music_player, "volume_db", -80, fade_time)
	music_fade_tween.tween_callback(music_player.stop.bind())
	current_music = ""

func play_sfx(sound_path: String, pitch_variance: float = 0.1, volume_db: float = 0.0) -> AudioStreamPlayer:
	var player = _get_free_sfx_player()
	if not player:
		return null

	var stream = load(sound_path)
	if not stream:
		return null

	player.stream = stream
	player.volume_db = volume_db + linear_to_db(sfx_volume)
	player.pitch_scale = 1.0 + randf_range(-pitch_variance, pitch_variance)
	player.play()
	return player

func play_manja_sound(manja_id: String, sound_type: String, pitch_variance: float = 0.05) -> void:
	var sounds = manja_sounds.get(manja_id)
	if not sounds:
		return
	var path = sounds.get(sound_type)
	if path:
		play_sfx(path, pitch_variance)

func play_ui(sound_name: String) -> void:
	var path = ui_sounds.get(sound_name)
	if path:
		play_sfx(path, 0.0)

func play_ambience(map_id: String) -> void:
	var path = map_ambience.get(map_id)
	if path:
		play_music(path, 3.0)

func _get_free_sfx_player() -> AudioStreamPlayer:
	for p in sfx_players:
		if not p.playing:
			return p
	# Steal oldest
	return sfx_players[0]

func set_master_volume(vol: float) -> void:
	master_volume = clamp(vol, 0.0, 1.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), linear_to_db(master_volume))

func set_sfx_volume(vol: float) -> void:
	sfx_volume = clamp(vol, 0.0, 1.0)

func set_music_volume(vol: float) -> void:
	music_volume = clamp(vol, 0.0, 1.0)
	if music_player.playing:
		music_player.volume_db = linear_to_db(music_volume)

func linear_to_db(linear: float) -> float:
	if linear <= 0.0:
		return -80.0
	return 20.0 * log10(linear)