class_name CharacterVisual3D
extends Node3D

signal one_shot_finished(animation_name: StringName)

@export var animation_sources: Array[PackedScene] = []

@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _moving := false
var _active_action: StringName = &""
var _hold_action_on_last_frame := false


func _ready() -> void:
	animation_player.animation_finished.connect(_on_animation_finished)
	if not CharacterAnimationLibrary.merge_into(animation_player, animation_sources):
		return
	set_moving(false)


func set_moving(moving: bool) -> void:
	_moving = moving
	if _active_action.is_empty():
		_play_locomotion()


func play_action(animation_name: StringName, hold_on_last_frame: bool = false) -> bool:
	if not animation_player.has_animation(animation_name):
		return false
	_active_action = animation_name
	_hold_action_on_last_frame = hold_on_last_frame
	animation_player.play(animation_name)
	return true


func has_animation(animation_name: StringName) -> bool:
	return animation_player.has_animation(animation_name)


func get_animation_duration(animation_name: StringName) -> float:
	if not animation_player.has_animation(animation_name):
		return 0.0
	return animation_player.get_animation(animation_name).length


func hold_current_action_on_last_frame() -> void:
	if animation_player.current_animation.is_empty():
		return
	_active_action = &""
	_hold_action_on_last_frame = false
	animation_player.pause()
	animation_player.seek(animation_player.current_animation_length, true)


func _play_locomotion() -> void:
	var animation_name: StringName = &"Running_A" if _moving else &"Idle_A"
	if (
		animation_player.has_animation(animation_name)
		and animation_player.current_animation != animation_name
	):
		animation_player.play(animation_name)


func _on_animation_finished(animation_name: StringName) -> void:
	if _active_action != animation_name:
		return
	_active_action = &""
	if _hold_action_on_last_frame:
		_hold_action_on_last_frame = false
		animation_player.pause()
		one_shot_finished.emit(animation_name)
		return
	one_shot_finished.emit(animation_name)
	_play_locomotion()
