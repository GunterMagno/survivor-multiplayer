class_name WaveManager
extends Node

enum Phase { IDLE, START_DELAY, ACTIVE, INTERMISSION, COUNTDOWN }

const INITIAL_WAVE_DELAY := 10
const NEXT_WAVE_DELAY := 10

@onready var _players_root: Node3D = $"../Players"
@onready var _enemy_spawn: EnemySpawn = $"../EnemySpawn"

var current_wave := 0
var phase: Phase = Phase.IDLE
var seconds_remaining := 0

var _random := RandomNumberGenerator.new()
var _match_started := false
var _upgrade_options_by_peer: Dictionary = {}
var _upgrade_choices: Dictionary = {}
var _upgrade_stacks_by_peer: Dictionary = {}


func _ready() -> void:
	_random.randomize()
	_enemy_spawn.wave_cleared.connect(_on_wave_cleared)
	SignalBus.upgrade_selected.connect(_on_local_upgrade_selected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.peer_connected.connect(_on_peer_connected)
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		call_deferred("_request_state_from_server")


func begin_match() -> void:
	if not _is_authority() or _match_started:
		return
	_match_started = true
	current_wave = 1
	await _run_countdown(Phase.START_DELAY, current_wave, INITIAL_WAVE_DELAY)
	if phase == Phase.START_DELAY:
		_start_wave(current_wave)


func get_display_state() -> Dictionary:
	return {
		"wave": current_wave,
		"phase": _phase_name(phase),
		"seconds_remaining": seconds_remaining,
	}


@rpc("any_peer", "call_remote", "reliable")
func request_upgrade_choice(upgrade_id: String) -> void:
	if not _is_authority():
		return
	_accept_upgrade(multiplayer.get_remote_sender_id(), upgrade_id)


@rpc("any_peer", "call_remote", "reliable")
func _request_current_wave_state_rpc() -> void:
	if not _is_authority():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	_receive_wave_state.rpc_id(peer_id, current_wave, phase, seconds_remaining)
	if phase == Phase.INTERMISSION and _upgrade_options_by_peer.has(peer_id):
		_receive_upgrade_options.rpc_id(peer_id, _upgrade_options_by_peer[peer_id])


@rpc("authority", "call_local", "reliable")
func _receive_wave_state(wave: int, next_phase: Phase, seconds_left: int) -> void:
	current_wave = wave
	phase = next_phase
	seconds_remaining = seconds_left
	SignalBus.wave_status_changed.emit(wave, _phase_name(next_phase), seconds_left)
	_set_players_locked(false)
	if next_phase == Phase.COUNTDOWN or next_phase == Phase.ACTIVE:
		UIManager.hide_screen(&"upgrade_menu")


@rpc("authority", "call_remote", "reliable")
func _receive_upgrade_options(options: Array) -> void:
	var menu := UIManager.push_screen(&"upgrade_menu") as UpgradeMenu
	if menu == null:
		push_error("Could not open the upgrade selection screen.")
		return
	menu.show_options(options)


@rpc("authority", "call_remote", "reliable")
func _receive_upgrade_rejection(reason: String) -> void:
	SignalBus.upgrade_selection_rejected.emit(reason)


@rpc("authority", "call_local", "reliable")
func _apply_player_upgrade(peer_id: int, upgrade_id: String) -> void:
	var player := _players_root.get_node_or_null("Player_%d" % peer_id) as Player3D
	if player == null:
		push_error("Cannot apply upgrade '%s': player %d is missing." % [upgrade_id, peer_id])
		return
	if not player.apply_upgrade(upgrade_id):
		push_error("Unknown player upgrade: %s" % upgrade_id)


func _run_countdown(countdown_phase: Phase, wave: int, duration: int) -> void:
	_publish_wave_state(wave, countdown_phase, duration)
	for seconds_left in range(duration - 1, -1, -1):
		await get_tree().create_timer(1.0).timeout
		if phase != countdown_phase:
			return
		_publish_wave_state(wave, countdown_phase, seconds_left)


func _start_wave(wave: int) -> void:
	if not _is_authority():
		return
	current_wave = wave
	_publish_wave_state(wave, Phase.ACTIVE, 0)
	_enemy_spawn.begin_wave(wave, maxi(1, _players_root.get_child_count()))


func _on_wave_cleared() -> void:
	if not _is_authority() or phase != Phase.ACTIVE:
		return
	_publish_wave_state(current_wave, Phase.INTERMISSION, 0)
	_upgrade_options_by_peer.clear()
	_upgrade_choices.clear()
	for peer_id in _get_peer_ids():
		var options := WaveUpgradeCatalog.roll_options(_get_upgrade_stacks(peer_id), _random)
		if options.size() != WaveUpgradeCatalog.OPTION_COUNT:
			push_error("Could not generate three upgrade options for player %d." % peer_id)
			return
		_upgrade_options_by_peer[peer_id] = options
		_send_upgrade_options(peer_id, options)


func _on_local_upgrade_selected(upgrade_id: String) -> void:
	if phase != Phase.INTERMISSION:
		return
	if _is_authority():
		_accept_upgrade(multiplayer.get_unique_id(), upgrade_id)
	else:
		request_upgrade_choice.rpc_id(1, upgrade_id)


func _accept_upgrade(peer_id: int, upgrade_id: String) -> void:
	if phase != Phase.INTERMISSION or _upgrade_choices.has(peer_id):
		_reject_upgrade(peer_id, "You have already chosen an upgrade.")
		return
	var options: Array = _upgrade_options_by_peer.get(peer_id, [])
	var is_offered := false
	for option in options:
		if String(option.get("id", "")) == upgrade_id:
			is_offered = true
			break
	if not is_offered:
		_reject_upgrade(peer_id, "That upgrade was not offered to you.")
		return

	_upgrade_choices[peer_id] = upgrade_id
	var stacks := _get_upgrade_stacks(peer_id)
	stacks[upgrade_id] = int(stacks.get(upgrade_id, 0)) + 1
	_upgrade_stacks_by_peer[peer_id] = stacks
	if multiplayer.has_multiplayer_peer():
		_apply_player_upgrade.rpc(peer_id, upgrade_id)
	else:
		_apply_player_upgrade(peer_id, upgrade_id)
	_maybe_start_next_wave()


func _maybe_start_next_wave() -> void:
	for peer_id in _get_peer_ids():
		if not _upgrade_choices.has(peer_id):
			return
	_start_next_wave_countdown()


func _start_next_wave_countdown() -> void:
	if phase != Phase.INTERMISSION:
		return
	var next_wave := current_wave + 1
	await _run_countdown(Phase.COUNTDOWN, next_wave, NEXT_WAVE_DELAY)
	if phase == Phase.COUNTDOWN:
		_start_wave(next_wave)


func _send_upgrade_options(peer_id: int, options: Array[Dictionary]) -> void:
	if peer_id == multiplayer.get_unique_id():
		_receive_upgrade_options(options)
	else:
		_receive_upgrade_options.rpc_id(peer_id, options)


func _reject_upgrade(peer_id: int, reason: String) -> void:
	if peer_id == multiplayer.get_unique_id():
		SignalBus.upgrade_selection_rejected.emit(reason)
	else:
		_receive_upgrade_rejection.rpc_id(peer_id, reason)


func _on_peer_disconnected(peer_id: int) -> void:
	if not _is_authority():
		return
	_upgrade_options_by_peer.erase(peer_id)
	_upgrade_choices.erase(peer_id)
	_maybe_start_next_wave()


func _on_peer_connected(peer_id: int) -> void:
	if not _is_authority() or phase != Phase.INTERMISSION:
		return
	var options := WaveUpgradeCatalog.roll_options(_get_upgrade_stacks(peer_id), _random)
	_upgrade_options_by_peer[peer_id] = options
	_send_upgrade_options(peer_id, options)


func _request_state_from_server() -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		_request_current_wave_state_rpc.rpc_id(1)


func _publish_wave_state(wave: int, next_phase: Phase, seconds_left: int) -> void:
	if multiplayer.has_multiplayer_peer():
		_receive_wave_state.rpc(wave, next_phase, seconds_left)
	else:
		_receive_wave_state(wave, next_phase, seconds_left)


func _set_players_locked(locked: bool) -> void:
	for node in _players_root.get_children():
		var player := node as Player3D
		if player != null:
			player.set_controls_locked(locked)


func _get_peer_ids() -> Array[int]:
	var peer_ids: Array[int] = [multiplayer.get_unique_id()]
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		for peer_id in multiplayer.get_peers():
			peer_ids.append(peer_id)
	return peer_ids


func _get_upgrade_stacks(peer_id: int) -> Dictionary:
	if not _upgrade_stacks_by_peer.has(peer_id):
		_upgrade_stacks_by_peer[peer_id] = {}
	return _upgrade_stacks_by_peer[peer_id]


func _phase_name(value: Phase) -> StringName:
	match value:
		Phase.START_DELAY:
			return &"starting"
		Phase.ACTIVE:
			return &"active"
		Phase.INTERMISSION:
			return &"upgrade"
		Phase.COUNTDOWN:
			return &"countdown"
		_:
			return &"idle"


func _is_authority() -> bool:
	return not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
