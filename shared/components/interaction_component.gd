class_name InteractionComponent
extends Node

signal interacted(actor: Node)

@export var prompt: String = "Interact"


func interact(actor: Node) -> void:
	interacted.emit(actor)
