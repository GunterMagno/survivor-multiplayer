class_name DebugCommand
extends RefCounted

var name: StringName
var description: String
var usage: String
var min_args: int
var max_args: int
var callable: Callable
var dev_only: bool


func _init(
	p_name: StringName,
	p_description: String,
	p_usage: String,
	p_min_args: int,
	p_max_args: int,
	p_callable: Callable,
	p_dev_only: bool = false
) -> void:
	name = p_name
	description = p_description
	usage = p_usage
	min_args = p_min_args
	max_args = p_max_args
	callable = p_callable
	dev_only = p_dev_only
