
class_name TileGeometry4D
extends RefCounted

const SUBDIVISION: int = 4

enum Type {
	AIR,
	CUBE,
	HALF_CUBE,
	QUARTER_CUBE,
	RAMP,
	RAMP_LOW,
	RAMP_HIGH,
	RAMP_INVERTED,
	RAMP_SUSPENDED,
	DOUBLE_SLOPE
}


# Un plan est défini par :
# normal.dot(position) <= distance

static func plane(
	normal: Vector4,
	distance: float
) -> Dictionary:
	return {
		"normal": normal,
		"distance": distance
	}


# Limites de la cellule locale :
# de -0.5 à +0.5 sur chaque axe.

static func cell_bounds() -> Array[Dictionary]:
	return [
		plane(Vector4(1, 0, 0, 0), 0.5),
		plane(Vector4(-1, 0, 0, 0), 0.5),

		plane(Vector4(0, 1, 0, 0), 0.5),
		plane(Vector4(0, -1, 0, 0), 0.5),

		plane(Vector4(0, 0, 1, 0), 0.5),
		plane(Vector4(0, 0, -1, 0), 0.5),

		plane(Vector4(0, 0, 0, 1), 0.5),
		plane(Vector4(0, 0, 0, -1), 0.5)
	]


# Surface supérieure :
# Y <= hauteur + pente_x * X
#              + pente_z * Z
#              + pente_w * W

static func upper_plane(
	height: float,
	slope_x: float = 0.0,
	slope_z: float = 0.0,
	slope_w: float = 0.0
) -> Dictionary:

	return plane(
		Vector4(-slope_x, 1, -slope_z, -slope_w),
		height
	)


# Surface inférieure.

static func lower_plane(
	height: float,
	slope_x: float = 0.0,
	slope_z: float = 0.0,
	slope_w: float = 0.0
) -> Dictionary:

	return plane(
		Vector4(slope_x, -1, slope_z, slope_w),
		-height
	)


# Génération d'une primitive.

static func get_planes(
	tile_type: int
) -> Array[Dictionary]:

	if tile_type == Type.AIR:
		return []

	var planes: Array[Dictionary] = cell_bounds()

	match tile_type:

		Type.CUBE:
			pass

		Type.HALF_CUBE:
			planes.append(
				upper_plane(0.0)
			)

		Type.QUARTER_CUBE:
			planes.append(
				upper_plane(-0.25)
			)

		Type.RAMP:
			planes.append(
				upper_plane(0.0, 1.0)
			)

		Type.RAMP_LOW:
			planes.append(
				upper_plane(-0.25, 0.5)
			)

		Type.RAMP_HIGH:
			planes.append(
				upper_plane(0.25, 0.5)
			)

		Type.RAMP_INVERTED:
			planes.append(
				lower_plane(0.0, 1.0)
			)

		Type.RAMP_SUSPENDED:
			planes.append(
				upper_plane(0.125, 0.75)
			)
			planes.append(
				lower_plane(-0.125, 0.75)
			)

		Type.DOUBLE_SLOPE:
			planes.append(
				upper_plane(0.5, 2.0)
			)
			planes.append(
				upper_plane(0.5, -2.0)
			)

		_:
			return []

	return planes


# Primitive entièrement paramétrique.
# Les valeurs sont exprimées en quarts de tile.

static func create_parametric(
	bottom: Vector4i,
	top: Vector4i
) -> Array[Dictionary]:

	var planes: Array[Dictionary] = cell_bounds()

	planes.append(
		lower_plane(
			float(bottom.x) / SUBDIVISION,
			float(bottom.y) / SUBDIVISION,
			float(bottom.z) / SUBDIVISION,
			float(bottom.w) / SUBDIVISION
		)
	)

	planes.append(
		upper_plane(
			float(top.x) / SUBDIVISION,
			float(top.y) / SUBDIVISION,
			float(top.z) / SUBDIVISION,
			float(top.w) / SUBDIVISION
		)
	)

	return planes


# Vérifie si un point appartient au volume.

static func contains_point(
	planes: Array[Dictionary],
	point: Vector4
) -> bool:

	if planes.is_empty():
		return false

	for p in planes:

		var normal: Vector4 = p["normal"]
		var distance: float = p["distance"]

		if normal.dot(point) > distance + 0.000001:
			return false

	return true
