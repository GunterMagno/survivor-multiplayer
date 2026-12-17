extends Node

## Steam-only networking (GodotSteam + SteamMultiplayerPeer).
## The host creates a lobby and clients join with the lobby ID; there is no IP or port.
## The Steam peer is assigned to `multiplayer.multiplayer_peer`, so
## MultiplayerSpawner, MultiplayerSynchronizer and `rpc` work as usual.

signal lobby_ready(lobby_id: int)
signal lobby_failed(reason: String)
signal roster_changed(members: Array)
signal character_selections_changed
signal character_selection_rejected(reason: String)
signal steam_ready_changed(ready: bool)

const APP_ID := 480
const MAX_MEMBERS := 4
const GAME_TAG := "survivor_multiplayer"

## createLobby/joinLobby have no return value; if Steam never answers, fail instead of hanging.
const LOBBY_TIMEOUT := 10.0

var steam_ready := false
var lobby_id := 0

var _peer: SteamMultiplayerPeer
var _is_server := false
var _active := false
var _status := "offline"
var _pending := ""
var _timeout_token := 0
var _character_selections: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

	if not ClassDB.class_exists("Steam"):
		LogManager.error("GodotSteam is not loaded: co-op is disabled", &"net")
		return

	Steam.lobby_created.connect(_on_lobby_created)
	Steam.lobby_joined.connect(_on_lobby_joined)
	Steam.lobby_chat_update.connect(_on_lobby_chat_update)
	Steam.lobby_kicked.connect(_on_lobby_kicked)
	Steam.join_requested.connect(_on_join_requested)

	_init_steam()
	_check_invite_command_line()


func _process(_delta: float) -> void:
	if steam_ready:
		Steam.run_callbacks()


func _exit_tree() -> void:
	if steam_ready:
		Steam.steamShutdown()
		steam_ready = false


# --- Steam ------------------------------------------------------------------

func _init_steam() -> void:
	if not Steam.isSteamRunning():
		LogManager.warn("Steam is not running: Steam co-op is disabled", &"net")
		return
	var result: Dictionary = Steam.steamInitEx(APP_ID, false)
	steam_ready = int(result.get("status", 1)) == 0
	if not steam_ready:
		LogManager.error("Steam failed to initialize: %s" % String(result.get("verbal", "")), &"net")
		return
	LogManager.info("Steam ready as %s (%d)" % [Steam.getPersonaName(), Steam.getSteamID()], &"net")
	steam_ready_changed.emit(true)


# --- Lobby ------------------------------------------------------------------

## Legacy alias from the ENet version; prefer host_lobby() directly.
func host(_port: int = 7777, _max_clients: int = MAX_MEMBERS) -> Error:
	host_lobby()
	return OK


func host_lobby() -> void:
	if not steam_ready:
		_fail("Steam is not available")
		return
	leave()
	LogManager.info("Creating Steam lobby for %d players..." % MAX_MEMBERS, &"net")
	Steam.createLobby(Steam.LOBBY_TYPE_PUBLIC, MAX_MEMBERS)
	_arm_lobby_timeout("host")


func join_lobby(id: int) -> void:
	if not steam_ready:
		_fail("Steam is not available")
		return
	if id <= 0:
		_fail("Invalid lobby ID")
		return
	leave()
	LogManager.info("Joining lobby %d..." % id, &"net")
	Steam.joinLobby(id)
	_arm_lobby_timeout("join")


func join_lobby_by_text(text: String) -> void:
	join_lobby(int(text.strip_edges()))


func leave() -> void:
	if _peer != null:
		_peer.close()
		_peer = null
	if steam_ready and lobby_id != 0:
		Steam.leaveLobby(lobby_id)
	_reset_local()
	_set_status("offline")


func invite_friend() -> void:
	if lobby_id == 0:
		_fail("You are not in a lobby yet")
		return
	Steam.activateGameOverlayInviteDialog(lobby_id)


# --- Steam signals ----------------------------------------------------------

func _on_lobby_created(result: int, new_lobby_id: int) -> void:
	_pending = ""
	if result != Steam.RESULT_OK:
		_fail("Could not create lobby (%d)" % result)
		return
	lobby_id = new_lobby_id

	_peer = SteamMultiplayerPeer.new()
	_peer.no_nagle = true
	_peer.server_relay = true

	var err := _peer.host_with_lobby(lobby_id)
	if err != OK:
		_peer = null
		lobby_id = 0
		_fail("host_with_lobby failed: %s" % error_string(err))
		return

	multiplayer.multiplayer_peer = _peer
	_is_server = true
	_active = true
	Steam.setLobbyJoinable(lobby_id, true)
	Steam.setLobbyData(lobby_id, "game", GAME_TAG)
	Steam.setLobbyData(lobby_id, "name", Steam.getPersonaName())
	_set_status("hosting:%d" % lobby_id)
	LogManager.info("Lobby created: %d" % lobby_id, &"net")
	_emit_roster()
	lobby_ready.emit(lobby_id)


func _on_lobby_joined(joined_id: int, _permissions: int, _locked: bool, response: int) -> void:
	_pending = ""
	if response != Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		_fail("Could not join lobby (%d)" % response)
		return

	lobby_id = joined_id

	# The host also receives lobby_joined; its peer was already set up in lobby_created.
	if _peer != null:
		return

	# Same Steam account hosting and joining: the owner is ourselves, so no peer would
	# ever connect. Steam has one identity per account, so this cannot work.
	if Steam.getLobbyOwner(lobby_id) == Steam.getSteamID():
		# Do not call leave(): it would remove this account from the lobby the host owns.
		_reset_local()
		_set_status("offline")
		_fail("You are already this lobby's host. Use a second Steam account to join")
		return

	_peer = SteamMultiplayerPeer.new()
	_peer.server_relay = true
	var err := _peer.connect_to_lobby(lobby_id)
	if err != OK:
		_peer = null
		_fail("connect_to_lobby failed: %s" % error_string(err))
		return

	multiplayer.multiplayer_peer = _peer
	_is_server = false
	_active = true
	_set_status("connecting:%d" % lobby_id)
	_emit_roster()


func _on_lobby_chat_update(changed_lobby_id: int, _changed_id: int, _making_change_id: int, _chat_state: int) -> void:
	if changed_lobby_id != lobby_id:
		return
	_emit_roster()


func _on_lobby_kicked(kicked_lobby_id: int, _admin_id: int, due_to_disconnect: int) -> void:
	if kicked_lobby_id != lobby_id:
		return
	leave()
	if due_to_disconnect == 0:
		_fail("You were kicked from the lobby")
	else:
		_fail("Lost connection to the lobby")


func _on_join_requested(requested_lobby_id: int, _friend_id: int) -> void:
	join_lobby(requested_lobby_id)


func _check_invite_command_line() -> void:
	var args := OS.get_cmdline_args()
	var index := args.find("+connect_lobby")
	if index != -1 and index + 1 < args.size():
		LogManager.info("Joining lobby from invite: %s" % args[index + 1], &"net")
		join_lobby(int(args[index + 1]))


# --- Multiplayer signals ----------------------------------------------------

func _on_peer_connected(id: int) -> void:
	LogManager.info("Peer connected: %d" % id, &"net")
	SignalBus.network_peer_joined.emit(id)
	if _is_server:
		_broadcast_character_selections()
	_emit_roster()


func _on_peer_disconnected(id: int) -> void:
	LogManager.info("Peer disconnected: %d" % id, &"net")
	SignalBus.network_peer_left.emit(id)
	if _is_server and _character_selections.erase(id):
		_broadcast_character_selections()
	_emit_roster()


func _on_connected_to_server() -> void:
	_active = true
	_set_status("connected:%d" % multiplayer.get_unique_id())
	LogManager.info("Connected to host as peer %d" % multiplayer.get_unique_id(), &"net")
	_emit_roster()
	lobby_ready.emit(lobby_id)


func _on_connection_failed() -> void:
	_cleanup_peer()
	_fail("Could not connect to host")


func _on_server_disconnected() -> void:
	_cleanup_peer()
	_fail("Host disconnected")


# --- Roster and state -------------------------------------------------------

func get_roster() -> Array[Dictionary]:
	var members: Array[Dictionary] = []
	if lobby_id == 0 or not steam_ready:
		return members
	var host_steam_id := Steam.getLobbyOwner(lobby_id)
	for index in Steam.getNumLobbyMembers(lobby_id):
		var member_steam_id := Steam.getLobbyMemberByIndex(lobby_id, index)
		members.append({
			"steam_id": member_steam_id,
			"name": Steam.getFriendPersonaName(member_steam_id),
			"peer_id": get_peer_id_for_steam_id(member_steam_id),
			"is_host": member_steam_id == host_steam_id,
			"character_id": String(
				_character_selections.get(get_peer_id_for_steam_id(member_steam_id), "")
			),
		})
	return members


func request_character_selection(character_id: String) -> void:
	if not _active or lobby_id == 0:
		character_selection_rejected.emit("Join a lobby before choosing a character.")
		return
	if _is_server:
		_try_assign_character(multiplayer.get_unique_id(), character_id)
		return
	_request_character_selection_rpc.rpc_id(1, character_id)


@rpc("any_peer", "call_remote", "reliable")
func _request_character_selection_rpc(character_id: String) -> void:
	if not multiplayer.is_server():
		return
	_try_assign_character(multiplayer.get_remote_sender_id(), character_id)


func _try_assign_character(peer_id: int, character_id: String) -> void:
	if not PlayerCharacterCatalog.is_valid_character(character_id):
		_reject_character_selection(peer_id, "That character is not available.")
		return
	if not PlayerCharacterCatalog.is_character_available(
		character_id, _character_selections, peer_id
	):
		var owner_name := PlayerCharacterCatalog.get_character_name(character_id)
		_reject_character_selection(peer_id, "%s is already selected." % owner_name)
		return
	_character_selections[peer_id] = character_id
	_broadcast_character_selections()


func _broadcast_character_selections() -> void:
	if not _is_server:
		return
	_receive_character_selections.rpc(_character_selections.duplicate())


@rpc("authority", "call_local", "reliable")
func _receive_character_selections(selections: Dictionary) -> void:
	_character_selections = selections.duplicate()
	character_selections_changed.emit()
	_emit_roster()


func _reject_character_selection(peer_id: int, reason: String) -> void:
	if peer_id == multiplayer.get_unique_id():
		character_selection_rejected.emit(reason)
		return
	_receive_character_selection_rejection.rpc_id(peer_id, reason)


@rpc("authority", "call_remote", "reliable")
func _receive_character_selection_rejection(reason: String) -> void:
	character_selection_rejected.emit(reason)


func get_selected_character(peer_id: int, fallback: String = "") -> String:
	var character_id := String(_character_selections.get(peer_id, ""))
	if PlayerCharacterCatalog.is_valid_character(character_id):
		return character_id
	return fallback


func can_start_match() -> bool:
	if not _is_server or not _active or lobby_id == 0:
		return false
	var members := get_roster()
	if members.is_empty():
		return false
	var selected := {}
	for member in members:
		var peer_id := int(member["peer_id"])
		var character_id := String(member["character_id"])
		if (
			peer_id == 0
			or not _character_selections.has(peer_id)
			or not PlayerCharacterCatalog.is_valid_character(character_id)
			or selected.has(character_id)
		):
			return false
		selected[character_id] = true
	return true


func get_peer_id_for_steam_id(steam_id: int) -> int:
	if _peer == null:
		return 0
	return _peer.get_peer_id_for_steam_id(steam_id)


func get_steam_id_for_peer_id(peer_id: int) -> int:
	if _peer == null:
		return 0
	return _peer.get_steam_id_for_peer_id(peer_id)


func get_lobby_id() -> int:
	return lobby_id


func is_steam_ready() -> bool:
	return steam_ready


func is_active() -> bool:
	return _active


func is_server() -> bool:
	return _is_server


func get_status() -> Dictionary:
	return {
		"active": _active,
		"server": _is_server,
		"status": _status,
		"steam_ready": steam_ready,
		"lobby_id": lobby_id,
		"unique_id": multiplayer.get_unique_id() if _active else 0,
		"peers": multiplayer.get_peers() if _active else PackedInt32Array(),
	}


# --- Internals --------------------------------------------------------------

func _reset_local() -> void:
	lobby_id = 0
	_character_selections.clear()
	character_selections_changed.emit()
	multiplayer.multiplayer_peer = null
	_is_server = false
	_active = false
	_pending = ""
	_timeout_token += 1


func _cleanup_peer() -> void:
	if _peer != null:
		_peer.close()
		_peer = null
	_reset_local()
	_set_status("offline")


## createLobby()/joinLobby() are asynchronous and can go unanswered; never leave the UI hanging.
func _arm_lobby_timeout(action: String) -> void:
	_pending = action
	_timeout_token += 1
	var token := _timeout_token
	await get_tree().create_timer(LOBBY_TIMEOUT).timeout
	if token != _timeout_token or _pending != action:
		return
	_pending = ""
	_fail("Timed out creating the lobby" if action == "host" else "Timed out joining the lobby")


func _emit_roster() -> void:
	roster_changed.emit(get_roster())


func _fail(reason: String) -> void:
	LogManager.warn("Network: %s" % reason, &"net")
	_set_status("error:" + reason)
	lobby_failed.emit(reason)


func _set_status(status: String) -> void:
	_status = status
	SignalBus.network_status_changed.emit(status)
