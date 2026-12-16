class_name Slime3D
extends Area3D

signal touched_player(body: Node, damage: int)

@export var stats: EntityStats

@onready var _health: HealthComponent = $HealthComponent

var _damage := 1


func _ready() -> void:
	add_to_group(&"slime")
	_damage = stats.contact_damage if stats != null else 1
	if stats != null:
		_health.setup(stats.max_health)
	_health.died.connect(_on_died)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group(&"player"):
		touched_player.emit(body, _damage)


func _on_died() -> void:
	queue_free()
