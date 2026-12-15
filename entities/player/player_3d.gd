class_name Player3D
extends CharacterBody3D

const MARGIN := 8.0
const DEFAULT_STATS: EntityStats = preload("res://data/entities/player_stats.tres")

@export var stats: EntityStats

@onready var health: HealthComponent = $HealthComponent

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D

func _ready() -> void:
	add_to_group(&"player")
	if stats == null:
		stats = DEFAULT_STATS
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	health.setup(stats.max_health)


func _physics_process(_delta: float) -> void:
	var input := Vector2.ZERO
	if not DebugConsole.visible:
		input = Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	var move_direction := global_basis * Vector3(input.x, 0.0, input.y)
	move_direction.y = 0.0
	velocity = move_direction.normalized() * stats.move_speed_3d
	move_and_slide()
	position.x = clampf(position.x, -MARGIN, MARGIN)
	position.z = clampf(position.z, -MARGIN, MARGIN)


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
