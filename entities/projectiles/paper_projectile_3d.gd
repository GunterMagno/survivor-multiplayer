class_name PaperProjectile3D
extends Node3D

signal target_hit(target: Node, damage: int)

enum Appearance { CARDBOARD_DART, ORIGAMI_STAR }

const PROJECTILE_GROUP := &"paper_projectile"
const IMPACT_FADE_DURATION := 0.12

@export_range(0.1, 100.0, 0.1) var speed := 24.0
@export_range(0.1, 100.0, 0.1) var maximum_range := 25.0
@export_range(1, 1000, 1) var damage := 1
@export_range(0, 5, 1) var penetration := 0
@export_flags_3d_physics var collision_mask := 5
@export var appearance := Appearance.CARDBOARD_DART

var _direction := Vector3.FORWARD
var _remaining_range := 0.0
var _remaining_penetration := 0
var _excluded_rids: Array[RID] = []
var _damage_authority := false
var _launched := false
var _visual_root: Node3D


func _ready() -> void:
	add_to_group(PROJECTILE_GROUP)
	_build_visual()


func launch(
	start_position: Vector3,
	direction: Vector3,
	source: CollisionObject3D,
	damage_authority: bool
) -> bool:
	if speed <= 0.0 or maximum_range <= 0.0 or damage <= 0 or direction.is_zero_approx():
		push_error("Paper projectile requires positive speed, range, damage, and direction.")
		return false

	_direction = direction.normalized()
	_remaining_range = maximum_range
	_remaining_penetration = penetration
	_damage_authority = damage_authority
	_excluded_rids.clear()
	if source != null:
		_excluded_rids.append(source.get_rid())
	global_position = start_position
	var up := Vector3.FORWARD if absf(_direction.dot(Vector3.UP)) > 0.98 else Vector3.UP
	look_at(start_position + _direction, up)
	_launched = true
	return true


func _physics_process(delta: float) -> void:
	if not _launched:
		return

	var step_distance := minf(speed * delta, _remaining_range)
	var segment_end := global_position + _direction * step_distance
	var segment_start := global_position
	while segment_start.distance_to(segment_end) > 0.001:
		var query := PhysicsRayQueryParameters3D.create(
			segment_start,
			segment_end,
			collision_mask,
			_excluded_rids
		)
		query.collide_with_areas = true
		query.collide_with_bodies = true
		var result := get_world_3d().direct_space_state.intersect_ray(query)
		if result.is_empty():
			break

		var impact_position: Vector3 = result["position"]
		var collider := result.get("collider") as Node
		var target := _find_target(collider)
		if target == null:
			_finish_at(impact_position)
			return
		if _damage_authority:
			target_hit.emit(target, damage)
		if _remaining_penetration <= 0:
			_finish_at(impact_position)
			return

		_remaining_penetration -= 1
		var hit_rid: RID = result["rid"]
		if not _excluded_rids.has(hit_rid):
			_excluded_rids.append(hit_rid)
		segment_start = impact_position + _direction * 0.01

	global_position = segment_end
	_remaining_range -= step_distance
	if _remaining_range <= 0.0:
		queue_free()


func _find_target(collider: Node) -> Node:
	if collider == null:
		return null
	if collider.is_in_group(&"player"):
		return collider

	var current: Node = collider
	while current != null:
		if current.get_node_or_null("HurtboxComponent") is HurtboxComponent:
			return current
		current = current.get_parent()
	return null


func _finish_at(impact_position: Vector3) -> void:
	global_position = impact_position
	_launched = false
	_show_paper_impact(impact_position)
	if _visual_root == null:
		queue_free()
		return

	var tween := create_tween()
	tween.tween_property(_visual_root, "scale", Vector3.ZERO, IMPACT_FADE_DURATION)
	tween.tween_callback(queue_free)


func _build_visual() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "PaperVisual"
	add_child(_visual_root)
	if appearance == Appearance.ORIGAMI_STAR:
		_build_origami_star()
	else:
		_build_cardboard_dart()


func _build_cardboard_dart() -> void:
	_add_mesh(
		_box_mesh(Vector3(0.065, 0.065, 0.19)),
		Vector3(0.0, 0.0, 0.045),
		_paper_material(Color(0.64, 0.38, 0.19))
	)

	var tip := CylinderMesh.new()
	tip.bottom_radius = 0.052
	tip.top_radius = 0.004
	tip.height = 0.12
	tip.radial_segments = 5
	_add_mesh(
		tip,
		Vector3(0.0, 0.0, -0.105),
		_paper_material(Color(0.91, 0.67, 0.35)),
		Vector3(-PI * 0.5, 0.0, 0.0)
	)
	_add_mesh(
		_box_mesh(Vector3(0.13, 0.014, 0.07)),
		Vector3(0.0, 0.0, 0.135),
		_paper_material(Color(0.82, 0.58, 0.31))
	)
	_add_mesh(
		_box_mesh(Vector3(0.02, 0.075, 0.08)),
		Vector3(0.0, 0.0, 0.14),
		_paper_material(Color(0.46, 0.26, 0.14))
	)


func _build_origami_star() -> void:
	var star_mesh := _star_mesh(0.14, 0.055)
	_add_mesh(
		star_mesh,
		Vector3.ZERO,
		_paper_material(Color(0.94, 0.58, 0.19))
	)
	_add_mesh(
		star_mesh,
		Vector3(0.0, 0.0, -0.025),
		_paper_material(Color(0.2, 0.72, 0.7)),
		Vector3(0.0, 0.0, PI / 8.0),
		Vector3(0.68, 0.68, 0.68)
	)

	var center := SphereMesh.new()
	center.radius = 0.035
	center.height = 0.07
	center.radial_segments = 5
	center.rings = 2
	_add_mesh(
		center,
		Vector3(0.0, 0.0, -0.045),
		_paper_material(Color(1.0, 0.86, 0.45))
	)
	_add_mesh(
		_box_mesh(Vector3(0.026, 0.018, 0.2)),
		Vector3(0.0, 0.0, 0.16),
		_paper_material(Color(0.85, 0.82, 0.58))
	)


func _add_mesh(
	mesh: Mesh,
	mesh_position: Vector3,
	material: Material,
	mesh_rotation: Vector3 = Vector3.ZERO,
	mesh_scale: Vector3 = Vector3.ONE
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = mesh_position
	instance.rotation = mesh_rotation
	instance.scale = mesh_scale
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(instance)
	return instance


func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _paper_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _star_mesh(outer_radius: float, inner_radius: float) -> ArrayMesh:
	var points := PackedVector3Array()
	for index in range(8):
		var angle := -PI * 0.5 + float(index) * PI / 4.0
		var radius := outer_radius if index % 2 == 0 else inner_radius
		points.append(Vector3(cos(angle) * radius, sin(angle) * radius, 0.0))

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(points.size()):
		surface.add_vertex(Vector3.ZERO)
		surface.add_vertex(points[index])
		surface.add_vertex(points[(index + 1) % points.size()])
	surface.generate_normals()
	return surface.commit()


func _show_paper_impact(impact_position: Vector3) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var burst := MeshInstance3D.new()
	burst.mesh = _star_mesh(0.095, 0.035)
	burst.material_override = _paper_material(
		Color(0.25, 0.78, 0.68) if appearance == Appearance.ORIGAMI_STAR
		else Color(0.93, 0.68, 0.35)
	)
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(burst)
	burst.global_position = impact_position
	burst.global_rotation = global_rotation
	var tween := burst.create_tween()
	tween.set_parallel(true)
	tween.tween_property(burst, "scale", Vector3.ZERO, IMPACT_FADE_DURATION)
	tween.tween_property(burst, "rotation", rotation + Vector3(0.0, 0.0, PI), IMPACT_FADE_DURATION)
	tween.chain().tween_callback(burst.queue_free)
