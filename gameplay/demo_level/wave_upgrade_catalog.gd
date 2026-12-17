class_name WaveUpgradeCatalog
extends RefCounted

const OPTION_COUNT := 3
const UPGRADES := [
	{
		"id": "vitality",
		"name": "Vitality",
		"description": "+25 maximum health and heal 25 health.",
		"max_stacks": 15,
	},
	{
		"id": "damage",
		"name": "Weapon Power",
		"description": "+10% weapon damage.",
		"max_stacks": 20,
	},
	{
		"id": "mobility",
		"name": "Mobility",
		"description": "+10% movement speed.",
		"max_stacks": 10,
	},
	{
		"id": "rapid_fire",
		"name": "Rapid Fire",
		"description": "+10% weapon fire rate.",
		"max_stacks": 10,
	},
	{
		"id": "armor",
		"name": "Armor",
		"description": "Take 10% less contact damage.",
		"max_stacks": 5,
	},
	{
		"id": "penetration",
		"name": "Piercing Rounds",
		"description": "Bullets pass through one additional enemy.",
		"max_stacks": 3,
	},
	{
		"id": "recovery",
		"name": "Recovery",
		"description": "Restore up to 25 health.",
		"max_stacks": 999,
	},
]


static func roll_options(
	stacks: Dictionary,
	random: RandomNumberGenerator
) -> Array[Dictionary]:
	var available: Array[Dictionary] = []
	for upgrade in UPGRADES:
		var upgrade_id := String(upgrade["id"])
		if int(stacks.get(upgrade_id, 0)) < int(upgrade["max_stacks"]):
			available.append(upgrade)
	if available.size() < OPTION_COUNT:
		push_error("The upgrade catalog must have at least three available options.")
		return []

	for index in range(available.size() - 1, 0, -1):
		var swap_index := random.randi_range(0, index)
		var temporary := available[index]
		available[index] = available[swap_index]
		available[swap_index] = temporary

	var options: Array[Dictionary] = []
	for index in range(OPTION_COUNT):
		options.append(available[index].duplicate(true))
	return options


static func get_upgrade(upgrade_id: String) -> Dictionary:
	for upgrade in UPGRADES:
		if String(upgrade["id"]) == upgrade_id:
			return upgrade.duplicate(true)
	return {}
