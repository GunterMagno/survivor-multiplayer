class_name ShotTracer
extends MeshInstance3D

var _remaining_lifetime := 0.08
var start_point := Vector3.ZERO
var end_point := Vector3.ZERO


func _ready() -> void:
	add_to_group(&"shot_tracer")


func setup(start_position: Vector3, end_position: Vector3) -> void:
	start_point = start_position
	end_point = end_position
	var tracer_mesh := ImmediateMesh.new()
	var tracer_material := StandardMaterial3D.new()
	tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tracer_material.albedo_color = Color(1.0, 0.78, 0.3)
	tracer_material.emission_enabled = true
	tracer_material.emission = Color(1.0, 0.55, 0.12)
	tracer_material.emission_energy_multiplier = 1.5
	tracer_mesh.surface_begin(Mesh.PRIMITIVE_LINES, tracer_material)
	tracer_mesh.surface_add_vertex(start_position)
	tracer_mesh.surface_add_vertex(end_position)
	tracer_mesh.surface_end()
	mesh = tracer_mesh
	set_as_top_level(true)


func _process(delta: float) -> void:
	_remaining_lifetime -= delta
	if _remaining_lifetime <= 0.0:
		queue_free()
