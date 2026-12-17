extends Control

@onready var score_label: Label = $Panel/VBox/ScoreLabel
@onready var health_label: Label = $Panel/VBox/HealthLabel
@onready var ammo_label: Label = $Panel/VBox/AmmoLabel
@onready var wave_label: Label = $WaveLabel

var _local_player: Player3D
var _equipped_weapon: Weapon


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	SignalBus.score_changed.connect(_on_score_changed)
	SignalBus.health_changed.connect(_on_health_changed)
	SignalBus.wave_status_changed.connect(_on_wave_status_changed)
	SignalBus.local_player_ready.connect(_on_local_player_ready)
	var session := GameManager.get_session()
	if session != null:
		_on_score_changed(session.score)
		_on_health_changed(session.health, session.max_health)
	var level := get_tree().current_scene as DemoLevel3D
	if level != null and level.wave_manager != null:
		var wave_state := level.wave_manager.get_display_state()
		_on_wave_status_changed(
			int(wave_state.get("wave", 0)),
			StringName(wave_state.get("phase", "idle")),
			int(wave_state.get("seconds_remaining", 0))
		)
	for node in get_tree().get_nodes_in_group(&"player"):
		var player := node as Player3D
		if player != null and player.is_multiplayer_authority():
			_on_local_player_ready(player)
			break


func _exit_tree() -> void:
	if SignalBus.local_player_ready.is_connected(_on_local_player_ready):
		SignalBus.local_player_ready.disconnect(_on_local_player_ready)
	if _local_player != null and _local_player.weapon_selection_changed.is_connected(
		_on_weapon_selection_changed
	):
		_local_player.weapon_selection_changed.disconnect(_on_weapon_selection_changed)
	_bind_weapon(null)


func focus_first() -> void:
	pass


func _on_score_changed(score: int) -> void:
	score_label.text = "Score: %d" % score


func _on_health_changed(current: int, maximum: int) -> void:
	health_label.text = "Health: %d / %d" % [current, maximum]


func _on_local_player_ready(player: Player3D) -> void:
	if not player.is_multiplayer_authority() or _local_player == player:
		return
	if _local_player != null and _local_player.weapon_selection_changed.is_connected(
		_on_weapon_selection_changed
	):
		_local_player.weapon_selection_changed.disconnect(_on_weapon_selection_changed)
	_local_player = player
	_local_player.weapon_selection_changed.connect(_on_weapon_selection_changed)
	_bind_weapon(_local_player.get_current_weapon())


func _on_weapon_selection_changed(weapon: Weapon) -> void:
	_bind_weapon(weapon)


func _bind_weapon(weapon: Weapon) -> void:
	if _equipped_weapon != null and _equipped_weapon.ammo_changed.is_connected(
		_on_ammo_changed
	):
		_equipped_weapon.ammo_changed.disconnect(_on_ammo_changed)
	_equipped_weapon = weapon
	if _equipped_weapon == null:
		ammo_label.text = "Ammo: --"
		return
	if _equipped_weapon.stats == null:
		push_error("Cannot show HUD ammo for a weapon without stats.")
		ammo_label.text = "Ammo unavailable"
		return
	_equipped_weapon.ammo_changed.connect(_on_ammo_changed)
	_on_ammo_changed(_equipped_weapon.current_ammo, _equipped_weapon.stats.magazine_size)


func _on_ammo_changed(current: int, maximum: int) -> void:
	if _equipped_weapon == null or _equipped_weapon.stats == null:
		return
	ammo_label.text = "%s: %d / %d" % [
		_equipped_weapon.stats.display_name,
		current,
		maximum,
	]


func _on_wave_status_changed(wave: int, phase: StringName, seconds_remaining: int) -> void:
	match phase:
		&"starting":
			wave_label.text = "Wave %d starts in %d" % [wave, seconds_remaining]
		&"active":
			wave_label.text = "Wave %d" % wave
		&"upgrade":
			wave_label.text = "Wave %d complete - choose an upgrade" % wave
		&"countdown":
			wave_label.text = "Wave %d starts in %d" % [wave, seconds_remaining]
		_:
			wave_label.text = ""
