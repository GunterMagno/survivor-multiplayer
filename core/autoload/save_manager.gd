extends Node

const SAVE_DIR := "user://saves"
const AUTOSAVE_SLOT := 0
const MIN_MANUAL_SLOT := 1
const MAX_MANUAL_SLOTS := 3
const CURRENT_SCHEMA := 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not _ensure_dir(SAVE_DIR):
		LogManager.error("Could not create save directory: %s" % SAVE_DIR, &"save")
	else:
		LogManager.info("Save system ready at %s" % SAVE_DIR, &"save")


func save_game(slot: int, payload: Dictionary, meta: Dictionary = {}) -> bool:
	var data := _make_save_data(CURRENT_SCHEMA, String(ProjectSettings.get_setting("application/config/version", "0.0.0")), StringName(meta.get("scene_id", "")), float(meta.get("playtime", 0.0)), int(Time.get_unix_time_from_system()), payload)
	var raw := _save_data_to_dict(data)
	raw["checksum"] = _checksum(raw)
	var text := JSON.stringify(raw, "\t")
	if not _write_atomic(_slot_path(slot), text):
		LogManager.error("Could not write save slot %d" % slot, &"save")
		SignalBus.save_failed.emit(slot, "write_failed")
		return false
	LogManager.info("Saved slot %d" % slot, &"save")
	SignalBus.save_completed.emit(slot)
	return true


func load_game(slot: int) -> Dictionary:
	var path := _slot_path(slot)
	var text := _read_text(path)
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		LogManager.error("Save slot %d is not valid JSON" % slot, &"save")
		return {}
	var raw := {}
	if typeof(parsed) == TYPE_DICTIONARY:
		for key in parsed:
			raw[key] = parsed[key]
	else:
		return {}
	var stored_checksum := String(raw.get("checksum", ""))
	if stored_checksum.is_empty() or _checksum(raw) != stored_checksum:
		LogManager.error("Save slot %d failed checksum validation" % slot, &"save")
		return {}
	var migrated := _migrate(raw)
	if migrated.is_empty():
		LogManager.error("Save slot %d could not be migrated" % slot, &"save")
		return {}
	migrated.erase("checksum")
	return migrated


func has_save(slot: int) -> bool:
	return FileAccess.file_exists(_slot_path(slot))


func has_any_save() -> bool:
	return get_latest_slot() != -1


func get_latest_slot() -> int:
	var latest_slot := -1
	var latest_time := -1
	for slot in range(AUTOSAVE_SLOT, MAX_MANUAL_SLOTS + 1):
		var info := get_slot_info(slot)
		if not bool(info.get("exists", false)):
			continue
		var saved_at := int(info.get("saved_at", 0))
		if saved_at > latest_time:
			latest_time = saved_at
			latest_slot = slot
	return latest_slot


func get_slot_info(slot: int) -> Dictionary:
	var raw := load_game(slot)
	if raw.is_empty():
		return {"slot": slot, "exists": false}
	return {
		"slot": slot,
		"exists": true,
		"saved_at": int(raw.get("saved_at", 0)),
		"scene_id": StringName(raw.get("scene_id", "")),
		"playtime": float(raw.get("playtime", 0.0)),
		"game_version": String(raw.get("game_version", "")),
	}


func list_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for slot in range(MIN_MANUAL_SLOT, MAX_MANUAL_SLOTS + 1):
		slots.append(get_slot_info(slot))
	return slots


func delete_save(slot: int) -> bool:
	var path := _slot_path(slot)
	_remove(path + ".tmp")
	_remove(path + ".bak")
	return _remove(path)


func get_slot_path(slot: int) -> String:
	return _slot_path(slot)


func _slot_path(slot: int) -> String:
	return SAVE_DIR.path_join("slot_%02d.json" % slot)


func _checksum(raw: Dictionary) -> String:
	var copy := raw.duplicate(true)
	copy.erase("checksum")
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(_canonical(copy).to_utf8_buffer())
	return context.finish().hex_encode()


func _canonical(value: Variant) -> String:
	match typeof(value):
		TYPE_NIL:
			return "null"
		TYPE_BOOL:
			return "true" if bool(value) else "false"
		TYPE_INT, TYPE_FLOAT:
			return str(float(value))
		TYPE_STRING, TYPE_STRING_NAME:
			return JSON.stringify(String(value))
		TYPE_ARRAY:
			var array_parts := PackedStringArray()
			for item in value:
				array_parts.append(_canonical(item))
			return "[%s]" % ",".join(array_parts)
		TYPE_DICTIONARY:
			var dictionary_parts := PackedStringArray()
			for key in value:
				dictionary_parts.append("%s:%s" % [
					JSON.stringify(String(key)),
					_canonical(value[key]),
				])
			return "{%s}" % ",".join(dictionary_parts)
		_:
			return JSON.stringify(str(value))


# -- Internal helper classes as dictionaries (no class_name to avoid GDScript 4.8 restrictions) --

func _make_save_data(schema: int, game_version: String, scene_id: StringName, playtime: float, saved_at: int, payload: Dictionary) -> Dictionary:
	return {
		"schema": schema,
		"game_version": game_version,
		"scene_id": scene_id,
		"playtime": playtime,
		"saved_at": saved_at,
		"payload": payload,
	}


func _save_data_to_dict(data: Dictionary) -> Dictionary:
	return {
		"schema": data.get("schema", CURRENT_SCHEMA),
		"game_version": data.get("game_version", ""),
		"scene_id": String(data.get("scene_id", "")),
		"playtime": float(data.get("playtime", 0.0)),
		"saved_at": int(data.get("saved_at", 0)),
		"payload": data.get("payload", {}),
	}


func _migrate(raw: Dictionary) -> Dictionary:
	var schema := int(raw.get("schema", 0))
	if schema == CURRENT_SCHEMA:
		return raw
	if schema > CURRENT_SCHEMA:
		push_warning("Save schema %d is newer than supported schema %d" % [schema, CURRENT_SCHEMA])
		return {}
	var migrated := raw.duplicate(true)
	while schema < CURRENT_SCHEMA:
		match schema:
			0:
				migrated["payload"] = migrated.get("payload", {})
				migrated["game_version"] = migrated.get("game_version", "0.0.0")
				migrated["scene_id"] = migrated.get("scene_id", "demo_2d")
				migrated["playtime"] = float(migrated.get("playtime", 0.0))
				migrated["saved_at"] = int(migrated.get("saved_at", 0))
				schema = 1
				migrated["schema"] = schema
			_:
				return {}
	return migrated


# -- File storage helpers --

func _ensure_dir(path: String) -> bool:
	if DirAccess.open(path) != null:
		return true
	var parent := DirAccess.open(path.get_base_dir())
	if parent == null:
		return false
	return parent.make_dir(path.get_file()) == OK


func _write_atomic(path: String, content: String) -> bool:
	if not _ensure_dir(path.get_base_dir()):
		return false
	var tmp_path := path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.flush()
	file.close()
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return false
	var file_name := path.get_file()
	var tmp_name := file_name + ".tmp"
	var bak_name := file_name + ".bak"
	if dir.file_exists(file_name):
		if dir.file_exists(bak_name):
			dir.remove(bak_name)
		var backup_error := dir.rename(file_name, bak_name)
		if backup_error != OK:
			return false
	return dir.rename(tmp_name, file_name) == OK


func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


func _remove(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return false
	return dir.remove(path.get_file()) == OK
