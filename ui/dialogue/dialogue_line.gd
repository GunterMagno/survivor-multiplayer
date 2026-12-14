class_name DialogueLine
extends Node

signal line_complete

@export var speaker: String = ""
@export var text: String = ""
@export var portrait: StringName = &""

var _typing_speed: float = 0.03
var _is_typing := false
var _typing_tween: Tween


func show_line() -> void:
	DialogueManager.dialogue_line_shown.emit(StringName(speaker), text, portrait)
	if text.is_empty():
		line_complete.emit()
		return
	_is_typing = true
	var full_text := text
	text = ""
	_typing_tween = create_tween()
	_typing_tween.tween_callback(func():
		var current_len: int = text.length()
		if current_len < full_text.length():
			text = full_text.substr(0, current_len + 1)
		else:
			_is_typing = false
			line_complete.emit()
	)
	_typing_tween.tween_interval(_typing_speed).set_loops(full_text.length())


func skip_typing() -> void:
	if _typing_tween != null:
		_typing_tween.kill()
		_typing_tween = null
	_is_typing = false
	line_complete.emit()


func is_typing() -> bool:
	return _is_typing