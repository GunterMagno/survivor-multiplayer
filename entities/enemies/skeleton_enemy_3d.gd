class_name SkeletonEnemy3D
extends Area3D

signal touched_player(body: Node, damage: int)
signal defeated
signal death_pose_reached
signal state_changed(state: State)

enum State { IDLE, CHASE, ATTACK, HIT, DEAD }

const PAPER_PROJECTILE_SCENE: PackedScene = preload(
	"res://entities/projectiles/paper_projectile_3d.tscn"
)
const TRANSFORM_SYNC_INTERVAL := 0.05
const MIN_ENEMY_DISTANCE := 0.7
const MAX_SEPARATION_STEP := 0.2
const ATTACK_IMPACT_ANIMATION_RATIO := 0.8

@export var stats: EntityStats
@export_range(0.1, 10.0, 0.1) var attack_range := 0.72
@export_range(0.1, 5.0, 0.1) var attack_interval := 1.0
@export_range(0.0, 60.0, 0.5) var corpse_lifetime := 5.0
@export var attack_animation: StringName = &"Attack_A"
@export_range(0.0, 100.0, 0.1) var projectile_speed := 0.0

@onready var _health: HealthComponent = $HealthComponent
@onready var _hurtbox: HurtboxComponent = $HurtboxComponent
@onready var _visual: CharacterVisual3D = $CharacterVisual

var state: State = State.IDLE
var _navigation_agent: NavigationAgent3D
var _damage := 1
var _active := false
var _dying := false
var _attack_cooldown := 0.0
var _sync_accum := 0.0
var _last_target_position := Vector3.INF
var _remote_position := Vector3.ZERO
var _remote_yaw := 0.0
var _remote_moving := false


func _ready() -> void:
	add_to_group(&"enemy")
	_visual.rotation.y = PI
	_damage = stats.contact_damage if stats != null else 1
	if stats != null:
		_health.setup(stats.max_health)
	_health.died.connect(_on_died)
	_hurtbox.hit.connect(_on_hit)
	_visual.one_shot_finished.connect(_on_animation_finished)
	_navigation_agent = NavigationAgent3D.new()
	_navigation_agent.name = "NavigationAgent3D"
	_navigation_agent.path_desired_distance = 0.6
	_navigation_agent.target_desired_distance = attack_range
	add_child(_navigation_agent)
	_remote_position = global_position
	_remote_yaw = rotation.y
	suspend()


func activate() -> void:
	if _dying:
		return
	_active = true
	visible = true
	_set_state(State.IDLE)


func suspend() -> void:
	_active = false
	visible = false
	_remote_position = global_position


func configure_health(maximum: int) -> void:
	_health.setup(maximum)


func apply_damage_multiplier(multiplier: float) -> void:
	_damage = maxi(1, roundi(float(stats.contact_damage if stats != null else 1) * multiplier))


func _physics_process(delta: float) -> void:
	if not _active or _dying or not _is_authority():
		return
	if state == State.HIT:
		return
	_sync_accum += delta
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	var target := _find_nearest_player()
	if target == null:
		_set_state(State.IDLE)
		_visual.set_moving(false)
		_sync_transform(delta)
		return

	var target_position := target.global_position
	var distance := global_position.distance_to(target_position)
	var separation_offset := _get_separation_offset(target)
	if distance <= attack_range:
		_face_target(target_position)
		_set_state(State.ATTACK)
		_visual.set_moving(false)
		global_position += separation_offset
		if _attack_cooldown <= 0.0:
			_attack_target(target)
		_sync_transform(delta)
		return

	_set_state(State.CHASE)
	if _last_target_position.distance_to(target_position) > 0.4:
		_navigation_agent.target_position = target_position
		_last_target_position = target_position
	if _navigation_agent.is_navigation_finished():
		_visual.set_moving(false)
		global_position += separation_offset
		_sync_transform(delta)
		return

	var next_position := _navigation_agent.get_next_path_position()
	var direction := next_position - global_position
	direction.y = 0.0
	if direction.length_squared() > 0.001:
		direction = direction.normalized()
		var velocity := direction * (stats.move_speed if stats != null else 2.0)
		global_position += velocity * delta
		global_position += separation_offset
		_visual.set_moving(true)
	else:
		_visual.set_moving(false)
		global_position += separation_offset
	_face_target(target_position)
	_sync_transform(delta)


func _process(delta: float) -> void:
	if is_multiplayer_authority() or not _active or _dying:
		return
	var weight := minf(1.0, delta * 15.0)
	global_position = global_position.lerp(_remote_position, weight)
	rotation.y = lerp_angle(rotation.y, _remote_yaw, weight)
	_visual.set_moving(_remote_moving)


func _find_nearest_player() -> Player3D:
	var nearest: Player3D
	var nearest_distance := INF
	for node in get_tree().get_nodes_in_group(&"player"):
		var player := node as Player3D
		if player == null or player.health.is_dead():
			continue
		var distance := global_position.distance_squared_to(player.global_position)
		if distance < nearest_distance:
			nearest = player
			nearest_distance = distance
	return nearest


func _attack_target(target: Player3D) -> void:
	var animation_name := _play_attack_animation()
	var impact_delay := (
		_visual.get_animation_duration(animation_name) * ATTACK_IMPACT_ANIMATION_RATIO
		if not animation_name.is_empty()
		else 0.0
	)
	_attack_cooldown = maxf(attack_interval, impact_delay)
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_receive_enemy_attack.rpc()
	if impact_delay > 0.0:
		await get_tree().create_timer(impact_delay).timeout
	if (
		not _active
		or _dying
		or state != State.ATTACK
		or not is_instance_valid(target)
		or target.health.is_dead()
		or global_position.distance_to(target.global_position) > attack_range
	):
		return
	if projectile_speed > 0.0:
		_launch_ranged_projectile(target)
	else:
		touched_player.emit(target, _damage)


func _launch_ranged_projectile(target: Player3D) -> void:
	var start_position := global_position + Vector3.UP * 0.6
	var target_position := target.global_position + Vector3.UP * 0.55
	var direction := (target_position - start_position).normalized()
	if direction.is_zero_approx():
		return
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_spawn_enemy_projectile.rpc(start_position, direction, _damage)
	else:
		_spawn_enemy_projectile(start_position, direction, _damage)


@rpc("authority", "call_local", "reliable")
func _spawn_enemy_projectile(
	start_position: Vector3,
	direction: Vector3,
	projectile_damage: int
) -> void:
	var projectile := PAPER_PROJECTILE_SCENE.instantiate() as PaperProjectile3D
	if projectile == null:
		push_error("Enemy projectile scene must have a PaperProjectile3D root.")
		return
	projectile.speed = projectile_speed
	projectile.maximum_range = attack_range + 0.5
	projectile.damage = projectile_damage
	projectile.collision_mask = 3
	projectile.appearance = PaperProjectile3D.Appearance.ORIGAMI_STAR
	var projectile_parent := get_tree().current_scene
	if projectile_parent == null:
		projectile_parent = get_tree().root
	projectile_parent.add_child(projectile)
	projectile.target_hit.connect(_on_ranged_projectile_hit)
	if not projectile.launch(start_position, direction, self, _is_authority()):
		projectile.queue_free()


func _on_ranged_projectile_hit(target: Node, damage: int) -> void:
	if not _is_authority():
		return
	var player := target as Player3D
	if player != null and not player.health.is_dead():
		touched_player.emit(player, damage)


func _face_target(target_position: Vector3) -> void:
	var direction := target_position - global_position
	direction.y = 0.0
	if direction.length_squared() > 0.001:
		look_at(global_position + direction, Vector3.UP)


func _get_separation_offset(target: Player3D) -> Vector3:
	var separation := Vector3.ZERO
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var other := node as SkeletonEnemy3D
		if other == null or other == self or not other._active or other._dying:
			continue
		var direction := global_position - other.global_position
		direction.y = 0.0
		var distance := direction.length()
		if distance >= MIN_ENEMY_DISTANCE:
			continue
		var radial := global_position - target.global_position
		radial.y = 0.0
		if radial.length_squared() > 0.001:
			radial = radial.normalized()
		else:
			radial = Vector3.RIGHT
		if distance > 0.001:
			direction /= distance
		var tangent := direction - radial * direction.dot(radial)
		if tangent.length_squared() > 0.001:
			direction = tangent.normalized()
		else:
			direction = Vector3.UP.cross(radial).normalized()
			if get_instance_id() > other.get_instance_id():
				direction = -direction
		separation += direction * (MIN_ENEMY_DISTANCE - distance) * 0.5
	return separation.limit_length(MAX_SEPARATION_STEP)


func _play_attack_animation() -> StringName:
	if _visual.has_animation(attack_animation):
		_visual.play_action(attack_animation)
		return attack_animation
	for animation_name in [&"Attack_A", &"Throw", &"Use_Item"]:
		if _visual.has_animation(animation_name):
			_visual.play_action(animation_name)
			return animation_name
	return &""


func _sync_transform(delta: float) -> void:
	if _sync_accum < TRANSFORM_SYNC_INTERVAL:
		return
	_sync_accum = 0.0
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_sync_enemy_transform.rpc(global_position, rotation.y, _visual_is_moving())


func _visual_is_moving() -> bool:
	return state == State.CHASE and not _navigation_agent.is_navigation_finished()


func _set_state(next_state: State) -> void:
	if state == next_state:
		return
	state = next_state
	state_changed.emit(state)
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_receive_enemy_state.rpc(state)


@rpc("authority", "call_remote", "unreliable_ordered")
func _sync_enemy_transform(position_value: Vector3, yaw: float, is_moving: bool) -> void:
	if is_multiplayer_authority():
		return
	_remote_position = position_value
	_remote_yaw = yaw
	_remote_moving = is_moving


@rpc("authority", "call_remote", "reliable")
func _receive_enemy_attack() -> void:
	if _active and not _dying:
		_play_attack_animation()


@rpc("authority", "call_remote", "reliable")
func _receive_enemy_state(next_state: State) -> void:
	if state == next_state:
		return
	state = next_state
	state_changed.emit(state)
	if state == State.HIT:
		_visual.play_action(&"Hit_A")
	elif state == State.DEAD:
		_dying = true
		_active = false
		monitoring = false
		monitorable = false
		if not _visual.play_action(&"Death_A", true):
			queue_free()


func _on_hit(_damage_received: int) -> void:
	if not _dying:
		_set_state(State.HIT)
		if not _visual.play_action(&"Hit_A"):
			_set_state(State.CHASE if _find_nearest_player() != null else State.IDLE)


func _on_died() -> void:
	_dying = true
	_active = false
	monitoring = false
	monitorable = false
	_set_state(State.DEAD)
	defeated.emit()
	if not _visual.play_action(&"Death_A", true):
		queue_free()
		return
	await get_tree().create_timer(_visual.get_animation_duration(&"Death_A")).timeout
	if not is_instance_valid(self):
		return
	_visual.hold_current_action_on_last_frame()
	death_pose_reached.emit()
	await get_tree().create_timer(corpse_lifetime).timeout
	if is_instance_valid(self):
		queue_free()


func _on_animation_finished(animation_name: StringName) -> void:
	if state == State.HIT and animation_name == &"Hit_A":
		_set_state(State.CHASE if _find_nearest_player() != null else State.IDLE)


func _is_authority() -> bool:
	return not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
