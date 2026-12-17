class_name HurtboxComponent
extends Node

signal hit(damage: int)

@export var health_component_path: NodePath

var _health: HealthComponent


func _ready() -> void:
	if not health_component_path.is_empty():
		_health = get_node_or_null(health_component_path) as HealthComponent


@rpc("authority", "call_local", "reliable")
func apply_hit(damage: int) -> int:
	hit.emit(damage)
	if _health != null:
		return _health.damage(damage)
	return 0
