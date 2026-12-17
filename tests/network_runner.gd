extends Node

## Two-process ENet harness for validating the server-authoritative weapon RPCs.
## Run host and client processes with `-- --role=host` and `-- --role=client`.

const PORT := 7788
const SPAWN_POINT := Vector3(0.0, 0.6, 0.0)

const STEP_FIRE_VALID := 1
const STEP_REJECT_SLOT := 2
const STEP_COOLDOWN_TWO := 3
const STEP_REJECT_EMPTY := 4
const STEP_REJECT_DEAD := 5
const STEP_REJECT_STATE := 6
const STEP_RELOAD_START := 7
const STEP_RELOAD_WAIT := 8
const STEP_SWITCH_SHOTGUN := 9
const STEP_SHOTGUN_FIRE := 10
const STEP_SWITCH_PISTOL := 11
const STEP_ARM_EFFECTS := 12
const STEP_VERIFY_EFFECTS := 13
const STEP_VERIFY_RESPAWN := 14
const STEP_STOP := -1

signal _step_received
signal _report_received

var _role := "host"
var _client_id := 0
var _assertions := 0
var _failures := 0
var _finished := false
var _client_ready := false
var _client_steps: Array[int] = []
var _reports: Array[Dictionary] = []
var _effects_signals_connected := false
var _effects := {"count": -1, "projectile": false, "flash": false}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.substr("--role=".length())
	print("[NET] starting role=%s" % _role)
	var watchdog := get_tree().create_timer(40.0, true, false, true)
	watchdog.timeout.connect(_on_watchdog)
	if _role == "host":
		await _run_host()
	else:
		await _run_client()
	_finish()


func _on_watchdog() -> void:
	if _finished:
		return
	_finished = true
	print("[NET] WATCHDOG TIMEOUT role=%s" % _role)
	get_tree().quit(1)


func _finish() -> void:
	if _finished:
		return
	_finished = true
	print("NET SUMMARY role=%s assertions=%d failures=%d" % [_role, _assertions, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _check(condition: bool, description: String) -> void:
	_assertions += 1
	if condition:
		return
	_failures += 1
	print("NET FAIL [%s]: %s" % [_role, description])


func _wait_until(predicate: Callable, timeout_sec: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_sec * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if predicate.call():
			return true
		await get_tree().process_frame
	return bool(predicate.call())


func _wait_seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


# --- RPC barrier helpers ----------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func client_ready() -> void:
	if _role != "host":
		return
	_client_ready = true


@rpc("authority", "call_remote", "reliable")
func client_step(step: int) -> void:
	if _role != "client":
		return
	_client_steps.append(step)
	_step_received.emit()


@rpc("any_peer", "call_remote", "reliable")
func report_step(step: int, data: Dictionary) -> void:
	if _role != "host":
		return
	if multiplayer.get_remote_sender_id() != _client_id:
		return
	_reports.append({"step": step, "data": data})
	_report_received.emit()


func _host_step(step: int) -> Dictionary:
	client_step.rpc(step)
	while true:
		for index in range(_reports.size()):
			if int(_reports[index].get("step", 123456)) == step:
				var data: Dictionary = _reports[index].get("data", {})
				_reports.remove_at(index)
				return data
		await _report_received
	return {}


func _client_next_step() -> int:
	while _client_steps.is_empty():
		await _step_received
	return _client_steps.pop_front()


# --- Roles ------------------------------------------------------------------

func _run_host() -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, 4)
	_check(err == OK, "host creates ENet server")
	if err != OK:
		return
	multiplayer.multiplayer_peer = peer

	var connected := await _wait_until(func() -> bool: return multiplayer.get_peers().size() > 0, 10.0)
	_check(connected, "client connected to host")
	if not connected:
		return
	_client_id = multiplayer.get_peers()[0]
	print("[NET] host sees client %d" % _client_id)
	await _wait_seconds(0.25)

	await GameManager.start_match(&"demo_3d")
	var ready := await _wait_for_gameplay(8.0)
	_check(ready, "host loaded demo_3d with two players")
	if not ready:
		return
	var level := get_tree().current_scene as DemoLevel3D
	var host_player := level._get_player(1)
	var client_player := level._get_player(_client_id)
	_check(host_player != null, "host has its own player")
	_check(client_player != null, "host has the client's player")
	if host_player == null or client_player == null:
		return
	_check(host_player.get_multiplayer_authority() == 1, "host player authority is 1")
	_check(client_player.get_multiplayer_authority() == _client_id, "client player authority is client id")
	_check(host_player.camera.current, "host camera belongs to host player")
	_check(not client_player.camera.current, "client player camera is inactive on host")
	_check(host_player.current_weapon_index == 0, "host player starts with pistol")
	_check(client_player.current_weapon_index == 0, "client player copy starts with pistol")

	var client_ready_ok := await _wait_until(func() -> bool: return _client_ready, 8.0)
	_check(client_ready_ok, "client reported ready")
	if not client_ready_ok:
		return

	var direction := Vector3(0.0, 0.0, -1.0)
	var client_pistol := client_player.get_weapon(0)
	var client_shotgun := client_player.get_weapon(1)
	var host_pistol := host_player.get_weapon(0)

	# 1. Client fire request is accepted and its ammo syncs back.
	var data := await _host_step(STEP_FIRE_VALID)
	_check(int(data.get("ammo", -1)) == 11, "client observed pistol ammo 11 after firing")
	_check(client_pistol.current_ammo == 11, "host-side client pistol consumed one round")
	_check(host_pistol.current_ammo == 12, "client fire request does not consume host ammo")
	_check(host_player.current_weapon_index == 0, "host remains on pistol")

	# 2. Non-equipped slot and a backward direction are rejected.
	data = await _host_step(STEP_REJECT_SLOT)
	_check(client_pistol.current_ammo == 11, "non-equipped slot and backward fire requests are rejected")

	# 3. Two back-to-back requests only consume one round (server cooldown).
	client_pistol.current_ammo = 12
	client_pistol.is_reloading = false
	client_pistol._reload_time_remaining = 0.0
	client_pistol._next_fire_time_usec = 0
	level.broadcast_weapon_state(_client_id, 0, client_pistol.get_state())
	await _wait_seconds(0.2)
	data = await _host_step(STEP_COOLDOWN_TWO)
	_check(client_pistol.current_ammo == 11, "cooldown rejects the second rapid fire request")
	_check(int(data.get("ammo", -1)) == 11, "client observed one round consumed by rapid fire")

	# 4. Empty magazine is rejected.
	client_pistol.current_ammo = 0
	data = await _host_step(STEP_REJECT_EMPTY)
	_check(client_pistol.current_ammo == 0, "empty magazine fire request is rejected")
	client_pistol.current_ammo = 12
	client_pistol.is_reloading = false
	client_pistol._reload_time_remaining = 0.0
	client_pistol._next_fire_time_usec = 0
	level.broadcast_weapon_state(_client_id, 0, client_pistol.get_state())
	await _wait_seconds(0.2)

	# 5. Dead player is rejected.
	var client_max_hp := client_player.health.max_health
	client_player.health.set_health(0)
	data = await _host_step(STEP_REJECT_DEAD)
	_check(client_player.health.is_dead(), "host copy of client player stays dead after rejected request")
	_check(client_pistol.current_ammo == 12, "dead player fire request is rejected")
	client_player.health.setup(client_max_hp)
	await _wait_seconds(0.1)

	# 6. Requests outside PLAYING are rejected; direct server checks cover
	#    senders without a player and paused trees.
	GameManager.current_state = GameManager.GameState.MAIN_MENU
	data = await _host_step(STEP_REJECT_STATE)
	_check(client_pistol.current_ammo == 12, "non-PLAYING state rejects client fire request")
	level._process_fire_request(999999, 0, direction)
	_check(client_pistol.current_ammo == 12, "sender without a player is rejected")
	get_tree().paused = true
	level._process_fire_request(_client_id, 0, direction)
	_check(client_pistol.current_ammo == 12, "paused tree rejects fire requests")
	get_tree().paused = false
	GameManager.current_state = GameManager.GameState.PLAYING
	await _wait_seconds(0.1)

	# 7-8. Client reload request syncs state, blocks firing, and fills magazine.
	client_pistol.current_ammo = 11
	client_pistol.is_reloading = false
	client_pistol._reload_time_remaining = 0.0
	client_pistol._next_fire_time_usec = 0
	level.broadcast_weapon_state(_client_id, 0, client_pistol.get_state())
	await _wait_seconds(0.2)
	data = await _host_step(STEP_RELOAD_START)
	_check(bool(data.get("is_reloading", false)), "client observed reload start")
	_check(int(data.get("ammo", -1)) == 11, "fire during reload does not consume ammo on client")
	_check(client_pistol.is_reloading, "server copy is reloading after client request")
	_check(client_pistol.current_ammo == 11, "fire during reload does not consume server ammo")
	data = await _host_step(STEP_RELOAD_WAIT)
	var server_reload_done := await _wait_until(
		func() -> bool: return not client_pistol.is_reloading and client_pistol.current_ammo == 12,
		4.0
	)
	_check(server_reload_done, "server-side reload completes with a full magazine")
	_check(int(data.get("ammo", -1)) == 12 and not bool(data.get("is_reloading", true)),
		"client observed the completed reload with a full magazine")

	# 9-11. Weapon switches replicate to the server and keep per-slot ammo.
	data = await _host_step(STEP_SWITCH_SHOTGUN)
	_check(client_player.current_weapon_index == 1, "server copy switched to shotgun")
	_check(client_pistol.current_ammo == 12 and client_shotgun.current_ammo == 6,
		"shotgun switch preserves both magazines on server")
	_check(bool(data.get("visible_ok", false)), "client shows only the selected shotgun")
	_check(host_player.current_weapon_index == 0, "client switch does not affect host weapon")

	data = await _host_step(STEP_SHOTGUN_FIRE)
	_check(client_player.current_weapon_index == 1, "client remains on shotgun for its fire request")
	_check(client_shotgun.current_ammo == 5, "server copy of shotgun consumed one shell")
	_check(client_pistol.current_ammo == 12, "pistol stays loaded during shotgun fire")
	_check(int(data.get("ammo", -1)) == 5, "client observed shotgun ammo 5")

	data = await _host_step(STEP_SWITCH_PISTOL)
	_check(client_player.current_weapon_index == 0, "server copy switched back to pistol")
	_check(client_shotgun.current_ammo == 5, "shotgun magazine persisted on server")
	_check(client_pistol.current_ammo == 12, "pistol magazine persisted on server")
	_check(bool(data.get("visible_ok", false)), "client shows only the selected pistol")
	_check(bool(data.get("persisted", false)), "client preserved both magazines across switches")

	# 12-13. Enemy damage and projectile effects replicate from host to client.
	level.enemy.get_node("HealthComponent").setup(100)
	host_pistol.current_ammo = 12
	host_pistol._next_fire_time_usec = 0
	host_player._next_local_fire_time_usec = 0
	host_player.rotation = Vector3.ZERO
	var expected_enemy_health := 100 - maxi(
		1,
		roundi(float(host_pistol.stats.damage) * host_player.damage_multiplier)
	)
	var host_effects := {"count": -1, "projectile": false, "flash": false}
	level.shot_effects_shown.connect(
		func(_peer_id: int, _weapon_index: int, projectile_count: int) -> void:
			host_effects["count"] = projectile_count
			host_effects["projectile"] = not get_tree().get_nodes_in_group(
				&"paper_projectile"
			).is_empty()
			host_effects["flash"] = not get_tree().get_nodes_in_group(&"muzzle_flash").is_empty()
	)
	data = await _host_step(STEP_ARM_EFFECTS)
	_check(bool(data.get("armed", false)), "client armed effect listener and enemy health")
	var shot_origin := host_player.camera.global_position
	var shot_direction := (level.enemy.global_position - shot_origin).normalized()
	host_player.rotation.y = atan2(-shot_direction.x, -shot_direction.z)
	level.submit_fire_request(0, shot_direction)
	_check(int(host_effects["count"]) == 1, "host sees its own shot effect exactly once")
	_check(
		bool(host_effects["projectile"]) and bool(host_effects["flash"]),
		"host creates a paper projectile and muzzle flash locally"
	)
	var projectile_hit: bool = await _wait_until(
		func() -> bool: return _health_of(level.enemy) == expected_enemy_health,
		2.0
	)
	_check(projectile_hit, "host applies damage when its projectile hits")
	_check(host_pistol.current_ammo == 11, "host pistol consumed one round")
	data = await _host_step(STEP_VERIFY_EFFECTS)
	_check(
		int(data.get("enemy_health", -1)) == expected_enemy_health,
		"client enemy received one replicated projectile hit"
	)
	_check(int(data.get("count", -1)) == 1, "client received the shot effect once")
	_check(bool(data.get("projectile", false)) and bool(data.get("flash", false)),
		"client created the paper projectile and world muzzle flash")

	# 14. Death and respawn replicate across peers; only the dead peer spectates.
	level._apply_player_damage.rpc(_client_id, 999)
	var client_dead_on_host := await _wait_until(
		func() -> bool: return client_player.health.is_dead(),
		2.0
	)
	_check(client_dead_on_host, "client death replicated to the host")
	_check(host_player.camera.current, "host first-person camera stays active when the client dies")
	_check(not level.spectator_camera.current,
		"host does not enter spectator mode when the client dies")
	data = await _host_step(STEP_VERIFY_RESPAWN)
	var server_respawned := await _wait_until(
		func() -> bool:
			return not client_player.health.is_dead() \
				and client_player.position.distance_to(SPAWN_POINT) < 0.6,
		5.0
	)
	_check(server_respawned, "server copy of client respawned at the spawn point")
	_check(client_player.health.current_health == client_player.health.max_health,
		"server copy of client has full health after respawn")
	_check(int(data.get("health", 0)) > 0, "client player has health after respawn")
	_check(bool(data.get("at_spawn", false)), "client player respawned at the spawn point")

	# Stop the client and finish.
	await _host_step(STEP_STOP)


func _run_client() -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client("127.0.0.1", PORT)
	_check(err == OK, "client creates ENet client")
	if err != OK:
		return
	multiplayer.multiplayer_peer = peer
	var connected := await _wait_until(
		func() -> bool: return not multiplayer.is_server() and multiplayer.get_unique_id() > 1,
		10.0
	)
	_check(connected, "client obtained a peer id")
	if not connected:
		return
	print("[NET] client connected id=%d" % multiplayer.get_unique_id())

	var ready := await _wait_for_gameplay(10.0)
	_check(ready, "client loaded demo_3d with two players")
	if not ready:
		return
	var level := get_tree().current_scene as DemoLevel3D
	var local_id := multiplayer.get_unique_id()
	var client_player := level._get_player(local_id)
	var host_player := level._get_player(1)
	_check(client_player != null, "client has its own player")
	_check(host_player != null, "client sees the host player")
	if client_player == null or host_player == null:
		return
	_check(host_player.get_multiplayer_authority() == 1, "client sees host authority 1")
	_check(client_player.get_multiplayer_authority() == local_id, "client player authority is local id")
	_check(client_player.camera.current, "client camera belongs to client player")
	_check(not host_player.camera.current, "host player camera is inactive on client")
	_check(level.players_root.get_child_count() == 2, "client has exactly two player copies")

	client_ready.rpc_id(1)
	while true:
		var step := await _client_next_step()
		if step == STEP_STOP:
			report_step.rpc_id(1, STEP_STOP, {"done": true})
			break
		var data := await _client_execute_step(level, client_player, step)
		report_step.rpc_id(1, step, data)


func _client_execute_step(level: DemoLevel3D, player: Player3D, step: int) -> Dictionary:
	var direction := Vector3(0.0, 0.0, -1.0)
	var pistol := player.get_weapon(0)
	var shotgun := player.get_weapon(1)
	match step:
		STEP_FIRE_VALID:
			level.submit_fire_request(0, direction)
			await _wait_until(func() -> bool: return pistol.current_ammo == 11, 1.5)
			_check(pistol.current_ammo == 11, "client pistol ammo synced to 11 after its fire")
			return {"ammo": pistol.current_ammo}
		STEP_REJECT_SLOT:
			level.request_fire.rpc_id(1, 2, direction)
			# Client yaw is zero, so this points straight backwards.
			level.request_fire.rpc_id(1, 0, Vector3(0.0, 0.0, 1.0))
			await _wait_seconds(0.25)
			_check(pistol.current_ammo == 11, "client ammo unchanged by rejected slot/direction requests")
			return {"ammo": pistol.current_ammo}
		STEP_COOLDOWN_TWO:
			await _wait_until(func() -> bool: return pistol.current_ammo == 12, 1.0)
			level.request_fire.rpc_id(1, 0, direction)
			level.request_fire.rpc_id(1, 0, direction)
			await _wait_until(func() -> bool: return pistol.current_ammo == 11, 1.0)
			await _wait_seconds(0.1)
			_check(pistol.current_ammo == 11, "client sees only one round consumed by rapid fire")
			return {"ammo": pistol.current_ammo}
		STEP_REJECT_EMPTY:
			await _wait_until(func() -> bool: return pistol.current_ammo == 12, 1.0)
			level.request_fire.rpc_id(1, 0, direction)
			await _wait_seconds(0.25)
			return {"ammo": pistol.current_ammo}
		STEP_REJECT_DEAD:
			level.request_fire.rpc_id(1, 0, direction)
			await _wait_seconds(0.25)
			return {"ammo": pistol.current_ammo}
		STEP_REJECT_STATE:
			level.request_fire.rpc_id(1, 0, direction)
			await _wait_seconds(0.25)
			return {"ammo": pistol.current_ammo}
		STEP_RELOAD_START:
			level.submit_reload_request(0)
			var started := await _wait_until(func() -> bool: return pistol.is_reloading, 1.5)
			_check(started, "client saw reload start synced from server")
			level.request_fire.rpc_id(1, 0, direction)
			await _wait_seconds(0.25)
			_check(pistol.is_reloading, "client still reloading during rejected fire")
			_check(pistol.current_ammo == 11, "client still has 11 rounds during reload")
			return {"is_reloading": pistol.is_reloading, "ammo": pistol.current_ammo}
		STEP_RELOAD_WAIT:
			var finished := await _wait_until(
				func() -> bool: return not pistol.is_reloading and pistol.current_ammo == 12,
				4.0
			)
			_check(finished, "client reload completed with a full magazine")
			return {"is_reloading": pistol.is_reloading, "ammo": pistol.current_ammo}
		STEP_SWITCH_SHOTGUN:
			var selected := player.select_weapon(1)
			_check(selected, "client selects the shotgun locally")
			level.submit_weapon_switch(1)
			await _wait_seconds(0.3)
			var visible_ok := not pistol.visible and shotgun.visible and not player.get_weapon(2).visible
			_check(player.current_weapon_index == 1, "client current weapon is shotgun")
			_check(visible_ok, "client shows only the shotgun")
			_check(pistol.current_ammo == 12 and shotgun.current_ammo == 6,
				"client magazines unchanged by switch")
			return {
				"visible_ok": visible_ok,
				"index": player.current_weapon_index,
				"pistol_ammo": pistol.current_ammo,
				"shotgun_ammo": shotgun.current_ammo,
			}
		STEP_SHOTGUN_FIRE:
			level.submit_fire_request(1, direction)
			await _wait_until(func() -> bool: return shotgun.current_ammo == 5, 1.5)
			_check(shotgun.current_ammo == 5, "client shotgun ammo synced to 5 after firing")
			_check(pistol.current_ammo == 12, "client pistol ammo unchanged by shotgun fire")
			return {"ammo": shotgun.current_ammo, "pistol_ammo": pistol.current_ammo}
		STEP_SWITCH_PISTOL:
			var selected := player.select_weapon(0)
			_check(selected, "client selects the pistol locally")
			level.submit_weapon_switch(0)
			await _wait_seconds(0.3)
			var visible_ok := pistol.visible and not shotgun.visible and not player.get_weapon(2).visible
			var persisted := pistol.current_ammo == 12 and shotgun.current_ammo == 5
			_check(player.current_weapon_index == 0, "client current weapon is pistol")
			_check(visible_ok, "client shows only the pistol")
			_check(persisted, "client preserves shotgun and pistol magazines")
			return {"visible_ok": visible_ok, "persisted": persisted}
		STEP_ARM_EFFECTS:
			level.enemy.get_node("HealthComponent").setup(100)
			_effects = {"count": -1, "projectile": false, "flash": false}
			if not _effects_signals_connected:
				_effects_signals_connected = true
				level.shot_effects_shown.connect(_on_client_shot_effects)
			return {"armed": true}
		STEP_VERIFY_EFFECTS:
			var expected_enemy_health := 100 - maxi(
				1,
				roundi(float(pistol.stats.damage) * player.damage_multiplier)
			)
			var got_effects := await _wait_until(
				func() -> bool:
					return int(_effects["count"]) != -1 \
						and _health_of(level.enemy) == expected_enemy_health,
				2.5
			)
			_check(got_effects, "client received replicated damage and shot effects")
			_check(
				_health_of(level.enemy) == expected_enemy_health,
				"client enemy received one replicated projectile hit"
			)
			_check(int(_effects["count"]) == 1, "client received exactly one projectile effect")
			_check(bool(_effects["projectile"]) and bool(_effects["flash"]),
				"client created paper projectile and world muzzle flash")
			return {
				"enemy_health": _health_of(level.enemy),
				"count": _effects["count"],
				"projectile": _effects["projectile"],
				"flash": _effects["flash"],
			}
		STEP_VERIFY_RESPAWN:
			var spectating := await _wait_until(
				func() -> bool:
					return player.health.is_dead() \
						and level.spectator_camera != null \
						and level.spectator_camera.current \
						and not player.camera.current,
				2.0
			)
			_check(spectating, "client switches to the overhead spectator camera on death")
			if spectating:
				_check(level.spectator_camera.global_position.y > 10.0,
					"client spectator camera is above the level")
			var respawned := await _wait_until(
				func() -> bool:
					return not player.health.is_dead() \
						and player.health.current_health == player.health.max_health \
						and player.position.distance_to(SPAWN_POINT) < 0.6,
				6.0
			)
			_check(respawned, "client respawned at the spawn point with full health")
			_check(player.camera.current, "client first-person camera restored after respawn")
			_check(not level.spectator_camera.current,
				"client spectator camera disabled after respawn")
			return {
				"health": player.health.current_health,
				"at_spawn": player.position.distance_to(SPAWN_POINT) < 0.6,
				"position": player.position,
			}
	return {}


func _on_client_shot_effects(
	_peer_id: int,
	_weapon_index: int,
	projectile_count: int
) -> void:
	_effects["count"] = projectile_count
	_effects["projectile"] = not get_tree().get_nodes_in_group(&"paper_projectile").is_empty()
	_effects["flash"] = not get_tree().get_nodes_in_group(&"muzzle_flash").is_empty()


func _wait_for_gameplay(timeout_sec: float) -> bool:
	return await _wait_until(
		func() -> bool:
			var scene := get_tree().current_scene
			if not (scene is DemoLevel3D):
				return false
			var level := scene as DemoLevel3D
			return (
				GameManager.current_state == GameManager.GameState.PLAYING
				and level.players_root != null
				and level.players_root.get_child_count() == 2
				and level._local_player != null
			),
		timeout_sec
	)


func _health_of(node: Node) -> int:
	var health := node.get_node_or_null("HealthComponent") as HealthComponent
	return health.current_health if health != null else -1
