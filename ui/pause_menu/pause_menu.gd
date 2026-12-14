extends Control

@onready var resume_button: Button = $Panel/VBox/ResumeButton
@onready var save_button: Button = $Panel/VBox/SaveButton
@onready var load_button: Button = $Panel/VBox/LoadButton
@onready var settings_button: Button = $Panel/VBox/SettingsButton
@onready var menu_button: Button = $Panel/VBox/MenuButton


func _ready() -> void:
	resume_button.pressed.connect(_on_resume)
	save_button.pressed.connect(_on_save)
	load_button.pressed.connect(_on_load)
	settings_button.pressed.connect(_on_settings)
	menu_button.pressed.connect(_on_menu)


func focus_first() -> void:
	resume_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	if UIManager.get_screen(&"settings_menu") != null or UIManager.get_screen(&"save_menu") != null:
		return
	GameManager.resume_game()
	get_viewport().set_input_as_handled()


func _on_resume() -> void:
	AudioManager.play(&"ui_click")
	GameManager.resume_game()


func _on_save() -> void:
	AudioManager.play(&"ui_click")
	UIManager.push_screen(&"save_menu")


func _on_load() -> void:
	AudioManager.play(&"ui_click")
	UIManager.push_screen(&"save_menu")


func _on_settings() -> void:
	AudioManager.play(&"ui_click")
	UIManager.push_screen(&"settings_menu")


func _on_menu() -> void:
	AudioManager.play(&"ui_click")
	GameManager.quit_to_menu()
