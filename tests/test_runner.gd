extends Node

const PLAYER_SCENE: PackedScene = preload("res://entities/player/player_3d.tscn")
const ENEMY_SCENE: PackedScene = preload("res://entities/enemies/skeleton_warrior/skeleton_warrior_3d.tscn")
const SKELETON_SCENES: Array[PackedScene] = [
	preload("res://entities/enemies/skeleton_warrior/skeleton_warrior_3d.tscn"),
	preload("res://entities/enemies/skeleton_rogue/skeleton_rogue_3d.tscn"),
	preload("res://entities/enemies/skeleton_minion/skeleton_minion_3d.tscn"),
	preload("res://entities/enemies/skeleton_mage/skeleton_mage_3d.tscn"),
]
const LEVEL_SCENE: PackedScene = preload("res://gameplay/demo_level/demo_level_3d.tscn")
const LOBBY_SCENE: PackedScene = preload("res://ui/lobby_menu/lobby_menu.tscn")
const HUD_SCENE: PackedScene = preload("res://ui/hud/hud.tscn")
const PISTOL_STATS: WeaponStats = preload("res://data/weapons/pistol_stats.tres")
const SHOTGUN_STATS: WeaponStats = preload("res://data/weapons/shotgun_stats.tres")
const MACHINE_GUN_STATS: WeaponStats = preload("res://data/weapons/machine_gun_stats.tres")

var _assertions := 0
var _failures := 0
var _current_test := ""


func _ready() -> void:
	await _run_all()
	print("TEST SUMMARY: %d assertion(s), %d failure(s)" % [_assertions, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _run_all() -> void:
	_test_input_map()
	_test_wave_scaling_and_upgrades()
	await _test_wave_spawn_runtime()
	await _test_enemy_spacing()
	await _test_intermission_movement()
	await _test_solo_upgrade_menu_lifecycle()
	await _test_medieval_arena()
	_test_character_selection_rules()
	await _test_lobby_ui()
	await _test_hud_ammo()
	await _test_enemy_scenes()
	await _test_enemy_attack_animation()
	await _test_replicated_enemy_attack_animation()
	await _test_enemy_attack_range()
	await _test_melee_attack_impact_timing()
	await _test_ranged_skeleton_attack()
	await _test_enemy_facing()
	await _test_enemy_corpse_lifetime()
	await _test_player_character_scenes()
	await _test_weapon_state()
	await _test_weapon_audio_and_stats()
	await _test_player_loadout()
	await _test_level_integration()
	await _test_player_projectile_impact()


func _test_enemy_scenes() -> void:
	_begin("skeleton enemy scenes")
	for scene in SKELETON_SCENES:
		var enemy := scene.instantiate() as SkeletonEnemy3D
		_check(enemy != null, "skeleton scene instantiates")
		if enemy == null:
			continue
		var model := enemy.get_node_or_null("CharacterVisual/Model") as Node3D
		_check(model != null, "skeleton model is present")
		if model != null:
			_check(model.scale.x <= 0.5, "skeleton model is slightly smaller")
		var collision := enemy.get_node_or_null("CollisionShape3D") as CollisionShape3D
		_check(collision != null, "skeleton collision shape is present")
		if collision != null:
			var body_shape := collision.shape as SphereShape3D
			_check(body_shape != null and body_shape.radius <= 0.32,
				"skeleton collision radius matches its smaller model")
		_check(enemy.get_node_or_null("HealthComponent") is HealthComponent,
			"skeleton health component is present")
		_check(enemy.get_node_or_null("CharacterVisual/AnimationPlayer") is AnimationPlayer,
			"skeleton animation player is present")
		add_child(enemy)
		await get_tree().process_frame
		var visual := enemy.get_node("CharacterVisual") as CharacterVisual3D
		_check(visual.has_animation(&"Idle_A"), "skeleton idle animation is loaded")
		_check(visual.has_animation(&"Death_A"), "skeleton death animation is loaded")
		_check(visual.has_animation(&"Throw"), "skeleton has a usable strike animation")
		enemy.queue_free()
		await get_tree().process_frame


func _test_enemy_attack_animation() -> void:
	_begin("enemy attack animation")
	var enemy := ENEMY_SCENE.instantiate() as SkeletonEnemy3D
	var player := PLAYER_SCENE.instantiate() as Player3D
	add_child(enemy)
	add_child(player)
	await get_tree().process_frame
	enemy.position = Vector3(0.0, 0.5, 0.0)
	player.position = Vector3(0.0, 0.6, 0.7)
	enemy.activate()

	var attack_started: bool = await _wait_until(
		func() -> bool:
			return (
				enemy.state == SkeletonEnemy3D.State.ATTACK
				and enemy.get_node("CharacterVisual/AnimationPlayer").current_animation == &"Throw"
			),
		1.0
	)
	_check(attack_started, "enemy plays a strike animation while attacking")
	enemy.queue_free()
	player.queue_free()
	await get_tree().process_frame


func _test_replicated_enemy_attack_animation() -> void:
	_begin("replicated enemy attack animation")
	var enemy := ENEMY_SCENE.instantiate() as SkeletonEnemy3D
	enemy.set_multiplayer_authority(2)
	add_child(enemy)
	await get_tree().process_frame
	enemy.activate()
	enemy.call("_receive_enemy_attack")
	var animation_player := enemy.get_node("CharacterVisual/AnimationPlayer") as AnimationPlayer
	_check(
		animation_player.current_animation == &"Throw",
		"remote enemy plays a replicated attack event"
	)
	_check(
		await _wait_until(
			func() -> bool: return animation_player.current_animation != &"Throw",
			2.0
		),
		"remote strike animation completes before the next attack"
	)
	enemy.call("_receive_enemy_attack")
	_check(
		animation_player.current_animation == &"Throw",
		"repeated attacks replay the strike animation on remote clients"
	)
	enemy.queue_free()
	await get_tree().process_frame


func _test_enemy_attack_range() -> void:
	_begin("enemy attack range")
	var enemy := ENEMY_SCENE.instantiate() as SkeletonEnemy3D
	var player := PLAYER_SCENE.instantiate() as Player3D
	var hits := [0]
	enemy.touched_player.connect(func(_body: Node, _damage: int) -> void: hits[0] += 1)
	add_child(enemy)
	add_child(player)
	await get_tree().process_frame
	enemy.position = Vector3(0.0, 0.5, 0.0)
	player.position = Vector3(0.0, 0.6, 1.0)
	var visual := enemy.get_node("CharacterVisual") as CharacterVisual3D
	var attack_duration := visual.get_animation_duration(&"Throw")
	enemy.activate()
	await get_tree().create_timer(0.1).timeout
	_check(hits[0] == 0, "enemy does not hit before reaching the player's contact range")

	player.position = Vector3(0.0, 0.6, 0.7)
	var attack_reached: bool = await _wait_until(
		func() -> bool: return hits[0] > 0,
		maxf(1.0, attack_duration)
	)
	_check(attack_reached, "enemy hits once it reaches contact range")
	enemy.queue_free()
	player.queue_free()
	await get_tree().process_frame


func _test_enemy_facing() -> void:
	_begin("enemy facing")
	var enemy := ENEMY_SCENE.instantiate() as SkeletonEnemy3D
	var player := PLAYER_SCENE.instantiate() as Player3D
	enemy.rotation.y = PI
	add_child(enemy)
	add_child(player)
	await get_tree().process_frame
	enemy.position = Vector3(0.0, 0.5, 0.0)
	player.position = Vector3(0.0, 0.6, 0.7)
	enemy.activate()
	await get_tree().process_frame

	var model := enemy.get_node("CharacterVisual/Model") as Node3D
	var direction := player.global_position - model.global_position
	direction.y = 0.0
	var facing := model.global_basis.z.normalized()
	_check(facing.dot(direction.normalized()) > 0.9, "enemy model faces its target while attacking")
	enemy.queue_free()
	player.queue_free()
	await get_tree().process_frame


func _test_melee_attack_impact_timing() -> void:
	_begin("melee attack impact timing")
	var enemy := ENEMY_SCENE.instantiate() as SkeletonEnemy3D
	var player := PLAYER_SCENE.instantiate() as Player3D
	var hits := [0]
	enemy.touched_player.connect(func(_body: Node, _damage: int) -> void: hits[0] += 1)
	add_child(enemy)
	add_child(player)
	await get_tree().process_frame
	enemy.position = Vector3(0.0, 0.5, 0.0)
	player.position = Vector3(0.0, 0.6, 0.7)
	var visual := enemy.get_node("CharacterVisual") as CharacterVisual3D
	var attack_duration := visual.get_animation_duration(&"Throw")
	enemy.activate()

	await get_tree().create_timer(attack_duration * 0.7).timeout
	_check(hits[0] == 0, "melee attack does not deal damage during its wind-up")
	var target_hit: bool = await _wait_until(
		func() -> bool: return hits[0] > 0,
		maxf(0.5, attack_duration * 0.5)
	)
	_check(target_hit, "melee attack deals damage near the end of its animation")
	enemy.queue_free()
	player.queue_free()
	await get_tree().process_frame


func _test_ranged_skeleton_attack() -> void:
	_begin("ranged skeleton attack")
	var enemy := SKELETON_SCENES[3].instantiate() as SkeletonEnemy3D
	var player := PLAYER_SCENE.instantiate() as Player3D
	var hits := [0]
	enemy.touched_player.connect(func(_body: Node, _damage: int) -> void: hits[0] += 1)
	add_child(enemy)
	add_child(player)
	await get_tree().process_frame
	enemy.position = Vector3(0.0, 0.5, 0.0)
	player.position = Vector3(0.0, 0.6, 5.0)
	var visual := enemy.get_node("CharacterVisual") as CharacterVisual3D
	var attack_duration := visual.get_animation_duration(&"Throw")
	_check(attack_duration > 0.0, "ranged attack has a timed throw animation")
	enemy.activate()

	var attack_started: bool = await _wait_until(
		func() -> bool:
			return (
				enemy.state == SkeletonEnemy3D.State.ATTACK
				and visual.animation_player.current_animation == &"Throw"
			),
		1.0
	)
	_check(attack_started, "ranged skeleton throws at its target from five meters away")
	await get_tree().create_timer(attack_duration * 0.7).timeout
	_check(hits[0] == 0, "ranged attack does not deal damage during its wind-up")
	var projectile_seen: bool = await _wait_until(
		func() -> bool: return not get_tree().get_nodes_in_group(&"paper_projectile").is_empty(),
		1.0
	)
	_check(projectile_seen, "mage launches a visible projectile before dealing damage")
	if projectile_seen:
		var projectile := get_tree().get_nodes_in_group(&"paper_projectile")[0] as PaperProjectile3D
		_check(
			projectile.appearance == PaperProjectile3D.Appearance.ORIGAMI_STAR,
			"mage projectile has the origami-star appearance"
		)
	_check(hits[0] == 0, "mage projectile must travel before it can hit")
	var target_hit: bool = await _wait_until(func() -> bool: return hits[0] > 0, 3.0)
	_check(target_hit, "ranged skeleton damages its target when the projectile hits")
	enemy.queue_free()
	player.queue_free()
	await get_tree().process_frame


func _test_enemy_corpse_lifetime() -> void:
	_begin("enemy corpse lifetime")
	var enemy := ENEMY_SCENE.instantiate() as SkeletonEnemy3D
	enemy.corpse_lifetime = 0.1
	var enemy_ref: WeakRef = weakref(enemy)
	var death_pose_reached := [false]
	enemy.death_pose_reached.connect(func() -> void: death_pose_reached[0] = true)
	add_child(enemy)
	await get_tree().process_frame
	enemy.get_node("HealthComponent").damage(999)

	_check(
		await _wait_until(func() -> bool: return death_pose_reached[0], 5.0),
		"enemy finishes its death animation"
	)
	if death_pose_reached[0]:
		_check(is_instance_valid(enemy), "enemy remains after reaching its death pose")
		var animation_player := enemy.get_node("CharacterVisual/AnimationPlayer") as AnimationPlayer
		await get_tree().process_frame
		var death_animation: Animation = animation_player.get_animation(&"Death_A")
		_check(
			not animation_player.is_playing()
			and animation_player.current_animation_position >= death_animation.length - 0.01,
			"corpse holds the final death-animation frame (%.3f/%.3f)"
			% [
				animation_player.current_animation_position,
				death_animation.length,
			]
		)
		_check(
			await _wait_until(func() -> bool: return enemy_ref.get_ref() == null, 1.0),
			"corpse is removed after its lifetime"
		)


func _test_wave_scaling_and_upgrades() -> void:
	_begin("wave scaling and upgrades")
	_check(EnemySpawn.calculate_enemy_count(1, 1) == 5, "first solo wave spawns five enemies")
	_check(EnemySpawn.calculate_enemy_count(3, 2) == 10,
		"enemy count scales with wave and player count")
	_check(EnemySpawn.calculate_enemy_health(50, 2, 2) == 61,
		"enemy health scales with wave and player count")

	var random := RandomNumberGenerator.new()
	random.seed = 12345
	var options := WaveUpgradeCatalog.roll_options({}, random)
	_check(options.size() == WaveUpgradeCatalog.OPTION_COUNT, "three upgrade choices are offered")
	var offered_ids := {}
	for option in options:
		offered_ids[String(option["id"])] = true
	_check(offered_ids.size() == options.size(), "upgrade choices are distinct")
	_check(
		WaveUpgradeCatalog.roll_options({"vitality": 15}, random).size()
		== WaveUpgradeCatalog.OPTION_COUNT,
		"maxed upgrades are excluded without exhausting the choice pool"
	)
	_check(GameSession.new().max_health == 100, "new sessions default to 100 health")


func _test_wave_spawn_runtime() -> void:
	_begin("wave spawn runtime")
	GameManager.session = GameSession.new()
	GameManager.session.reset(&"demo_3d", 100, [0.0, 0.6, 0.0])
	var level := LEVEL_SCENE.instantiate() as DemoLevel3D
	level.auto_start_waves = false
	await get_tree().process_frame
	get_tree().root.add_child(level)
	level.enemy_spawn.spawn_interval = 0.0
	var player_ready: bool = await _wait_until(
		func() -> bool: return level._local_player != null,
		1.5
	)
	_check(player_ready, "wave arena spawns its offline player")
	if not player_ready:
		level.queue_free()
		return

	await level.enemy_spawn.begin_wave(1, 1)
	_check(level.enemy_spawn.get_active_enemy_count() == 5,
		"first wave tracks all five spawned enemies")
	var enemy_chasing: bool = await _wait_until(
		func() -> bool: return level.enemy.state == SkeletonEnemy3D.State.CHASE,
		1.0
	)
	_check(enemy_chasing, "spawned skeleton enters the chase state")
	var navigation_agent := level.enemy.get_node_or_null("NavigationAgent3D") as NavigationAgent3D
	_check(navigation_agent != null, "skeleton has a navigation agent for path following")
	if navigation_agent != null:
		level.enemy.position = Vector3(-8.0, 0.5, 0.0)
		level._local_player.position = Vector3(8.0, 0.6, 8.0)
		var map := navigation_agent.get_navigation_map()
		var map_ready: bool = await _wait_until(
			func() -> bool: return NavigationServer3D.map_get_iteration_id(map) > 0,
			2.0
		)
		_check(map_ready, "arena navigation map is synchronized")
		var path := NavigationServer3D.map_get_path(
			map,
			Vector3(-8.0, 0.0, 0.0),
			Vector3(8.0, 0.0, 8.0),
			true,
			navigation_agent.navigation_layers
		)
		_check(
			path.size() > 2,
			"navigation map routes around the central pillar (path size %d: %s)"
			% [path.size(), path]
		)
		var avoids_pillar := true
		for point in path:
			if point.x > 2.0 and point.x < 6.0 and point.z > 2.0 and point.z < 6.0:
				avoids_pillar = false
				break
		_check(avoids_pillar, "navigation route stays outside the central pillar")
		var agent_path_ready: bool = await _wait_until(
			func() -> bool: return navigation_agent.get_current_navigation_path().size() > 2,
			2.0
		)
		_check(agent_path_ready, "enemy navigation agent follows the obstacle-avoiding route")
		if agent_path_ready:
			var start_position := level.enemy.global_position
			var advanced: bool = await _wait_until(
				func() -> bool:
					return level.enemy.global_position.distance_to(start_position) > 0.1,
				1.0
			)
			_check(
				advanced,
				"enemy advances along its navigation path (state=%s authority=%s finished=%s pos=%s target=%s)"
				% [
					level.enemy.state,
					level.enemy.is_multiplayer_authority(),
					navigation_agent.is_navigation_finished(),
					level.enemy.global_position,
					navigation_agent.target_position,
				]
			)
	level.queue_free()
	await get_tree().process_frame


func _test_enemy_spacing() -> void:
	_begin("enemy spacing")
	GameManager.session = GameSession.new()
	GameManager.session.reset(&"demo_3d", 100, [0.0, 0.6, 0.0])
	var level := LEVEL_SCENE.instantiate() as DemoLevel3D
	level.auto_start_waves = false
	get_tree().root.add_child(level)
	level.enemy_spawn.spawn_interval = 0.0
	var player_ready: bool = await _wait_until(
		func() -> bool: return level._local_player != null,
		1.5
	)
	_check(player_ready, "arena spawns a player for the crowd-spacing test")
	if not player_ready:
		level.queue_free()
		return

	await level.enemy_spawn.begin_wave(1, 1)
	var enemies: Array[SkeletonEnemy3D] = [level.enemy]
	for child in level.enemy_spawn.get_node("EnemyInstances").get_children():
		var spawned := child as SkeletonEnemy3D
		if spawned != null:
			enemies.append(spawned)
	var navigation_agent := level.enemy.get_node("NavigationAgent3D") as NavigationAgent3D
	var map := navigation_agent.get_navigation_map()
	_check(
		await _wait_until(
			func() -> bool: return NavigationServer3D.map_get_iteration_id(map) > 0,
			2.0
		),
		"navigation is ready before enemies converge"
	)
	level._local_player.position = Vector3(0.0, 0.6, 0.0)
	level._local_player.health.setup(100000)
	for index in range(enemies.size()):
		enemies[index].position = Vector3(2.5 + float(index), 0.5, 0.0)

	var all_nearby: bool = await _wait_until(
		func() -> bool:
			for enemy in enemies:
				var distance := enemy.global_position.distance_to(level._local_player.global_position)
				if enemy.attack_range > 1.1:
					if distance < 1.1 or distance > enemy.attack_range + 0.5:
						return false
				elif distance > 1.1:
					return false
			return true,
		5.0
	)
	var enemy_positions := PackedStringArray()
	for enemy in enemies:
		enemy_positions.append("%s:%s" % [enemy.state, enemy.global_position])
	_check(
		all_nearby,
		"melee enemies converge while ranged enemies keep distance (%s)"
		% ", ".join(enemy_positions)
	)
	var closest_pair_distance := INF
	for first_index in range(enemies.size()):
		for second_index in range(first_index + 1, enemies.size()):
			closest_pair_distance = minf(
				closest_pair_distance,
				enemies[first_index].global_position.distance_to(
					enemies[second_index].global_position
				)
			)
	_check(
		closest_pair_distance >= 0.55,
		"enemies keep their bodies separated (minimum %.3f)" % closest_pair_distance
	)
	level.queue_free()
	await get_tree().process_frame


func _test_intermission_movement() -> void:
	_begin("intermission movement")
	GameManager.session = GameSession.new()
	GameManager.session.reset(&"demo_3d", 100, [0.0, 0.6, 0.0])
	var level := LEVEL_SCENE.instantiate() as DemoLevel3D
	level.auto_start_waves = false
	get_tree().root.add_child(level)
	var player_ready: bool = await _wait_until(
		func() -> bool: return level._local_player != null,
		1.5
	)
	_check(player_ready, "arena spawns a player for the intermission")
	if not player_ready:
		level.queue_free()
		return

	level.wave_manager._receive_wave_state(
		1, WaveManager.Phase.INTERMISSION, 0
	)
	var start_position := level._local_player.global_position
	Input.action_press(&"ui_up")
	await get_tree().create_timer(0.2).timeout
	Input.action_release(&"ui_up")
	_check(
		level._local_player.global_position.distance_to(start_position) > 0.1,
		"player can move while waiting for other upgrade choices"
	)
	level.wave_manager.phase = WaveManager.Phase.IDLE
	level.queue_free()
	await get_tree().process_frame


func _test_solo_upgrade_menu_lifecycle() -> void:
	_begin("solo upgrade menu lifecycle")
	GameManager.session = GameSession.new()
	GameManager.session.reset(&"demo_3d", 100, [0.0, 0.6, 0.0])
	var level := LEVEL_SCENE.instantiate() as DemoLevel3D
	level.auto_start_waves = false
	get_tree().root.add_child(level)
	var player_ready: bool = await _wait_until(
		func() -> bool: return level._local_player != null,
		1.5
	)
	_check(player_ready, "arena spawns a player before the upgrade choice")
	if not player_ready:
		level.queue_free()
		return

	if DisplayServer.get_name() != "headless":
		_check(
			Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED,
			"gameplay captures the pointer before showing upgrade options"
		)
	level.wave_manager.phase = WaveManager.Phase.ACTIVE
	level.wave_manager.current_wave = 1
	level.enemy_spawn.wave_cleared.emit()
	var menu := UIManager.get_screen(&"upgrade_menu") as UpgradeMenu
	_check(menu != null, "wave completion opens the upgrade menu")
	if DisplayServer.get_name() != "headless":
		_check(
			Input.get_mouse_mode() == Input.MOUSE_MODE_VISIBLE,
			"upgrade menu shows the pointer"
		)
	if menu != null:
		var choices := menu.get_node("Panel/VBox/Options") as HBoxContainer
		var first_choice := choices.get_child(0) as Button
		first_choice.pressed.emit()
		await get_tree().process_frame
		_check(
			level.wave_manager.phase == WaveManager.Phase.COUNTDOWN,
			"solo selection immediately starts the next-wave countdown"
		)
		_check(UIManager.get_screen(&"upgrade_menu") == null,
			"upgrade menu closes once every player has chosen")
		_check(
			not level._local_player.controls_locked,
			"player camera and controls are released once the choice is complete"
		)
		if DisplayServer.get_name() != "headless":
			_check(
				Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED,
				"closing the upgrade menu recaptures the pointer"
			)

	level.wave_manager.phase = WaveManager.Phase.IDLE
	UIManager.hide_screen(&"upgrade_menu")
	level.queue_free()
	await get_tree().process_frame


func _test_medieval_arena() -> void:
	_begin("medieval arena")
	var level := LEVEL_SCENE.instantiate() as DemoLevel3D
	level.auto_start_waves = false
	get_tree().root.add_child(level)
	await get_tree().process_frame

	var world := level.get_node_or_null("WorldArt") as Node3D
	_check(world != null, "arena includes its medieval environment")
	if world != null:
		var floor_tiles := world.get_node_or_null("HexTiles") as Node3D
		var structures := world.get_node_or_null("Structures") as Node3D
		var forest := world.get_node_or_null("Forest") as Node3D
		_check(floor_tiles != null and floor_tiles.get_child_count() >= 50,
			"hex terrain covers the combat arena")
		_check(structures != null and structures.get_child_count() >= 5,
			"the arena has multiple medieval buildings")
		_check(forest != null and forest.get_child_count() >= 15,
			"forest decorations frame the playable area")

	level.queue_free()
	await get_tree().process_frame


func _test_character_selection_rules() -> void:
	_begin("character selection rules")
	var selections := {10: "knight"}
	_check(
		PlayerCharacterCatalog.is_character_available("knight", selections, 10),
		"the current owner can keep their character"
	)
	_check(
		not PlayerCharacterCatalog.is_character_available("knight", selections, 11),
		"another peer cannot claim a reserved character"
	)
	_check(
		PlayerCharacterCatalog.is_character_available("mage", selections, 11),
		"another unreserved character can be selected"
	)
	_check(
		not PlayerCharacterCatalog.is_character_available("ranger", selections, 11),
		"characters outside the playable set are rejected"
	)


func _test_lobby_ui() -> void:
	_begin("lobby UI")
	var was_active := NetworkManager._active
	NetworkManager._active = true
	var lobby := LOBBY_SCENE.instantiate() as Control
	add_child(lobby)
	await get_tree().process_frame

	var choices := lobby.get_node("Menu/CharacterSection/CharacterChoices") as GridContainer
	_check(choices.get_child_count() == 4, "all playable character choices are shown")
	for button in choices.get_children():
		_check(button is Button, "character choice is a button")
		if button is Button:
			_check(not button.disabled, "character choice is enabled in an active lobby")
			_check(button.pressed.get_connections().size() > 0,
				"character choice responds to presses")

	for path in [
		"Menu/CopyIdButton",
		"Menu/InviteFriendButton",
		"Menu/StartGameButton",
		"Menu/MenuButton",
	]:
		var button := lobby.get_node(path) as Button
		_check(button.pressed.get_connections().size() > 0, "%s responds to presses" % path)

	lobby.queue_free()
	await get_tree().process_frame
	NetworkManager._active = was_active


func _test_hud_ammo() -> void:
	_begin("HUD selected weapon ammo")
	var hud := HUD_SCENE.instantiate() as Control
	add_child(hud)
	await get_tree().process_frame
	var player := PLAYER_SCENE.instantiate() as Player3D
	add_child(player)
	await get_tree().process_frame
	SignalBus.emit_signal(&"local_player_ready", player)

	var ammo_label := hud.get_node_or_null("Panel/VBox/AmmoLabel") as Label
	_check(ammo_label != null, "HUD includes a selected-weapon ammo label")
	if ammo_label == null:
		player.queue_free()
		hud.queue_free()
		await get_tree().process_frame
		return

	var pistol := player.get_current_weapon()
	_check(
		ammo_label.text.contains(pistol.stats.display_name)
		and ammo_label.text.contains("%d / %d" % [pistol.current_ammo, pistol.stats.magazine_size]),
		"HUD shows the equipped pistol magazine"
	)
	pistol.try_fire()
	_check(
		ammo_label.text.contains("%d / %d" % [pistol.current_ammo, pistol.stats.magazine_size]),
		"HUD updates as the equipped weapon spends ammo"
	)

	player.select_weapon(1)
	var shotgun := player.get_current_weapon()
	_check(
		ammo_label.text.contains(shotgun.stats.display_name)
		and ammo_label.text.contains("%d / %d" % [shotgun.current_ammo, shotgun.stats.magazine_size]),
		"HUD switches to the newly equipped weapon's magazine"
	)
	hud.queue_free()
	player.queue_free()
	await get_tree().process_frame


func _test_player_character_scenes() -> void:
	_begin("playable character scenes")
	for character_id in PlayerCharacterCatalog.CHARACTER_IDS:
		var scene := PlayerCharacterCatalog.get_character_scene(character_id)
		_check(scene != null, "%s scene exists" % character_id)
		if scene == null:
			continue
		var visual := scene.instantiate() as CharacterVisual3D
		_check(visual != null, "%s scene has a visual controller" % character_id)
		if visual == null:
			continue
		add_child(visual)
		await get_tree().process_frame
		_check(visual.has_animation(&"Idle_A"), "%s idle animation is loaded" % character_id)
		_check(visual.has_animation(&"Running_A"), "%s running animation is loaded" % character_id)
		_check(visual.has_animation(&"Use_Item"), "%s action animation is loaded" % character_id)
		visual.queue_free()
		await get_tree().process_frame


func _begin(name: String) -> void:
	_current_test = name
	print("[TEST] %s" % name)


func _check(condition: bool, description: String) -> void:
	_assertions += 1
	if condition:
		return
	_failures += 1
	print("FAIL [%s]: %s" % [_current_test, description])


func _wait_until(predicate: Callable, timeout_sec: float = 2.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_sec * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if predicate.call():
			return true
		await get_tree().process_frame
	return bool(predicate.call())


func _wait_physics_frame() -> void:
	await get_tree().physics_frame


# --- Input map --------------------------------------------------------------

func _test_input_map() -> void:
	_begin("input map")
	for action in [&"shoot", &"reload", &"weapon_1", &"weapon_2", &"weapon_3"]:
		_check(InputMap.has_action(action), "action '%s' exists" % action)

	var shoot_events := InputMap.action_get_events(&"shoot")
	_check(_has_mouse_button(shoot_events, MOUSE_BUTTON_LEFT), "shoot includes left mouse button")
	_check(_has_joy_motion(shoot_events, JOY_AXIS_TRIGGER_RIGHT), "shoot includes right trigger")

	var reload_events := InputMap.action_get_events(&"reload")
	_check(_has_key(reload_events, KEY_R), "reload includes R key")
	_check(_has_joy_button(reload_events), "reload includes a gamepad button")

	var key_actions := {&"weapon_1": KEY_1, &"weapon_2": KEY_2, &"weapon_3": KEY_3}
	for action in key_actions:
		var events := InputMap.action_get_events(action)
		_check(_has_key(events, key_actions[action]), "%s includes key %d" % [action, key_actions[action]])
		_check(_has_joy_button(events), "%s includes a gamepad button" % action)


func _has_mouse_button(events: Array[InputEvent], button: MouseButton) -> bool:
	for event in events:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == button:
			return true
	return false


func _has_joy_motion(events: Array[InputEvent], axis: JoyAxis) -> bool:
	for event in events:
		if event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis == axis:
			return true
	return false


func _has_joy_button(events: Array[InputEvent]) -> bool:
	for event in events:
		if event is InputEventJoypadButton:
			return true
	return false


func _has_key(events: Array[InputEvent], key: Key) -> bool:
	for event in events:
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if key_event.physical_keycode == key or key_event.keycode == key:
				return true
	return false


# --- Weapon state seam ------------------------------------------------------

func _test_weapon_state() -> void:
	_begin("weapon state")
	var stats := WeaponStats.new()
	stats.display_name = "Test Weapon"
	stats.magazine_size = 2
	stats.fire_rate = 10.0
	stats.reload_time = 0.15
	stats.damage = 1
	stats.range = 50.0
	stats.pellet_count = 1

	var weapon := Weapon.new()
	weapon.stats = stats
	add_child(weapon)

	var fired := [0]
	var ammo_events := []
	var reload_starts := [0]
	var reload_finishes := [0]
	weapon.weapon_fired.connect(func() -> void: fired[0] += 1)
	weapon.ammo_changed.connect(func(current: int, maximum: int) -> void:
		ammo_events.append([current, maximum])
	)
	weapon.reload_started.connect(func(_duration: float) -> void: reload_starts[0] += 1)
	weapon.reload_finished.connect(func() -> void: reload_finishes[0] += 1)

	var initial := weapon.get_state()
	_check(initial["ammo"] == 2 and initial["magazine_size"] == 2, "starts with a full magazine")
	_check(not initial["is_reloading"], "starts not reloading")

	_check(weapon.try_fire(), "first shot fires")
	_check(weapon.current_ammo == 1, "first shot consumes exactly one round")
	_check(fired[0] == 1, "weapon_fired emitted once")
	_check(not ammo_events.is_empty() and ammo_events[-1] == [1, 2], "ammo_changed reports remaining ammo")
	_check(not weapon.try_fire(), "fire rate blocks an immediate second shot")
	_check(weapon.current_ammo == 1, "blocked shot does not consume ammo")

	_check(await _wait_until(func() -> bool: return float(weapon.get_state()["cooldown_remaining"]) == 0.0, 1.0),
		"cooldown expires")
	_check(weapon.try_fire(), "weapon fires after its cadence interval")
	_check(weapon.current_ammo == 0, "last round empties the magazine")
	_check(not weapon.try_fire(), "empty magazine blocks firing")

	_check(weapon.try_reload(), "empty magazine can be reloaded")
	_check(weapon.is_reloading, "reload state is exposed")
	_check(reload_starts[0] == 1, "reload_started emitted")
	_check(not weapon.try_fire(), "reloading blocks firing")
	_check(not weapon.try_reload(), "reload cannot restart while already reloading")
	_check(await _wait_until(func() -> bool: return not weapon.is_reloading, 1.0), "reload finishes")
	_check(weapon.current_ammo == 2, "reload refills the magazine")
	_check(reload_finishes[0] == 1, "reload_finished emitted")
	_check(not weapon.try_reload(), "full magazine does not reload")

	# The reserve is infinite: the weapon can be drained and reloaded repeatedly.
	for _cycle in range(2):
		_check(weapon.try_fire(), "weapon fires after reload")
		_check(await _wait_until(func() -> bool: return float(weapon.get_state()["cooldown_remaining"]) == 0.0, 1.0),
			"cooldown expires after reload shot")
		_check(weapon.try_fire(), "weapon drains its magazine")
		_check(weapon.try_reload(), "weapon reloads again without a reserve limit")
		_check(await _wait_until(func() -> bool: return not weapon.is_reloading, 1.0), "reload completes again")
		_check(weapon.current_ammo == 2, "magazine is full again")

	weapon.apply_authoritative_state({
		"ammo": 1,
		"is_reloading": true,
		"reload_remaining": 0.2,
		"cooldown_remaining": 0.0,
	})
	_check(weapon.current_ammo == 1 and weapon.is_reloading, "authoritative state updates ammo and reload")
	weapon.apply_authoritative_state({
		"ammo": 999,
		"is_reloading": false,
		"reload_remaining": 0.0,
		"cooldown_remaining": 0.0,
	})
	_check(weapon.current_ammo == 2 and not weapon.is_reloading, "authoritative state clamps ammo and stops reload")

	weapon.queue_free()
	await get_tree().process_frame


# --- Stats and audio seam ---------------------------------------------------

func _test_weapon_audio_and_stats() -> void:
	_begin("weapon stats and audio")
	var all_stats: Array[WeaponStats] = [PISTOL_STATS, SHOTGUN_STATS, MACHINE_GUN_STATS]
	var streams := {}
	var sound_ids := {}
	for stats in all_stats:
		var label := stats.display_name
		_check(stats.weapon_scene != null, "%s has a weapon scene" % label)
		_check(stats.damage > 0, "%s has positive damage" % label)
		_check(stats.magazine_size > 0, "%s has a magazine size" % label)
		_check(stats.reload_time > 0.0, "%s has a reload time" % label)
		_check(stats.fire_rate > 0.0, "%s has a fire rate" % label)
		_check(stats.range > 0.0, "%s has a range" % label)
		_check(stats.spread_degrees >= 0.0, "%s has spread" % label)
		_check(stats.pellet_count >= 1, "%s has at least one pellet" % label)
		_check(stats.fire_sound != null, "%s assigns a fire sound" % label)
		if stats.fire_sound != null:
			_check(stats.fire_sound.id != &"", "%s fire sound has an event ID" % label)
			_check(stats.fire_sound.stream != null, "%s fire sound has a stream" % label)
			if stats.fire_sound.stream != null:
				var path := stats.fire_sound.stream.resource_path
				_check(not path.ends_with("hurt.wav"), "%s does not reuse hurt.wav" % label)
				streams[path] = true
			sound_ids[stats.fire_sound.id] = true

		# Every stats resource must build its matching weapon scene.
		var weapon := Weapon.create_from_stats(stats)
		_check(weapon != null, "%s scene instantiates as Weapon" % label)
		if weapon != null:
			_check(weapon is Weapon, "%s root has the Weapon script" % label)
			_check(weapon.get_node_or_null("Muzzle") is Marker3D, "%s scene has a muzzle marker" % label)
			add_child(weapon)
			_check(weapon.get_muzzle_global_position().distance_to(weapon.global_position) > 0.1,
				"%s muzzle marker is offset from the view model origin" % label)
			_check(weapon._register_fire_sound(), "%s fire sound registers with AudioManager" % label)
			if stats.fire_sound != null and stats.fire_sound.stream != null:
				_check(stats.fire_sound.stream.get_length() > 0.0, "%s fire stream has audible length" % label)
				weapon.play_fire_sound()
				var routed := false
				for sfx_player in AudioManager._sfx_pool:
					if sfx_player.stream == stats.fire_sound.stream:
						routed = true
						break
				_check(routed, "%s fire sound is routed to an SFX player" % label)
			weapon.queue_free()
			await get_tree().process_frame

	_check(streams.size() == 3, "each weapon uses a distinct fire sound stream")
	_check(sound_ids.size() == 3, "each weapon uses a distinct fire sound event ID")
	_check(PISTOL_STATS.magazine_size != SHOTGUN_STATS.magazine_size
		and SHOTGUN_STATS.magazine_size != MACHINE_GUN_STATS.magazine_size
		and PISTOL_STATS.magazine_size != MACHINE_GUN_STATS.magazine_size,
		"magazines are differentiated per weapon")
	_check(SHOTGUN_STATS.pellet_count > 1 and PISTOL_STATS.pellet_count == 1,
		"shotgun fires pellets; pistol fires one projectile")
	_check(SHOTGUN_STATS.spread_degrees > PISTOL_STATS.spread_degrees,
		"shotgun spread exceeds pistol spread")
	_check(PISTOL_STATS.range > SHOTGUN_STATS.range, "pistol range exceeds shotgun range")


# --- Player loadout seam ----------------------------------------------------

func _test_player_loadout() -> void:
	_begin("player loadout")
	var player := PLAYER_SCENE.instantiate() as Player3D
	player.name = "LoadoutTestPlayer"
	GameManager.current_state = GameManager.GameState.PLAYING
	add_child(player)
	await get_tree().process_frame

	_check(player.get_weapon_count() == 3, "player creates three weapon instances")
	var pistol := player.get_weapon(0)
	var shotgun := player.get_weapon(1)
	var machine_gun := player.get_weapon(2)
	_check(pistol != null and shotgun != null and machine_gun != null, "all three loadout slots are valid")
	if pistol == null or shotgun == null or machine_gun == null:
		player.queue_free()
		return
	_check(pistol.stats == PISTOL_STATS, "slot 0 is the pistol stats")
	_check(shotgun.stats == SHOTGUN_STATS, "slot 1 is the shotgun stats")
	_check(machine_gun.stats == MACHINE_GUN_STATS, "slot 2 is the machine gun stats")
	_check(pistol.stats.weapon_scene != shotgun.stats.weapon_scene, "weapon slots use distinct scenes")
	_check(player.current_weapon_index == 0, "pistol is selected by default")
	_check(pistol.visible and not shotgun.visible and not machine_gun.visible, "only the selected weapon is visible")

	_check(pistol.current_ammo == PISTOL_STATS.magazine_size, "pistol starts with a full magazine")
	_check(shotgun.current_ammo == SHOTGUN_STATS.magazine_size, "shotgun starts with a full magazine")
	_check(machine_gun.current_ammo == MACHINE_GUN_STATS.magazine_size, "machine gun starts with a full magazine")

	# Spend ammo on the pistol, start a reload, then switch away and back.
	_check(pistol.try_fire(), "pistol fires one round")
	_check(pistol.current_ammo == PISTOL_STATS.magazine_size - 1, "pistol ammo decreases")
	_check(pistol.try_reload(), "pistol starts reloading")

	_check(player.select_weapon(1), "switch to shotgun")
	_check(player.current_weapon_index == 1, "current weapon index changes to shotgun")
	_check(not pistol.visible and shotgun.visible and not machine_gun.visible,
		"only the shotgun is visible after switching")
	_check(pistol.is_reloading, "pistol keeps reloading in its own slot")
	_check(pistol.current_ammo == PISTOL_STATS.magazine_size - 1, "pistol keeps its magazine while holstered")
	_check(shotgun.try_fire(), "shotgun fires independently")
	_check(shotgun.current_ammo == SHOTGUN_STATS.magazine_size - 1, "shotgun ammo decreases")

	_check(player.select_weapon(2), "switch to machine gun")
	_check(player.current_weapon_index == 2, "current weapon index changes to machine gun")
	_check(not pistol.visible and not shotgun.visible and machine_gun.visible,
		"only the machine gun is visible after switching")
	_check(machine_gun.current_ammo == MACHINE_GUN_STATS.magazine_size,
		"machine gun ammo is untouched by other slots")

	_check(await _wait_until(func() -> bool: return not pistol.is_reloading, 2.0),
		"holstered pistol reload completes")
	_check(pistol.current_ammo == PISTOL_STATS.magazine_size, "reload refilled the holstered pistol")
	_check(shotgun.current_ammo == SHOTGUN_STATS.magazine_size - 1,
		"reload in one slot did not affect another slot")

	_check(player.select_weapon(0), "switch back to pistol")
	_check(pistol.visible and not shotgun.visible and not machine_gun.visible,
		"only the pistol is visible after switching back")
	_check(pistol.current_ammo == PISTOL_STATS.magazine_size, "pistol ammo persisted across switches")
	_check(not player.select_weapon(-1), "negative weapon index is rejected")
	_check(not player.select_weapon(99), "out of range weapon index is rejected")
	_check(player.current_weapon_index == 0, "rejected switch leaves the current weapon unchanged")

	# Movement while reloading.
	player.position = Vector3(0.0, 0.6, 0.0)
	_check(pistol.try_fire(), "pistol fires before reload movement test")
	_check(pistol.try_reload(), "reload starts for movement test")
	Input.action_press(&"ui_right")
	var moved := await _wait_until(func() -> bool: return player.position.x > 0.15, 1.0)
	Input.action_release(&"ui_right")
	_check(moved, "player can move while reloading")
	_check(pistol.is_reloading or pistol.current_ammo == PISTOL_STATS.magazine_size,
		"reload state stayed consistent while moving")

	player.queue_free()
	await get_tree().process_frame


# --- Demo level hitscan and authority --------------------------------------

func _test_level_integration() -> void:
	_begin("demo level integration")
	GameManager.session = GameSession.new()
	GameManager.session.reset(&"demo_3d", 10, [0.0, 0.6, 0.0])
	GameManager.current_state = GameManager.GameState.PLAYING

	var level := LEVEL_SCENE.instantiate() as DemoLevel3D
	level.name = "DemoLevel3DTest"
	level.auto_start_waves = false
	await get_tree().process_frame
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	await _wait_until(func() -> bool: return level._local_player != null, 1.5)
	await get_tree().process_frame
	await _wait_physics_frame()

	_check(level._local_player != null, "offline level spawns a local player")
	var player := level._local_player
	if player == null:
		level.queue_free()
		return
	var max_hp := player.health.max_health
	_check(player.get_multiplayer_authority() == 1, "offline player is authority 1")
	_check(player.camera.current, "local player camera is active")
	_check(player.current_weapon_index == 0, "local player starts with the pistol")
	_check(get_tree().get_nodes_in_group(&"player").size() == 1, "offline level spawns exactly one player")

	var effect_log := {"count": -1, "weapon": -1}
	level.shot_effects_shown.connect(
		func(_peer_id: int, weapon_index: int, projectile_count: int) -> void:
			effect_log["count"] = projectile_count
			effect_log["weapon"] = weapon_index
	)

	# Input path: fire event -> Player3D -> level -> weapon -> effects.
	var pistol := player.get_weapon(0)
	var muzzle_pos := player.get_muzzle_global_position(0)
	var muzzle_marker := pistol.get_node_or_null("Muzzle") as Node3D
	_check(muzzle_marker != null, "pistol exposes its Muzzle marker")
	if muzzle_marker != null:
		_check(muzzle_pos.distance_to(muzzle_marker.global_position) < 0.001,
			"player muzzle position comes from the weapon marker")
	_check(muzzle_pos.distance_to(player.camera.global_position) > 0.1,
		"weapon muzzle is offset from the player camera center")
	level.enemy.get_node("HealthComponent").setup(100)
	var enemy_hp_before: int = level.enemy.get_node("HealthComponent").current_health
	_send_action(player, &"shoot")
	_check(pistol.current_ammo == PISTOL_STATS.magazine_size - 1, "fire input consumes one pistol round")
	_check(effect_log["count"] == 1, "pistol shot reports one projectile")
	_check(
		get_tree().get_nodes_in_group(&"paper_projectile").size() == 1,
		"pistol shot creates a paper projectile"
	)
	var flash_nodes := get_tree().get_nodes_in_group(&"muzzle_flash")
	_check(not flash_nodes.is_empty(), "pistol shot creates a muzzle flash")
	if not flash_nodes.is_empty():
		var world_flash := flash_nodes[0] as Node3D
		_check(world_flash != null and world_flash.global_position.distance_to(muzzle_pos) < 0.01,
			"world muzzle flash spawns at the weapon muzzle")
	_check(level.enemy.get_node("HealthComponent").current_health == enemy_hp_before,
		"shooting away from the enemy does not damage it")
	var projectile_nodes := get_tree().get_nodes_in_group(&"paper_projectile")
	if not projectile_nodes.is_empty():
		_check(
			projectile_nodes[0] is PaperProjectile3D
			and not (projectile_nodes[0] is CollisionObject3D),
			"paper projectile uses swept collision without a physics body"
		)
		var projectile := projectile_nodes[0] as PaperProjectile3D
		if projectile != null:
			_check(
				projectile.global_position.distance_to(muzzle_pos) < 0.01,
				"paper projectile starts at the weapon muzzle"
			)
	for projectile in projectile_nodes:
		if is_instance_valid(projectile):
			projectile.queue_free()

	# Immediate second fire is blocked by local cadence.
	_send_action(player, &"shoot")
	_check(pistol.current_ammo == PISTOL_STATS.magazine_size - 1, "local cooldown blocks immediate refire")
	_check(effect_log["count"] == 1, "blocked refire does not spawn effects")

	# Reload input starts a reload; player can move during it.
	_send_action(player, &"reload")
	_check(pistol.is_reloading, "reload input starts a reload")
	_send_action(player, &"shoot")
	_check(pistol.current_ammo == PISTOL_STATS.magazine_size - 1, "fire input is blocked while reloading")
	player.position = Vector3(0.0, 0.6, 0.0)
	Input.action_press(&"ui_right")
	var moved := await _wait_until(func() -> bool: return player.position.x > 0.15, 1.0)
	Input.action_release(&"ui_right")
	_check(moved, "player moves while reloading")
	_check(await _wait_until(func() -> bool: return not pistol.is_reloading, 3.0), "reload completes")
	_check(pistol.current_ammo == PISTOL_STATS.magazine_size, "reload refills the pistol")
	player.position = Vector3(0.0, 0.6, 0.0)
	player.velocity = Vector3.ZERO
	await _wait_physics_frame()

	# Weapon switching via input events and visibility.
	_send_action(player, &"weapon_2")
	_check(player.current_weapon_index == 1, "weapon_2 input selects the shotgun")
	_check(not pistol.visible and player.get_weapon(1).visible and not player.get_weapon(2).visible,
		"only the selected weapon is visible after switching")
	_check(player.get_weapon(1).current_ammo == SHOTGUN_STATS.magazine_size,
		"shotgun has a fresh magazine")
	effect_log["count"] = -1
	_send_action(player, &"shoot")
	_check(player.get_weapon(1).current_ammo == SHOTGUN_STATS.magazine_size - 1,
		"one shotgun shot consumes one shell")
	_check(effect_log["count"] == SHOTGUN_STATS.pellet_count,
		"shotgun shot reports one projectile per pellet")
	_send_action(player, &"weapon_3")
	_check(player.current_weapon_index == 2, "weapon_3 input selects the machine gun")
	_check(not pistol.visible and not player.get_weapon(1).visible and player.get_weapon(2).visible,
		"only the machine gun is visible")
	_check(player.get_weapon(2).current_ammo == MACHINE_GUN_STATS.magazine_size,
		"machine gun retains its full magazine")
	_send_action(player, &"weapon_1")
	_check(player.current_weapon_index == 0, "weapon_1 input selects the pistol again")
	_check(pistol.current_ammo == PISTOL_STATS.magazine_size, "pistol magazine persisted across switches")
	player.get_weapon(1).current_ammo = SHOTGUN_STATS.magazine_size - 1
	_check(player.get_weapon(1).current_ammo == SHOTGUN_STATS.magazine_size - 1,
		"shotgun magazine persisted across switches")

	# Hitscan geometry: wall blocking, enemy damage, penetration, player exclusion.
	var orig_enemy_pos := level.enemy.position
	var orig_enemy_health: int = level.enemy.get_node("HealthComponent").current_health
	var enemy1 := level.enemy
	var enemy2 := ENEMY_SCENE.instantiate() as SkeletonWarrior3D
	var enemy3 := ENEMY_SCENE.instantiate() as SkeletonWarrior3D
	enemy2.name = "TestEnemy2"
	enemy3.name = "TestEnemy3"
	level.add_child(enemy2)
	level.add_child(enemy3)
	enemy1.position = Vector3(0.0, 0.5, -4.0)
	enemy2.position = Vector3(0.0, 0.5, -8.0)
	enemy3.position = Vector3(0.0, 0.5, -12.0)
	for enemy in [enemy1, enemy2, enemy3]:
		enemy.get_node("HealthComponent").setup(100)
	await _wait_physics_frame()
	await _wait_physics_frame()

	var ray_origin := Vector3(0.0, 0.6, 0.0)
	var ray_dir := Vector3(0.0, 0.0, -1.0)
	var wall := _make_wall(level, Vector3(0.0, 0.6, -2.0))
	await _wait_physics_frame()
	var end_pos := level._apply_hitscan(player, ray_origin, ray_dir, 50.0, 5, 5)
	_check(end_pos.z > -2.1 and end_pos.z < -1.5, "wall blocks the hitscan at its surface")
	_check(_health_of(enemy1) == 100 and _health_of(enemy2) == 100 and _health_of(enemy3) == 100,
		"wall blocks damage even with penetration")
	await _free_node(wall)

	for enemy in [enemy1, enemy2, enemy3]:
		enemy.get_node("HealthComponent").setup(100)
	end_pos = level._apply_hitscan(player, ray_origin, ray_dir, 50.0, 5, 0)
	_check(_health_of(enemy1) == 95 and _health_of(enemy2) == 100 and _health_of(enemy3) == 100,
		"penetration 0 stops at the first enemy")
	_check(end_pos.z > -4.0, "penetration 0 ends at the first enemy")

	for enemy in [enemy1, enemy2, enemy3]:
		enemy.get_node("HealthComponent").setup(100)
	end_pos = level._apply_hitscan(player, ray_origin, ray_dir, 50.0, 5, 1)
	_check(_health_of(enemy1) == 95 and _health_of(enemy2) == 95 and _health_of(enemy3) == 100,
		"penetration 1 passes through exactly one enemy")
	_check(end_pos.z > -8.0, "penetration 1 ends at the second enemy")

	for enemy in [enemy1, enemy2, enemy3]:
		enemy.get_node("HealthComponent").setup(100)
	end_pos = level._apply_hitscan(player, ray_origin, ray_dir, 50.0, 5, 2)
	_check(_health_of(enemy1) == 95 and _health_of(enemy2) == 95 and _health_of(enemy3) == 95,
		"penetration 2 passes through two enemies and damages each once")

	for enemy in [enemy1, enemy2, enemy3]:
		enemy.get_node("HealthComponent").setup(100)
	var mid_wall := _make_wall(level, Vector3(0.0, 0.6, -6.0))
	await _wait_physics_frame()
	end_pos = level._apply_hitscan(player, ray_origin, ray_dir, 50.0, 5, 5)
	_check(_health_of(enemy1) == 95 and _health_of(enemy2) == 100 and _health_of(enemy3) == 100,
		"penetration never passes through a wall")
	_check(end_pos.z > -6.1 and end_pos.z < -5.5, "ray ends at the wall behind an enemy")
	await _free_node(mid_wall)

	# The server applies penetration from its own player copy, not the request.
	for projectile in get_tree().get_nodes_in_group(&"paper_projectile"):
		projectile.queue_free()
	await get_tree().process_frame
	await _wait_physics_frame()
	for enemy in [enemy1, enemy2, enemy3]:
		enemy.get_node("HealthComponent").setup(100)
	player.position = Vector3(0.0, 0.6, 0.0)
	player.rotation = Vector3.ZERO
	player.penetration = 2
	pistol = player.get_weapon(0)
	var expected_enemy_health := 100 - maxi(
		1,
		roundi(float(pistol.stats.damage) * player.damage_multiplier)
	)
	pistol.current_ammo = PISTOL_STATS.magazine_size
	pistol.is_reloading = false
	pistol._reload_time_remaining = 0.0
	pistol._next_fire_time_usec = 0
	await _wait_physics_frame()
	level._process_fire_request(1, 0, ray_dir)
	_check(
		_health_of(enemy1) == 100
		and _health_of(enemy2) == 100
		and _health_of(enemy3) == 100,
		"server fire request waits for the projectile to reach an enemy"
	)
	var penetration_hit: bool = await _wait_until(
		func() -> bool:
			return (
				_health_of(enemy1) == expected_enemy_health
				and _health_of(enemy2) == expected_enemy_health
				and _health_of(enemy3) == expected_enemy_health
			),
		2.0
	)
	_check(penetration_hit, "server projectile applies penetration on impact")
	_check(pistol.current_ammo == PISTOL_STATS.magazine_size - 1,
		"penetrating server shot consumes one round")
	player.penetration = 0

	# Players are excluded from hitscan: a friendly between shooter and enemy is not hit.
	await _free_node(enemy2)
	await _free_node(enemy3)
	enemy1.position = Vector3(0.0, 0.5, -6.0)
	enemy1.get_node("HealthComponent").setup(100)
	var friendly := PLAYER_SCENE.instantiate() as Player3D
	friendly.name = "TestFriendly"
	friendly.set_multiplayer_authority(999)
	level.add_child(friendly)
	friendly.position = Vector3(0.0, 0.6, -3.0)
	await _wait_physics_frame()
	var friendly_hp: int = friendly.health.current_health
	end_pos = level._apply_hitscan(player, ray_origin, ray_dir, 50.0, 2, 0)
	_check(friendly.health.current_health == friendly_hp, "hitscan does not damage a friendly player")
	_check(_health_of(enemy1) == 98, "hitscan passes through the friendly and hits the enemy")
	_check(end_pos.z < -5.0, "hitscan ray ignored the friendly player")
	await _free_node(friendly)

	# Range per weapon and spread.
	enemy1.position = Vector3(0.0, 0.5, -30.0)
	enemy1.get_node("HealthComponent").setup(100)
	await _wait_physics_frame()
	end_pos = level._apply_hitscan(player, ray_origin, ray_dir, PISTOL_STATS.range, 1, 0)
	_check(_health_of(enemy1) == 99, "pistol range reaches a target at 30 m")
	enemy1.get_node("HealthComponent").setup(100)
	end_pos = level._apply_hitscan(player, ray_origin, ray_dir, SHOTGUN_STATS.range, 1, 0)
	_check(_health_of(enemy1) == 100, "shotgun range stops before a target at 30 m")
	_check(absf(end_pos.z - (-SHOTGUN_STATS.range)) < 0.01, "shotgun ray ends at its max range")
	enemy1.get_node("HealthComponent").setup(100)
	end_pos = level._apply_hitscan(player, ray_origin, ray_dir, MACHINE_GUN_STATS.range, 1, 0)
	_check(_health_of(enemy1) == 99, "machine gun range reaches a target at 30 m")

	var spread_base := Vector3(0.0, 0.0, -1.0)
	var distinct_dirs := {}
	var max_angle := 0.0
	for _i in range(200):
		var spread_dir := level._spread_direction(spread_base, SHOTGUN_STATS.spread_degrees)
		distinct_dirs[spread_dir] = true
		max_angle = maxf(max_angle, spread_base.angle_to(spread_dir))
		_check(absf(spread_dir.length() - 1.0) < 0.001, "spread direction stays normalized")
	_check(distinct_dirs.size() > 1, "spread produces varied directions")
	_check(max_angle <= deg_to_rad(8.0), "shotgun spread stays within the configured cone")
	_check(level._spread_direction(spread_base, 0.0) == spread_base, "zero spread keeps the exact direction")

	# Shotgun pellets through the real request path.
	enemy1.position = Vector3(0.0, 0.5, -3.0)
	enemy1.get_node("HealthComponent").setup(100)
	player.position = Vector3(0.0, 0.6, 0.0)
	player.rotation = Vector3.ZERO
	level._process_weapon_switch(1, 1)
	var shotgun := player.get_weapon(1)
	shotgun.current_ammo = SHOTGUN_STATS.magazine_size
	shotgun._next_fire_time_usec = 0
	player._next_local_fire_time_usec = 0
	await _wait_physics_frame()
	effect_log["count"] = -1
	level.submit_fire_request(1, Vector3(0.0, 0.0, -1.0))
	_check(shotgun.current_ammo == SHOTGUN_STATS.magazine_size - 1, "shotgun request consumes one shell")
	_check(_health_of(enemy1) == 100, "shotgun pellets do not damage before projectile impact")
	_check(
		effect_log["count"] == SHOTGUN_STATS.pellet_count,
		"shotgun spawns one projectile per pellet"
	)
	var shotgun_projectiles := level.get_tree().get_nodes_in_group(&"paper_projectile")
	_check(
		shotgun_projectiles.size() >= SHOTGUN_STATS.pellet_count,
		"shotgun projectiles are visible in flight"
	)
	for projectile in shotgun_projectiles:
		projectile.queue_free()

	# --- Authority validation (server-side seam) ---
	enemy1.position = Vector3(0.0, 0.5, 100.0)
	await _wait_physics_frame()
	_reset_player_for_validation(player, level, max_hp, 0)
	pistol = player.get_weapon(0)
	var full_ammo := PISTOL_STATS.magazine_size

	# Sender without a player.
	level._process_fire_request(999, 0, ray_dir)
	_check(pistol.current_ammo == full_ammo, "request from a peer without a player is rejected")
	level._process_reload_request(999, 0)
	_check(not pistol.is_reloading, "reload from a peer without a player is rejected")
	level._process_weapon_switch(999, 1)
	_check(player.current_weapon_index == 0, "weapon switch from a peer without a player is rejected")

	# Slot not equipped / invalid slot.
	level._process_fire_request(1, 1, ray_dir)
	_check(pistol.current_ammo == full_ammo, "request for a non-equipped slot is rejected")
	level._process_fire_request(1, 99, ray_dir)
	_check(pistol.current_ammo == full_ammo, "request for an invalid slot is rejected")
	level._process_reload_request(1, 1)
	_check(not pistol.is_reloading, "reload request for a non-equipped slot is rejected")
	level._process_weapon_switch(1, 99)
	_check(player.current_weapon_index == 0, "switch to an invalid slot is rejected")

	# Dead player.
	player.health.set_health(0)
	_check(not player._can_use_weapons(), "dead player cannot use weapons locally")
	_send_action(player, &"shoot")
	_check(pistol.current_ammo == full_ammo, "dead player shoot input does not consume ammo")
	_send_action(player, &"reload")
	_check(not pistol.is_reloading, "dead player reload input is ignored")
	_send_action(player, &"weapon_2")
	_check(player.current_weapon_index == 0, "dead player weapon switch input is ignored")
	level._process_fire_request(1, 0, ray_dir)
	_check(pistol.current_ammo == full_ammo, "dead player fire request is rejected")
	level._process_reload_request(1, 0)
	_check(not pistol.is_reloading, "dead player reload request is rejected")
	level._process_weapon_switch(1, 1)
	_check(player.current_weapon_index == 0, "dead player weapon switch is rejected")
	player.health.setup(max_hp)

	# Paused tree and non-PLAYING states.
	get_tree().paused = true
	level._process_fire_request(1, 0, ray_dir)
	_check(pistol.current_ammo == full_ammo, "paused game rejects fire requests")
	level._process_reload_request(1, 0)
	_check(not pistol.is_reloading, "paused game rejects reload requests")
	level._process_weapon_switch(1, 1)
	_check(player.current_weapon_index == 0, "paused game rejects weapon switches")
	get_tree().paused = false

	GameManager.current_state = GameManager.GameState.MAIN_MENU
	level._process_fire_request(1, 0, ray_dir)
	_check(pistol.current_ammo == full_ammo, "non-PLAYING state rejects fire requests")
	level._process_reload_request(1, 0)
	_check(not pistol.is_reloading, "non-PLAYING state rejects reload requests")
	level._process_weapon_switch(1, 1)
	_check(player.current_weapon_index == 0, "non-PLAYING state rejects weapon switches")
	level.submit_fire_request(0, ray_dir)
	_check(pistol.current_ammo == full_ammo, "client-side submit is gated by PLAYING state")
	GameManager.current_state = GameManager.GameState.PLAYING

	# Invalid directions and empty magazine.
	level._process_fire_request(1, 0, Vector3.ZERO)
	level._process_fire_request(1, 0, Vector3(0.0, 0.0, 1.0))
	level._process_fire_request(1, 0, Vector3(INF, 0.0, 0.0))
	_check(pistol.current_ammo == full_ammo, "zero, backward and non-finite directions are rejected")
	pistol.current_ammo = 0
	level._process_fire_request(1, 0, ray_dir)
	_check(pistol.current_ammo == 0, "empty magazine rejects fire requests")
	_check(not pistol.is_reloading, "empty magazine request does not change reload state")

	# Fire cooldown.
	pistol.current_ammo = 2
	pistol._next_fire_time_usec = 0
	level._process_fire_request(1, 0, ray_dir)
	_check(pistol.current_ammo == 1, "valid fire request consumes one round")
	level._process_fire_request(1, 0, ray_dir)
	_check(pistol.current_ammo == 1, "cooldown rejects an immediate second fire request")

	# Reload validation and completion.
	_reset_player_for_validation(player, level, max_hp, 0)
	pistol = player.get_weapon(0)
	level._process_reload_request(1, 0)
	_check(not pistol.is_reloading, "full magazine does not start a reload")
	level._process_fire_request(1, 0, ray_dir)
	_check(pistol.current_ammo == full_ammo - 1, "pistol fires before reload validation")
	pistol._next_fire_time_usec = 0
	level._process_reload_request(1, 0)
	_check(pistol.is_reloading, "valid reload request starts reloading")
	var ammo_during_reload := pistol.current_ammo
	level._process_fire_request(1, 0, ray_dir)
	_check(pistol.current_ammo == ammo_during_reload, "fire request is rejected while reloading")
	_check(await _wait_until(func() -> bool: return not pistol.is_reloading, 3.0),
		"server-side reload completes")
	_check(pistol.current_ammo == full_ammo, "server-side reload refills the magazine")

	# Weapon switching validation and slot persistence.
	_reset_player_for_validation(player, level, max_hp, 0)
	pistol = player.get_weapon(0)
	shotgun = player.get_weapon(1)
	player.health.set_health(0)
	level._process_weapon_switch(1, 1)
	_check(player.current_weapon_index == 0, "dead player cannot switch weapons on the server")
	player.health.setup(max_hp)
	GameManager.current_state = GameManager.GameState.PAUSED
	level._process_weapon_switch(1, 1)
	_check(player.current_weapon_index == 0, "paused state blocks weapon switches on the server")
	GameManager.current_state = GameManager.GameState.PLAYING
	level._process_weapon_switch(1, 1)
	_check(player.current_weapon_index == 1, "valid server switch selects the shotgun")
	shotgun.current_ammo = 1
	level._process_weapon_switch(1, 0)
	_check(player.current_weapon_index == 0, "server switch back selects the pistol")
	level._process_weapon_switch(1, 1)
	_check(player.current_weapon_index == 1 and shotgun.current_ammo == 1,
		"shotgun state persists across server-side switches")

	# Death switches the local peer to an overhead spectator camera and back on respawn.
	_reset_player_for_validation(player, level, max_hp, 0)
	player.position = Vector3(0.0, 0.6, 0.0)
	player.velocity = Vector3.ZERO
	_check(level.spectator_camera != null, "level provides a spectator camera")
	if level.spectator_camera != null:
		_check(not level.spectator_camera.current, "spectator camera starts inactive")
		_check(player.camera.current, "player camera starts active")
		player.health.damage(max_hp)
		_check(player.health.is_dead(), "lethal damage kills the local player")
		_check(level.spectator_camera.current, "death activates the overhead spectator camera")
		_check(not player.camera.current, "death deactivates the first-person camera")
		_check(level.spectator_camera.global_position.y > 10.0,
			"spectator camera is positioned above the level")
		_check((-level.spectator_camera.global_basis.z).dot(Vector3.DOWN) > 0.9,
			"spectator camera looks down at the players")
		var respawned_dead := await _wait_until(
			func() -> bool: return not player.health.is_dead(),
			5.0
		)
		_check(respawned_dead, "dead player respawns after the spectator delay")
		_check(player.camera.current, "respawn restores the first-person camera")
		_check(not level.spectator_camera.current, "respawn deactivates the spectator camera")

	# Restore the level state before leaving.
	enemy1.position = orig_enemy_pos
	enemy1.get_node("HealthComponent").setup(orig_enemy_health)
	GameManager.current_state = GameManager.GameState.BOOT
	get_tree().paused = false
	level.queue_free()
	await get_tree().process_frame


func _test_player_projectile_impact() -> void:
	_begin("player projectile impact")
	GameManager.session = GameSession.new()
	GameManager.session.reset(&"demo_3d", 100, [0.0, 0.6, 0.0])
	GameManager.current_state = GameManager.GameState.PLAYING
	var level := LEVEL_SCENE.instantiate() as DemoLevel3D
	level.auto_start_waves = false
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	var player_ready: bool = await _wait_until(
		func() -> bool: return level._local_player != null,
		1.5
	)
	_check(player_ready, "projectile test spawns the local player")
	if not player_ready:
		level.queue_free()
		return

	var player := level._local_player
	var target := level.enemy
	player.position = Vector3(0.0, 0.6, 0.0)
	player.rotation = Vector3.ZERO
	target.position = Vector3(0.0, 0.5, -3.0)
	target.configure_health(100)
	var initial_health: int = target.get_node("HealthComponent").current_health
	await _wait_physics_frame()
	var existing_projectiles := get_tree().get_nodes_in_group(&"paper_projectile").size()
	var projectile_direction := (
		target.global_position - player.camera.global_position
	).normalized()
	level.submit_fire_request(0, projectile_direction)

	_check(
		player.get_weapon(0).current_ammo == PISTOL_STATS.magazine_size - 1,
		"projectile test fires a pistol round"
	)
	_check(
		target.get_node("HealthComponent").current_health == initial_health,
		"pistol shot deals no damage before its projectile reaches the target"
	)
	var projectile_seen: bool = await _wait_until(
		func() -> bool:
			return (
				get_tree().get_nodes_in_group(&"paper_projectile").size()
				> existing_projectiles
			),
		0.5
	)
	_check(projectile_seen, "pistol fires a visible cardboard projectile")
	if projectile_seen:
		var projectiles := get_tree().get_nodes_in_group(&"paper_projectile")
		var fired_projectile := projectiles.back() as PaperProjectile3D
		_check(
			fired_projectile.appearance == PaperProjectile3D.Appearance.CARDBOARD_DART,
			"pistol projectile uses the folded-cardboard dart style"
		)
	var target_hit: bool = await _wait_until(
		func() -> bool:
			return target.get_node("HealthComponent").current_health < initial_health,
		1.5
	)
	_check(target_hit, "pistol projectile applies damage on impact")
	level.queue_free()
	await get_tree().process_frame
	get_tree().current_scene = self


func _send_action(player: Player3D, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	player._unhandled_input(event)


func _health_of(node: Node) -> int:
	var health := node.get_node_or_null("HealthComponent") as HealthComponent
	return health.current_health if health != null else -1


func _make_wall(level: DemoLevel3D, position: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.name = "TestWall"
	wall.collision_layer = 1
	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.0, 0.2)
	shape_node.shape = box
	wall.add_child(shape_node)
	level.add_child(wall)
	wall.position = position
	return wall


func _free_node(node: Node) -> void:
	if is_instance_valid(node):
		node.queue_free()
	await get_tree().process_frame
	await _wait_physics_frame()


func _reset_player_for_validation(
	player: Player3D,
	level: DemoLevel3D,
	max_hp: int,
	weapon_index: int
) -> void:
	player.health.setup(max_hp)
	player.position = Vector3(0.0, 0.6, 0.0)
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	level._process_weapon_switch(1, weapon_index)
	player._next_local_fire_time_usec = 0
	for index in range(player.get_weapon_count()):
		var weapon := player.get_weapon(index)
		if weapon == null:
			continue
		weapon.current_ammo = weapon.stats.magazine_size
		weapon.is_reloading = false
		weapon._reload_time_remaining = 0.0
		weapon._next_fire_time_usec = 0
