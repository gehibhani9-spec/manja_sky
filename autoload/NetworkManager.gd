extends Node

## Nakama-based multiplayer manager with rollback support

class_name NetworkManager

@export var nakama_host: String = "localhost"
@export var nakama_port: int = 7350
@export var nakama_server_key: String = "defaultkey"
@export var use_ssl: bool = false

var client: Object = null
var socket: Object = null
var session: Object = null
var match: Object = null
var match_id: String = ""

var local_player_index: int = -1
var player_inputs: Array[Dictionary] = []
var pending_inputs: Dictionary = {}
var frame_number: int = 0
var last_server_frame: int = 0

var rollback_frames: int = 3
var input_buffer: Array[Dictionary] = []

signal connected
signal disconnected(reason: String)
signal match_joined(match_data: Dictionary)
signal match_left
signal player_joined(presence: Dictionary)
signal player_left(presence: Dictionary)
signal match_state_received(state: Dictionary)
signal error(message: String)

func _ready() -> void:
	_init_nakama()

func _init_nakama() -> void:
	# Nakama GDScript client initialization
	# In production, use the official Nakama Godot client
	# For now, stub for ENet relay fallback
	pass

func connect_anonymous() -> void:
	# Connect to Nakama anonymously
	# await client.authenticate_device(device_id, create=true)
	pass

func find_match(mode: String) -> void:
	# match = await socket.matchmake_add("+label.duel", min_count=2, max_count=2)
	pass

func create_match(mode: String) -> void:
	# match = await socket.match_create(mode)
	pass

func join_match(match_id: String) -> void:
	# match = await socket.match_join(match_id)
	pass

func send_input(input_data: Dictionary) -> void:
	# Send input to server with frame number
	# socket.match_data_send(match_id, 1, JSON.stringify(input_data))
	pass

func send_state(state: Dictionary) -> void:
	# Broadcast state (host only)
	pass

func leave_match() -> void:
	if match:
		# socket.match_leave(match_id)
		match = null
		match_id = ""
		emit_signal("match_left")

func _on_match_data_received(data: Dictionary) -> void:
	var opcode = data.op
	var payload = JSON.parse_string(data.data)

	match opcode:
		1:  # Input
			_process_remote_input(payload)
		2:  # State
			emit_signal("match_state_received", payload)
		3:  # Frame sync
			last_server_frame = payload.frame
		_:
			pass

func _process_remote_input(input: Dictionary) -> void:
	# Add to input buffer for rollback
	input_buffer.append(input)
	if input_buffer.size() > rollback_frames * 2:
		input_buffer.pop_front()

# Rollback netcode helpers
func get_confirmed_frame() -> int:
	return last_server_frame - rollback_frames

func get_predicted_frame() -> int:
	return frame_number

func rollback_to(frame: int) -> void:
	# Re-simulate from frame to current
	pass

# ENet Relay Fallback (simpler, no server needed)
func start_enet_host(port: int = 7777) -> void:
	# var peer = ENetMultiplayerPeer.new()
	# peer.create_server(port, 8)
	# multiplayer.multiplayer_peer = peer
	pass

func connect_enet_host(ip: String, port: int = 7777) -> void:
	# var peer = ENetMultiplayerPeer.new()
	# peer.create_client(ip, port)
	# multiplayer.multiplayer_peer = peer
	pass

@rpc("any_peer", "call_local", "reliable")
func rpc_send_input(input_data: Dictionary, frame: int) -> void:
	_process_remote_input(input_data)

@rpc("authority", "call_remote", "reliable")
func rpc_send_state(state: Dictionary) -> void:
	emit_signal("match_state_received", state)