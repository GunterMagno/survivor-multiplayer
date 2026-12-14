class_name Coin3D
extends Area3D

signal collected(coin_id: StringName)

@export var coin_id: StringName = &"coin"


func _ready() -> void:
	add_to_group(&"coin")
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	rotate_y(delta * 2.5)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group(&"player"):
		collected.emit(coin_id)
