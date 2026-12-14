class_name DemoLevel3D
extends Node3D

const SPAWN_POSITION := Vector3(0.0, 0.6, 0.0)

@onready var camera: Camera3D = $Camera3D
@onready var player: Player3D = $Player
@onready var slime: Slime3D = $Slime

var _session: GameSession
var _total_coins := 0


func _ready() -> void:
	camera.look_at_from_position(Vector3(0.0, 9.0, 11.0), Vector3.ZERO, Vector3.UP)
	GameManager.register_gameplay_controller(self)
	_session = GameManager.get_session()
	if _session == null:
		_session = GameSession.new()
		_session.reset(&"demo_3d", 3, [SPAWN_POSITION.x, SPAWN_POSITION.y, SPAWN_POSITION.z])
	_apply_session()
	_total_coins = get_tree().get_nodes_in_group(&"coin").size()
	for coin in get_tree().get_nodes_in_group(&"coin"):
		var coin_node := coin as Coin3D
		if coin_node == null:
			continue
		if _session.collected_coin_ids.has(coin_node.coin_id):
			coin_node.queue_free()
			continue
		coin_node.collected.connect(_on_coin_collected)
	player.health.health_changed.connect(_on_health_changed)
	player.health.died.connect(_on_player_died)
	slime.touched_player.connect(_on_slime_touched)
	_emit_state()


func _exit_tree() -> void:
	GameManager.unregister_gameplay_controller(self)


func get_player_position_array() -> Array:
	return player.get_player_position_array()


func _apply_session() -> void:
	if _session.player_position.size() >= 3:
		player.set_player_position_array(_session.player_position)
	player.health.setup(_session.max_health)
	var restored_health := clampi(_session.health, 1, _session.max_health)
	player.health.set_health(restored_health)
	_session.set_health(restored_health)


func _emit_state() -> void:
	SignalBus.score_changed.emit(_session.score)
	SignalBus.health_changed.emit(_session.health, _session.max_health)
	SignalBus.coins_changed.emit(_session.collected_coin_ids.size(), _total_coins)


func _on_coin_collected(coin_id: StringName) -> void:
	if not _session.collect_coin(coin_id):
		return
	AudioManager.play(&"coin_pickup")
	SignalBus.score_changed.emit(_session.score)
	SignalBus.coins_changed.emit(_session.collected_coin_ids.size(), _total_coins)
	for coin in get_tree().get_nodes_in_group(&"coin"):
		var coin_node := coin as Coin3D
		if coin_node != null and coin_node.coin_id == coin_id:
			coin_node.queue_free()
			break


func _on_slime_touched(damage: int) -> void:
	if GameManager.god_mode:
		return
	player.health.damage(damage)
	_session.set_health(player.health.current_health)
	AudioManager.play(&"hurt")
	SignalBus.health_changed.emit(_session.health, _session.max_health)


func _on_health_changed(current: int, maximum: int) -> void:
	_session.set_health(current)
	SignalBus.health_changed.emit(current, maximum)


func _on_player_died() -> void:
	player.position = SPAWN_POSITION
	player.health.setup(_session.max_health)
	_session.set_health(_session.max_health)
	_session.player_position = [SPAWN_POSITION.x, SPAWN_POSITION.y, SPAWN_POSITION.z]
	SignalBus.toast_requested.emit("You died. Respawning...", 2)
	_emit_state()
