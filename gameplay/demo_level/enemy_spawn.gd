class_name EnemySpawn
extends Node3D

signal enemy_touched_player(body: Node, damage: int)
signal wave_cleared

const ENEMY_SCENES: Array[PackedScene] = [
	preload("res://entities/enemies/skeleton_warrior/skeleton_warrior_3d.tscn"),
	preload("res://entities/enemies/skeleton_rogue/skeleton_rogue_3d.tscn"),
	preload("res://entities/enemies/skeleton_minion/skeleton_minion_3d.tscn"),
	preload("res://entities/enemies/skeleton_mage/skeleton_mage_3d.tscn"),
]
const SPAWN_POINTS := [
	Vector3(-8.0, 0.5, -8.0),
	Vector3(8.0, 0.5, -8.0),
	Vector3(-8.0, 0.5, 8.0),
	Vector3(8.0, 0.5, 8.0),
	Vector3(-8.0, 0.5, 0.0),
	Vector3(8.0, 0.5, 0.0),
	Vector3(0.0, 0.5, -8.0),
	Vector3(0.0, 0.5, 8.0),
]

@export_range(1, 100, 1) var first_wave_enemy_count := 5
@export_range(0, 100, 1) var extra_enemies_per_wave := 2
@export_range(0.0, 5.0, 0.1) var spawn_interval := 0.6
@export_range(0.0, 2.0, 0.01) var per_wave_health_scale := 0.1
@export_range(0.0, 2.0, 0.01) var per_player_scale := 0.1

@onready var _enemy_root: Node3D = $EnemyInstances
@onready var _starter_enemy: SkeletonEnemy3D = get_node_or_null("../SkeletonWarrior")

var _random := RandomNumberGenerator.new()
var _alive_enemy_ids: Dictionary = {}
var _pending_spawns := 0
var _next_enemy_id := 1
var _starter_enemy_used := false
var _wave_active := false
var _wave_clear_emitted := false


func _ready() -> void:
	_random.randomize()
	if _starter_enemy == null:
		push_error("EnemySpawn requires the SkeletonWarrior starter enemy.")
	else:
		_starter_enemy.suspend()


func begin_wave(wave: int, player_count: int) -> void:
	if not _is_authority():
		return
	if _wave_active:
		push_error("Cannot begin a new wave while the previous wave is active.")
		return
	if wave < 1 or player_count < 1:
		push_error("Wave number and player count must be positive.")
		return

	_wave_active = true
	_wave_clear_emitted = false
	_alive_enemy_ids.clear()
	var count := calculate_enemy_count(
		wave, player_count, first_wave_enemy_count, extra_enemies_per_wave, per_player_scale
	)
	_pending_spawns = count
	var available_positions := SPAWN_POINTS.duplicate()
	for index in range(count):
		if available_positions.is_empty():
			available_positions = SPAWN_POINTS.duplicate()
		var position_index := _random.randi_range(0, available_positions.size() - 1)
		var spawn_position: Vector3 = available_positions.pop_at(position_index)
		if not _starter_enemy_used and _starter_enemy != null:
			_alive_enemy_ids[0] = true
			var scaled_health := calculate_enemy_health(
				_starter_enemy.stats.max_health, wave, player_count,
				per_wave_health_scale, per_player_scale
			)
			if multiplayer.has_multiplayer_peer():
				_activate_starter_enemy.rpc(spawn_position, scaled_health)
			else:
				_activate_starter_enemy(spawn_position, scaled_health)
			_starter_enemy_used = true
		else:
			var scene_index := _random.randi_range(0, ENEMY_SCENES.size() - 1)
			var enemy_stats := ENEMY_SCENES[scene_index].instantiate() as SkeletonEnemy3D
			if enemy_stats == null:
				push_error("Enemy scene %d does not have a SkeletonEnemy3D root." % scene_index)
				_pending_spawns -= 1
				continue
			if enemy_stats.stats == null:
				push_error("Enemy scene %d has no EntityStats resource." % scene_index)
				enemy_stats.free()
				_pending_spawns -= 1
				continue
			var scaled_health := calculate_enemy_health(
				enemy_stats.stats.max_health, wave, player_count,
				per_wave_health_scale, per_player_scale
			)
			enemy_stats.free()
			var enemy_id := _next_enemy_id
			_next_enemy_id += 1
			_alive_enemy_ids[enemy_id] = true
			if multiplayer.has_multiplayer_peer():
				_spawn_enemy.rpc(enemy_id, scene_index, spawn_position, scaled_health)
			else:
				_spawn_enemy(enemy_id, scene_index, spawn_position, scaled_health)

		_pending_spawns -= 1
		if index < count - 1 and spawn_interval > 0.0:
			await get_tree().create_timer(spawn_interval).timeout
			if not is_inside_tree():
				return
	_check_wave_cleared()


func get_active_enemy_count() -> int:
	return _alive_enemy_ids.size()


static func calculate_enemy_count(
	wave: int,
	player_count: int,
	base_count: int = 5,
	per_wave: int = 2,
	player_scale: float = 0.1
) -> int:
	var wave_count := maxi(1, base_count + (wave - 1) * per_wave)
	var multiplier := 1.0 + maxf(0.0, float(player_count - 1) * player_scale)
	return maxi(1, ceili(float(wave_count) * multiplier))


static func calculate_enemy_health(
	base_health: int,
	wave: int,
	player_count: int,
	wave_scale: float = 0.1,
	player_scale: float = 0.1
) -> int:
	var wave_multiplier := 1.0 + maxf(0.0, float(wave - 1) * wave_scale)
	var player_multiplier := 1.0 + maxf(0.0, float(player_count - 1) * player_scale)
	return maxi(1, ceili(float(base_health) * wave_multiplier * player_multiplier))


@rpc("authority", "call_local", "reliable")
func _activate_starter_enemy(spawn_position: Vector3, scaled_health: int) -> void:
	if _starter_enemy == null:
		push_error("The replicated starter enemy is missing.")
		return
	_starter_enemy.position = spawn_position
	_starter_enemy.configure_health(scaled_health)
	_register_enemy(_starter_enemy, 0)
	_starter_enemy.activate()


@rpc("authority", "call_local", "reliable")
func _spawn_enemy(
	enemy_id: int,
	scene_index: int,
	spawn_position: Vector3,
	scaled_health: int
) -> void:
	if scene_index < 0 or scene_index >= ENEMY_SCENES.size():
		push_error("Received invalid enemy scene index %d." % scene_index)
		return
	var enemy := ENEMY_SCENES[scene_index].instantiate() as SkeletonEnemy3D
	if enemy == null:
		push_error("Spawned enemy scene has no SkeletonEnemy3D root.")
		return
	enemy.name = "Enemy_%05d" % enemy_id
	enemy.set_multiplayer_authority(1)
	_enemy_root.add_child(enemy)
	enemy.position = spawn_position
	enemy.configure_health(scaled_health)
	_register_enemy(enemy, enemy_id)
	enemy.activate()


func _register_enemy(enemy: SkeletonEnemy3D, enemy_id: int) -> void:
	_alive_enemy_ids[enemy_id] = true
	enemy.touched_player.connect(_on_enemy_touched_player)
	enemy.defeated.connect(_on_enemy_defeated.bind(enemy_id), CONNECT_ONE_SHOT)


func _on_enemy_touched_player(body: Node, damage: int) -> void:
	enemy_touched_player.emit(body, damage)


func _on_enemy_defeated(enemy_id: int) -> void:
	if not _alive_enemy_ids.erase(enemy_id):
		return
	if _is_authority():
		_check_wave_cleared()


func _check_wave_cleared() -> void:
	if (
		not _wave_active
		or _wave_clear_emitted
		or _pending_spawns > 0
		or not _alive_enemy_ids.is_empty()
	):
		return
	_wave_active = false
	_wave_clear_emitted = true
	wave_cleared.emit()


func _is_authority() -> bool:
	return not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
