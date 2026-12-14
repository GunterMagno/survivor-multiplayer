extends Node

var _is_server := false
var _active := false
var _status := "offline"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host(port: int = 7777, max_clients: int = 8) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, max_clients)
	if error != OK:
		LogManager.error("Could not host on port %d: %s" % [port, error_string(error)], &"net")
		return error
	multiplayer.multiplayer_peer = peer
	_is_server = true
	_active = true
	_set_status("hosting:%d" % port)
	LogManager.info("Hosting on port %d" % port, &"net")
	return OK


func join(address: String, port: int = 7777) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		LogManager.error("Could not join %s: %s" % [address, error_string(error)], &"net")
		return error
	multiplayer.multiplayer_peer = peer
	_is_server = false
	_active = true
	_set_status("connecting:%s:%d" % [address, port])
	LogManager.info("Joining %s:%d" % [address, port], &"net")
	return OK


func leave() -> void:
	if _active:
		var peer := multiplayer.multiplayer_peer
		if peer is ENetMultiplayerPeer:
			peer.close()
	multiplayer.multiplayer_peer = null
	_is_server = false
	_active = false
	_set_status("offline")


func is_active() -> bool:
	return _active


func is_server() -> bool:
	return _is_server


func get_status() -> Dictionary:
	return {
		"active": _active,
		"server": _is_server,
		"status": _status,
		"unique_id": multiplayer.get_unique_id() if _active else 0,
		"peers": multiplayer.get_peers() if _active else PackedInt32Array(),
	}


func _set_status(status: String) -> void:
	_status = status
	SignalBus.network_status_changed.emit(status)


func _on_peer_connected(id: int) -> void:
	LogManager.info("Peer connected: %d" % id, &"net")
	SignalBus.network_peer_joined.emit(id)


func _on_peer_disconnected(id: int) -> void:
	LogManager.info("Peer disconnected: %d" % id, &"net")
	SignalBus.network_peer_left.emit(id)


func _on_connected_to_server() -> void:
	_set_status("connected:%d" % multiplayer.get_unique_id())
	LogManager.info("Connected to server", &"net")


func _on_connection_failed() -> void:
	_set_status("connection_failed")
	LogManager.warn("Connection failed", &"net")
	multiplayer.multiplayer_peer = null
	_is_server = false
	_active = false


func _on_server_disconnected() -> void:
	_set_status("server_disconnected")
	LogManager.warn("Server disconnected", &"net")
	multiplayer.multiplayer_peer = null
	_is_server = false
	_active = false
