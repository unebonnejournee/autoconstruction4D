extends RefCounted

const EPS: float = 0.00001
const LIMIT: int = 512
var cache: Dictionary = {}
var hits: int = 0
var builds: int = 0

func planes_for(data: Dictionary, origin: Vector3) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var offset: Vector3 = data["position"] - origin
	if data.get("kind", 0) == 1:
		for p in data["section"]["planes"]:
			var n: Vector3 = p["normal"]
			result.append({"normal": n, "distance": float(p["distance"]) + n.dot(offset)})
	else:
		var size: Vector3 = data["size"]
		for axis in range(3):
			for side in [-1, 1]:
				var n := Vector3.ZERO
				n[axis] = float(side)
				result.append({"normal": n, "distance": size[axis] * 0.5 + n.dot(offset)})
	return result

func clip(poly: PackedVector3Array, n: Vector3, d: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	if poly.is_empty():
		return out
	var a: Vector3 = poly[poly.size() - 1]
	var da: float = n.dot(a) - d
	for b in poly:
		var db: float = n.dot(b) - d
		if (da <= EPS) != (db <= EPS):
			var t: float = clampf(da / (da - db), 0.0, 1.0)
			out.append(a.lerp(b, t))
		if db <= EPS:
			out.append(b)
		a = b
		da = db
	return out

# Subtract a convex neighbour only on a shared, oppositely oriented plane.
func subtract(poly: PackedVector3Array, normal: Vector3, planes: Array[Dictionary]) -> Array[PackedVector3Array]:
	var result: Array[PackedVector3Array] = []
	var shared: bool = false
	for p in planes:
		var n: Vector3 = p["normal"]
		if n.dot(normal) < -1.0 + EPS and absf(n.dot(poly[0]) - float(p["distance"])) <= EPS:
			shared = true
			break
	if not shared:
		result.append(poly)
		return result
	var inside := poly
	for p in planes:
		var n: Vector3 = p["normal"]
		var d: float = p["distance"]
		var has_outside: bool = false
		for point in inside:
			if n.dot(point) > d + EPS:
				has_outside = true
				break
		if has_outside:
			var outside := clip(inside, -n, -d)
			if outside.size() >= 3:
				result.append(outside)
		inside = clip(inside, n, d)
		if inside.size() < 3:
			break
	return result

func build(source: Mesh, neighbours: Array) -> ArrayMesh:
	var key: String = str(source.get_instance_id()) + var_to_str(neighbours)
	if cache.has(key):
		hits += 1
		return cache[key][1]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	for s in range(source.get_surface_count()):
		var arrays: Array = source.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices = arrays[Mesh.ARRAY_INDEX]
		if indices == null or indices.is_empty():
			indices = PackedInt32Array(range(points.size()))
		for i in range(0, indices.size(), 3):
			var normal: Vector3 = directions[indices[i]]
			var parts: Array[PackedVector3Array] = [PackedVector3Array([points[indices[i]], points[indices[i+1]], points[indices[i+2]]])]
			for planes in neighbours:
				var next: Array[PackedVector3Array] = []
				for part in parts:
					next.append_array(subtract(part, normal, planes))
				parts = next
			for part in parts:
				for j in range(1, part.size()-1):
					if (part[j]-part[0]).cross(part[j+1]-part[0]).length_squared() < EPS*EPS:
						continue
					for point in [part[0], part[j], part[j+1]]:
						vertices.append(point)
						normals.append(normal)
						uv.append(Vector2.ZERO)
	var mesh := ArrayMesh.new()
	if not vertices.is_empty():
		var output: Array = []
		output.resize(Mesh.ARRAY_MAX)
		output[Mesh.ARRAY_VERTEX] = vertices
		output[Mesh.ARRAY_NORMAL] = normals
		output[Mesh.ARRAY_TEX_UV] = uv
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, output)
	if cache.size() >= LIMIT:
		cache.erase(cache.keys()[0])
	cache[key] = [source, mesh]
	builds += 1
	return mesh
