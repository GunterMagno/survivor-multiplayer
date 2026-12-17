class_name HealthComponent
extends Node

signal health_changed(current: int, maximum: int)
signal died

@export var max_health: int = 3

var current_health := 0


func _ready() -> void:
	if current_health <= 0:
		current_health = max_health


func setup(maximum: int) -> void:
	max_health = maxi(1, maximum)
	current_health = max_health
	health_changed.emit(current_health, max_health)


func set_health(value: int) -> void:
	current_health = clampi(value, 0, max_health)
	health_changed.emit(current_health, max_health)


func damage(amount: int) -> int:
	if amount <= 0 or current_health <= 0:
		return 0
	var previous_health := current_health
	current_health = maxi(0, current_health - amount)
	var real_damage := previous_health - current_health
	health_changed.emit(current_health, max_health)
	if current_health == 0:
		died.emit()
	return real_damage


func heal(amount: int) -> void:
	if amount <= 0 or current_health <= 0:
		return
	current_health = mini(max_health, current_health + amount)
	health_changed.emit(current_health, max_health)


func is_dead() -> bool:
	return current_health <= 0
