extends Control

@onready var new_game_2d_button: Button = $Menu/NewGame2DButton
@onready var new_game_3d_button: Button = $Menu/NewGame3DButton
@onready var continue_button: Button = $Menu/ContinueButton
@onready var load_button: Button = $Menu/LoadButton
@onready var settings_button: Button = $Menu/SettingsButton
@onready var quit_button: Button = $Menu/QuitButton


func _ready() -> void:
	new_game_2d_button.pressed.connect(_on_new_game_2d)
	new_game_3d_button.pressed.connect(_on_new_game_3d)
	continue_button.pressed.connect(_on_continue)
	load_button.pressed.connect(_on_load)
	settings_button.pressed.connect(_on_settings)
	quit_button.pressed.connect(_on_quit)
	continue_button.disabled = not SaveManager.has_any_save()
	call_deferred("focus_first")


func focus_first() -> void:
	new_game_2d_button.grab_focus()


func _on_new_game_2d() -> void:
	AudioManager.play(&"ui_click")
	GameManager.start_new_game(&"demo_2d")


func _on_new_game_3d() -> void:
	AudioManager.play(&"ui_click")
	GameManager.start_new_game(&"demo_3d")


func _on_continue() -> void:
	AudioManager.play(&"ui_click")
	GameManager.continue_game()


func _on_load() -> void:
	AudioManager.play(&"ui_click")
	UIManager.push_screen(&"save_menu")


func _on_settings() -> void:
	AudioManager.play(&"ui_click")
	UIManager.push_screen(&"settings_menu")


func _on_quit() -> void:
	AudioManager.play(&"ui_click")
	GameManager.quit_game()
