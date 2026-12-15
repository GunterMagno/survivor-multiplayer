class_name Slime3D
extends Area3D

signal touched_player(body: Node, damage: int)

@export var stats: EntityStats

var _damage := 1


func _ready() -> void:
	add_to_group(&"slime")
	_damage = stats.contact_damage if stats != null else 1
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group(&"player"):
		touched_player.emit(body, _damage)
