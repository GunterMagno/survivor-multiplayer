class_name CharacterAnimationLibrary
extends RefCounted

const LOOPING_ANIMATIONS := [
	&"Idle_A",
	&"Idle_B",
	&"Running_A",
	&"Running_B",
	&"Walking_A",
	&"Walking_B",
	&"Walking_C",
]


static func merge_into(
	target: AnimationPlayer,
	animation_scenes: Array[PackedScene],
) -> bool:
	var merged := AnimationLibrary.new()
	for scene in animation_scenes:
		var source_root := scene.instantiate()
		var source_player := _find_animation_player(source_root)
		if source_player == null:
			push_error("Animation scene has no AnimationPlayer: %s" % scene.resource_path)
			source_root.free()
			return false

		for library_name in source_player.get_animation_library_list():
			var source_library := source_player.get_animation_library(library_name)
			for animation_name in source_library.get_animation_list():
				if merged.has_animation(animation_name):
					continue
				var source_animation := source_library.get_animation(animation_name)
				var animation := source_animation.duplicate() as Animation
				if animation == null:
					push_error("Could not duplicate animation '%s'." % animation_name)
					source_root.free()
					return false
				if LOOPING_ANIMATIONS.has(animation_name):
					animation.loop_mode = Animation.LOOP_LINEAR
				var error := merged.add_animation(animation_name, animation)
				if error != OK:
					push_error("Could not add animation '%s': %s" % [animation_name, error_string(error)])
					source_root.free()
					return false
		source_root.free()

	if merged.get_animation_list().is_empty():
		push_error("Animation sources did not provide any animations.")
		return false
	if target.has_animation_library(&""):
		target.remove_animation_library(&"")
	var error := target.add_animation_library(&"", merged)
	if error != OK:
		push_error("Could not install character animation library: %s" % error_string(error))
		return false
	return true


static func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var player := _find_animation_player(child)
		if player != null:
			return player
	return null
