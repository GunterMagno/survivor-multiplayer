class_name Player3D
extends CharacterBody3D

const MARGIN := 8.0
const DEFAULT_STATS: EntityStats = preload("res://data/entities/player_stats.tres")

@export var stats: EntityStats

@onready var health: HealthComponent = $HealthComponent


func _ready() -> void:
	add_to_group(&"player")
	if stats == null:
		stats = DEFAULT_STATS
	health.setup(stats.max_health)


func _physics_process(_delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	velocity = Vector3(input.x, 0.0, input.y) * stats.move_speed_3d
	move_and_slide()
	position.x = clampf(position.x, -MARGIN, MARGIN)
	position.z = clampf(position.z, -MARGIN, MARGIN)


func get_player_position_array() -> Array:
	return [position.x, position.y, position.z]


func set_player_position_array(values: Array) -> void:
	if values.size() >= 3:
		position = Vector3(float(values[0]), float(values[1]), float(values[2]))
