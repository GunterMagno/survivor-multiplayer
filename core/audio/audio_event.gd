class_name AudioEvent
extends Resource

@export var id: StringName
@export var stream: AudioStream
@export var bus: StringName = &"SFX"
@export var volume_db: float = 0.0
@export var pitch_scale: float = 1.0
@export var pitch_jitter: float = 0.0
@export var max_polyphony: int = 1
