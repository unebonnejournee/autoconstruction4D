
class_name TileMap4D
extends RefCounted

const Geometry = preload(
    "res://core4d/tile_geometry4d.gd"
)

const Rotation = preload(
    "res://core4d/tile_rotation4d.gd"
)

const AIR: int = 0
const SOLID: int = 1

const PARAMETRIC: int = 100

# Stockage principal : position et type.
var tiles: Dictionary = {}

# Geometries personnalisees ou orientees.
var custom_geometry: Dictionary = {}


# ==========================================
# FONCTIONS HISTORIQUES
# ==========================================

func set_tile(
	position: Vector4i,
	tile_id: int
) -> void:

	if edit_locks.has(position):
		return
	touch(position)
	if tile_id == AIR:
		remove_tile(position)
		return

	tiles[position] = tile_id

	# Reinitialise une ancienne geometrie.
	custom_geometry.erase(position)


func get_tile(position: Vector4i) -> int:

	return tiles.get(position, AIR)


func remove_tile(position: Vector4i) -> void:

	if edit_locks.has(position):
		return
	touch(position)
	tiles.erase(position)
	custom_geometry.erase(position)


func has_tile(position: Vector4i) -> bool:

	return tiles.has(position)


func get_all_tiles() -> Dictionary:

	return tiles


func clear() -> void:

	if journaling:
		for p in tiles:
			touch(p)
	tiles.clear()
	custom_geometry.clear()


func fill_box(
	start: Vector4i,
	end: Vector4i,
	tile_id: int
) -> void:

	for x in range(start.x, end.x + 1):
		for y in range(start.y, end.y + 1):
			for z in range(start.z, end.z + 1):
				for w in range(start.w, end.w + 1):

					set_tile(
						Vector4i(x, y, z, w),
						tile_id
					)


# ==========================================
# GEOMETRIE DES TILES
# ==========================================

func get_tile_planes(
	position: Vector4i
) -> Array[Dictionary]:

	if not has_tile(position):
		return []

	if custom_geometry.has(position):

		var planes: Array[Dictionary] = \
			custom_geometry[position]

		return planes.duplicate(true)

	return Geometry.get_planes(
		get_tile(position)
	)


# ==========================================
# ROTATIONS
# ==========================================

func rotate_tile(
	position: Vector4i,
	rotation_plane: int,
	quarter_turns: int = 1
) -> void:

	if edit_locks.has(position):
		return
	if not has_tile(position):
		return

	var planes: Array[Dictionary] = \
		get_tile_planes(position)

	if planes.is_empty():
		return

	touch(position)
	custom_geometry[position] = \
		Rotation.rotate_planes(
			planes,
			rotation_plane,
			quarter_turns
		)


func reset_tile_rotation(
	position: Vector4i
) -> void:

	if edit_locks.has(position):
		return
	touch(position)
	if get_tile(position) == PARAMETRIC:
		return

	custom_geometry.erase(position)


# ==========================================
# TILES PARAMETRIQUES
# ==========================================

func set_parametric_tile(
	position: Vector4i,
	bottom: Vector4i,
	top: Vector4i
) -> void:

	if edit_locks.has(position):
		return
	var planes: Array[Dictionary] = \
		Geometry.create_parametric(
			bottom,
			top
		)

	touch(position)
	tiles[position] = PARAMETRIC
	custom_geometry[position] = planes


# ==========================================
# DUPLICATION
# ==========================================

func copy_tile(
	source: Vector4i,
	destination: Vector4i
) -> void:

	if source == destination:
		return

	if not has_tile(source):
		remove_tile(destination)
		return

	set_tile(
		destination,
		get_tile(source)
	)

	if custom_geometry.has(source):

		custom_geometry[destination] = \
			custom_geometry[source].duplicate(true)


# ==========================================
# TESTS GEOMETRIQUES
# ==========================================

func contains_point(
	tile_position: Vector4i,
	world_point: Vector4
) -> bool:

	if not has_tile(tile_position):
		return false

	var center := Vector4(
		float(tile_position.x),
		float(tile_position.y),
		float(tile_position.z),
		float(tile_position.w)
	)

	var local_point: Vector4 = \
		world_point - center

	return Geometry.contains_point(
		get_tile_planes(tile_position),
		local_point
	)


# ==========================================
# STATISTIQUES
# ==========================================

func get_tile_count() -> int:

	return tiles.size()


func get_custom_geometry_count() -> int:

	return custom_geometry.size()

# Optional editor journal; inactive in the game.
var edit_locks: Dictionary = {}
var journaling := false
var before_cells: Dictionary = {}

func cell_state(p: Vector4i) -> Array:
	return [get_tile(p), custom_geometry.get(p, []).duplicate(true)]

func begin_journal() -> void:
	before_cells.clear()
	journaling = true

func touch(p: Vector4i) -> void:
	if journaling and not before_cells.has(p):
		before_cells[p] = cell_state(p)

func end_journal() -> Dictionary:
	journaling = false
	var changes: Dictionary = {}
	for p in before_cells:
		var after := cell_state(p)
		if before_cells[p] != after:
			changes[p] = [before_cells[p], after]
	before_cells.clear()
	return changes

func apply_journal(changes: Dictionary, forward: bool) -> void:
	for p in changes:
		var value: Array = changes[p][1 if forward else 0]
		set_tile(p, value[0])
		if not value[1].is_empty():
			custom_geometry[p] = value[1].duplicate(true)

func set_visual_tile(position: Vector4i, planes: Array) -> void:
	if edit_locks.has(position):
		return
	touch(position)
	tiles[position] = PARAMETRIC
	var geometry: Array[Dictionary] = []
	geometry.assign(planes.duplicate(true))
	custom_geometry[position] = geometry
