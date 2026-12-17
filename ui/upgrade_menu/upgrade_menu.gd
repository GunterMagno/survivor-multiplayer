class_name UpgradeMenu
extends Control

@onready var options_container: HBoxContainer = $Panel/VBox/Options
@onready var status_label: Label = $Panel/VBox/Status

var _selection_sent := false


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	SignalBus.upgrade_selection_rejected.connect(_on_selection_rejected)


func _exit_tree() -> void:
	if SignalBus.upgrade_selection_rejected.is_connected(_on_selection_rejected):
		SignalBus.upgrade_selection_rejected.disconnect(_on_selection_rejected)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func show_options(options: Array) -> void:
	_selection_sent = false
	status_label.text = "Choose one upgrade. The next wave starts after everyone chooses."
	for child in options_container.get_children():
		options_container.remove_child(child)
		child.queue_free()
	for option in options:
		var upgrade_id := String(option.get("id", ""))
		var button := Button.new()
		button.custom_minimum_size = Vector2(210.0, 150.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.text = "%s\n\n%s" % [
			String(option.get("name", "Upgrade")),
			String(option.get("description", "")),
		]
		button.pressed.connect(_on_upgrade_pressed.bind(upgrade_id))
		options_container.add_child(button)


func _on_upgrade_pressed(upgrade_id: String) -> void:
	if _selection_sent:
		return
	_selection_sent = true
	status_label.text = "Waiting for all players to choose..."
	for child in options_container.get_children():
		var button := child as Button
		if button != null:
			button.disabled = true
	SignalBus.upgrade_selected.emit(upgrade_id)


func _on_selection_rejected(reason: String) -> void:
	_selection_sent = false
	status_label.text = reason
	for child in options_container.get_children():
		var button := child as Button
		if button != null:
			button.disabled = false
