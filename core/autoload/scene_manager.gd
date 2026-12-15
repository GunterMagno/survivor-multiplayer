extends Node

const LOADING_SCENE: PackedScene = preload("res://ui/boot/loading/loading_screen.tscn")

var scenes := {
	"main_menu": "res://ui/main_menu/main_menu.tscn",
	"lobby_menu": "res://ui/lobby_menu/lobby_menu.tscn",
	"demo_2d": "res://gameplay/demo_level/demo_level_2d.tscn",
	"demo_3d": "res://gameplay/demo_level/demo_level_3d.tscn",
}

var current_scene_id: StringName = ""
var _is_loading := false
var _loading_screen: CanvasLayer
var _progress := [0.0]
var _payload := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	LogManager.info("Scene manager ready with %d scenes" % scenes.size(), &"scene")


func change_scene(scene_id: StringName, payload: Dictionary = {}) -> void:
	if _is_loading:
		LogManager.warn("Scene change already in progress", &"scene")
		return
	var path: String = scenes.get(scene_id, "") as String
	if path == "":
		LogManager.error("Unknown scene: %s" % scene_id, &"scene")
		SignalBus.scene_load_failed.emit(scene_id, "unknown_scene")
		return
	_is_loading = true
	_payload = payload.duplicate(true)
	SignalBus.scene_load_started.emit(scene_id)
	LogManager.info("Loading scene: %s" % scene_id, &"scene")
	if scene_id != "main_menu":
		_show_loading()
	var request_error := ResourceLoader.load_threaded_request(path)
	if request_error != OK:
		_fail(scene_id, "request_failed")
		return
	while true:
		var status := ResourceLoader.load_threaded_get_status(path, _progress)
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				var value := float(_progress[0]) if not _progress.is_empty() else 0.0
				_update_loading(value)
				SignalBus.scene_load_progress.emit(value)
				await get_tree().process_frame
			ResourceLoader.THREAD_LOAD_LOADED:
				break
			_:
				_fail(scene_id, "load_failed")
				return
	_update_loading(1.0)
	var packed := ResourceLoader.load_threaded_get(path) as PackedScene
	if packed == null:
		_fail(scene_id, "packed_scene_null")
		return
	var change_error := get_tree().change_scene_to_packed(packed)
	if change_error != OK:
		_fail(scene_id, "change_failed")
		return
	await get_tree().process_frame
	await get_tree().process_frame
	current_scene_id = scene_id
	_is_loading = false
	_hide_loading()
	SignalBus.scene_loaded.emit(scene_id)
	LogManager.info("Scene ready: %s" % scene_id, &"scene")


func reload_current() -> void:
	if current_scene_id == "":
		LogManager.warn("No current scene to reload", &"scene")
		return
	await change_scene(current_scene_id)


func has_scene(scene_id: StringName) -> bool:
	return scenes.has(scene_id)


func get_scene_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in scenes:
		ids.append(key)
	return ids


func get_payload() -> Dictionary:
	return _payload


func consume_payload() -> Dictionary:
	var payload := _payload
	_payload = {}
	return payload


func _show_loading() -> void:
	if _loading_screen == null:
		_loading_screen = LOADING_SCENE.instantiate() as CanvasLayer
		add_child(_loading_screen)
	_loading_screen.visible = true
	_update_loading(0.0)


func _update_loading(value: float) -> void:
	if _loading_screen != null and _loading_screen.has_method("set_progress"):
		_loading_screen.set_progress(value)


func _hide_loading() -> void:
	if _loading_screen != null:
		_loading_screen.queue_free()
		_loading_screen = null


func _fail(scene_id: StringName, reason: String) -> void:
	_is_loading = false
	_hide_loading()
	LogManager.error("Scene load failed: %s (%s)" % [scene_id, reason], &"scene")
	SignalBus.scene_load_failed.emit(scene_id, reason)
