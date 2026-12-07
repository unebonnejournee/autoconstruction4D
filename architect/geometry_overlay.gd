extends Node3D
var work_material := ShaderMaterial.new()
const Section = preload("res://core4d/section4d.gd")
const Builder = preload("res://core4d/mesh_builder4d.gd")
var chunks: Dictionary = {}
var cache: Dictionary = {}
var last_w: int = 2147483647
func _ready() -> void:
	work_material.shader = preload("res://architect/work_light.gdshader")
func rebuild(tilemap, renderer, w: int) -> void:
	if last_w != w:
		for node in chunks.values():
			remove_child(node)
			node.queue_free()
		chunks.clear()
	last_w = w
	for chunk in renderer.dirty_chunks:
		if chunks.has(chunk):
			var old: Node3D = chunks[chunk]
			remove_child(old)
			old.queue_free()
			chunks.erase(chunk)
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var origin: Vector3i = chunk * 8
		for x in range(origin.x,origin.x+8):
			for y in range(origin.y,origin.y+8):
				for z in range(origin.z,origin.z+8):
					var p := Vector4i(x,y,z,w)
					if not renderer.previous.has(p) or renderer.is_cube(p):
						continue
					var planes: Array[Dictionary] = tilemap.get_tile_planes(p)
					var key := str(planes)
					if not cache.has(key):
						var section: Dictionary = Section.intersect(planes,Vector4i.ZERO,Vector4.ZERO,0.0)
						var mesh: ArrayMesh = Builder.build_mesh(section)
						if cache.size() >= 512:
							cache.erase(cache.keys()[0])
						cache[key] = mesh.surface_get_arrays(0) if mesh.get_surface_count()>0 else []
					var data: Array = cache[key]
					if data.is_empty():
						continue
					for v in data[Mesh.ARRAY_VERTEX]:
						vertices.append(v+Vector3(x,y,z))
					normals.append_array(data[Mesh.ARRAY_NORMAL])
		if vertices.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = work_material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		chunks[chunk] = node
