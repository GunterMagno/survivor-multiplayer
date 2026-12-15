extends Control

@onready var players_label: Label = $Menu/Players
@onready var address_label: Label = $Menu/Address
@onready var status_label: Label = $Menu/Status
@onready var copy_id_button: Button = $Menu/CopyIdButton
@onready var invite_friend_button: Button = $Menu/InviteFriendButton
@onready var start_game_button: Button = $Menu/StartGameButton
@onready var menu_button: Button = $Menu/MenuButton


func _ready() -> void:
	invite_friend_button.pressed.connect(_on_invite_friend)
	start_game_button.pressed.connect(_on_start_game)
	menu_button.pressed.connect(_on_menu)
	copy_id_button.pressed.connect(_on_copy_id)
	NetworkManager.lobby_ready.connect(_on_lobby_ready)
	NetworkManager.lobby_failed.connect(_on_lobby_failed)
	NetworkManager.roster_changed.connect(_on_roster_changed)

	if NetworkManager.is_active():
		_refresh()
	else:
		status_label.text = "Creating lobby..."
		NetworkManager.host_lobby()
	_refresh()
	call_deferred("focus_first")


func focus_first() -> void:
	invite_friend_button.grab_focus()


func _on_lobby_ready(_lobby_id: int) -> void:
	status_label.text = "Waiting for players..."
	_refresh()


func _on_lobby_failed(reason: String) -> void:
	status_label.text = reason
	_refresh()


func _on_roster_changed(_members: Array) -> void:
	_refresh()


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
	if not NetworkManager.is_server():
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
		lines.append("%s%s" % [member["name"], suffix])
	if lines.is_empty():
		lines.append("Waiting for players...")
	players_label.text += "\n" + "\n".join(lines)

	var id := NetworkManager.get_lobby_id()
	address_label.text = "Lobby ID: %s" % (str(id) if id != 0 else "-")
	copy_id_button.disabled = id == 0
	invite_friend_button.disabled = id == 0
	start_game_button.disabled = not NetworkManager.is_server()
