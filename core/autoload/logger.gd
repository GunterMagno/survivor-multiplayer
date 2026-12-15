extends Node

signal logged(level: int, category: StringName, message: String)

enum Level { TRACE, DEBUG, INFO, WARN, ERROR }

const MAX_BUFFER := 500
const LOG_DIR := "user://logs"
const MAX_LOG_FILES := 5

var min_level: int = Level.TRACE
var _buffer: Array[Dictionary] = []
var _file: FileAccess
var _session_path := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_config()
	_parse_cli_args()
	_ensure_log_dir()
	_rotate_logs()
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	# Include the PID so two instances launched in the same second don't share a log file.
	_session_path = "%s/session_%s_p%d.log" % [LOG_DIR, stamp, OS.get_process_id()]
	_file = FileAccess.open(_session_path, FileAccess.WRITE)
	info("Session started | engine=%s | os=%s" % [_engine_version(), OS.get_name()], &"boot")


func _exit_tree() -> void:
	if _file != null:
		_file.flush()
		_file.close()
		_file = null


func trace(message: String, category: StringName = &"general") -> void:
	_log(Level.TRACE, message, category)


func debug(message: String, category: StringName = &"general") -> void:
	_log(Level.DEBUG, message, category)


func info(message: String, category: StringName = &"general") -> void:
	_log(Level.INFO, message, category)


func warn(message: String, category: StringName = &"general") -> void:
	_log(Level.WARN, message, category)


func error(message: String, category: StringName = &"general") -> void:
	_log(Level.ERROR, message, category)


func get_recent(limit: int = 100) -> Array:
	var start := maxi(0, _buffer.size() - limit)
	return _buffer.slice(start)


func get_session_path() -> String:
	return _session_path


func _log(level: int, message: String, category: StringName) -> void:
	if level < min_level:
		return
	var level_name: String = Level.keys()[level]
	var line := "[%s] [%s] [%s] %s" % [
		Time.get_time_string_from_system(),
		level_name,
		category,
		message,
	]
	print(line)
	_buffer.append({
		"level": level,
		"level_name": level_name,
		"category": category,
		"message": message,
		"line": line,
	})
	if _buffer.size() > MAX_BUFFER:
		_buffer.pop_front()
	if _file != null:
		_file.store_line(line)
		if level >= Level.WARN:
			_file.flush()
	logged.emit(level, category, message)


func _ensure_log_dir() -> void:
	if DirAccess.open(LOG_DIR) != null:
		return
	if DirAccess.make_dir_recursive_absolute(LOG_DIR) != OK:
		push_warning("Could not create log directory: %s" % LOG_DIR)


func _rotate_logs() -> void:
	var files := DirAccess.get_files_at(LOG_DIR)
	if files.size() < MAX_LOG_FILES:
		return
	var logs: Array[String] = []
	for file in files:
		if file.ends_with(".log"):
			logs.append(file)
	logs.sort()
	while logs.size() >= MAX_LOG_FILES:
		var oldest: String = logs.pop_front()
		DirAccess.remove_absolute(LOG_DIR.path_join(oldest))


func _parse_cli_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--quiet":
			min_level = Level.WARN
		elif arg == "--verbose":
			min_level = Level.TRACE


func _apply_config() -> void:
	var config := load("res://data/config/game_config.tres") as GameConfig
	if config != null:
		min_level = clampi(config.log_level, Level.TRACE, Level.ERROR)


func _engine_version() -> String:
	var version_info := Engine.get_version_info()
	return String(version_info.get("string", "unknown"))
