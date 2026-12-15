class_name DebugConsoleView
extends Control

signal command_submitted(command: String)
signal history_previous
signal history_next
signal autocomplete_requested
signal close_requested

@onready var output: RichTextLabel = $Panel/VBox/Output
@onready var input: LineEdit = $Panel/VBox/Input


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	input.keep_editing_on_text_submit = true
	input.text_submitted.connect(_on_text_submitted)
	input.gui_input.connect(_on_input_gui_input)


func write_line(text: String, color: Color = Color.WHITE) -> void:
	output.push_color(color)
	output.add_text(text + "\n")
	output.pop()
	output.scroll_to_line(maxi(0, output.get_line_count() - 1))


func clear_output() -> void:
	output.clear()


func focus_input() -> void:
	input.grab_focus()


func get_input_text() -> String:
	return input.text


func set_input_text(text: String) -> void:
	input.text = text
	input.caret_column = text.length()


func move_caret_to_end() -> void:
	input.caret_column = input.text.length()


func _on_text_submitted(text: String) -> void:
	command_submitted.emit(text)
	input.clear()


func _on_input_gui_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	match event.keycode:
		KEY_UP:
			history_previous.emit()
			accept_event()
		KEY_DOWN:
			history_next.emit()
			accept_event()
		KEY_TAB:
			autocomplete_requested.emit()
			accept_event()
		KEY_ESCAPE:
			close_requested.emit()
			accept_event()
