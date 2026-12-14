extends Control

@onready var slot_list: VBoxContainer = $Panel/VBox/SlotList
@onready var back_button: Button = $Panel/VBox/BackButton


func _ready() -> void:
	back_button.pressed.connect(_close)
	_refresh()


func focus_first() -> void:
	back_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	for child in slot_list.get_children():
		slot_list.remove_child(child)
		child.queue_free()
	for info in SaveManager.list_slots():
		var slot := int(info.get("slot", 0))
		var exists := bool(info.get("exists", false))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if exists:
			label.text = "Slot %d | %s | %s | %.1fs" % [
				slot,
				String(info.get("scene_id", "")),
				Time.get_datetime_string_from_unix_time(int(info.get("saved_at", 0))),
				float(info.get("playtime", 0.0)),
			]
		else:
			label.text = "Slot %d | Empty" % slot
			label.modulate = Color(0.65, 0.7, 0.8)
		row.add_child(label)
		if GameManager.has_active_session():
			var save_button := Button.new()
			save_button.text = "Save"
			save_button.pressed.connect(_on_save.bind(slot))
			row.add_child(save_button)
		var load_button := Button.new()
		load_button.text = "Load"
		load_button.disabled = not exists
		load_button.pressed.connect(_on_load.bind(slot))
		row.add_child(load_button)
		var delete_button := Button.new()
		delete_button.text = "Delete"
		delete_button.disabled = not exists
		delete_button.pressed.connect(_on_delete.bind(slot))
		row.add_child(delete_button)
		slot_list.add_child(row)


func _on_save(slot: int) -> void:
	AudioManager.play(&"ui_click")
	GameManager.save_game(slot)
	_refresh()


func _on_load(slot: int) -> void:
	AudioManager.play(&"ui_click")
	GameManager.load_game(slot)


func _on_delete(slot: int) -> void:
	AudioManager.play(&"ui_click")
	SaveManager.delete_save(slot)
	_refresh()


func _close() -> void:
	AudioManager.play(&"ui_click")
	UIManager.pop_screen(UIManager.LAYER_MODAL)
