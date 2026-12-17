class_name PlayerCharacterCatalog
extends RefCounted

const CHARACTER_IDS := ["knight", "barbarian", "mage", "rogue"]

const CHARACTER_NAMES := {
	"knight": "Knight",
	"barbarian": "Barbarian",
	"mage": "Mage",
	"rogue": "Rogue",
}

const CHARACTER_SCENES := {
	"knight": preload("res://entities/player/characters/knight/knight_3d.tscn"),
	"barbarian": preload("res://entities/player/characters/barbarian/barbarian_3d.tscn"),
	"mage": preload("res://entities/player/characters/mage/mage_3d.tscn"),
	"rogue": preload("res://entities/player/characters/rogue/rogue_3d.tscn"),
}


static func is_valid_character(character_id: String) -> bool:
	return CHARACTER_IDS.has(character_id)


static func is_character_available(
	character_id: String,
	selections: Dictionary,
	requesting_peer_id: int,
) -> bool:
	if not is_valid_character(character_id):
		return false
	for peer_id in selections:
		if (
			int(peer_id) != requesting_peer_id
			and String(selections[peer_id]) == character_id
		):
			return false
	return true


static func get_character_name(character_id: String) -> String:
	return String(CHARACTER_NAMES.get(character_id, "Unknown"))


static func get_character_scene(character_id: String) -> PackedScene:
	return CHARACTER_SCENES.get(character_id) as PackedScene
