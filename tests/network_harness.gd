extends Node


func _ready() -> void:
	var runner := Node.new()
	runner.name = &"NetworkRunner"
	runner.set_script(load("res://tests/network_runner.gd"))
	get_tree().root.add_child.call_deferred(runner)
