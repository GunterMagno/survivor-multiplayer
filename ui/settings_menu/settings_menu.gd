extends Control

@onready var master_slider: HSlider = $Panel/VBox/MasterRow/MasterSlider
@onready var music_slider: HSlider = $Panel/VBox/MusicRow/MusicSlider
@onready var sfx_slider: HSlider = $Panel/VBox/SfxRow/SfxSlider
@onready var ui_slider: HSlider = $Panel/VBox/UiRow/UiSlider
@onready var fullscreen_check: CheckButton = $Panel/VBox/FullscreenRow/FullscreenCheck
@onready var mouse_sensibility_slider: HSlider = $Panel/VBox/MouseSensibilityRow/MouseSensibilitySlider
@onready var back_button: Button = $Panel/VBox/BackButton


func _ready() -> void:
	master_slider.value = SettingsManager.get_audio_volume(&"master")
	music_slider.value = SettingsManager.get_audio_volume(&"music")
	sfx_slider.value = SettingsManager.get_audio_volume(&"sfx")
	ui_slider.value = SettingsManager.get_audio_volume(&"ui")
	fullscreen_check.button_pressed = int(SettingsManager.get_value(&"video", &"window_mode", 0)) != 0
	mouse_sensibility_slider.value = SettingsManager.get_mouse_sensibility()
	master_slider.value_changed.connect(_on_master_changed)
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	ui_slider.value_changed.connect(_on_ui_changed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	back_button.pressed.connect(_close)
	mouse_sensibility_slider.value_changed.connect(_on_mouse_sensibility_changed)


func focus_first() -> void:
	back_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _on_master_changed(value: float) -> void:
	SettingsManager.set_value(&"audio", &"master", value)


func _on_music_changed(value: float) -> void:
	SettingsManager.set_value(&"audio", &"music", value)


func _on_sfx_changed(value: float) -> void:
	SettingsManager.set_value(&"audio", &"sfx", value)


func _on_ui_changed(value: float) -> void:
	SettingsManager.set_value(&"audio", &"ui", value)


func _on_fullscreen_toggled(enabled: bool) -> void:
	SettingsManager.set_value(&"video", &"window_mode", 1 if enabled else 0)
	AudioManager.play(&"ui_click")


func _on_mouse_sensibility_changed(value: float) -> void:
	SettingsManager.set_value(&"controls", &"mouse_sensibility", value)


func _close() -> void:
	AudioManager.play(&"ui_click")
	UIManager.pop_screen(UIManager.LAYER_MENU)
