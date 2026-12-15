class_name DemoLevel3D
extends Node3D

const PLAYER_SCENE: PackedScene = preload("res://entities/player/player_3d.tscn")

## One spawn point per peer, in join order, so players never spawn inside each other.
const SPAWN_POINTS := [
	Vector3(0.0, 0.6, 0.0),
	Vector3(2.5, 0.6, 0.0),
	Vector3(-2.5, 0.6, 0.0),
	Vector3(0.0, 0.6, 2.5),
]

@onready var players_root: Node3D = $Players
@onready var slime: Slime3D = $Slime

var _session: GameSession
var _total_coins := 0
var _local_player: Player3D
var _spawn_slots := {}


func _ready() -> void:
	GameManager.register_gameplay_controller(self)
	_session = GameManager.get_session()
	if _session == null:
		_session = GameSession.new()
		_session.reset(&"demo_3d", 3, [SPAWN_POINTS[0].x, SPAWN_POINTS[0].y, SPAWN_POINTS[0].z])

	_setup_coins()

	slime.touched_player.connect(_on_slime_touched)
	players_root.child_entered_tree.connect(_on_player_entered)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	# Give connected peers a frame to register so get_peers() is complete.
	await get_tree().create_timer(0.5).timeout
	_spawn_initial_players()
	_emit_state()
func _exit_tree() -> void:
	GameManager.unregister_gameplay_controller(self)


func get_player_position_array() -> Array:
	if _local_player == null:
		return []
	return _local_player.get_player_position_array()


# --- Spawning ---

func _spawn_initial_players() -> void:
	if not multiplayer.has_multiplayer_peer():
		# Steam/ENet unavailable: keep the level playable offline.
		var player := _build_player(multiplayer.get_unique_id(), 0)
		players_root.add_child(player)
		return
	if not multiplayer.is_server():
		return
	_spawn_for_peer(multiplayer.get_unique_id())
	for peer_id in multiplayer.get_peers():
		_spawn_for_peer(peer_id)


func _spawn_for_peer(peer_id: int) -> void:
	if _spawn_slots.has(peer_id):
		return
	var slot := _spawn_slots.size()
	_spawn_slots[peer_id] = slot
	_spawn_player_rpc.rpc(peer_id, slot)


## Runs on every peer (server is authority): each peer builds its local copy of the player.
@rpc("authority", "call_local", "reliable")
func _spawn_player_rpc(peer_id: int, slot: int) -> void:
	call_deferred("_do_spawn_player", peer_id, slot)


func _do_spawn_player(peer_id: int, slot: int) -> void:
	var player := _build_player(peer_id, slot)
	players_root.add_child(player)


func _build_player(peer_id: int, slot: int) -> Player3D:
	var player := PLAYER_SCENE.instantiate() as Player3D
	player.name = "Player_%d" % peer_id
	player.set_multiplayer_authority(peer_id)
	player.position = SPAWN_POINTS[slot % SPAWN_POINTS.size()]
	return player


func _on_peer_connected(peer_id: int) -> void:
	if multiplayer.is_server():
		_spawn_for_peer(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	_spawn_slots.erase(peer_id)
	if not multiplayer.is_server():
		return
	for child in players_root.get_children():
		if child.get_multiplayer_authority() == peer_id:
			child.queue_free()
			break
	if _local_player != null and _local_player.get_multiplayer_authority() == peer_id:
		_local_player = null


func _on_player_entered(node: Node) -> void:
	var player := node as Player3D
	if player == null or not player.is_multiplayer_authority():
		return
	_local_player = player
	if not player.is_node_ready():
		await player.ready
	player.health.health_changed.connect(_on_local_health_changed)
	player.health.died.connect(_on_local_player_died)
	_restore_local_session(player)
	_emit_state()


func _restore_local_session(player: Player3D) -> void:
	player.health.setup(_session.max_health)
	if not multiplayer.has_multiplayer_peer():
		player.set_player_position_array(_session.player_position)
		player.health.set_health(clampi(_session.health, 1, _session.max_health))
	_session.set_health(player.health.current_health)


# --- Coins ---

func _setup_coins() -> void:
	_total_coins = get_tree().get_nodes_in_group(&"coin").size()
	for coin in get_tree().get_nodes_in_group(&"coin"):
		var coin_node := coin as Coin3D
		if coin_node == null:
			continue
		if _session.collected_coin_ids.has(coin_node.coin_id):
			coin_node.queue_free()
			continue
		# Only the server (or offline) processes coin pickup; clients just render.
		if not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
			coin_node.collected.connect(_on_coin_collected)


func _on_coin_collected(coin_id: StringName) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	if not multiplayer.has_multiplayer_peer():
		_apply_coin(coin_id)
		return
	_apply_coin.rpc(coin_id)


## Runs on every peer: removes the coin locally and updates score for everyone.
@rpc("authority", "call_local", "reliable")
func _apply_coin(coin_id: StringName) -> void:
	if not _session.collect_coin(coin_id):
		return
	AudioManager.play(&"coin_pickup")
	for coin in get_tree().get_nodes_in_group(&"coin"):
		var coin_node := coin as Coin3D
		if coin_node != null and coin_node.coin_id == coin_id:
			coin_node.queue_free()
			break
	SignalBus.score_changed.emit(_session.score)
	SignalBus.coins_changed.emit(_session.collected_coin_ids.size(), _total_coins)


# --- Health ---

func _on_slime_touched(body: Node, damage: int) -> void:
	var player := body as Player3D
	if player == null or not player.is_multiplayer_authority():
		return
	if GameManager.god_mode:
		return
	player.health.damage(damage)
	AudioManager.play(&"hurt")


func _on_local_health_changed(current: int, maximum: int) -> void:
	_session.set_health(current)
	SignalBus.health_changed.emit(current, maximum)


func _on_local_player_died() -> void:
	if _local_player == null:
		return
	var spawn := SPAWN_POINTS[0]
	_local_player.position = spawn
	_local_player.health.setup(_session.max_health)
	_session.set_health(_local_player.health.current_health)
	_session.player_position = [spawn.x, spawn.y, spawn.z]
	SignalBus.toast_requested.emit("You died. Respawning...", 2)
	_emit_state()


func _emit_state() -> void:
	SignalBus.score_changed.emit(_session.score)
	SignalBus.coins_changed.emit(_session.collected_coin_ids.size(), _total_coins)
	var current := _session.max_health
	if _local_player != null:
		current = _local_player.health.current_health
	SignalBus.health_changed.emit(current, _session.max_health)
