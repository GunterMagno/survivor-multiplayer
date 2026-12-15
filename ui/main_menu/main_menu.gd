extends Control

@onready var new_game_button: Button = $Menu/NewGameButton
@onready var join_game_button: Button = $Menu/JoinGameButton

@onready var settings_button: Button = $Menu/SettingsButton
@onready var quit_button: Button = $Menu/QuitButton


func _ready() -> void:
	new_game_button.pressed.connect(_on_new_game)
	join_game_button.pressed.connect(_on_join_game)
	settings_button.pressed.connect(_on_settings)
	quit_button.pressed.connect(_on_quit)
	call_deferred("focus_first")


func focus_first() -> void:
	new_game_button.grab_focus()

func _on_new_game() -> void:
	AudioManager.play(&"ui_click")
	GameManager.start_new_game(&"demo_3d")

func _on_join_game() -> void:
	AudioManager.play(&"ui_click")
	GameManager.join_game()


func _on_settings() -> void:
	AudioManager.play(&"ui_click")
	UIManager.push_screen(&"settings_menu")


func _on_quit() -> void:
	AudioManager.play(&"ui_click")
	GameManager.quit_game()
