class_name Player3D
extends CharacterBody3D

const MARGIN := 8.0
const DEFAULT_STATS: EntityStats = preload("res://data/entities/player_stats.tres")
## How often the owning peer sends its transform to the others (seconds).
const SYNC_INTERVAL := 0.05

@export var stats: EntityStats

@onready var health: HealthComponent = $HealthComponent

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D

var _sync_accum := 0.0
var _remote_position := Vector3.ZERO
var _remote_yaw := 0.0


func _ready() -> void:
	add_to_group(&"player")
	if stats == null:
		stats = DEFAULT_STATS
	health.setup(stats.max_health)
	_setup_authority()


## Only the peer that owns this player reads input and renders the camera.
func _setup_authority() -> void:
	var is_local := is_multiplayer_authority()
	camera.current = is_local
	set_process_unhandled_input(is_local)
	set_process(is_local == false)
	if is_local:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return

	var input := Vector2.ZERO
	if not DebugConsole.visible:
		input = Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	var move_direction := global_basis * Vector3(input.x, 0.0, input.y)
	move_direction.y = 0.0
	velocity = move_direction.normalized() * stats.move_speed_3d
	move_and_slide()
	position.x = clampf(position.x, -MARGIN, MARGIN)
	position.z = clampf(position.z, -MARGIN, MARGIN)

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
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mouse_sensibility := SettingsManager.get_mouse_sensibility()
		rotate_y(-event.relative.x * mouse_sensibility)
		head.rotate_x(-event.relative.y * mouse_sensibility)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-90), deg_to_rad(90))
