extends MeshInstance3D

const ShaderCode = preload("res://core4d/hybrid_cubes.gdshader")
const GeometryJob = preload("res://core4d/hybrid_geometry.gd")
var cells: Array[Vector4i] = []
var has_complex := false
var shader_material: ShaderMaterial

func prepare(map, pivot: Vector4, anchor: Vector3, source: ShaderMaterial, window_radius: int = 10) -> void:
	var data: Dictionary = GeometryJob.prepare(map, pivot, anchor, window_radius)
	publish(data, pivot, anchor, source, window_radius)

func publish(data: Dictionary, pivot: Vector4, anchor: Vector3, source: ShaderMaterial, window_radius: int) -> void:
	cells = data["cells"]
	has_complex = data["has_complex"]
	var minimum: float = data["minimum"]
	var maximum: float = data["maximum"]
	var center: Vector3i = data["center"]
	shader_material = ShaderMaterial.new()
	shader_material.shader = ShaderCode
	for item in source.shader.get_shader_uniform_list():
		var uniform_name: String = item["name"]
		var value = source.get_shader_parameter(uniform_name)
		if value != null:
			shader_material.set_shader_parameter(uniform_name,value)
	shader_material.set_shader_parameter("pivot_xw",Vector2(pivot.x,pivot.w))
	shader_material.set_shader_parameter("anchor_x",anchor.x)
	shader_material.set_shader_parameter("clip_x",Vector2(minimum,maximum))
	material_override = shader_material
	var arrays: Array = data["arrays"]
	var result := ArrayMesh.new()
	if not arrays[Mesh.ARRAY_VERTEX].is_empty():
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT))
	mesh = result
	custom_aabb = AABB(Vector3(anchor.x+minimum-1,center.y-window_radius-1,center.z-window_radius-1),Vector3(maximum-minimum+2,window_radius*2+2,window_radius*2+2))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func set_angle(degrees: float) -> void:
	var radians := deg_to_rad(degrees)
	shader_material.set_shader_parameter("direction_xw",Vector2(cos(radians),sin(radians)))

