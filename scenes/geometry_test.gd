
extends Node

const Geometry = preload(
    "res://core4d/tile_geometry4d.gd"
)

const Rotation = preload(
    "res://core4d/tile_rotation4d.gd"
)


func _ready() -> void:

	print("=== BABEL GEOMETRY TEST ===")

	var ramp = Geometry.get_planes(
		Geometry.Type.RAMP
	)

	test(
		"Interieur de la rampe",
		Geometry.contains_point(
			ramp,
			Vector4(0.25, -0.25, 0, 0)
		)
	)

	test(
		"Exterieur de la rampe",
		not Geometry.contains_point(
			ramp,
			Vector4(-0.25, 0.25, 0, 0)
		)
	)

	var rotated = Rotation.rotate_planes(
		ramp,
		Rotation.RotationPlane.XW,
		1
	)

	test(
		"Rampe orientee selon W",
		Geometry.contains_point(
			rotated,
			Vector4(0, 0.1, 0, 0.25)
		)
	)

	test(
		"Exterieur de la rampe selon W",
		not Geometry.contains_point(
			rotated,
			Vector4(0, 0.1, 0, -0.25)
		)
	)

	var v := Vector4(1, 2, 3, 4)

	for p in range(6):

		test(
			"Rotation complete plan " + str(p),
			Rotation.rotate_vector(v, p, 4) == v
		)

	var parametric = Geometry.create_parametric(
		Vector4i(-2, 0, 0, 0),
		Vector4i(0, 0, 0, 4)
	)

	test(
		"Pente parametrique W",
		Geometry.contains_point(
			parametric,
			Vector4(0, 0.1, 0, 0.25)
		)
	)

	print("=== FIN DES TESTS ===")


func test(label: String, success: bool) -> void:

	if success:
		print("[OK] ", label)
	else:
		push_error("[ERREUR] " + label)
