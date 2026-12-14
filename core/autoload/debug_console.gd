extends CanvasLayer

const CONSOLE_SCENE: PackedScene = preload("res://ui/debug_console/debug_console.tscn")

var _view: Control
var _commands := {}
var _history: Array[String] = []
var _history_index := 0
var _enabled := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var config := load("res://data/config/game_config.tres") as GameConfig
	_enabled = OS.is_debug_build() or (config != null and config.debug_console_enabled)
	if not _enabled:
		set_process_input(false)
		return
	_view = CONSOLE_SCENE.instantiate() as Control
	add_child(_view)
	_view.command_submitted.connect(_on_command_submitted)
	_view.history_previous.connect(_history_previous)
	_view.history_next.connect(_history_next)
	_view.autocomplete_requested.connect(_autocomplete)
	_view.close_requested.connect(_close)
	_register_commands()
	LogManager.info("Debug console ready with %d commands" % _commands.size(), &"debug")


func _register_commands() -> void:
	_register("help", "List commands or show help for one command.", "help [command]", 0, 1, Callable(self, "_cmd_help"))
	_register("clear", "Clear the console output.", "clear", 0, 0, Callable(self, "_cmd_clear"))
	_register("fps", "Print the current frames per second.", "fps", 0, 0, Callable(self, "_cmd_fps"))
	_register("version", "Print the project version.", "version", 0, 0, Callable(self, "_cmd_version"))
	_register("timescale", "Set Engine.time_scale.", "timescale <value>", 1, 1, Callable(self, "_cmd_timescale"))
	_register("pause", "Toggle the pause state.", "pause", 0, 0, Callable(self, "_cmd_pause"))
	_register("give", "Add score to the current session.", "give <amount>", 1, 1, Callable(self, "_cmd_give"))
	_register("god", "Toggle god mode.", "god", 0, 0, Callable(self, "_cmd_god"))
	_register("quit", "Quit the game.", "quit", 0, 0, Callable(self, "_cmd_quit"))
	_register("scene", "List, change or reload scenes.", "scene <list|change|reload> [id]", 1, 2, Callable(self, "_cmd_scene"))
	_register("save", "Save the current session to a slot.", "save <slot>", 1, 1, Callable(self, "_cmd_save"))
	_register("load", "Load a session from a slot.", "load <slot>", 1, 1, Callable(self, "_cmd_load"))
	_register("saves", "List save slots and metadata.", "saves", 0, 0, Callable(self, "_cmd_saves"))


func _register(name: StringName, description: String, usage: String, min_args: int, max_args: int, callable: Callable) -> void:
	_commands[name] = {
		"name": name,
		"description": description,
		"usage": usage,
		"min_args": min_args,
		"max_args": max_args,
		"callable": callable,
	}


func _input(event: InputEvent) -> void:
	if not _enabled or not InputMap.has_action("debug_console"):
		return
	if event.is_action_pressed("debug_console"):
		if visible:
			_close()
		else:
			_open()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _open() -> void:
	visible = true
	_view.clear_output()
	_print_line("Type 'help' for the command list.", Color(0.6, 0.7, 0.9))
	_view.focus_input()


func _close() -> void:
	visible = false


func execute_line(line: String) -> void:
	var trimmed := line.strip_edges()
	if trimmed.is_empty():
		return
	_print_line("> %s" % trimmed, Color(0.55, 0.75, 1.0))
	_history.append(trimmed)
	_history_index = _history.size()
	var tokens := _tokenize(trimmed)
	if tokens.is_empty():
		return
	var command_name := StringName(tokens[0])
	var command: Dictionary = _commands.get(command_name) as Dictionary
	if command == null:
		_print_line("Unknown command: %s" % command_name, Color(1.0, 0.45, 0.45))
		return
	var args := tokens.slice(1)
	if args.size() < command["min_args"] or args.size() > command["max_args"]:
		_print_line("Usage: %s" % command["usage"], Color(1.0, 0.75, 0.35))
		return
	command["callable"].call(args)


func _on_command_submitted(line: String) -> void:
	execute_line(line)


func _history_previous() -> void:
	if _history.is_empty():
		return
	_history_index = maxi(0, _history_index - 1)
	_view.set_input_text(_history[_history_index])
	_view.move_caret_to_end()


func _history_next() -> void:
	if _history.is_empty():
		return
	_history_index = mini(_history.size(), _history_index + 1)
	_view.set_input_text("" if _history_index >= _history.size() else _history[_history_index])
	_view.move_caret_to_end()


func _autocomplete() -> void:
	var prefix: String = _view.get_input_text().strip_edges()
	if prefix.contains(" "):
		return
	var matches := PackedStringArray()
	for command_name in _commands:
		if prefix.is_empty() or String(command_name).begins_with(prefix):
			matches.append(String(command_name))
	if matches.size() == 1:
		_view.set_input_text(matches[0] + " ")
		_view.move_caret_to_end()
	elif matches.size() > 1:
		_print_line("  ".join(matches), Color(0.7, 0.8, 0.9))


func _print_line(text: String, color: Color = Color.WHITE) -> void:
	if _view != null:
		_view.write_line(text, color)


func _tokenize(line: String) -> PackedStringArray:
	var tokens := PackedStringArray()
	var current := ""
	var in_quotes := false
	for index in line.length():
		var character := line[index]
		if character == "\"":
			in_quotes = not in_quotes
		elif character == " " and not in_quotes:
			if not current.is_empty():
				tokens.append(current)
				current = ""
		else:
			current += character
	if not current.is_empty():
		tokens.append(current)
	return tokens


func _cmd_help(args: PackedStringArray) -> void:
	if args.is_empty():
		_print_line("Commands:", Color(0.7, 0.85, 1.0))
		for command in _commands:
			var cmd: Dictionary = _commands[command] as Dictionary
			_print_line("  %-14s %s" % [cmd["name"], cmd["description"]], Color(0.8, 0.85, 0.95))
		return
	var command: Dictionary = _commands.get(StringName(args[0])) as Dictionary
	if command == null:
		_print_line("Unknown command: %s" % args[0], Color(1.0, 0.45, 0.45))
		return
	_print_line("%s - %s" % [command["name"], command["description"]], Color(0.7, 0.85, 1.0))
	_print_line("Usage: %s" % command["usage"], Color(0.8, 0.85, 0.95))


func _cmd_clear(_args: PackedStringArray) -> void:
	_view.clear_output()


func _cmd_fps(_args: PackedStringArray) -> void:
	_print_line("FPS: %d" % Engine.get_frames_per_second())


func _cmd_version(_args: PackedStringArray) -> void:
	_print_line("Version: %s" % ProjectSettings.get_setting("application/config/version", "0.0.0"))


func _cmd_timescale(args: PackedStringArray) -> void:
	if not args[0].is_valid_float():
		_print_line("Usage: timescale <value>", Color(1.0, 0.75, 0.35))
		return
	var value := clampf(float(args[0]), 0.0, 4.0)
	Engine.time_scale = value
	_print_line("Engine.time_scale = %.2f" % value)


func _cmd_pause(_args: PackedStringArray) -> void:
	GameManager.toggle_pause()
	_print_line("Pause toggled.")


func _cmd_give(args: PackedStringArray) -> void:
	if not args[0].is_valid_int():
		_print_line("Usage: give <amount>", Color(1.0, 0.75, 0.35))
		return
	if GameManager.get_session() == null:
		_print_line("There is no active session.", Color(1.0, 0.75, 0.35))
		return
	GameManager.add_score(int(args[0]))
	_print_line("Score: %d" % GameManager.get_session().score)


func _cmd_god(_args: PackedStringArray) -> void:
	var enabled := GameManager.toggle_god_mode()
	_print_line("God mode: %s" % ("on" if enabled else "off"))


func _cmd_quit(_args: PackedStringArray) -> void:
	GameManager.quit_game()


func _cmd_scene(args: PackedStringArray) -> void:
	match args[0]:
		"list":
			var scene_ids := PackedStringArray()
			for scene_id in SceneManager.get_scene_ids():
				scene_ids.append(String(scene_id))
			_print_line(", ".join(scene_ids))
		"change":
			if args.size() < 2:
				_print_line("Usage: scene change <id>", Color(1.0, 0.75, 0.35))
				return
			SceneManager.change_scene(StringName(args[1]))
			_print_line("Changing scene to %s" % args[1])
		"reload":
			SceneManager.reload_current()
			_print_line("Reloading current scene.")
		_:
			_print_line("Usage: scene <list|change|reload> [id]", Color(1.0, 0.75, 0.35))


func _cmd_save(args: PackedStringArray) -> void:
	if not args[0].is_valid_int():
		_print_line("Usage: save <slot>", Color(1.0, 0.75, 0.35))
		return
	GameManager.save_game(int(args[0]))
	_print_line("Game saved to slot %d." % args[0])


func _cmd_load(args: PackedStringArray) -> void:
	if not args[0].is_valid_int():
		_print_line("Usage: load <slot>", Color(1.0, 0.75, 0.35))
		return
	GameManager.load_game(int(args[0]))
	_print_line("Game loaded from slot %d." % args[0])


func _cmd_saves(_args: PackedStringArray) -> void:
	for slot in range(SaveManager.AUTOSAVE_SLOT, SaveManager.MAX_MANUAL_SLOTS + 1):
		var info := SaveManager.get_slot_info(slot)
		if bool(info.get("exists", false)):
			_print_line("Slot %d: %s | %s | %.1fs" % [
				slot,
				info.get("scene_id", ""),
				Time.get_datetime_string_from_unix_time(int(info.get("saved_at", 0))),
				float(info.get("playtime", 0.0)),
			])
		else:
			_print_line("Slot %d: empty" % slot, Color(0.6, 0.65, 0.7))
