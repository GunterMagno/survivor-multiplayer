class_name WeaponStats
extends Resource

@export var display_name: String = "Weapon"
@export var weapon_scene: PackedScene
@export var fire_sound: AudioEvent
@export var damage: int = 1
@export var magazine_size: int = 12
@export var reload_time: float = 1.5
@export_range(0.1, 20.0, 0.1) var fire_rate: float = 4.0
@export_range(0.0, 15.0, 0.1) var spread_degrees: float = 0.5
@export_range(1, 16, 1) var pellet_count: int = 1
@export var range: float = 50.0
