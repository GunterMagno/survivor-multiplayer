class_name Player3D
extends CharacterBody3D

signal weapon_selection_changed(weapon: Weapon)

const MARGIN := 8.0
const DEFAULT_STATS: EntityStats = preload("res://data/entities/player_stats.tres")
const PISTOL_STATS: WeaponStats = preload("res://data/weapons/pistol_stats.tres")
const SHOTGUN_STATS: WeaponStats = preload("res://data/weapons/shotgun_stats.tres")
const MACHINE_GUN_STATS: WeaponStats = preload("res://data/weapons/machine_gun_stats.tres")
## How often the owning peer sends its transform to the others (seconds).
const SYNC_INTERVAL := 0.05

@export var stats: EntityStats
@export var character_id := "knight"
@export var weapon_loadout: Array[WeaponStats] = [PISTOL_STATS, SHOTGUN_STATS, MACHINE_GUN_STATS]
@export_range(0, 100, 1) var penetration: int = 0

@onready var health: HealthComponent = $HealthComponent
@onready var character_anchor: Node3D = $CharacterVisual

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D

var _weapons: Array[Weapon] = []
var _character_visual: CharacterVisual3D
var _weapon_index := -1
var _fire_held := false
var _next_local_fire_time_usec := 0
var _sync_accum := 0.0
var _remote_position := Vector3.ZERO
var _remote_yaw := 0.0
var _controls_locked := false

var damage_multiplier := 1.0
var move_speed_multiplier := 1.0
var damage_reduction := 0.0
var controls_locked: bool:
	get:
		return _controls_locked

var current_weapon_index: int:
	get:
		return _weapon_index


func _ready() -> void:
	add_to_group(&"player")
	if stats == null:
		stats = DEFAULT_STATS
	health.setup(stats.max_health)
	health.died.connect(_on_health_died)
	_setup_authority()
	_setup_character_visual()
	_create_loadout()
	select_weapon(0)


func _setup_character_visual() -> void:
	var character_scene := PlayerCharacterCatalog.get_character_scene(character_id)
	if character_scene == null:
		push_error("Unknown player character: %s" % character_id)
		return
	_character_visual = character_scene.instantiate() as CharacterVisual3D
	if _character_visual == null:
		push_error("Player character scene has no CharacterVisual3D root: %s" % character_id)
		return
	_character_visual.position = Vector3(0.0, -0.6, 0.0)
	_character_visual.visible = not is_multiplayer_authority()
	character_anchor.add_child(_character_visual)


func _create_loadout() -> void:
	for index in range(weapon_loadout.size()):
		var weapon_stats := weapon_loadout[index]
		if weapon_stats == null:
			push_error("Weapon loadout slot %d is empty." % index)
			_weapons.append(null)
			continue

		var weapon := Weapon.create_from_stats(weapon_stats)
		if weapon == null:
			_weapons.append(null)
			continue
		weapon.position = Vector3(0.28, -0.25, -0.52)
		weapon.visible = false
		camera.add_child(weapon)
		weapon.reload_finished.connect(_on_weapon_reload_finished.bind(index))
		_weapons.append(weapon)


func select_weapon(index: int) -> bool:
	if index < 0 or index >= _weapons.size():
		return false
	if _weapons[index] == null:
		return false

	_weapon_index = index
	_next_local_fire_time_usec = 0
	for weapon_index in range(_weapons.size()):
		var weapon := _weapons[weapon_index]
		if weapon != null:
			weapon.visible = is_multiplayer_authority() and weapon_index == index
	weapon_selection_changed.emit(_weapons[index])
	return true


func get_current_weapon() -> Weapon:
	return get_weapon(_weapon_index)


func get_weapon_count() -> int:
	return _weapons.size()


func get_weapon(index: int) -> Weapon:
	if index < 0 or index >= _weapons.size():
		return null
	return _weapons[index]


func get_weapon_state(index: int) -> Dictionary:
	var weapon := get_weapon(index)
	if weapon == null:
		return {}
	return weapon.get_state()


func apply_weapon_state(index: int, state: Dictionary) -> void:
	var weapon := get_weapon(index)
	if weapon == null:
		return
	weapon.apply_authoritative_state(state)


func get_muzzle_global_position(weapon_index: int) -> Vector3:
	var weapon := get_weapon(weapon_index)
	if weapon != null:
		return weapon.get_muzzle_global_position()
	return camera.global_position


## Only the peer that owns this player reads input and renders the camera.
func _setup_authority() -> void:
	var is_local := is_multiplayer_authority()
	camera.current = is_local
	set_process_unhandled_input(is_local)
	set_process(is_local == false)
	if is_local:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		# Start interpolation from the spawn point instead of the world origin.
		_remote_position = position
		_remote_yaw = rotation.y


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	if health.is_dead():
		velocity = Vector3.ZERO
		_fire_held = false
		return
	if _controls_locked:
		velocity = Vector3.ZERO
		_fire_held = false
		return

	var input := Vector2.ZERO
	if not DebugConsole.visible:
		input = Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	var move_direction := global_basis * Vector3(input.x, 0.0, input.y)
	move_direction.y = 0.0
	velocity = move_direction.normalized() * stats.move_speed * move_speed_multiplier
	move_and_slide()
	if _character_visual != null:
		_character_visual.set_moving(input.length_squared() > 0.0)
	position.x = clampf(position.x, -MARGIN, MARGIN)
	position.z = clampf(position.z, -MARGIN, MARGIN)

	if (
		_fire_held
		and Input.is_action_pressed(&"shoot")
		and _can_use_weapons()
	):
		_try_request_fire()

	if not multiplayer.has_multiplayer_peer():
		return
	_sync_accum += delta
	if _sync_accum >= SYNC_INTERVAL:
		_sync_accum = 0.0
		_replicate_transform.rpc(position, rotation.y)


## Remote copies interpolate towards the last transform received from the owner.
func _process(delta: float) -> void:
	if is_multiplayer_authority():
		return
	if _character_visual != null:
		_character_visual.set_moving(position.distance_squared_to(_remote_position) > 0.0004)
	var weight := minf(1.0, delta * 15.0)
	position = position.lerp(_remote_position, weight)
	rotation.y = lerp_angle(rotation.y, _remote_yaw, weight)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _replicate_transform(remote_position: Vector3, yaw: float) -> void:
	if is_multiplayer_authority():
		return
	_remote_position = remote_position
	_remote_yaw = yaw


func get_player_position_array() -> Array:
	return [position.x, position.y, position.z]


func set_player_position_array(values: Array) -> void:
	if values.size() >= 3:
		position = Vector3(float(values[0]), float(values[1]), float(values[2]))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_released(&"shoot"):
		_fire_held = false
		return
	if DebugConsole.visible or get_tree().paused or health.is_dead() or _controls_locked:
		_fire_held = false
		return

	if event.is_action_pressed(&"shoot") and not event.is_echo():
		_fire_held = true
		_try_request_fire()
		return

	if event.is_action_pressed(&"reload") and not event.is_echo():
		_request_reload()
		return

	for index in range(3):
		var action := StringName("weapon_%d" % (index + 1))
		if event.is_action_pressed(action) and not event.is_echo():
			_request_weapon_switch(index)
			return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mouse_sensibility := SettingsManager.get_mouse_sensibility()
		rotate_y(-event.relative.x * mouse_sensibility)
		head.rotate_x(-event.relative.y * mouse_sensibility)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-90), deg_to_rad(90))


func _can_use_weapons() -> bool:
	return (
		not DebugConsole.visible
		and not get_tree().paused
		and not health.is_dead()
		and not _controls_locked
		and GameManager.current_state == GameManager.GameState.PLAYING
	)


func set_controls_locked(locked: bool) -> void:
	_controls_locked = locked
	if locked:
		_fire_held = false
		velocity = Vector3.ZERO
		if _character_visual != null:
			_character_visual.set_moving(false)


func apply_upgrade(upgrade_id: String) -> bool:
	match upgrade_id:
		"vitality":
			health.max_health += 25
			health.set_health(mini(health.max_health, health.current_health + 25))
		"damage":
			damage_multiplier = minf(3.0, damage_multiplier + 0.1)
		"mobility":
			move_speed_multiplier = minf(2.0, move_speed_multiplier + 0.1)
		"rapid_fire":
			for weapon in _weapons:
				if weapon != null:
					weapon.fire_rate_multiplier = minf(2.0, weapon.fire_rate_multiplier + 0.1)
		"armor":
			damage_reduction = minf(0.5, damage_reduction + 0.1)
		"penetration":
			penetration = mini(5, penetration + 1)
		"recovery":
			health.heal(25)
		_:
			return false
	return true


func _try_request_fire() -> void:
	var weapon := get_current_weapon()
	if not is_multiplayer_authority() or not _can_use_weapons() or weapon == null:
		return

	var state := weapon.get_state()
	if (
		weapon.is_reloading
		or weapon.current_ammo <= 0
		or float(state.get("cooldown_remaining", 0.0)) > 0.0
	):
		return

	var current_time_usec := Time.get_ticks_usec()
	if current_time_usec < _next_local_fire_time_usec:
		return
	_next_local_fire_time_usec = current_time_usec + roundi(
		1_000_000.0 / (weapon.stats.fire_rate * weapon.fire_rate_multiplier)
	)

	var level := get_tree().current_scene as DemoLevel3D
	if level == null:
		push_error("Cannot fire without an active DemoLevel3D.")
		return
	_play_visual_action(&"Use_Item")
	level.submit_fire_request(_weapon_index, -camera.global_basis.z)


func _play_visual_action(animation_name: StringName) -> void:
	if not multiplayer.has_multiplayer_peer():
		_apply_visual_action(animation_name)
		return
	_apply_visual_action_rpc.rpc(animation_name)


@rpc("authority", "call_local", "unreliable")
func _apply_visual_action_rpc(animation_name: StringName) -> void:
	_apply_visual_action(animation_name)


func _apply_visual_action(animation_name: StringName) -> void:
	if _character_visual != null:
		_character_visual.play_action(animation_name)


func _on_health_died() -> void:
	if _character_visual != null:
		_character_visual.set_moving(false)
		_character_visual.play_action(&"Death_A")


func _request_reload() -> void:
	if not is_multiplayer_authority() or not _can_use_weapons():
		return
	var level := get_tree().current_scene as DemoLevel3D
	if level == null:
		push_error("Cannot reload without an active DemoLevel3D.")
		return
	level.submit_reload_request(_weapon_index)


func _request_weapon_switch(index: int) -> void:
	if not is_multiplayer_authority() or not _can_use_weapons():
		return
	if not select_weapon(index):
		return
	var level := get_tree().current_scene as DemoLevel3D
	if level == null:
		push_error("Cannot switch weapons without an active DemoLevel3D.")
		return
	level.submit_weapon_switch(index)


func _on_weapon_reload_finished(index: int) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	var level := get_tree().current_scene as DemoLevel3D
	if level != null:
		level.broadcast_weapon_state(get_multiplayer_authority(), index, get_weapon_state(index))
