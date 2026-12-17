extends Node

enum GameState {
	BOOT,
	MAIN_MENU,
	PLAYING,
	PAUSED,
}

var session: GameSession
var current_state: GameState = GameState.BOOT
var god_mode := false

var _booted := false
var _gameplay_controller: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false


func boot() -> void:
	if _booted:
		return
	_booted = true
	AudioManager.apply_settings()
	LogManager.info("Game booting", &"game")
	await _go_to_main_menu()


func start_new_game(scene_id: StringName = "demo_3d") -> void:
	if not SceneManager.has_scene(scene_id):
		LogManager.warn("Unknown scene '%s', falling back to demo_3d" % scene_id, &"game")
		scene_id = "demo_3d"
	session = GameSession.new()
	session.reset(scene_id, 100, _default_position(scene_id))
	god_mode = false
	await SceneManager.change_scene(scene_id)
	if SceneManager.current_scene_id != scene_id:
		return
	_enter_playing()
	SignalBus.game_started.emit()
	LogManager.info("New game started: %s" % scene_id, &"game")


func join_game() -> void:
	pass
	#NetworkManager.join()


## Starts the match on every peer. Only the host (Steam lobby owner) may call it.
func start_match(scene_id: StringName = "demo_3d") -> void:
	if not multiplayer.has_multiplayer_peer():
		await start_new_game(scene_id)
		return
	if not multiplayer.is_server():
		LogManager.warn("Only the host can start a match", &"net")
		return
	LogManager.info("Starting match on all peers: %s" % scene_id, &"net")
	_start_match_rpc.rpc(scene_id)


@rpc("authority", "call_local", "reliable")
func _start_match_rpc(scene_id: StringName) -> void:
	await start_new_game(scene_id)

func pause_game() -> void:
	if current_state != GameState.PLAYING:
		return
	current_state = GameState.PAUSED
	get_tree().paused = true
	UIManager.push_screen("pause_menu")
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	SignalBus.game_paused.emit(true)
	LogManager.debug("Game paused", &"game")


func resume_game() -> void:
	if current_state != GameState.PAUSED:
		return
	UIManager.pop_screen(UIManager.LAYER_MENU)
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	current_state = GameState.PLAYING
	SignalBus.game_paused.emit(false)
	SignalBus.game_resumed.emit()
	LogManager.debug("Game resumed", &"game")


func toggle_pause() -> void:
	if current_state == GameState.PLAYING:
		pause_game()
	elif current_state == GameState.PAUSED:
		resume_game()


func quit_to_menu() -> void:
	#if session != null and _gameplay_controller != null:
	#	save_game(SaveManager.AUTOSAVE_SLOT)
	session = null
	_gameplay_controller = null
	god_mode = false
	await _go_to_main_menu()
	LogManager.info("Returned to main menu", &"game")


func quit_game() -> void:
	#if session != null and _gameplay_controller != null:
	#	save_game(SaveManager.AUTOSAVE_SLOT)
	LogManager.info("Quitting game", &"game")
	get_tree().quit()


func register_gameplay_controller(controller: Node) -> void:
	_gameplay_controller = controller


func unregister_gameplay_controller(controller: Node) -> void:
	if _gameplay_controller == controller:
		_gameplay_controller = null


func get_session() -> GameSession:
	return session


func has_active_session() -> bool:
	return session != null


func current_scene_id() -> StringName:
	if SceneManager.current_scene_id != "":
		return SceneManager.current_scene_id
	if session != null:
		return session.scene_id
	return ""


func add_score(amount: int) -> void:
	if session == null:
		return
	session.add_score(amount)
	SignalBus.score_changed.emit(session.score)


func toggle_god_mode() -> bool:
	god_mode = not god_mode
	return god_mode


func _process(delta: float) -> void:
	if current_state == GameState.PLAYING and session != null:
		session.playtime += delta


func _unhandled_input(event: InputEvent) -> void:
	if DebugConsole.visible:
		return
	if not InputMap.has_action("ui_pause"):
		return
	if event.is_action_pressed("ui_pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _go_to_main_menu() -> void:
	current_state = GameState.MAIN_MENU
	get_tree().paused = false
	UIManager.clear_all()
	UIManager.hide_hud()
	await SceneManager.change_scene("main_menu")


func _enter_playing() -> void:
	current_state = GameState.PLAYING
	get_tree().paused = false
	UIManager.clear_layer(UIManager.LAYER_MENU)
	UIManager.clear_layer(UIManager.LAYER_MODAL)
	UIManager.show_hud()


func _default_position(scene_id: StringName) -> Array:
	if scene_id == "demo_3d":
		return [0.0, 0.6, 0.0]
	return [640.0, 360.0]


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		#if session != null and _gameplay_controller != null:
		#	save_game(SaveManager.AUTOSAVE_SLOT)
		get_tree().quit()
