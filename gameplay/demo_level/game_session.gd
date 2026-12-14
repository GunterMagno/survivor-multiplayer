class_name GameSession
extends RefCounted

signal score_changed(score: int)
signal health_changed(current: int, maximum: int)
signal coins_changed(collected: int)

const COIN_SCORE := 10

var scene_id: StringName = &"demo_2d"
var score := 0
var health := 3
var max_health := 3
var collected_coin_ids: Array[StringName] = []
var player_position := []
var playtime := 0.0


func reset(p_scene_id: StringName, p_max_health: int, p_position: Array) -> void:
	scene_id = p_scene_id
	score = 0
	max_health = maxi(1, p_max_health)
	health = max_health
	collected_coin_ids.clear()
	player_position = p_position.duplicate()
	playtime = 0.0
	score_changed.emit(score)
	health_changed.emit(health, max_health)
	coins_changed.emit(0)


func add_score(amount: int) -> void:
	if amount == 0:
		return
	score = maxi(0, score + amount)
	score_changed.emit(score)


func collect_coin(coin_id: StringName) -> bool:
	if coin_id == &"" or collected_coin_ids.has(coin_id):
		return false
	collected_coin_ids.append(coin_id)
	add_score(COIN_SCORE)
	coins_changed.emit(collected_coin_ids.size())
	return true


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
	var coin_ids: Array[String] = []
	for coin_id in collected_coin_ids:
		coin_ids.append(String(coin_id))
	return {
		"scene_id": String(scene_id),
		"score": score,
		"health": health,
		"max_health": max_health,
		"collected_coin_ids": coin_ids,
		"player_position": Array(player_position),
		"playtime": playtime,
	}


static func from_dict(source: Dictionary) -> GameSession:
	var session := GameSession.new()
	session.scene_id = StringName(source.get("scene_id", "demo_2d"))
	session.score = int(source.get("score", 0))
	session.max_health = maxi(1, int(source.get("max_health", 3)))
	session.health = clampi(int(source.get("health", session.max_health)), 0, session.max_health)
	for coin_id in source.get("collected_coin_ids", []):
		session.collected_coin_ids.append(StringName(coin_id))
	for value in source.get("player_position", []):
		session.player_position.append(float(value))
	session.playtime = float(source.get("playtime", 0.0))
	return session

