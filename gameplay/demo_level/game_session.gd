class_name GameSession
extends RefCounted

signal score_changed(score: int)
signal health_changed(current: int, maximum: int)

var scene_id: StringName = &"demo_2d"
var score := 0
var health := 100
var max_health := 100
var player_position := []
var playtime := 0.0


func reset(p_scene_id: StringName, p_max_health: int, p_position: Array) -> void:
	scene_id = p_scene_id
	score = 0
	max_health = maxi(1, p_max_health)
	health = max_health
	player_position = p_position.duplicate()
	playtime = 0.0
	score_changed.emit(score)
	health_changed.emit(health, max_health)


func add_score(amount: int) -> void:
	if amount == 0:
		return
	score = maxi(0, score + amount)
	score_changed.emit(score)


func damage(amount: int) -> bool:
	if amount <= 0:
		return health <= 0
	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	return health <= 0


func heal(amount: int) -> void:
	if amount <= 0:
		return
	health = mini(max_health, health + amount)
	health_changed.emit(health, max_health)


func set_health(value: int) -> void:
	health = clampi(value, 0, max_health)
	health_changed.emit(health, max_health)


func to_dict() -> Dictionary:
	return {
		"scene_id": String(scene_id),
		"score": score,
		"health": health,
		"max_health": max_health,
		"player_position": Array(player_position),
		"playtime": playtime,
	}


static func from_dict(source: Dictionary) -> GameSession:
	var session := GameSession.new()
	session.scene_id = StringName(source.get("scene_id", "demo_2d"))
	session.score = int(source.get("score", 0))
	session.max_health = maxi(1, int(source.get("max_health", 100)))
	session.health = clampi(int(source.get("health", session.max_health)), 0, session.max_health)
	for value in source.get("player_position", []):
		session.player_position.append(float(value))
	session.playtime = float(source.get("playtime", 0.0))
	return session
