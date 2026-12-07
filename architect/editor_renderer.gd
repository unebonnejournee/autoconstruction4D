
extends Node3D


# ==========================================
# PARAMETRES
# ==========================================

const CUBE_COLOR := Color(
	0.65, 0.68, 0.71, 1.0
)

const PREVIEW_COLOR := Color(
	0.25, 0.65, 1.0, 0.30
)

const REMOVE_COLOR := Color(
	1.0, 0.20, 0.15, 0.35
)


# ==========================================
# ETAT
# ==========================================

var tile_nodes: Dictionary = {}

var cube_mesh: BoxMesh

var cube_material: ShaderMaterial

var preview_mesh: MeshInstance3D

var preview_outline: MeshInstance3D

var preview_material: StandardMaterial3D

var outline_material: StandardMaterial3D

var active_w: int = 0


# ==========================================
# INITIALISATION
# ==========================================

func _ready() -> void:

	cube_mesh = BoxMesh.new()

	cube_mesh.size = Vector3.ONE

	create_cube_material()

	create_preview()


# ==========================================
# MATERIAU ARCHITECTURAL
# ==========================================

func create_cube_material() -> void:

	var shader = preload("res://architect/cube_cut.gdshader")

	cube_material = ShaderMaterial.new()

	cube_material.shader = shader

	cube_material.set_shader_parameter(
		"base_color",
		CUBE_COLOR
	)


# ==========================================
# CUBE FANTOME
# ==========================================

func create_preview() -> void:

	preview_material = StandardMaterial3D.new()

	preview_material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	preview_material.transparency = \
		BaseMaterial3D.TRANSPARENCY_ALPHA

	preview_material.albedo_color = PREVIEW_COLOR

	preview_material.cull_mode = \
		BaseMaterial3D.CULL_DISABLED

	preview_material.no_depth_test = false

	preview_mesh = MeshInstance3D.new()

	var box := BoxMesh.new()

	box.size = Vector3.ONE * 1.01

	preview_mesh.mesh = box

	preview_mesh.material_override = \
		preview_material

	preview_mesh.cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	preview_mesh.visible = false

	add_child(preview_mesh)


	# --------------------------------------
	# CONTOUR DU CUBE FANTOME
	# --------------------------------------

	outline_material = StandardMaterial3D.new()

	outline_material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	outline_material.albedo_color = Color(
		0.45, 0.80, 1.0
	)

	var outline := ImmediateMesh.new()

	outline.surface_begin(
		Mesh.PRIMITIVE_LINES
	)

	var h: float = 0.51

	var corners: Array[Vector3] = [
		Vector3(-h, -h, -h),
		Vector3(h, -h, -h),
		Vector3(h, -h, h),
		Vector3(-h, -h, h),
		Vector3(-h, h, -h),
		Vector3(h, h, -h),
		Vector3(h, h, h),
		Vector3(-h, h, h)
	]

	var edges: Array[Vector2i] = [
		Vector2i(0, 1),
		Vector2i(1, 2),
		Vector2i(2, 3),
		Vector2i(3, 0),
		Vector2i(4, 5),
		Vector2i(5, 6),
		Vector2i(6, 7),
		Vector2i(7, 4),
		Vector2i(0, 4),
		Vector2i(1, 5),
		Vector2i(2, 6),
		Vector2i(3, 7)
	]

	for edge in edges:

		outline.surface_add_vertex(
			corners[edge.x]
		)

		outline.surface_add_vertex(
			corners[edge.y]
		)

	outline.surface_end()

	preview_outline = MeshInstance3D.new()

	preview_outline.mesh = outline

	preview_outline.material_override = \
		outline_material

	preview_outline.cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	preview_mesh.add_child(preview_outline)


# ==========================================
# AJOUT D'UNE TILE
# ==========================================

# Cell membership remains independent of render nodes for selection.
const CHUNK_SIZE := 8
var slices: Dictionary = {}
var chunk_nodes: Dictionary = {}
var dirty_chunks: Dictionary = {}
var previous: Dictionary = {}
var previous_w: int = 2147483647
var rebuilt_chunks: int = 0
var selection_chunks: Dictionary = {}
var selection_revision: int = 0
var cut_visibility = preload("res://ecosystem/visibility.gd").new()

func chunk_of(p: Vector4i) -> Vector3i:
	return Vector3i(floori(p.x / 8.0), floori(p.y / 8.0), floori(p.z / 8.0))

func add_tile(_cell: Vector4i) -> void:
	pass # The next rebuild reconciles all mutations atomically.

func remove_tile(_cell: Vector4i) -> void:
	pass

func mark_dirty(p: Vector4i) -> void:
	dirty_chunks[chunk_of(p)] = true
	for d in [Vector4i(1,0,0,0),Vector4i(-1,0,0,0),Vector4i(0,1,0,0),Vector4i(0,-1,0,0),Vector4i(0,0,1,0),Vector4i(0,0,-1,0)]:
		dirty_chunks[chunk_of(p+d)] = true

var hidden_cells: Dictionary = {}

func rebuild_slice(tilemap, slice_w: int, changes: Variant = null) -> void:
	var full_selection_rebuild: bool = changes == null or previous_w != slice_w
	active_w = slice_w
	selection_revision += 1
	# Bulk imports and clipboard operations also write dictionaries directly.
	# Reconcile once, including custom planes, rather than miss those writes.
	if changes != null and previous_w == slice_w:
		dirty_chunks.clear()
		for p in changes:
			if not slices.has(p.w):
				slices[p.w] = {}
			if tilemap.has_tile(p) and not hidden_cells.has(p):
				slices[p.w][p] = true
			else:
				slices[p.w].erase(p)
			if p.w != slice_w:
				continue
			if tilemap.has_tile(p) and not hidden_cells.has(p):
				previous[p] = tilemap.cell_state(p)
			else:
				previous.erase(p)
			mark_dirty(p)
		tile_nodes = previous
	else:
		slices.clear()
		var current: Dictionary = {}
		for key in tilemap.tiles:
			var p: Vector4i = key
			if not slices.has(p.w):
				slices[p.w] = {}
			slices[p.w][p] = true
			if p.w == slice_w and not hidden_cells.has(p):
				current[p] = [tilemap.tiles[p], tilemap.custom_geometry.get(p, []).duplicate(true)]
		dirty_chunks.clear()
		if previous_w != slice_w:
			for node in chunk_nodes.values():
				remove_child(node)
				node.queue_free()
			chunk_nodes.clear()
			previous.clear()
		for p in previous:
			if not current.has(p):
				mark_dirty(p)
		for p in current:
			if not previous.has(p) or previous[p] != current[p]:
				mark_dirty(p)
		previous = current
		previous_w = slice_w
		tile_nodes = current
	# Refresh occupancy for dirty chunks only; full slice changes clear stale keys.
	if full_selection_rebuild:
		selection_chunks.clear()
		for p in previous:
			selection_chunks[chunk_of(p)] = true
	else:
		for chunk in dirty_chunks:
			selection_chunks.erase(chunk)
			var base: Vector3i = chunk * CHUNK_SIZE
			for x in range(base.x,base.x+CHUNK_SIZE):
				for y in range(base.y,base.y+CHUNK_SIZE):
					for z in range(base.z,base.z+CHUNK_SIZE):
						if previous.has(Vector4i(x,y,z,slice_w)):
							selection_chunks[chunk] = true
	rebuilt_chunks = dirty_chunks.size()
	for chunk in dirty_chunks:
		if chunk_nodes.has(chunk):
			var old: Node3D = chunk_nodes[chunk]
			remove_child(old)
			old.queue_free()
			chunk_nodes.erase(chunk)
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var origin: Vector3i = chunk * CHUNK_SIZE
		for x in range(origin.x, origin.x+CHUNK_SIZE):
			for y in range(origin.y, origin.y+CHUNK_SIZE):
				for z in range(origin.z, origin.z+CHUNK_SIZE):
					var p := Vector4i(x,y,z,slice_w)
					if not is_cube(p):
						continue
					for n in [Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.FORWARD,Vector3.BACK]:
						if is_cube(p+Vector4i(int(n.x),int(n.y),int(n.z),0)):
							continue
						var axis: Vector3 = Vector3.RIGHT if abs(n.y)>0.5 else Vector3.UP
						var u: Vector3 = axis.cross(n)*0.5
						var v: Vector3 = n.cross(u)
						var c: Vector3 = Vector3(x,y,z)+n*0.5
						for point in [c-u-v,c+u+v,c+u-v,c-u-v,c-u+v,c+u+v]:
							vertices.append(point)
							normals.append(n)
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
		node.material_override = cube_material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		chunk_nodes[chunk] = node

func is_cube(p: Vector4i) -> bool:
	return previous.has(p) and previous[p][0] == 1 and previous[p][1].is_empty()

# ==========================================
# PREVISUALISATION
# ==========================================

func show_preview(
	cell: Vector4i,
	removing: bool = false
) -> void:

	preview_mesh.position = Vector3(
		cell.x,
		cell.y,
		cell.z
	)

	if removing:

		preview_material.albedo_color = \
			REMOVE_COLOR

		outline_material.albedo_color = Color(
			1.0, 0.35, 0.25
		)

	else:

		preview_material.albedo_color = \
			PREVIEW_COLOR

		outline_material.albedo_color = Color(
			0.45, 0.80, 1.0
		)

	preview_mesh.visible = true


func hide_preview() -> void:

	preview_mesh.visible = false


# ==========================================
# STATISTIQUES
# ==========================================

func get_visible_count() -> int:

	return tile_nodes.size()


func get_visible_cells() -> Array:

	return tile_nodes.keys()


# ==========================================
# LIMITES DE LA TRANCHE
# ==========================================

func get_bounds() -> AABB:

	if tile_nodes.is_empty():

		return AABB(
			Vector3(-0.5, -0.5, -0.5),
			Vector3.ONE
		)

	var first: bool = true

	var bounds := AABB()

	for cell in tile_nodes:

		var center := Vector3(
			cell.x,
			cell.y,
			cell.z
		)

		var tile_bounds := AABB(
			center - Vector3.ONE * 0.5,
			Vector3.ONE
		)

		if first:

			bounds = tile_bounds

			first = false

		else:

			bounds = bounds.merge(tile_bounds)

	return bounds
