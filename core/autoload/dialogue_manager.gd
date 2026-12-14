extends Node

class_name DialogueManager

signal dialogue_started(tree_id: StringName)
signal dialogue_line_shown(speaker: StringName, text: String, portrait: StringName)
signal dialogue_option_shown(option_id: StringName, text: String)
signal dialogue_finished(tree_id: StringName)
signal dialogue_option_selected(option_id: StringName)

var _current_tree := {}
var _current_node_id: StringName = &""
var _is_active := false
var _history: Array[Dictionary] = []


func start_dialogue(tree_id: StringName, start_node: StringName = &"start") -> void:
	if _is_active:
		LogManager.warn("Dialogue already active. Finish current dialogue first.", &"dialogue")
		return
	var tree: Dictionary = _load_dialogue_tree(tree_id)
	if tree == null:
		LogManager.error("Dialogue tree not found: %s" % tree_id, &"dialogue")
		return
	_current_tree = tree
	_current_node_id = start_node
	_is_active = true
	_history.clear()
	dialogue_started.emit(tree_id)
	_show_current_node()


func _show_current_node() -> void:
	var node: Dictionary = _current_tree.get(_current_node_id) as Dictionary
	if node == null:
		LogManager.error("Dialogue node not found: %s" % _current_node_id, &"dialogue")
		finish_dialogue()
		return
	var node_type: String = String(node.get("type", ""))
	match node_type:
		"line":
			_show_line_node(node)
		"option":
			_show_option_node(node)
		"jump":
			_current_node_id = StringName(node.get("target", ""))
			_show_current_node()
		"set_flag":
			_set_flag(node.get("flag", ""), node.get("value", true))
			_current_node_id = StringName(node.get("next", ""))
			_show_current_node()
		"if_flag":
			var flag: String = String(node.get("flag", ""))
			var value: bool = bool(_current_tree.get("_flags", {}).get(flag, false))
			var target: String
			if value:
				target = node.get("true_target", "")
			else:
				target = node.get("false_target", "")
			_current_node_id = StringName(target)
			_show_current_node()
		"end":
			finish_dialogue()
		_:
			LogManager.error("Unknown dialogue node type: %s" % node_type, &"dialogue")
			finish_dialogue()


func _show_line_node(node: Dictionary) -> void:
	var speaker: String = String(node.get("speaker", ""))
	var text: String = String(node.get("text", ""))
	var portrait: StringName = StringName(node.get("portrait", ""))
	_history.append({
		"node_id": _current_node_id,
		"speaker": speaker,
		"text": text,
		"portrait": portrait,
		"type": "line"
	})
	dialogue_line_shown.emit(StringName(speaker), text, portrait)
	_current_node_id = StringName(node.get("next", ""))


func _show_option_node(node: Dictionary) -> void:
	var options: Array[Dictionary] = _current_tree.get("options", [])
	for opt in options:
		var opt_id: String = String(opt.get("id", ""))
		var opt_text: String = String(opt.get("text", ""))
		dialogue_option_shown.emit(StringName(opt_id), opt_text)
	_current_node_id = &""


func select_option(option_id: StringName) -> void:
	if not _is_active:
		return
	var node: Dictionary = _current_tree.get(_current_node_id) as Dictionary
	if node == null:
		return
	var options: Array[Dictionary] = node.get("options", [])
	var found: bool = false
	for opt in options:
		if String(opt.get("id", "")) == String(option_id):
			dialogue_option_selected.emit(option_id)
			_current_node_id = StringName(opt.get("next", ""))
			found = true
			break
	if not found:
		LogManager.warn("Option not found: %s" % option_id, &"dialogue")
		return
	_show_current_node()


func finish_dialogue() -> void:
	var tree_id: String = _current_tree.get("_id", &"") as String
	_is_active = false
	_current_tree = {}
	_current_node_id = &""
	dialogue_finished.emit(String(tree_id))


func is_active() -> bool:
	return _is_active


func get_history() -> Array[Dictionary]:
	return _history.duplicate()


func _load_dialogue_tree(tree_id: StringName) -> Dictionary:
	var path: String = "res://data/dialogues/%s.tres" % String(tree_id)
	var res := load(path)
	if res == null:
		return {}
	var raw: Dictionary = res.to_dict()
	var dict: Dictionary = raw.duplicate(true)
	dict["_id"] = tree_id
	return dict


func _set_flag(flag: String, value: Variant) -> void:
	if not _current_tree.has("_flags"):
		_current_tree["_flags"] = {}
	_current_tree["_flags"][flag] = value


func get_flag(flag: String) -> Variant:
	if _current_tree.has("_flags"):
		return _current_tree["_flags"][flag]
	return null
