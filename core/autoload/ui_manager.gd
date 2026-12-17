extends Node

const LAYER_HUD := 10
const LAYER_MENU := 20
const LAYER_MODAL := 30
const LAYER_DEBUG := 100

var screens := {
	"main_menu": "res://ui/main_menu/main_menu.tscn",
	"pause_menu": "res://ui/pause_menu/pause_menu.tscn",
	"settings_menu": "res://ui/settings_menu/settings_menu.tscn",
	"save_menu": "res://ui/save_menu/save_menu.tscn",
	"hud": "res://ui/hud/hud.tscn",
	"upgrade_menu": "res://ui/upgrade_menu/upgrade_menu.tscn",
	"debug_console": "res://ui/debug_console/debug_console.tscn",
}

var _layers := {}
var _stacks := {}
var _instances := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for layer in [LAYER_HUD, LAYER_MENU, LAYER_MODAL, LAYER_DEBUG]:
		_create_layer(layer)
		_stacks[layer] = []
	LogManager.info("UI manager ready with %d screens" % screens.size(), &"ui")


func push_screen(id: StringName) -> Control:
	var path: String = screens.get(id, "") as String
	if path == "":
		LogManager.warn("Unknown UI screen: %s" % id, &"ui")
		return null
	if _instances.has(id):
		var instance: Control = _instances.get(id) as Control
		return instance
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		LogManager.error("Could not load UI scene: %s" % path, &"ui")
		return null
	var instance: Control = scene.instantiate() as Control
	var layer := LAYER_MENU
	_layers[layer].add_child(instance)
	_stacks[layer].append(id)
	_instances[id] = instance
	if instance.has_method("focus_first"):
		instance.call_deferred("focus_first")
	return instance


func pop_screen(layer: int = LAYER_MENU) -> void:
	var stack: Array = _stacks.get(layer, []) as Array as Array
	if stack.is_empty():
		return
	var id: StringName = stack.pop_back()
	_free_screen(id)


func hide_screen(id: StringName) -> void:
	for layer in _stacks:
		var stack := []
		if _stacks.has(layer):
			stack = _stacks[layer] as Array
			if stack.has(id):
				stack.erase(id)
				_free_screen(id)


func clear_layer(layer: int) -> void:
	var stack := []
	if _stacks.has(layer):
		stack = _stacks[layer] as Array
	for id in stack.duplicate():
		_free_screen(id)
	stack.clear()


func clear_all() -> void:
	for layer in _stacks:
		clear_layer(layer)


func show_hud() -> void:
	if _instances.has("hud"):
		return
	push_screen("hud")


func hide_hud() -> void:
	hide_screen("hud")


func get_screen(id: StringName) -> Control:
	var instance: Control = _instances.get(id) as Control
	return instance


func _create_layer(index: int) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "Layer%d" % index
	layer.layer = index
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_layers[index] = layer


func _free_screen(id: StringName) -> void:
	var instance: Control = _instances.get(id)
	if instance != null:
		instance.queue_free()
	_instances.erase(id)
