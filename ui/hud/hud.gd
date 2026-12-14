extends Control

@onready var score_label: Label = $Panel/VBox/ScoreLabel
@onready var health_label: Label = $Panel/VBox/HealthLabel
@onready var coins_label: Label = $Panel/VBox/CoinsLabel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	SignalBus.score_changed.connect(_on_score_changed)
	SignalBus.health_changed.connect(_on_health_changed)
	SignalBus.coins_changed.connect(_on_coins_changed)
	var session := GameManager.get_session()
	if session != null:
		_on_score_changed(session.score)
		_on_health_changed(session.health, session.max_health)
		_on_coins_changed(session.collected_coin_ids.size())


func focus_first() -> void:
	pass


func _on_score_changed(score: int) -> void:
	score_label.text = "Score: %d" % score


func _on_health_changed(current: int, maximum: int) -> void:
	health_label.text = "Health: %d / %d" % [current, maximum]


func _on_coins_changed(collected: int, _total: int = 0) -> void:
	coins_label.text = "Coins: %d" % collected
