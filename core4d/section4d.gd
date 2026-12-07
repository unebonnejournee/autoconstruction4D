
class_name Section4D
extends RefCounted

const EPSILON: float = 0.000001
const POINT_EPSILON: float = 0.00001


# ==========================================
# RESULTAT VIDE
# ==========================================

static func empty_section() -> Dictionary:

	return {
		"valid": false,
		"vertices": PackedVector3Array(),
		"planes": []
	}


# ==========================================
# TRANSFORMATION DES PLANS 4D EN PLANS 3D
# ==========================================

static func project_planes(
	planes4d: Array[Dictionary],
	tile_position: Vector4i,
	pivot: Vector4,
	angle: float
) -> Dictionary:

	if planes4d.is_empty():
		return {
			"valid": false,
			"planes": []
		}

	var c: float = cos(angle)
	var s: float = sin(angle)

	var center := Vector4(
		float(tile_position.x),
		float(tile_position.y),
		float(tile_position.z),
		float(tile_position.w)
	)

	var offset: Vector4 = pivot - center

	var planes3d: Array[Dictionary] = []

	for p in planes4d:

		var n: Vector4 = p["normal"]
		var d: float = p["distance"]

		var normal3d := Vector3(
			n.x * c + n.w * s,
			n.y,
			n.z
		)

		var distance3d: float = (
			d - n.dot(offset)
		)

		var length: float = normal3d.length()

		# Le plan est perpendiculaire
		# a notre espace d'observation.

		if length < EPSILON:

			# La coupe est hors du volume.
			if distance3d < -EPSILON:

				return {
					"valid": false,
					"planes": []
				}

			# Sinon, le plan ne limite pas
			# la section tridimensionnelle.

			continue

		# Normalisation du plan.

		normal3d /= length
		distance3d /= length

		planes3d.append({
			"normal": normal3d,
			"distance": distance3d
		})

	return {
		"valid": true,
		"planes": planes3d
	}


# ==========================================
# INTERSECTION DE TROIS PLANS
# ==========================================

static func intersect_three_planes(
	a: Dictionary,
	b: Dictionary,
	c: Dictionary
) -> Dictionary:

	var na: Vector3 = a["normal"]
	var nb: Vector3 = b["normal"]
	var nc: Vector3 = c["normal"]

	var da: float = a["distance"]
	var db: float = b["distance"]
	var dc: float = c["distance"]

	var cross_bc: Vector3 = nb.cross(nc)

	var determinant: float = na.dot(cross_bc)

	# Plans paralleles ou dependants.

	if absf(determinant) < EPSILON:

		return {
			"valid": false,
			"point": Vector3.ZERO
		}

	var point: Vector3 = (
		cross_bc * da
		+ nc.cross(na) * db
		+ na.cross(nb) * dc
	) / determinant

	return {
		"valid": true,
		"point": point
	}


# ==========================================
# VERIFICATION D'UN SOMMET
# ==========================================

static func point_inside(
	point: Vector3,
	planes: Array[Dictionary]
) -> bool:

	for p in planes:

		var n: Vector3 = p["normal"]
		var d: float = p["distance"]

		if n.dot(point) > d + POINT_EPSILON:
			return false

	return true


# ==========================================
# SUPPRESSION DES DOUBLONS
# ==========================================

static func point_exists(
	point: Vector3,
	vertices: PackedVector3Array
) -> bool:

	for vertex in vertices:

		if vertex.distance_squared_to(point) \
				< POINT_EPSILON * POINT_EPSILON:

			return true

	return false


# ==========================================
# CALCUL DES SOMMETS
# ==========================================

static func compute_vertices(
	planes: Array[Dictionary]
) -> PackedVector3Array:

	var vertices := PackedVector3Array()

	var count: int = planes.size()

	if count < 4:
		return vertices

	for i in range(count - 2):

		for j in range(i + 1, count - 1):

			for k in range(j + 1, count):

				var result: Dictionary = \
					intersect_three_planes(
						planes[i],
						planes[j],
						planes[k]
					)

				if not result["valid"]:
					continue

				var point: Vector3 = result["point"]

				if not point_inside(point, planes):
					continue

				if point_exists(point, vertices):
					continue

				vertices.append(point)

	return vertices


# ==========================================
# VERIFICATION DU VOLUME
# ==========================================

static func has_volume(
	vertices: PackedVector3Array
) -> bool:

	if vertices.size() < 4:
		return false

	var origin: Vector3 = vertices[0]

	for i in range(1, vertices.size() - 2):

		var a: Vector3 = vertices[i] - origin

		for j in range(i + 1, vertices.size() - 1):

			var b: Vector3 = vertices[j] - origin

			var cross: Vector3 = a.cross(b)

			for k in range(j + 1, vertices.size()):

				var c: Vector3 = vertices[k] - origin

				if absf(cross.dot(c)) > EPSILON:
					return true

	return false


# ==========================================
# INTERSECTION PRINCIPALE
# ==========================================

static func intersect(
	planes4d: Array[Dictionary],
	tile_position: Vector4i,
	pivot: Vector4,
	angle: float
) -> Dictionary:

	var projected: Dictionary = project_planes(
		planes4d,
		tile_position,
		pivot,
		angle
	)

	if not projected["valid"]:
		return empty_section()

	var planes3d: Array[Dictionary] = \
		projected["planes"]

	var vertices: PackedVector3Array = \
		compute_vertices(planes3d)

	if not has_volume(vertices):
		return empty_section()

	return {
		"valid": true,
		"vertices": vertices,
		"planes": planes3d
	}


# ==========================================
# BOITE ENGLOBANTE
# ==========================================

static func get_bounds(
	vertices: PackedVector3Array
) -> AABB:

	if vertices.is_empty():
		return AABB()

	var minimum: Vector3 = vertices[0]
	var maximum: Vector3 = vertices[0]

	for vertex in vertices:

		minimum = minimum.min(vertex)
		maximum = maximum.max(vertex)

	return AABB(
		minimum,
		maximum - minimum
	)
