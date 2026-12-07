
extends RefCounted

const Intersection = preload(
    "res://core4d/intersection4d.gd"
)

const Section = preload(
    "res://core4d/section4d.gd"
)

const Geometry = preload(
    "res://core4d/tile_geometry4d.gd"
)

const RADIUS: int = 10
const SIZE: int = RADIUS * 2 + 1
var window_radius: int = 15

func set_window_radius(value: int) -> void:
	window_radius = clampi(value, 10, 30)
	invalidate_stable_cache()
	end_rotation_cache()

const EPSILON: float = 0.000001


func get_cell(p: Vector3) -> Vector3i:

	return Vector3i(
		floori(p.x + 0.5),
		floori(p.y + 0.5),
		floori(p.z + 0.5)
	)


func get_sections(
	tilemap,
	pivot: Vector4,
	angle: float,
	anchor: Vector3
) -> Dictionary:

	var result: Dictionary = {}

	var c: float = cos(angle)
	var s: float = sin(angle)

	var center: Vector3i = get_cell(anchor)

	var minimum: float = (
		float(center.x - window_radius)
		- 0.5 - anchor.x
	)

	var maximum: float = (
		float(center.x + window_radius)
		+ 0.5 - anchor.x
	)

	var x1: float = pivot.x + minimum * c
	var x2: float = pivot.x + maximum * c

	var w1: float = pivot.w + minimum * s
	var w2: float = pivot.w + maximum * s

	var min_x: int = floori(
		minf(x1, x2) - 0.5
	)

	var max_x: int = ceili(
		maxf(x1, x2) + 0.5
	)

	var min_w: int = floori(
		minf(w1, w2) - 0.5
	)

	var max_w: int = ceili(
		maxf(w1, w2) + 0.5
	)

	for x in range(min_x, max_x + 1):

		for w in range(min_w, max_w + 1):

			var section: Vector2 = intersect_xw(x, w, pivot, c, s, minimum, maximum)

			var width: float = (
				section.y - section.x
			)

			if width <= EPSILON:
				continue

			var section_center: float = (
				section.x + section.y
			) * 0.5

			var occupied: Array = get_occupied_column(tilemap, x, w, center)
			for entry in occupied:
				var key: Vector4i = entry[0]
				var tile_id: int = entry[1]
				if tile_id == Geometry.Type.CUBE:
					if complex_only:
						continue
					result[key] = {
						"kind": 0,
						"position": Vector3(anchor.x + section_center, float(key.y), float(key.z)),
						"width": width,
						"size": Vector3(width, 1.0, 1.0)
					}
				else:
					var complex_section: Dictionary = get_complex_section(tilemap, key, pivot, angle, anchor, minimum, maximum)
					if complex_section["valid"]:
						result[key] = complex_section

	return result


func get_complex_section(
	tilemap,
	key: Vector4i,
	pivot: Vector4,
	angle: float,
	anchor: Vector3,
	minimum: float,
	maximum: float
) -> Dictionary:

	var planes4d: Array[Dictionary] = \
		tilemap.get_tile_planes(key)

	var projected: Dictionary = \
		Section.project_planes(
			planes4d,
			key,
			pivot,
			angle
		)

	if not projected["valid"]:
		return {"valid": false}

	var planes: Array[Dictionary] = \
		projected["planes"]

	# Limites horizontales de la
	# fenetre glissante.

	planes.append({
		"normal": Vector3.RIGHT,
		"distance": maximum
	})

	planes.append({
		"normal": Vector3.LEFT,
		"distance": -minimum
	})

	var vertices: PackedVector3Array = \
		Section.compute_vertices(planes)

	if not Section.has_volume(vertices):
		return {"valid": false}

	var bounds: AABB = \
		Section.get_bounds(vertices)

	var local_center: Vector3 = \
		bounds.get_center()

	var centered_vertices := PackedVector3Array()

	for vertex in vertices:

		centered_vertices.append(
			vertex - local_center
		)

	var centered_planes: Array[Dictionary] = []

	for p in planes:

		var normal: Vector3 = p["normal"]
		var distance: float = p["distance"]

		centered_planes.append({
			"normal": normal,
			"distance": (
				distance
				- normal.dot(local_center)
			)
		})

	return {
		"valid": true,
		"kind": 1,
		"position": anchor + local_center,
		"width": bounds.size.x,
		"size": bounds.size,
		"section": {
			"valid": true,
			"vertices": centered_vertices,
			"planes": centered_planes
		}
	}


# Cache reserve aux orientations orthogonales stables du monde statique.
var stable_map = null
var stable_orientation: int = -1
var stable_hidden: float = 0.0
var stable_center := Vector3i.ZERO
var stable_sections: Dictionary = {}

func invalidate_stable_cache() -> void:
	stable_map = null
	stable_sections.clear()

func stable_key(cell: Vector3i, orientation: int, hidden: float) -> Vector4i:
	match orientation:
		0: return Vector4i(cell.x, cell.y, cell.z, floori(hidden + 0.5))
		1: return Vector4i(floori(-hidden + 0.5), cell.y, cell.z, cell.x)
		2: return Vector4i(-cell.x, cell.y, cell.z, floori(-hidden + 0.5))
		_: return Vector4i(floori(hidden + 0.5), cell.y, cell.z, -cell.x)

func stable_local(key: Vector4i, orientation: int) -> Vector3i:
	match orientation:
		0: return Vector3i(key.x, key.y, key.z)
		1: return Vector3i(key.w, key.y, key.z)
		2: return Vector3i(-key.x, key.y, key.z)
		_: return Vector3i(-key.w, key.y, key.z)

func get_stable_sections(tilemap, pivot: Vector4, angle: float, anchor: Vector3) -> Dictionary:
	var orientation: int = posmod(roundi(angle / (PI * 0.5)), 4)
	var hidden: float = -pivot.x * sin(angle) + pivot.w * cos(angle)
	# Evite toute ambiguite numerique aux frontieres des cellules W.
	if absf(absf(hidden - roundf(hidden)) - 0.5) < 0.00001:
		invalidate_stable_cache()
		return get_sections(tilemap, pivot, angle, anchor)
	var center: Vector3i = get_cell(anchor)
	var reuse: bool = stable_map == tilemap and stable_orientation == orientation and absf(stable_hidden - hidden) < EPSILON
	var old_center: Vector3i = stable_center
	var result: Dictionary = stable_sections.duplicate() if reuse else {}
	var lo: Vector3i = center - Vector3i.ONE * window_radius
	var hi: Vector3i = center + Vector3i.ONE * window_radius
	var old_lo: Vector3i = old_center - Vector3i.ONE * window_radius
	var old_hi: Vector3i = old_center + Vector3i.ONE * window_radius
	if reuse:
		for key in result.keys():
			var cell: Vector3i = stable_local(key, orientation)
			if cell.x < lo.x or cell.x > hi.x or cell.y < lo.y or cell.y > hi.y or cell.z < lo.z or cell.z > hi.z:
				result.erase(key)
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var overlap: bool = reuse and x >= old_lo.x and x <= old_hi.x and y >= old_lo.y and y <= old_hi.y
			if overlap:
				for z in range(lo.z, mini(hi.z + 1, old_lo.z)):
					add_stable_cell(result, tilemap, Vector3i(x,y,z), orientation, hidden, angle)
				for z in range(maxi(lo.z, old_hi.z + 1), hi.z + 1):
					add_stable_cell(result, tilemap, Vector3i(x,y,z), orientation, hidden, angle)
			else:
				for z in range(lo.z, hi.z + 1):
					add_stable_cell(result, tilemap, Vector3i(x,y,z), orientation, hidden, angle)
	stable_map = tilemap
	stable_orientation = orientation
	stable_hidden = hidden
	stable_center = center
	stable_sections = result
	return result

func add_stable_cell(result: Dictionary, tilemap, cell: Vector3i, orientation: int, hidden: float, angle: float) -> void:
	var key: Vector4i = stable_key(cell, orientation, hidden)
	var tile_id: int = tilemap.get_tile(key)
	if tile_id == Geometry.Type.AIR:
		return
	if tile_id == Geometry.Type.CUBE:
		result[key] = {"kind": 0, "position": Vector3(cell), "width": 1.0, "size": Vector3.ONE}
		return
	var canonical_pivot: Vector4
	match orientation:
		0: canonical_pivot = Vector4(cell.x, cell.y, cell.z, hidden)
		1: canonical_pivot = Vector4(-hidden, cell.y, cell.z, cell.x)
		2: canonical_pivot = Vector4(-cell.x, cell.y, cell.z, -hidden)
		_: canonical_pivot = Vector4(hidden, cell.y, cell.z, -cell.x)
	var data: Dictionary = get_complex_section(tilemap, key, canonical_pivot, angle, Vector3(cell), -0.5, 0.5)
	if data["valid"]:
		result[key] = data


# Rotation-local occupancy cache. No scene objects or geometry are cached here.
var rotation_cache_enabled: bool = false
var rotation_columns: Dictionary = {}
var rotation_map = null
var rotation_center := Vector3i.ZERO

func begin_rotation_cache(tilemap, anchor: Vector3) -> void:
	rotation_columns.clear()
	rotation_map = tilemap
	rotation_center = get_cell(anchor)
	rotation_cache_enabled = true

func end_rotation_cache() -> void:
	rotation_cache_enabled = false
	rotation_columns.clear()
	rotation_map = null

func get_occupied_column(tilemap, x: int, w: int, center: Vector3i) -> Array:
	var use_cache: bool = rotation_cache_enabled and rotation_map == tilemap and rotation_center == center
	var column := Vector2i(x, w)
	if use_cache and rotation_columns.has(column):
		return rotation_columns[column]
	var occupied: Array = []
	for y in range(center.y - window_radius, center.y + window_radius + 1):
		for z in range(center.z - window_radius, center.z + window_radius + 1):
			var key := Vector4i(x, y, z, w)
			var tile_id: int = tilemap.get_tile(key)
			if tile_id != Geometry.Type.AIR:
				occupied.append([key, tile_id])
	if use_cache:
		rotation_columns[column] = occupied
	return occupied

# Analytic slab intersection, preserving the original half-open boundary rule.
func intersect_xw(x: int, w: int, pivot: Vector4, c: float, s: float, minimum: float, maximum: float) -> Vector2:
	var low: float = minimum
	var high: float = maximum
	var dx: float = float(x) - pivot.x
	var dw: float = float(w) - pivot.w
	if absf(c) < EPSILON:
		if dx <= -0.5 or dx > 0.5:
			return Vector2.ZERO
	else:
		var a: float = (dx - 0.5) / c
		var b: float = (dx + 0.5) / c
		low = maxf(low, minf(a, b))
		high = minf(high, maxf(a, b))
		if high - low <= EPSILON:
			return Vector2.ZERO
	if absf(s) < EPSILON:
		if dw <= -0.5 or dw > 0.5:
			return Vector2.ZERO
	else:
		var a: float = (dw - 0.5) / s
		var b: float = (dw + 0.5) / s
		low = maxf(low, minf(a, b))
		high = minf(high, maxf(a, b))
	if high - low <= EPSILON:
		return Vector2.ZERO
	return Vector2(low, high)

var complex_only: bool = false
