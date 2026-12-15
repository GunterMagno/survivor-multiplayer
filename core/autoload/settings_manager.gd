extends Node

const SETTINGS_PATH := "user://settings.cfg"

const DEFAULTS := {
	"audio": {
		"master": 0.8,
		"music": 0.7,
		"sfx": 0.8,
		"ui": 0.8,
	},
	"video": {
		"window_mode": 0,
		"vsync": true,
		"max_fps": 0,
	},
	"gameplay": {
		"language": "en",
	},
	"controls": {
		"mouse_sensibility": 0.001,
	}
}

var _config := ConfigFile.new()
var _mouse_sensibility := 0.001


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	apply_video()
	apply_controls()
	_apply_language()
	LogManager.info("Settings loaded from %s" % SETTINGS_PATH, &"settings")


func get_value(section: StringName, key: StringName, default: Variant = null) -> Variant:
	return _config.get_value(String(section), String(key), default)


func set_value(section: StringName, key: StringName, value: Variant) -> void:
	if section == &"controls" and key == &"mouse_sensibility":
		value = clampf(float(value), 0.0002, 0.003)
	var current: Variant = get_value(section, key)
	if current == value:
		return
	_config.set_value(String(section), String(key), value)
	_save()
	if section == &"video":
		apply_video()
	elif section == &"gameplay":
		_apply_language()
	elif section == &"controls":
		apply_controls()
	SignalBus.settings_changed.emit(section, key, value)


func get_section(section: StringName) -> Dictionary:
	var result := {}
	if not _config.has_section(String(section)):
		return result
	for key in _config.get_section_keys(String(section)):
		result[key] = _config.get_value(String(section), key)
	return result


func reset_to_defaults() -> void:
	for section in DEFAULTS:
		for key in DEFAULTS[section]:
			_config.set_value(section, key, DEFAULTS[section][key])
	_save()
	apply_video()
	apply_controls()
	_apply_language()
	SignalBus.settings_changed.emit(&"all", &"all", null)


func apply_video() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var window_mode := int(get_value(&"video", &"window_mode", 0))
	match window_mode:
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var vsync := bool(get_value(&"video", &"vsync", true))
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)
	Engine.max_fps = int(get_value(&"video", &"max_fps", 0))


func apply_controls() -> void:
	var saved_mouse_sensibility := float(get_value(&"controls", &"mouse_sensibility", 0.001))
	_mouse_sensibility = clampf(saved_mouse_sensibility, 0.0002, 0.003)
	if saved_mouse_sensibility != _mouse_sensibility:
		_config.set_value("controls", "mouse_sensibility", _mouse_sensibility)
		_save()


func get_audio_volume(bus_name: StringName) -> float:
	return float(get_value(&"audio", bus_name, 1.0))


func get_mouse_sensibility() -> float:
	return _mouse_sensibility


func _load() -> void:
	var load_error := _config.load(SETTINGS_PATH)
	if load_error != OK:
		_config = ConfigFile.new()
	for section in DEFAULTS:
		for key in DEFAULTS[section]:
			if not _config.has_section_key(section, key):
				_config.set_value(section, key, DEFAULTS[section][key])
	_save()


func _save() -> void:
	var save_error := _config.save(SETTINGS_PATH)
	if save_error != OK:
		LogManager.error("Could not save settings: %s" % error_string(save_error), &"settings")


func _apply_language() -> void:
	var language := String(get_value(&"gameplay", &"language", "en"))
	TranslationServer.set_locale(language)
