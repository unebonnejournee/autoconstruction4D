extends RefCounted

const EPS: float = 0.00001
const CACHE_LIMIT: int = 1024
var cache: Dictionary = {}

# Index opposite faces in projected 3D space, including fractional X sections.
func plane_key(axis: int, side: int, coordinate: float) -> Vector3i:
	return Vector3i(axis, side, roundi(coordinate / EPS))

func face_rect(bounds: AABB, axis: int) -> Rect2:
	var u: int = (axis + 1) % 3
	var v: int = (axis + 2) % 3
	return Rect2(Vector2(bounds.position[u], bounds.position[v]), Vector2(bounds.size[u], bounds.size[v]))

func subtract_rect(rect: Rect2, cover: Rect2) -> Array[Rect2]:
	var hit: Rect2 = rect.intersection(cover)
	var result: Array[Rect2] = []
	if hit.size.x <= EPS or hit.size.y <= EPS:
		result.append(rect)
		return result
	var candidates: Array[Rect2] = [
		Rect2(rect.position, Vector2(hit.position.x - rect.position.x, rect.size.y)),
		Rect2(Vector2(hit.end.x, rect.position.y), Vector2(rect.end.x - hit.end.x, rect.size.y)),
		Rect2(Vector2(hit.position.x, rect.position.y), Vector2(hit.size.x, hit.position.y - rect.position.y)),
		Rect2(Vector2(hit.position.x, hit.end.y), Vector2(hit.size.x, rect.end.y - hit.end.y))
	]
	for part in candidates:
		if part.size.x > EPS and part.size.y > EPS:
			result.append(part)
	return result

# Unit spatial buckets within each plane. A rectangle is indexed in every
# bucket it overlaps; touching edges alone do not count as overlap.
func rect_buckets(rect: Rect2) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for x in range(floori(rect.position.x + EPS), ceili(rect.end.x - EPS)):
		for y in range(floori(rect.position.y + EPS), ceili(rect.end.y - EPS)):
			result.append(Vector2i(x, y))
	return result

func build_index(sections: Dictionary) -> Dictionary:
	var index: Dictionary = {}
	for key in sections:
		var data: Dictionary = sections[key]
		if data.get("kind", 0) != 0:
			continue
		var size: Vector3 = data["size"]
		var center: Vector3 = data["position"]
		var bounds := AABB(center - size * 0.5, size)
		for axis in range(3):
			var rect: Rect2 = face_rect(bounds, axis)
			var buckets: Array[Vector2i] = rect_buckets(rect)
			for side in [-1, 1]:
				var coordinate: float = bounds.position[axis] if side == -1 else bounds.end[axis]
				var k: Vector3i = plane_key(axis, side, coordinate)
				if not index.has(k):
					index[k] = {}
				var plane: Dictionary = index[k]
				for bucket in buckets:
					if not plane.has(bucket):
						plane[bucket] = []
					plane[bucket].append(rect)
	return index

func build_arrays(data: Dictionary, index: Dictionary) -> Array:
	var size: Vector3 = data["size"]
	var center: Vector3 = data["position"]
	var bounds := AABB(center - size * 0.5, size)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var faces: Array[Dictionary] = []
	for axis in range(3):
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for side in [-1, 1]:
			var coordinate: float = bounds.position[axis] if side == -1 else bounds.end[axis]
			var rect: Rect2 = face_rect(bounds, axis)
			var parts: Array[Rect2] = [rect]
			var buckets: Array[Vector2i] = rect_buckets(rect)
			var bucket: int = roundi(coordinate / EPS)
			for delta in [-1, 0, 1]:
				var k := Vector3i(axis, -side, bucket + delta)
				var plane: Dictionary = index.get(k, {})
				var covers: Dictionary = {}
				for cell in buckets:
					for cover in plane.get(cell, []):
						covers[cover] = true
				for cover in covers:
					var remaining: Array[Rect2] = []
					for part in parts:
						remaining.append_array(subtract_rect(part, cover))
					parts = remaining
					if parts.is_empty():
						break
				if parts.is_empty():
					break
			for part in parts:
				var local_rect := Rect2(part.position - Vector2(center[u], center[v]), part.size)
				var depth: float = coordinate - center[axis]
				faces.append({"axis": axis, "side": side, "rect": local_rect, "depth": depth})
	
	for face in faces:
		var axis: int = face["axis"]
		var side: int = face["side"]
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		var part: Rect2 = face["rect"]
		var normal := Vector3.ZERO
		normal[axis] = float(side)
		var corners: Array[Vector2] = [part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y)]
		var order: PackedInt32Array = PackedInt32Array([0, 2, 1, 0, 3, 2]) if side == 1 else PackedInt32Array([0, 1, 2, 0, 2, 3])
		var base: int = vertices.size()
		for i in order:
			indices.append(base + i)
		for i in range(4):
			var point := Vector3.ZERO
			point[axis] = face["depth"]
			point[u] = corners[i].x
			point[v] = corners[i].y
			vertices.append(point)
			normals.append(normal)
			uv.append(Vector2(point[u], point[v]))
	var arrays: Array = []
	if not vertices.is_empty():
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = indices
	return arrays

func build(data: Dictionary, index: Dictionary) -> ArrayMesh:
	var size: Vector3 = data["size"]
	var center: Vector3 = data["position"]
	var bounds := AABB(center - size * 0.5, size)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var signature: Array[String] = []
	var faces: Array[Dictionary] = []
	for axis in range(3):
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for side in [-1, 1]:
			var coordinate: float = bounds.position[axis] if side == -1 else bounds.end[axis]
			var rect: Rect2 = face_rect(bounds, axis)
			var parts: Array[Rect2] = [rect]
			var buckets: Array[Vector2i] = rect_buckets(rect)
			var bucket: int = roundi(coordinate / EPS)
			for delta in [-1, 0, 1]:
				var k := Vector3i(axis, -side, bucket + delta)
				var plane: Dictionary = index.get(k, {})
				var covers: Dictionary = {}
				for cell in buckets:
					for cover in plane.get(cell, []):
						covers[cover] = true
				for cover in covers:
					var remaining: Array[Rect2] = []
					for part in parts:
						remaining.append_array(subtract_rect(part, cover))
					parts = remaining
					if parts.is_empty():
						break
				if parts.is_empty():
					break
			for part in parts:
				var local_rect := Rect2(part.position - Vector2(center[u], center[v]), part.size)
				var depth: float = coordinate - center[axis]
				faces.append({"axis": axis, "side": side, "rect": local_rect, "depth": depth})
				signature.append(str(Vector3i(axis, side, roundi(depth / EPS))) + str(Vector4i(roundi(local_rect.position.x / EPS), roundi(local_rect.position.y / EPS), roundi(local_rect.size.x / EPS), roundi(local_rect.size.y / EPS))))
	var cache_key: String = "|".join(signature)
	if cache.has(cache_key):
		return cache[cache_key]
	for face in faces:
		var axis: int = face["axis"]
		var side: int = face["side"]
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		var part: Rect2 = face["rect"]
		var normal := Vector3.ZERO
		normal[axis] = float(side)
		var corners: Array[Vector2] = [part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y)]
		var order: PackedInt32Array = PackedInt32Array([0, 2, 1, 0, 3, 2]) if side == 1 else PackedInt32Array([0, 1, 2, 0, 2, 3])
		for i in order:
			var point := Vector3.ZERO
			point[axis] = face["depth"]
			point[u] = corners[i].x
			point[v] = corners[i].y
			vertices.append(point)
			normals.append(normal)
			uv.append(Vector2(point[u], point[v]))
	var mesh := ArrayMesh.new()
	if not vertices.is_empty():
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if cache.size() >= CACHE_LIMIT:
		cache.clear()
	cache[cache_key] = mesh
	return mesh
