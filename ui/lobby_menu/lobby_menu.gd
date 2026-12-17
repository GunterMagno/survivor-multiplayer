extends Control

@onready var players_label: Label = $Menu/Players
@onready var address_label: Label = $Menu/Address
@onready var status_label: Label = $Menu/Status
@onready var character_status_label: Label = $Menu/CharacterSection/CharacterStatus
@onready var character_choices: GridContainer = $Menu/CharacterSection/CharacterChoices
@onready var preview_root: Node3D = $Menu/CharacterSection/PreviewContainer/SubViewport/PreviewWorld/PreviewRoot
@onready var preview_camera: Camera3D = $Menu/CharacterSection/PreviewContainer/SubViewport/PreviewWorld/PreviewCamera
@onready var copy_id_button: Button = $Menu/CopyIdButton
@onready var invite_friend_button: Button = $Menu/InviteFriendButton
@onready var start_game_button: Button = $Menu/StartGameButton
@onready var menu_button: Button = $Menu/MenuButton

var _character_buttons: Dictionary = {}
var _preview_character: CharacterVisual3D
var _last_local_character_id := ""


func _ready() -> void:
	_create_character_buttons()
	invite_friend_button.pressed.connect(_on_invite_friend)
	start_game_button.pressed.connect(_on_start_game)
	menu_button.pressed.connect(_on_menu)
	copy_id_button.pressed.connect(_on_copy_id)
	NetworkManager.lobby_ready.connect(_on_lobby_ready)
	NetworkManager.lobby_failed.connect(_on_lobby_failed)
	NetworkManager.roster_changed.connect(_on_roster_changed)
	NetworkManager.character_selections_changed.connect(_on_character_selections_changed)
	NetworkManager.character_selection_rejected.connect(_on_character_selection_rejected)

	if NetworkManager.is_active():
		_refresh()
	else:
		status_label.text = "Creating lobby..."
		NetworkManager.host_lobby()
	_refresh()
	call_deferred("focus_first")


func focus_first() -> void:
	if not _character_buttons.is_empty():
		_character_buttons.values()[0].grab_focus()


func _on_lobby_ready(_lobby_id: int) -> void:
	status_label.text = "Waiting for players..."
	_refresh()


func _on_lobby_failed(reason: String) -> void:
	status_label.text = reason
	_refresh()


func _on_roster_changed(_members: Array) -> void:
	_refresh()


func _on_character_selections_changed() -> void:
	_refresh()


func _on_character_selection_rejected(reason: String) -> void:
	character_status_label.text = reason
	_refresh()


func _create_character_buttons() -> void:
	for character_id in PlayerCharacterCatalog.CHARACTER_IDS:
		var button := Button.new()
		button.custom_minimum_size = Vector2(190.0, 40.0)
		button.toggle_mode = true
		button.text = PlayerCharacterCatalog.get_character_name(character_id)
		button.pressed.connect(_on_character_pressed.bind(character_id))
		character_choices.add_child(button)
		_character_buttons[character_id] = button


func _on_character_pressed(character_id: String) -> void:
	AudioManager.play(&"ui_click")
	NetworkManager.request_character_selection(character_id)


func _on_copy_id() -> void:
	var id := NetworkManager.get_lobby_id()
	if id == 0:
		return
	DisplayServer.clipboard_set(str(id))
	status_label.text = "Lobby ID copied"


func _on_invite_friend() -> void:
	AudioManager.play(&"ui_click")
	NetworkManager.invite_friend()


func _on_start_game() -> void:
	AudioManager.play(&"ui_click")
	if not NetworkManager.can_start_match():
		status_label.text = "Each player needs a different character before starting."
		return
	GameManager.start_match(&"demo_3d")


func _on_menu() -> void:
	AudioManager.play(&"ui_click")
	NetworkManager.leave()
	GameManager.quit_to_menu()


func _refresh() -> void:
	var members := NetworkManager.get_roster()
	players_label.text = "Players: %d/%d" % [members.size(), NetworkManager.MAX_MEMBERS]

	var lines: Array[String] = []
	for member in members:
		var suffix := " (host)" if member["is_host"] else ""
		var character_id := String(member.get("character_id", ""))
		var character_name := (
			PlayerCharacterCatalog.get_character_name(character_id)
			if PlayerCharacterCatalog.is_valid_character(character_id)
			else "choosing..."
		)
		lines.append("%s%s — %s" % [member["name"], suffix, character_name])
	if lines.is_empty():
		lines.append("Waiting for players...")
	players_label.text += "\n" + "\n".join(lines)

	var local_character_id := ""
	if NetworkManager.is_active():
		local_character_id = NetworkManager.get_selected_character(multiplayer.get_unique_id())
	for character_id in _character_buttons:
		var button := _character_buttons[character_id] as Button
		var selected_by := ""
		for member in members:
			if String(member.get("character_id", "")) == character_id:
				if int(member["peer_id"]) != multiplayer.get_unique_id():
					selected_by = String(member["name"])
					break
		var is_selected: bool = String(character_id) == local_character_id
		button.button_pressed = is_selected
		button.disabled = not NetworkManager.is_active() or (
			not is_selected and not selected_by.is_empty()
		)
		button.text = PlayerCharacterCatalog.get_character_name(character_id)
		if is_selected:
			button.text += " (selected)"
		elif not selected_by.is_empty():
			button.text += " (taken by %s)" % selected_by

	if local_character_id != _last_local_character_id:
		_last_local_character_id = local_character_id
		character_status_label.text = (
			"Selected: %s" % PlayerCharacterCatalog.get_character_name(local_character_id)
			if PlayerCharacterCatalog.is_valid_character(local_character_id)
			else "Choose an available character."
		)
	_update_preview(local_character_id)

	var id := NetworkManager.get_lobby_id()
	address_label.text = "Lobby ID: %s" % (str(id) if id != 0 else "-")
	copy_id_button.disabled = id == 0
	invite_friend_button.disabled = id == 0
	start_game_button.disabled = not NetworkManager.can_start_match()


func _update_preview(character_id: String) -> void:
	if not PlayerCharacterCatalog.is_valid_character(character_id):
		if _preview_character != null:
			_preview_character.queue_free()
			_preview_character = null
		return
	if _preview_character != null and _preview_character.name == character_id:
		return
	if _preview_character != null:
		_preview_character.queue_free()
	var scene := PlayerCharacterCatalog.get_character_scene(character_id)
	_preview_character = scene.instantiate() as CharacterVisual3D
	if _preview_character == null:
		push_error("Character preview scene has no CharacterVisual3D root: %s" % character_id)
		return
	_preview_character.name = character_id
	preview_root.add_child(_preview_character)


func _process(delta: float) -> void:
	if _preview_character != null:
		_preview_character.rotate_y(delta * 0.35)
