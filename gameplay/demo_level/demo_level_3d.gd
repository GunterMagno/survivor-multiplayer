class_name DemoLevel3D
extends Node3D

signal shot_effects_shown(peer_id: int, weapon_index: int, tracer_count: int)

const PLAYER_SCENE: PackedScene = preload("res://entities/player/player_3d.tscn")
const SHOT_TRACER_SCENE: PackedScene = preload("res://entities/projectiles/shot_tracer.tscn")
const HITSCAN_COLLISION_MASK := 5
const MUZZLE_FLASH_DURATION := 0.05
const RESPAWN_DELAY := 3.0
const SPECTATOR_CAMERA_POSITION := Vector3(0.0, 16.0, 0.0)
const SPECTATOR_CAMERA_ROTATION_DEGREES := Vector3(-90.0, 0.0, 0.0)
const SPECTATOR_CAMERA_FOV := 75.0

## One spawn point per peer, in join order, so players never spawn inside each other.
const SPAWN_POINTS := [
	Vector3(0.0, 0.6, 0.0),
	Vector3(2.5, 0.6, 0.0),
	Vector3(-2.5, 0.6, 0.0),
	Vector3(0.0, 0.6, 2.5),
]

@onready var players_root: Node3D = $Players
@onready var slime: Slime3D = $Slime
@onready var spectator_camera: Camera3D = $SpectatorCamera

var _session: GameSession
var _total_coins := 0
var _local_player: Player3D
var _spawn_slots := {}
var _pending_respawns := {}
var _local_spectating := false
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	_random.randomize()
	GameManager.register_gameplay_controller(self)
	_session = GameManager.get_session()
	if _session == null:
		_session = GameSession.new()
		_session.reset(&"demo_3d", 3, [SPAWN_POINTS[0].x, SPAWN_POINTS[0].y, SPAWN_POINTS[0].z])

	_setup_spectator_camera()
	_setup_coins()

	slime.touched_player.connect(_on_slime_touched)
	players_root.child_entered_tree.connect(_on_player_entered)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	if not multiplayer.has_multiplayer_peer():
		_spawn_initial_players()
		_emit_state()
		return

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


# --- Weapons ---

func submit_fire_request(weapon_index: int, direction: Vector3) -> void:
	if not _can_issue_weapon_action():
		return
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		request_fire.rpc_id(1, weapon_index, direction)
		return
	_process_fire_request(multiplayer.get_unique_id(), weapon_index, direction)


@rpc("any_peer", "call_remote", "unreliable")
func request_fire(weapon_index: int, direction: Vector3) -> void:
	if not multiplayer.is_server():
		return
	_process_fire_request(multiplayer.get_remote_sender_id(), weapon_index, direction)


func submit_reload_request(weapon_index: int) -> void:
	if not _can_issue_weapon_action():
		return
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		request_reload.rpc_id(1, weapon_index)
		return
	_process_reload_request(multiplayer.get_unique_id(), weapon_index)


@rpc("any_peer", "call_remote", "reliable")
func request_reload(weapon_index: int) -> void:
	if not multiplayer.is_server():
		return
	_process_reload_request(multiplayer.get_remote_sender_id(), weapon_index)


func submit_weapon_switch(weapon_index: int) -> void:
	if not _can_issue_weapon_action():
		return
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		request_weapon_switch.rpc_id(1, weapon_index)
		return
	_process_weapon_switch(multiplayer.get_unique_id(), weapon_index)


@rpc("any_peer", "call_remote", "reliable")
func request_weapon_switch(weapon_index: int) -> void:
	if not multiplayer.is_server():
		return
	_process_weapon_switch(multiplayer.get_remote_sender_id(), weapon_index)


func broadcast_weapon_state(peer_id: int, weapon_index: int, state: Dictionary) -> void:
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_sync_weapon_state.rpc(peer_id, weapon_index, state)


@rpc("authority", "call_remote", "reliable")
func _sync_weapon_state(peer_id: int, weapon_index: int, state: Dictionary) -> void:
	var player := _get_player(peer_id)
	if player == null or not player.is_multiplayer_authority():
		return
	player.apply_weapon_state(weapon_index, state)


func _process_fire_request(peer_id: int, weapon_index: int, direction: Vector3) -> void:
	if not _can_accept_weapon_actions() or not direction.is_finite() or direction.is_zero_approx():
		return

	var player := _get_player(peer_id)
	if (
		player == null
		or player.health.is_dead()
		or player.current_weapon_index != weapon_index
	):
		return

	var weapon := player.get_weapon(weapon_index)
	if weapon == null or weapon.stats == null:
		return
	var stats := weapon.stats
	if stats.damage <= 0 or stats.range <= 0.0 or stats.pellet_count <= 0:
		push_error("WeaponStats '%s' has invalid hitscan values." % stats.display_name)
		return

	var shot_direction := direction.normalized()
	if shot_direction.dot(-player.global_basis.z) < -0.1:
		return
	if not weapon.try_fire():
		return

	var shot_origin := player.camera.global_position
	var tracer_ends: Array[Vector3] = []
	for _pellet in range(stats.pellet_count):
		var pellet_direction := _spread_direction(shot_direction, stats.spread_degrees)
		tracer_ends.append(
			_apply_hitscan(
				player,
				shot_origin,
				pellet_direction,
				stats.range,
				stats.damage,
				player.penetration
			)
		)

	broadcast_weapon_state(peer_id, weapon_index, weapon.get_state())
	if multiplayer.has_multiplayer_peer():
		_show_shot_effects.rpc(peer_id, weapon_index, tracer_ends)
	else:
		_show_shot_effects(peer_id, weapon_index, tracer_ends)


func _process_reload_request(peer_id: int, weapon_index: int) -> void:
	if not _can_accept_weapon_actions():
		return
	var player := _get_player(peer_id)
	if (
		player == null
		or player.health.is_dead()
		or player.current_weapon_index != weapon_index
	):
		return

	var weapon := player.get_weapon(weapon_index)
	if weapon != null and weapon.try_reload():
		broadcast_weapon_state(peer_id, weapon_index, weapon.get_state())


func _process_weapon_switch(peer_id: int, weapon_index: int) -> void:
	if not _can_accept_weapon_actions():
		return
	var player := _get_player(peer_id)
	if player == null or player.health.is_dead():
		return
	player.select_weapon(weapon_index)


func _can_issue_weapon_action() -> bool:
	return (
		not get_tree().paused
		and GameManager.current_state == GameManager.GameState.PLAYING
	)


func _can_accept_weapon_actions() -> bool:
	return (
		(not multiplayer.has_multiplayer_peer() or multiplayer.is_server())
		and _can_issue_weapon_action()
	)


func _get_player(peer_id: int) -> Player3D:
	if peer_id <= 0:
		return null
	var player := players_root.get_node_or_null("Player_%d" % peer_id) as Player3D
	if player == null or player.get_multiplayer_authority() != peer_id:
		return null
	return player


func _spread_direction(direction: Vector3, spread_degrees: float) -> Vector3:
	if spread_degrees <= 0.0:
		return direction
	var up := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
	var basis := Basis.looking_at(direction, up)
	var spread := deg_to_rad(spread_degrees)
	var local_direction := Vector3(
		_random.randf_range(-spread, spread),
		_random.randf_range(-spread, spread),
		-1.0
	)
	return (basis * local_direction).normalized()


func _apply_hitscan(
	player: Player3D,
	origin: Vector3,
	direction: Vector3,
	max_range: float,
	damage: int,
	penetration: int
) -> Vector3:
	var end_position := origin + direction * max_range
	var ray_origin := origin
	var remaining_penetrations := maxi(0, penetration)
	var excluded: Array[RID] = [player.get_rid()]

	while true:
		var query := PhysicsRayQueryParameters3D.create(
			ray_origin,
			end_position,
			HITSCAN_COLLISION_MASK,
			excluded
		)
		query.collide_with_areas = true
		query.collide_with_bodies = true
		var result := get_world_3d().direct_space_state.intersect_ray(query)
		if result.is_empty():
			return end_position

		var impact_position: Vector3 = result["position"]
		var collider := result.get("collider") as Node
		if collider == null:
			return impact_position
		var hurtbox := _find_hurtbox(collider)
		if hurtbox == null:
			return impact_position

		if multiplayer.has_multiplayer_peer():
			hurtbox.apply_hit.rpc(damage)
		else:
			hurtbox.apply_hit(damage)
		if remaining_penetrations <= 0:
			return impact_position

		remaining_penetrations -= 1
		var hit_rid: RID = result["rid"]
		if not excluded.has(hit_rid):
			excluded.append(hit_rid)
		ray_origin = impact_position + direction * 0.01
	return end_position


func _find_hurtbox(collider: Node) -> HurtboxComponent:
	var current: Node = collider
	while current != null:
		var hurtbox := current.get_node_or_null("HurtboxComponent") as HurtboxComponent
		if hurtbox != null:
			return hurtbox
		current = current.get_parent()
	return null


@rpc("authority", "call_local", "unreliable")
func _show_shot_effects(
	peer_id: int,
	weapon_index: int,
	tracer_ends: Array[Vector3]
) -> void:
	var player := _get_player(peer_id)
	if player == null:
		return
	var weapon := player.get_weapon(weapon_index)
	if weapon == null:
		return
	var muzzle_origin := player.get_muzzle_global_position(weapon_index)
	weapon.show_muzzle_flash()
	weapon.play_fire_sound()
	_spawn_world_muzzle_flash(muzzle_origin)
	for tracer_end in tracer_ends:
		var tracer := SHOT_TRACER_SCENE.instantiate() as ShotTracer
		if tracer == null:
			push_error("Shot tracer scene must have a ShotTracer root.")
			continue
		tracer.setup(muzzle_origin, tracer_end)
		add_child(tracer)
	shot_effects_shown.emit(peer_id, weapon_index, tracer_ends.size())


## World-space flash so other peers also see where the shot came from; the
## per-weapon flash only lights the local first-person view model.
func _spawn_world_muzzle_flash(origin: Vector3) -> void:
	var flash := OmniLight3D.new()
	flash.name = "MuzzleFlash"
	flash.add_to_group(&"muzzle_flash")
	flash.light_color = Color(1.0, 0.68, 0.24)
	flash.light_energy = 2.0
	flash.omni_range = 2.5
	add_child(flash)
	flash.global_position = origin
	var tween := create_tween()
	tween.tween_property(flash, "light_energy", 0.0, MUZZLE_FLASH_DURATION)
	tween.tween_callback(flash.queue_free)


# --- Spectator camera ---

func _setup_spectator_camera() -> void:
	spectator_camera.position = SPECTATOR_CAMERA_POSITION
	spectator_camera.rotation_degrees = SPECTATOR_CAMERA_ROTATION_DEGREES
	spectator_camera.fov = SPECTATOR_CAMERA_FOV
	spectator_camera.current = false


func _set_local_spectating(active: bool) -> void:
	if _local_spectating == active:
		return
	if active and _local_player == null:
		return
	_local_spectating = active
	if active:
		_local_player.camera.current = false
		spectator_camera.current = true
	else:
		spectator_camera.current = false
		if _local_player != null:
			_local_player.camera.current = true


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
	if player == null:
		return
	if GameManager.god_mode:
		return
	if multiplayer.has_multiplayer_peer():
		if not multiplayer.is_server():
			return
		_apply_player_damage.rpc(player.get_multiplayer_authority(), damage)
	else:
		player.health.damage(damage)
		AudioManager.play(&"hurt")


@rpc("authority", "call_local", "reliable")
func _apply_player_damage(peer_id: int, damage: int) -> void:
	var player := _get_player(peer_id)
	if player == null:
		return
	player.health.damage(damage)
	AudioManager.play(&"hurt")


func _on_local_health_changed(current: int, maximum: int) -> void:
	_session.set_health(current)
	SignalBus.health_changed.emit(current, maximum)
	_set_local_spectating(current <= 0)


func _on_local_player_died() -> void:
	if _local_player == null:
		return
	var peer_id := _local_player.get_multiplayer_authority()
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		request_player_respawn.rpc_id(1)
		return
	_schedule_respawn(peer_id)


@rpc("any_peer", "call_remote", "reliable")
func request_player_respawn() -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var player := _get_player(peer_id)
	if player == null or not player.health.is_dead():
		return
	_schedule_respawn(peer_id)


func _schedule_respawn(peer_id: int) -> void:
	if _pending_respawns.has(peer_id):
		return
	var player := _get_player(peer_id)
	if player == null or not player.health.is_dead():
		return
	_pending_respawns[peer_id] = true
	await get_tree().create_timer(RESPAWN_DELAY, false).timeout
	_pending_respawns.erase(peer_id)
	if not is_inside_tree():
		return
	if multiplayer.has_multiplayer_peer():
		if not multiplayer.is_server():
			return
		_apply_player_respawn.rpc(peer_id)
		return
	_apply_player_respawn(peer_id)


@rpc("authority", "call_local", "reliable")
func _apply_player_respawn(peer_id: int) -> void:
	var player := _get_player(peer_id)
	if player == null:
		return
	var spawn := SPAWN_POINTS[0]
	player.position = spawn
	player.velocity = Vector3.ZERO
	player.health.setup(player.health.max_health)
	if player.is_multiplayer_authority():
		_session.set_health(player.health.current_health)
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
