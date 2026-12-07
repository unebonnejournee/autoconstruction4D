
class_name TileRotation4D
extends RefCounted

enum RotationPlane {
	XY,
	XZ,
	YZ,
	XW,
	YW,
	ZW
}


static func rotate_vector(
	v: Vector4,
	rotation_plane: int,
	quarter_turns: int = 1
) -> Vector4:

	var result: Vector4 = v
	var turns: int = posmod(quarter_turns, 4)

	for i in range(turns):

		var p: Vector4 = result

		match rotation_plane:

			RotationPlane.XY:
				result = Vector4(
					-p.y, p.x, p.z, p.w
				)

			RotationPlane.XZ:
				result = Vector4(
					-p.z, p.y, p.x, p.w
				)

			RotationPlane.YZ:
				result = Vector4(
					p.x, -p.z, p.y, p.w
				)

			RotationPlane.XW:
				result = Vector4(
					-p.w, p.y, p.z, p.x
				)

			RotationPlane.YW:
				result = Vector4(
					p.x, -p.w, p.z, p.y
				)

			RotationPlane.ZW:
				result = Vector4(
					p.x, p.y, -p.w, p.z
				)

	return result


static func rotate_planes(
	planes: Array[Dictionary],
	rotation_plane: int,
	quarter_turns: int = 1
) -> Array[Dictionary]:

	var result: Array[Dictionary] = []

	for p in planes:

		var normal: Vector4 = p["normal"]

		result.append({
			"normal": rotate_vector(
				normal,
				rotation_plane,
				quarter_turns
			),
			"distance": p["distance"]
		})

	return result
