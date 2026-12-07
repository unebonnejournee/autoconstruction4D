
class_name SliceRenderer
extends Node3D

const Lighting = preload(
    "res://core4d/lighting4d.gd"
)

const VoxelShader = preload(
    "res://core4d/chunk_opaque.gdshader"
)

const MeshBuilder = preload(
    "res://core4d/mesh_builder4d.gd"
)

var beam_initialized: bool = false
var occlusion_enabled: bool = false
var occlusion_camera := Vector3.ZERO
var occlusion_target := Vector3.ZERO

const CubeSurface = preload("res://core4d/cube_surface.gd")
var cube_surface = CubeSurface.new()
var perf_index_usec: int = 0
var perf_cube_usec: int = 0
var perf_chunk_usec: int = 0
var perf_chunk_max_usec: int = 0
var perf_chunk_count: int = 0
var aligned_cells: Dictionary = {}
var aligned_mode: bool = false
var greedy_orientation: int = 0
var aligned_meshes: Dictionary = {}

const CACHE_LIMIT: int = 512

var active: Dictionary = {}
var previous_sections: Dictionary = {}
var previous_stable: bool = false
var pool: Array[StaticBody3D] = []

var geometry_cache: Dictionary = {}

var cube_mesh := BoxMesh.new()
var cube_shape := BoxShape3D.new()

var materials: Array[ShaderMaterial] = []

var tile_light_levels: Dictionary = {}

var entered: int = 0
var exited: int = 0
var created: int = 0

var lighting_updates: int = 0
var material_changes: int = 0

var complex_count: int = 0
var geometry_builds: int = 0
var cache_hits: int = 0

var light_position4d := Vector4.ZERO
var light_position3d := Vector3.ZERO

var cut_enabled: bool = false
var cut_height: float = 0.0
var hidden_count: int = 0


# ==========================================
# INITIALISATION
# ==========================================

func _init() -> void:

	cube_mesh.size = Vector3.ONE
	cube_shape.size = Vector3.ONE

	for shader in [VoxelShader]:
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("base_color", Lighting.BASE_COLOR)
		material.set_shader_parameter("light_color", Lighting.LIGHT_COLOR)
		material.set_shader_parameter("face_minimum", Lighting.FACE_MINIMUM)
		material.set_shader_parameter("light_range", Lighting.LIGHT_RANGE)
		material.set_shader_parameter("light_power", Lighting.LIGHT_POWER)
		material.set_shader_parameter("light_attenuation", Lighting.LIGHT_ATTENUATION)
		material.set_shader_parameter("light_levels", float(Lighting.LIGHT_LEVELS - 1))
		materials.append(material)


# ==========================================
# CREATION ET RECYCLAGE
# ==========================================

func create_tile() -> StaticBody3D:

	var body := StaticBody3D.new()
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	body.collision_layer = 0
	body.collision_mask = 0

	var visual := MeshInstance3D.new()

	visual.name = "Mesh"
	visual.mesh = cube_mesh
	visual.material_override = materials[0]

	visual.cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	body.add_child(visual)

	var collision := CollisionShape3D.new()

	collision.name = "Collision"
	collision.shape = cube_shape

	body.add_child(collision)

	add_child(body)

	created += 1

	return body


func acquire_tile() -> StaticBody3D:

	var body: StaticBody3D

	if pool.is_empty():

		body = create_tile()

	else:

		body = pool.pop_back()

	body.visible = true

	var visual: MeshInstance3D = \
		body.get_node("Mesh")

	visual.visible = false

	return body


func release_tile(body: StaticBody3D) -> void:

	body.visible = false
	body.collision_layer = 0

	pool.append(body)


func disable_collisions() -> void:

	for body in active.values():

		body.collision_layer = 0


# ==========================================
# CACHE GEOMETRIQUE
# ==========================================

func get_geometry_key(
	section: Dictionary
) -> String:

	var vertices: PackedVector3Array = \
		section["vertices"]

	var parts: Array[String] = []

	for vertex in vertices:

		parts.append(
			str(vertex)
		)

	parts.sort()

	return "|".join(parts)


func get_complex_geometry(
	section: Dictionary,
	stable: bool
) -> Dictionary:

	# Pas de mise en cache des angles
	# intermediaires pendant les rotations.

	if not stable:

		geometry_builds += 1

		var mesh: ArrayMesh = MeshBuilder.build_mesh(section)
		return {"valid": mesh.get_surface_count() > 0, "mesh": mesh, "collision": null}

	var key: String = get_geometry_key(section)

	if geometry_cache.has(key):

		cache_hits += 1

		return geometry_cache[key]

	var generated: Dictionary = \
		MeshBuilder.build(section)

	geometry_builds += 1

	if generated["valid"]:

		if geometry_cache.size() >= CACHE_LIMIT:

			geometry_cache.clear()

		geometry_cache[key] = generated

	return generated


# ==========================================
# APPLICATION DES GEOMETRIES
# ==========================================

func apply_geometry(
	body: StaticBody3D,
	data: Dictionary,
	enable_collisions: bool
) -> bool:

	var visual: MeshInstance3D = \
		body.get_node("Mesh")

	var collision: CollisionShape3D = \
		body.get_node("Collision")

	body.position = data["position"]

	body.set_meta(
		"geometry_size",
		data["size"]
	)

	# CUBE ORDINAIRE

	if data.get("kind", 0) == 0:

		visual.mesh = cube_mesh

		visual.scale = Vector3(
			data["width"],
			1.0,
			1.0
		)

		collision.scale = Vector3.ONE

		# A orientation stable, les cubes
		# ont normalement une largeur de 1.
		# Gere aussi les sections tronquees.

		if enable_collisions:

			var width: float = data["width"]

			if is_equal_approx(width, 1.0):

				collision.shape = cube_shape

			else:

				var shape := BoxShape3D.new()

				shape.size = Vector3(
					width, 1.0, 1.0
				)

				collision.shape = shape

		else:

			collision.shape = cube_shape

		return true

	# PRIMITIVE COMPLEXE

	visual.scale = Vector3.ONE
	collision.scale = Vector3.ONE

	var generated: Dictionary = \
		get_complex_geometry(
			data["section"],
			enable_collisions
		)

	if not generated["valid"]:

		visual.mesh = null
		collision.shape = null

		return false

	visual.mesh = generated["mesh"]

	if enable_collisions:

		collision.shape = generated["collision"]

	else:

		collision.shape = null

	return true


# ==========================================
# ECLAIRAGE
# ==========================================

func set_light_position(
	player4d: Vector4,
	player3d: Vector3
) -> void:

	light_position4d = \
		Lighting.get_light_position(player4d)

	light_position3d = (
		player3d
		+ Vector3(0, Lighting.LIGHT_HEIGHT, 0)
	)

	for material in materials:

		material.set_shader_parameter("light_position", light_position3d)
		material.set_shader_parameter("light_position4d", light_position4d)


func update_lighting(player4d: Vector4, player3d: Vector3) -> void:
	material_changes = 0
	set_light_position(player4d, player3d)
	lighting_updates += 1

func update_occlusion(enabled: bool, camera_position: Vector3, target: Vector3) -> void:
	if beam_initialized and occlusion_enabled == enabled and occlusion_camera == camera_position and occlusion_target == target:
		return
	beam_initialized = true
	occlusion_enabled = enabled
	occlusion_camera = camera_position
	occlusion_target = target
	var offset: Vector3 = camera_position - target
	var beam_length: float = offset.length()
	var axis: Vector3 = offset / maxf(beam_length, 0.001)
	for material in materials:
		material.set_shader_parameter("beam_enabled", enabled)
		material.set_shader_parameter("beam_target", target)
		material.set_shader_parameter("beam_axis", axis)
		material.set_shader_parameter("beam_length", beam_length)

func update_dynamic_cut(_enabled: bool, _height: float) -> void:
	update_occlusion(false, Vector3.ZERO, Vector3.ZERO)

# ==========================================
# ACTUALISATION DE LA FENETRE
# ==========================================

# Stable slices retain their meshes and collision shapes until geometry changes.
func same_section(a: Dictionary, b: Dictionary) -> bool:
	if a.get("kind", 0) != b.get("kind", 0):
		return false
	var ap: Vector3 = a["position"]
	var bp: Vector3 = b["position"]
	var az: Vector3 = a["size"]
	var bz: Vector3 = b["size"]
	if (ap - bp).length_squared() > 0.000000000001 or (az - bz).length_squared() > 0.000000000001:
		return false
	if a.get("kind", 0) == 1:
		return a["section"] == b["section"]
	return true

# Conservative spatial neighbourhood: include both sides of each boundary.
func neighbourhood(data: Dictionary) -> Array[Vector3i]:
	var center: Vector3 = data["position"]
	var size: Vector3 = data["size"]
	var lo: Vector3 = center - size * 0.5 - Vector3.ONE * 0.001
	var hi: Vector3 = center + size * 0.5 + Vector3.ONE * 0.001
	var cells: Array[Vector3i] = []
	for x in range(floori(lo.x + 0.5), floori(hi.x + 0.5) + 1):
		for y in range(floori(lo.y + 0.5), floori(hi.y + 0.5) + 1):
			for z in range(floori(lo.z + 0.5), floori(hi.z + 0.5) + 1):
				cells.append(Vector3i(x, y, z))
	return cells

func mark_region(data: Dictionary, regions: Dictionary) -> void:
	if data.get("kind", 0) == 0:
		for cell in neighbourhood(data):
			regions[cell] = true

func touches_region(data: Dictionary, regions: Dictionary) -> bool:
	for cell in neighbourhood(data):
		if regions.has(cell):
			return true
	return false

func update_sections(
	sections: Dictionary,
	enable_collisions: bool = true
) -> void:

	entered = 0
	exited = 0

	complex_count = 0
	hidden_count = 0

	# Retire les tiles sorties de la coupe.

	for key in active.keys():

		if not sections.has(key):

			release_tile(active[key])

			active.erase(key)
			tile_light_levels.erase(key)

			exited += 1

	var incremental: bool = enable_collisions and previous_stable
	var changed: Dictionary = {}
	var regions: Dictionary = {}
	if incremental:
		for key in previous_sections:
			if not sections.has(key) or not same_section(previous_sections[key], sections[key]):
				mark_region(previous_sections[key], regions)
		for key in sections:
			if not previous_sections.has(key) or not same_section(previous_sections[key], sections[key]) or not active.has(key):
				changed[key] = true
				mark_region(sections[key], regions)
	var face_index: Dictionary = {}
	aligned_mode = enable_collisions
	aligned_cells.clear()
	if aligned_mode:
		for key in sections:
			var data: Dictionary = sections[key]
			if data.get("kind", 0) != 0:
				continue
			var pos: Vector3 = data["position"]
			var cell := Vector3i(pos.round())
			var size: Vector3 = data["size"]
			if not size.is_equal_approx(Vector3.ONE) or pos.distance_squared_to(Vector3(cell)) > 0.0000000001 or aligned_cells.has(cell) or key.y != cell.y or key.z != cell.z:
				aligned_mode = false
				break
			aligned_cells[cell] = true
	if not aligned_mode and (not incremental or not regions.is_empty()):
		var perf_start: int = Time.get_ticks_usec()
		face_index = cube_surface.build_index(sections)
		perf_index_usec += Time.get_ticks_usec() - perf_start

	# Actualise les tiles visibles.

	for key in sections:

		var data: Dictionary = sections[key]

		var body: StaticBody3D

		if active.has(key):

			body = active[key]

		else:

			body = acquire_tile()

			active[key] = body

			entered += 1

		var geometry_changed: bool = not incremental or changed.has(key)
		var surface_changed: bool = geometry_changed
		if not surface_changed and data.get("kind", 0) == 0 and not regions.is_empty():
			surface_changed = touches_region(data, regions)
		if not geometry_changed:
			if surface_changed:
				var existing_visual: MeshInstance3D = body.get_node("Mesh")
				existing_visual.mesh = perf_build_cube(data, face_index)
			if data.get("kind", 0) == 1:
				complex_count += 1
			continue

		if body.collision_layer != 0:
			body.collision_layer = 0

		var valid: bool = apply_geometry(
			body,
			data,
			enable_collisions
		)

		if not valid:

			release_tile(body)

			active.erase(key)
			tile_light_levels.erase(key)

			continue

		if data.get("kind", 0) == 0:
			var visual: MeshInstance3D = body.get_node("Mesh")
			visual.mesh = perf_build_cube(data, face_index)
			visual.scale = Vector3.ONE

		if enable_collisions:
			body.collision_layer = 1

		if data.get("kind", 0) == 1:

			complex_count += 1


	if not incremental or not changed.is_empty() or exited > 0 or previous_materializing != materializing:
		update_chunks(sections)
	previous_materializing = materializing.duplicate()
	previous_sections = sections
	previous_stable = enable_collisions

# ==========================================
# STATISTIQUES
# ==========================================

func get_active_count() -> int:
	return active.size()


func get_pool_count() -> int:
	return pool.size()


func get_material_count() -> int:
	return materials.size()


func get_hidden_count() -> int:
	return hidden_count


func get_visible_count() -> int:
	return active.size()


func get_complex_count() -> int:
	return complex_count


func get_cache_count() -> int:
	return geometry_cache.size()


func perf_build_cube(data: Dictionary, index: Dictionary) -> ArrayMesh:
	var start: int = Time.get_ticks_usec()
	var mesh: ArrayMesh
	if aligned_mode:
		mesh = build_aligned_cube(data)
	else:
		mesh = cube_surface.build(data, index)
	perf_cube_usec += Time.get_ticks_usec() - start
	return mesh



# A full, grid-aligned cube has only 64 possible visible-face masks.
# Reuse the exact existing face builder once per mask.
func build_aligned_cube(data: Dictionary) -> ArrayMesh:
	var cell := Vector3i(Vector3(data["position"]).round())
	var mask: int = 0
	var neighbours: Dictionary = {}
	for axis in range(3):
		for side in [-1, 1]:
			var offset := Vector3i.ZERO
			offset[axis] = side
			if aligned_cells.has(cell + offset):
				mask |= 1 << (axis * 2 + (1 if side == 1 else 0))
				neighbours[offset] = {"kind": 0, "position": Vector3(offset), "size": Vector3.ONE}
	if not aligned_meshes.has(mask):
		var local_data := {"kind": 0, "position": Vector3.ZERO, "size": Vector3.ONE}
		aligned_meshes[mask] = cube_surface.build(local_data, cube_surface.build_index(neighbours))
	return aligned_meshes[mask]

const CHUNK_SIZE: float = 8.0
var chunks: Dictionary = {}
var chunk_members: Dictionary = {}
var chunk_builds: int = 0
# Cache CPU arrays to avoid repeated renderer readbacks for shared meshes.
const SURFACE_CACHE_LIMIT: int = 512
var surface_cache: Dictionary = {}

func cached_surfaces(source: Mesh) -> Array:
	if surface_cache.has(source):
		return surface_cache[source]
	var result: Array = []
	for surface in range(source.get_surface_count()):
		result.append(source.surface_get_arrays(surface))
	if surface_cache.size() >= SURFACE_CACHE_LIMIT:
		surface_cache.clear()
	surface_cache[source] = result
	return result


var materializing: Dictionary = {}
var previous_materializing: Dictionary = {}

func update_chunks(sections: Dictionary) -> void:
	var groups: Dictionary = {}
	for key in active:
		if materializing.has(key): continue
		var body: StaticBody3D = active[key]
		var visual: MeshInstance3D = body.get_node("Mesh")
		if visual.mesh == null or visual.mesh.get_surface_count() == 0:
			continue
		var pos: Vector3 = body.position
		if aligned_mode and previous_stable and pos.distance_squared_to(pos.round()) < 0.0000000001:
			pos = pos.round()
		var cell := Vector3i(floori(pos.x / CHUNK_SIZE), floori(pos.y / CHUNK_SIZE), floori(pos.z / CHUNK_SIZE))
		if not groups.has(cell):
			groups[cell] = {}
		groups[cell][key] = [visual.mesh, pos, aligned_mode and sections[key].get("kind", 0) == 0, greedy_orientation]
	for cell in chunks.keys():
		if not groups.has(cell):
			chunks[cell]["opaque"].queue_free()
			chunks.erase(cell)
	for cell in groups:
		if chunk_members.has(cell) and chunk_members[cell] == groups[cell]:
			continue
		rebuild_chunk(cell, groups[cell])
	chunk_members = groups

func rebuild_chunk(cell: Vector3i, members: Dictionary) -> void:
	var started: int = Time.get_ticks_usec()
	var origin := Vector3(cell) * CHUNK_SIZE
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var tile_data := PackedFloat32Array()
	var output_indices := PackedInt32Array()
	var planes: Dictionary = {}
	var greedy_before: int = 0
	var greedy_after: int = 0
	var slope := Vector2(1, 0)
	match greedy_orientation:
		1: slope = Vector2(0, 1)
		2: slope = Vector2(-1, 0)
		3: slope = Vector2(0, -1)
	for key in members:
		if members[key][2]:
			var grid_pos := Vector3i(Vector3(members[key][1]).round())
			var mapping := Vector2(key.x, key.w) - slope * float(grid_pos.x)
			for axis in range(3):
				var u: int = (axis + 1) % 3
				var v: int = (axis + 2) % 3
				for side in [-1, 1]:
					var neighbour := grid_pos
					neighbour[axis] += side
					if aligned_cells.has(neighbour):
						continue
					var plane_key := Vector3i(axis, side, grid_pos[axis])
					if not planes.has(plane_key):
						planes[plane_key] = {}
					planes[plane_key][Vector2i(grid_pos[u], grid_pos[v])] = mapping
					greedy_before += 1
			continue
		var source: Mesh = members[key][0]
		var offset: Vector3 = members[key][1] - origin
		var top: float = offset.y + float(active[key].get_meta("geometry_size").y) * 0.5
		for arrays in cached_surfaces(source):
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices = arrays[Mesh.ARRAY_INDEX]
			var base: int = vertices.size()
			for j in range(points.size()):
				vertices.append(points[j] + offset)
				normals.append(directions[j])
				uv.append(Vector2(key.x, key.w))
				uv2.append(Vector2(key.y, key.z))
				tile_data.append(offset.x)
				tile_data.append(offset.y)
				tile_data.append(offset.z)
				tile_data.append(top)
			if indices == null or indices.is_empty():
				for j in range(points.size()):
					output_indices.append(base + j)
			else:
				for j in indices:
					output_indices.append(base + j)

	# Maximal rectangles on each oriented plane, restricted to this chunk.
	for plane_key in planes:
		var cells: Dictionary = planes[plane_key]
		var axis: int = plane_key.x
		var side: int = plane_key.y
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		while not cells.is_empty():
			var first: Vector2i = cells.keys()[0]
			for candidate in cells:
				if candidate.y < first.y or (candidate.y == first.y and candidate.x < first.x):
					first = candidate
			var mapping: Vector2 = cells[first]
			var width: int = 1
			var height: int = 1
			while cells.has(first + Vector2i(width, 0)) and cells[first + Vector2i(width, 0)] == mapping:
				width += 1
			while true:
				var complete: bool = true
				for x in range(width):
					var candidate := first + Vector2i(x, height)
					if not cells.has(candidate) or cells[candidate] != mapping:
						complete = false
						break
				if not complete:
					break
				height += 1
			for y in range(height):
				for x in range(width):
					cells.erase(first + Vector2i(x, y))
			var low := Vector2(first) - Vector2(0.5, 0.5)
			var high := low + Vector2(width, height)
			var corners: Array[Vector2] = [low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)]
			var normal := Vector3.ZERO
			normal[axis] = float(side)
			var base: int = vertices.size()
			for corner in corners:
				var point := Vector3.ZERO
				point[axis] = float(plane_key.z) + float(side) * 0.5
				point[u] = corner.x
				point[v] = corner.y
				vertices.append(point - origin)
				normals.append(normal)
				uv.append(mapping)
				uv2.append(slope)
				tile_data.append_array(PackedFloat32Array([0.0, 0.0, 0.0, -1.0e20]))
			var order := PackedInt32Array([0, 2, 1, 0, 3, 2]) if side == 1 else PackedInt32Array([0, 1, 2, 0, 2, 3])
			for j in order:
				output_indices.append(base + j)
			greedy_after += 1

	var mesh := ArrayMesh.new()
	if not vertices.is_empty():
		var output: Array = []
		output.resize(Mesh.ARRAY_MAX)
		output[Mesh.ARRAY_VERTEX] = vertices
		output[Mesh.ARRAY_NORMAL] = normals
		output[Mesh.ARRAY_TEX_UV] = uv
		output[Mesh.ARRAY_TEX_UV2] = uv2
		output[Mesh.ARRAY_CUSTOM0] = tile_data
		output[Mesh.ARRAY_INDEX] = output_indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, output, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	if not chunks.has(cell):
		var opaque := MeshInstance3D.new()
		opaque.position = origin
		opaque.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		opaque.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(opaque)
		opaque.material_override = materials[0]
		chunks[cell] = {"opaque": opaque}
	chunks[cell]["opaque"].mesh = mesh
	chunks[cell]["greedy"] = Vector2i(greedy_before, greedy_after)
	chunks[cell]["opaque"].show()
	chunk_builds += 1
	var elapsed: int = Time.get_ticks_usec() - started
	perf_chunk_usec += elapsed
	perf_chunk_max_usec = maxi(perf_chunk_max_usec, elapsed)
	perf_chunk_count += 1

# Two reusable node banks. Only the complete front bank is visible.
const ROTATION_UPLOAD_BUDGET_USEC: int = 2500
const ROTATION_UPLOAD_MAX_CHUNKS: int = 8
var rotation_back: Dictionary = {}
var rotation_upload_cells: Array = []
var rotation_upload_outputs: Array = []
var rotation_upload_present: Dictionary = {}
var rotation_upload_cursor: int = 0
var rotation_upload_pending: bool = false
var rotation_swaps: int = 0

func stage_rotation_chunks(cells: Array, outputs: Array) -> void:
	# Copy outer arrays: the next worker group reuses its output slots.
	rotation_upload_cells = cells.duplicate()
	rotation_upload_outputs = outputs.duplicate()
	rotation_upload_present.clear()
	rotation_upload_cursor = 0
	rotation_upload_pending = true

func upload_rotation_step() -> bool:
	if not rotation_upload_pending:
		return false
	var started: int = Time.get_ticks_usec()
	var count: int = 0
	while rotation_upload_cursor < rotation_upload_cells.size():
		var i: int = rotation_upload_cursor
		rotation_upload_cursor += 1
		var arrays: Array = rotation_upload_outputs[i]
		if not arrays.is_empty():
			var cell: Vector3i = rotation_upload_cells[i]
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			if not rotation_back.has(cell):
				var opaque := MeshInstance3D.new()
				opaque.position = Vector3(cell) * CHUNK_SIZE
				opaque.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
				opaque.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				opaque.material_override = materials[0]
				opaque.hide()
				add_child(opaque)
				rotation_back[cell] = {"opaque": opaque}
			rotation_back[cell]["opaque"].mesh = mesh
			rotation_back[cell]["greedy"] = Vector2i.ZERO
			rotation_upload_present[cell] = true
			chunk_builds += 1
			count += 1
		if count >= ROTATION_UPLOAD_MAX_CHUNKS or Time.get_ticks_usec() - started >= ROTATION_UPLOAD_BUDGET_USEC:
			break
	if rotation_upload_cursor < rotation_upload_cells.size():
		return false
	# Atomic visibility change on the main thread, before the next draw.
	for cell in chunks:
		chunks[cell]["opaque"].hide()
	for cell in rotation_back.keys():
		if rotation_upload_present.has(cell):
			rotation_back[cell]["opaque"].show()
		else:
			rotation_back[cell]["opaque"].queue_free()
			rotation_back.erase(cell)
	var old_front: Dictionary = chunks
	chunks = rotation_back
	rotation_back = old_front
	chunk_members.clear()
	previous_stable = false
	rotation_swaps += 1
	clear_rotation_upload()
	return true

func clear_rotation_upload() -> void:
	rotation_upload_pending = false
	rotation_upload_cells.clear()
	rotation_upload_outputs.clear()
	rotation_upload_present.clear()
	rotation_upload_cursor = 0

func discard_rotation_upload() -> void:
	clear_rotation_upload()
	for cell in rotation_back:
		rotation_back[cell]["opaque"].hide()
		rotation_back[cell]["opaque"].queue_free()
	rotation_back.clear()

func get_greedy_stats() -> Vector2i:
	var total := Vector2i.ZERO
	for cell in chunks:
		total += Vector2i(chunks[cell].get("greedy", Vector2i.ZERO))
	return total
