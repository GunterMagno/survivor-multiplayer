class_name CommandRegistry
extends RefCounted

var _commands := {}


func add(
	name: StringName,
	description: String,
	usage: String,
	min_args: int,
	max_args: int,
	callable: Callable,
	dev_only: bool = false
) -> void:
	_commands[name] = DebugCommand.new(
		name, description, usage, min_args, max_args, callable, dev_only
	)


func get_command(name: StringName) -> DebugCommand:
	return _commands.get(name)


func has_command(name: StringName) -> bool:
	return _commands.has(name)


func get_commands() -> Array[DebugCommand]:
	var commands: Array[DebugCommand] = []
	for key in _commands:
		commands.append(_commands[key])
	commands.sort_custom(func(a: DebugCommand, b: DebugCommand) -> bool:
		return String(a.name) < String(b.name)
	)
	return commands


func get_names() -> PackedStringArray:
	var names := PackedStringArray()
	for key in _commands:
		names.append(String(key))
	names.sort()
	return names
