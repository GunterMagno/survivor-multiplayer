extends Control

@onready var new_game_button: Button = $Menu/NewGameButton
@onready var join_game_button: Button = $Menu/JoinGameButton
@onready var lobby_id_edit: LineEdit = $Menu/LobbyIdEdit
@onready var status_label: Label = $Menu/StatusLabel
@onready var settings_button: Button = $Menu/SettingsButton
@onready var quit_button: Button = $Menu/QuitButton


func _ready() -> void:
	new_game_button.pressed.connect(_on_new_game)
	join_game_button.pressed.connect(_on_join_game)
	lobby_id_edit.text_submitted.connect(_on_join_game)
	settings_button.pressed.connect(_on_settings)
	quit_button.pressed.connect(_on_quit)
	NetworkManager.lobby_ready.connect(_on_lobby_ready)
	NetworkManager.lobby_failed.connect(_on_lobby_failed)
	call_deferred("focus_first")


func focus_first() -> void:
	new_game_button.grab_focus()


func _on_new_game() -> void:
	AudioManager.play(&"ui_click")
	SceneManager.change_scene(&"lobby_menu")


func _on_join_game() -> void:
	AudioManager.play(&"ui_click")
	var id_text := lobby_id_edit.text.strip_edges()
	if id_text.is_empty():
		_show_status("Enter a Steam lobby ID")
		return
	join_game_button.disabled = true
	_show_status("Joining lobby...")
	NetworkManager.join_lobby_by_text(id_text)


func _on_lobby_ready(_lobby_id: int) -> void:
	join_game_button.disabled = false
	SceneManager.change_scene(&"lobby_menu")


func _on_lobby_failed(reason: String) -> void:
	join_game_button.disabled = false
	_show_status(reason)


func _on_settings() -> void:
	AudioManager.play(&"ui_click")
	UIManager.push_screen(&"settings_menu")


func _on_quit() -> void:
	AudioManager.play(&"ui_click")
	GameManager.quit_game()


func _show_status(message: String) -> void:
	status_label.text = message
