extends Node3D

var solid: MeshInstance3D
var outline: MeshInstance3D
var material: StandardMaterial3D
var line_material: StandardMaterial3D

func _ready() -> void:
	material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	solid = MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	solid.mesh = cube
	solid.material_override = material
	solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(solid)
	line_material = StandardMaterial3D.new()
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for axis in range(3):
		for a in [-0.5,0.5]:
			for b in [-0.5,0.5]:
				var p := Vector3.ZERO
				p[axis] = -0.5
				p[(axis+1)%3] = a
				p[(axis+2)%3] = b
				var q := p
				q[axis] = 0.5
				lines.surface_add_vertex(p)
				lines.surface_add_vertex(q)
	lines.surface_end()
	outline = MeshInstance3D.new()
	outline.mesh = lines
	outline.material_override = line_material
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outline)
	hide()

func show_volume(volume: Dictionary, active_w: int, removing: bool) -> void:
	var lo: Vector4i = volume["lo"]
	var hi: Vector4i = volume["hi"]
	if active_w < lo.w or active_w > hi.w:
		hide()
		return
	var dimensions: Vector4i = volume["size"]
	position = (Vector3(lo.x,lo.y,lo.z)+Vector3(hi.x,hi.y,hi.z))*0.5
	var extent := Vector3(dimensions.x,dimensions.y,dimensions.z)+Vector3.ONE*0.015
	solid.scale = extent
	outline.scale = extent
	var color := Color(0.25,0.65,1.0) if not removing else Color(1.0,0.25,0.15)
	if not volume["valid"]:
		color = Color(1.0,0.65,0.1)
	material.albedo_color = Color(color.r,color.g,color.b,0.22)
	line_material.albedo_color = color
	show()
