extends Node3D

const HEX_GRASS: PackedScene = preload(
	"res://gameplay/demo_level/assets/world/medieval_hexagon/Assets/gltf/tiles/base/hex_grass.gltf"
)
const HEX_ROAD: PackedScene = preload(
	"res://gameplay/demo_level/assets/world/medieval_hexagon/Assets/gltf/tiles/roads/hex_road_A.gltf"
)
const HEX_CROSSROADS: PackedScene = preload(
	"res://gameplay/demo_level/assets/world/medieval_hexagon/Assets/gltf/tiles/roads/hex_road_M.gltf"
)
const TAVERN: PackedScene = preload(
	"res://gameplay/demo_level/assets/world/medieval_hexagon/Assets/gltf/buildings/green/building_tavern_green.gltf"
)
const CHURCH: PackedScene = preload(
	"res://gameplay/demo_level/assets/world/medieval_hexagon/Assets/gltf/buildings/green/building_church_green.gltf"
)
const BLACKSMITH: PackedScene = preload(
	"res://gameplay/demo_level/assets/world/medieval_hexagon/Assets/gltf/buildings/green/building_blacksmith_green.gltf"
)
const HOME: PackedScene = preload(
	"res://gameplay/demo_level/assets/world/medieval_hexagon/Assets/gltf/buildings/green/building_home_A_green.gltf"
)
const TOWER: PackedScene = preload(
	"res://gameplay/demo_level/assets/world/medieval_hexagon/Assets/gltf/buildings/green/building_tower_A_green.gltf"
)
const TREE_SCENES: Array[PackedScene] = [
	preload(
		"res://gameplay/demo_level/assets/world/forest/Assets/gltf/Tree_2_A_Color1.gltf"
	),
	preload(
		"res://gameplay/demo_level/assets/world/forest/Assets/gltf/Tree_3_B_Color1.gltf"
	),
	preload(
		"res://gameplay/demo_level/assets/world/medieval_hexagon/Assets/gltf/decoration/nature/trees_A_large.gltf"
	),
]
const BUSH_SCENES: Array[PackedScene] = [
	preload(
		"res://gameplay/demo_level/assets/world/forest/Assets/gltf/Bush_2_A_Color1.gltf"
	),
	preload(
		"res://gameplay/demo_level/assets/world/forest/Assets/gltf/Bush_4_C_Color1.gltf"
	),
]
const ROCK_SCENES: Array[PackedScene] = [
	preload(
		"res://gameplay/demo_level/assets/world/forest/Assets/gltf/Rock_1_G_Color1.gltf"
	),
	preload(
		"res://gameplay/demo_level/assets/world/medieval_hexagon/Assets/gltf/decoration/nature/rock_single_C.gltf"
	),
]

const HEX_ROW_SPACING := 1.7320508
const STRUCTURE_LAYOUT := [
	[TAVERN, Vector3(-11.0, 0.0, -7.5), 2.0, 0.0],
	[CHURCH, Vector3(11.0, 0.0, -7.5), 2.0, PI],
	[BLACKSMITH, Vector3(-11.0, 0.0, 7.5), 2.0, PI * 0.5],
	[HOME, Vector3(11.0, 0.0, 7.5), 2.0, -PI * 0.5],
	[TOWER, Vector3(0.0, 0.0, -12.0), 2.1, 0.0],
	[HOME, Vector3(0.0, 0.0, 12.0), 2.0, PI],
]
const TREE_POSITIONS := [
	Vector3(-13.0, 0.0, -12.0), Vector3(-8.0, 0.0, -13.0),
	Vector3(8.0, 0.0, -13.0), Vector3(13.0, 0.0, -12.0),
	Vector3(-14.0, 0.0, -5.0), Vector3(14.0, 0.0, -5.0),
	Vector3(-14.0, 0.0, 5.0), Vector3(14.0, 0.0, 5.0),
	Vector3(-13.0, 0.0, 12.0), Vector3(-8.0, 0.0, 13.0),
	Vector3(8.0, 0.0, 13.0), Vector3(13.0, 0.0, 12.0),
]
const BUSH_POSITIONS := [
	Vector3(-10.0, 0.0, -10.0), Vector3(-7.0, 0.0, -11.0),
	Vector3(7.0, 0.0, -11.0), Vector3(10.0, 0.0, -10.0),
	Vector3(-10.0, 0.0, 10.0), Vector3(-7.0, 0.0, 11.0),
	Vector3(7.0, 0.0, 11.0), Vector3(10.0, 0.0, 10.0),
]
const ROCK_POSITIONS := [
	Vector3(-12.0, 0.0, -8.0), Vector3(12.0, 0.0, -8.0),
	Vector3(-12.0, 0.0, 8.0), Vector3(12.0, 0.0, 8.0),
]


func _ready() -> void:
	_build_hex_floor()
	_build_structures()
	_build_forest()
	_configure_environment()


func _build_hex_floor() -> void:
	var tiles := Node3D.new()
	tiles.name = "HexTiles"
	add_child(tiles)
	for row in range(-5, 6):
		var stagger := float(posmod(row, 2))
		for column in range(-4, 5):
			var tile_scene := HEX_GRASS
			if column == 0:
				tile_scene = HEX_CROSSROADS if row == 0 else HEX_ROAD
			var tile := _place(
				tiles,
				tile_scene,
				Vector3(float(column) * 2.0 + stagger, 0.01, float(row) * HEX_ROW_SPACING)
			)
			if tile != null:
				tile.name = "Hex_%d_%d" % [row, column]


func _build_structures() -> void:
	var structures := Node3D.new()
	structures.name = "Structures"
	add_child(structures)
	for entry in STRUCTURE_LAYOUT:
		_place(structures, entry[0], entry[1], entry[2], entry[3])


func _build_forest() -> void:
	var forest := Node3D.new()
	forest.name = "Forest"
	add_child(forest)
	for index in range(TREE_POSITIONS.size()):
		_place(
			forest,
			TREE_SCENES[index % TREE_SCENES.size()],
			TREE_POSITIONS[index],
			1.0 + float(index % 3) * 0.08,
			float(index % 6) * PI / 3.0
		)
	for index in range(BUSH_POSITIONS.size()):
		_place(
			forest,
			BUSH_SCENES[index % BUSH_SCENES.size()],
			BUSH_POSITIONS[index],
			0.9,
			float(index % 4) * PI / 2.0
		)
	for index in range(ROCK_POSITIONS.size()):
		_place(
			forest,
			ROCK_SCENES[index % ROCK_SCENES.size()],
			ROCK_POSITIONS[index],
			1.1,
			float(index % 3) * PI / 3.0
		)


func _place(
	parent: Node3D,
	scene: PackedScene,
	position: Vector3,
	scale_value: float = 1.0,
	yaw: float = 0.0
) -> Node3D:
	var instance := scene.instantiate() as Node3D
	if instance == null:
		push_error("Medieval arena asset root is not a Node3D: %s" % scene.resource_path)
		return null
	instance.position = position
	instance.scale = Vector3.ONE * scale_value
	instance.rotation.y = yaw
	parent.add_child(instance)
	return instance


func _configure_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.18, 0.25, 0.28)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.72, 0.65)
	environment.ambient_light_energy = 0.8
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.42, 0.53, 0.49)
	environment.fog_density = 0.004
	var world_environment := WorldEnvironment.new()
	world_environment.name = "WorldEnvironment"
	world_environment.environment = environment
	add_child(world_environment)
