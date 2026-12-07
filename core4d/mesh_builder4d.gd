
class_name MeshBuilder4D
extends RefCounted


# ==========================================
# PARAMETRES
# ==========================================

const EPSILON: float = 0.00001

const FACE_EPSILON: float = 0.00005


# ==========================================
# CENTRE D'UNE FACE
# ==========================================

static func get_face_center(
	points: Array[Vector3]
) -> Vector3:

	if points.is_empty():
		return Vector3.ZERO

	var center := Vector3.ZERO

	for point in points:

		center += point

	return center / float(points.size())


# ==========================================
# TRI DES SOMMETS D'UNE FACE
# ==========================================

static func sort_face(
	points: Array[Vector3],
	normal: Vector3
) -> Array[Vector3]:

	var center: Vector3 = get_face_center(
		points
	)

	# Choix d'un axe de reference
	# non parallele a la normale.

	var reference_axis := Vector3.UP

	if absf(normal.dot(reference_axis)) > 0.9:

		reference_axis = Vector3.RIGHT

	# Construction du repere local
	# de la face.

	var axis_u: Vector3 = \
		reference_axis.cross(normal).normalized()

	var axis_v: Vector3 = \
		normal.cross(axis_u).normalized()

	var ordered: Array[Vector3] = \
		points.duplicate()

	# Tri angulaire autour du centre.

	ordered.sort_custom(

		func(a: Vector3, b: Vector3) -> bool:

			var offset_a: Vector3 = a - center

			var offset_b: Vector3 = b - center

			var angle_a: float = atan2(

				offset_a.dot(axis_v),

				offset_a.dot(axis_u)
			)

			var angle_b: float = atan2(

				offset_b.dot(axis_v),

				offset_b.dot(axis_u)
			)

			return angle_a < angle_b
	)

	return ordered


# ==========================================
# CONSTRUCTION DES FACES
# ==========================================

static func build_faces(
	section: Dictionary
) -> Array[Dictionary]:

	var faces: Array[Dictionary] = []

	if not section.get("valid", false):

		return faces

	var vertices: PackedVector3Array = \
		section["vertices"]

	var planes: Array = section["planes"]

	var existing_faces: Dictionary = {}


	# --------------------------------------
	# ANALYSE DES PLANS
	# --------------------------------------

	for plane in planes:

		var normal: Vector3 = \
			plane["normal"]

		var distance: float = \
			plane["distance"]

		var points: Array[Vector3] = []

		var indices: Array[int] = []


		# ----------------------------------
		# RECHERCHE DES SOMMETS COPLANAIRES
		# ----------------------------------

		for i in range(vertices.size()):

			var vertex: Vector3 = vertices[i]

			var plane_distance: float = absf(

				normal.dot(vertex) - distance
			)

			if plane_distance <= FACE_EPSILON:

				points.append(vertex)

				indices.append(i)


		# Une face doit avoir au moins
		# trois sommets.

		if points.size() < 3:

			continue


		# ----------------------------------
		# SUPPRESSION DES DOUBLONS
		# ----------------------------------

		var face_key: String = str(indices)

		if existing_faces.has(face_key):

			continue


		# ----------------------------------
		# TRI DES SOMMETS
		# ----------------------------------

		var ordered: Array[Vector3] = \
			sort_face(points, normal)


		# ----------------------------------
		# VERIFICATION DE LA SURFACE
		# ----------------------------------

		var area_vector := Vector3.ZERO

		var origin: Vector3 = ordered[0]

		for i in range(1, ordered.size() - 1):

			var edge_a: Vector3 = (
				ordered[i] - origin
			)

			var edge_b: Vector3 = (
				ordered[i + 1] - origin
			)

			area_vector += edge_a.cross(edge_b)

		if area_vector.length() <= EPSILON:

			continue


		# ----------------------------------
		# ENREGISTREMENT DE LA FACE
		# ----------------------------------

		existing_faces[face_key] = true

		faces.append({

			"normal": normal,

			"vertices": ordered
		})

	return faces


# ==========================================
# CONSTRUCTION DU MAILLAGE 3D
# ==========================================

static func build_mesh(
	section: Dictionary
) -> ArrayMesh:

	var mesh := ArrayMesh.new()

	if not section.get("valid", false):

		return mesh


	# --------------------------------------
	# RECUPERATION DES FACES
	# --------------------------------------

	var faces: Array[Dictionary] = \
		build_faces(section)

	if faces.is_empty():

		return mesh


	# --------------------------------------
	# TABLEAUX DU MAILLAGE
	# --------------------------------------

	var mesh_vertices := PackedVector3Array()

	var mesh_normals := PackedVector3Array()

	var mesh_uvs := PackedVector2Array()


	# --------------------------------------
	# TRIANGULATION DES FACES
	# --------------------------------------

	for face in faces:

		var normal: Vector3 = \
			face["normal"]

		var points: Array[Vector3] = \
			face["vertices"]

		if points.size() < 3:

			continue


		# ----------------------------------
		# REPERE LOCAL POUR LES UV
		# ----------------------------------

		var reference_axis := Vector3.UP

		if absf(normal.dot(reference_axis)) > 0.9:

			reference_axis = Vector3.RIGHT

		var axis_u: Vector3 = \
			reference_axis.cross(normal).normalized()

		var axis_v: Vector3 = \
			normal.cross(axis_u).normalized()


		# ----------------------------------
		# TRIANGULATION EN EVENTAIL
		# ----------------------------------

		for i in range(1, points.size() - 1):

			# Godot utilise un ordre horaire
			# pour les faces avant.

			var a: Vector3 = points[0]

			var b: Vector3 = points[i + 1]

			var c: Vector3 = points[i]


			# ------------------------------
			# VERIFICATION DU TRIANGLE
			# ------------------------------

			var edge_a: Vector3 = b - a

			var edge_b: Vector3 = c - a

			if edge_a.cross(edge_b).length() <= EPSILON:

				continue


			# ------------------------------
			# SOMMETS
			# ------------------------------

			mesh_vertices.append(a)

			mesh_vertices.append(b)

			mesh_vertices.append(c)


			# ------------------------------
			# NORMALES
			# ------------------------------

			mesh_normals.append(normal)

			mesh_normals.append(normal)

			mesh_normals.append(normal)


			# ------------------------------
			# COORDONNEES UV
			# ------------------------------

			mesh_uvs.append(

				Vector2(

					a.dot(axis_u),

					a.dot(axis_v)
				)
			)

			mesh_uvs.append(

				Vector2(

					b.dot(axis_u),

					b.dot(axis_v)
				)
			)

			mesh_uvs.append(

				Vector2(

					c.dot(axis_u),

					c.dot(axis_v)
				)
			)


	# --------------------------------------
	# VERIFICATION DU MAILLAGE
	# --------------------------------------

	if mesh_vertices.is_empty():

		return mesh


	# --------------------------------------
	# CONSTRUCTION DE LA SURFACE GODOT
	# --------------------------------------

	var arrays: Array = []

	arrays.resize(Mesh.ARRAY_MAX)

	arrays[Mesh.ARRAY_VERTEX] = mesh_vertices

	arrays[Mesh.ARRAY_NORMAL] = mesh_normals

	arrays[Mesh.ARRAY_TEX_UV] = mesh_uvs

	mesh.add_surface_from_arrays(

		Mesh.PRIMITIVE_TRIANGLES,

		arrays
	)

	return mesh


# ==========================================
# CONSTRUCTION DES COLLISIONS
# ==========================================

static func build_collision(
	section: Dictionary
) -> ConvexPolygonShape3D:

	if not section.get("valid", false):

		return null

	var vertices: PackedVector3Array = \
		section["vertices"]

	# Un volume convexe necessite
	# au minimum quatre sommets.

	if vertices.size() < 4:

		return null

	var shape := ConvexPolygonShape3D.new()

	shape.points = vertices

	return shape


# ==========================================
# CONSTRUCTION COMPLETE
# ==========================================

static func build(
	section: Dictionary
) -> Dictionary:

	var mesh: ArrayMesh = \
		build_mesh(section)

	var collision: ConvexPolygonShape3D = \
		build_collision(section)

	var valid: bool = (

		mesh.get_surface_count() > 0

		and collision != null
	)

	return {

		"valid": valid,

		"mesh": mesh,

		"collision": collision
	}
