
extends Node

const TileMapScript = preload(
    "res://core4d/tilemap4d.gd"
)

const Geometry = preload(
    "res://core4d/tile_geometry4d.gd"
)

const Rotation = preload(
    "res://core4d/tile_rotation4d.gd"
)

var tilemap = TileMapScript.new()


func _ready() -> void:

	print("=== BABEL TILEMAP TEST ===")

	var a := Vector4i(0, 0, 0, 0)
	var b := Vector4i(1, 0, 0, 0)
	var c := Vector4i(2, 0, 0, 0)
	var d := Vector4i(3, 0, 0, 0)


	# TEST 1 : cube historique

	tilemap.set_tile(a, 1)

	test(
		"Cube historique",
		tilemap.get_tile(a) == 1
	)


	# TEST 2 : geometrie du cube

	test(
		"Geometrie du cube",
		tilemap.get_tile_planes(a).size() == 8
	)


	# TEST 3 : creation rampe

	tilemap.set_tile(
		b,
		Geometry.Type.RAMP
	)

	test(
		"Creation rampe",
		tilemap.get_tile(b) == Geometry.Type.RAMP
	)


	# TEST 4 : interieur rampe

	test(
		"Interieur rampe",
		tilemap.contains_point(
			b,
			Vector4(1.25, 0.1, 0, 0)
		)
	)


	# TEST 5 : exterieur rampe

	test(
		"Exterieur rampe",
		not tilemap.contains_point(
			b,
			Vector4(0.75, 0.1, 0, 0)
		)
	)


	# TEST 6 : rotation XW

	tilemap.rotate_tile(
		b,
		Rotation.RotationPlane.XW,
		1
	)

	test(
		"Rotation rampe XW",
		tilemap.contains_point(
			b,
			Vector4(1, 0.1, 0, 0.25)
		)
	)


	# TEST 7 : exterieur apres rotation

	test(
		"Exterieur apres rotation",
		not tilemap.contains_point(
			b,
			Vector4(1, 0.1, 0, -0.25)
		)
	)


	# TEST 8 : duplication

	tilemap.copy_tile(b, c)

	test(
		"Duplication orientation",
		tilemap.contains_point(
			c,
			Vector4(2, 0.1, 0, 0.25)
		)
	)


	# TEST 9 : tile parametrique

	tilemap.set_parametric_tile(
		d,
		Vector4i(-2, 0, 0, 0),
		Vector4i(0, 0, 0, 4)
	)

	test(
		"Tile parametrique",
		tilemap.contains_point(
			d,
			Vector4(3, 0.1, 0, 0.25)
		)
	)


	# TEST 10 : suppression

	tilemap.remove_tile(c)

	test(
		"Suppression tile",
		not tilemap.has_tile(c)
	)


	# TEST 11 : reinitialisation rotation

	tilemap.reset_tile_rotation(b)

	test(
		"Reinitialisation rotation",
		tilemap.contains_point(
			b,
			Vector4(1.25, 0.1, 0, 0)
		)
	)


	# TEST 12 : remplissage historique

	tilemap.fill_box(
		Vector4i(10, 0, 0, 0),
		Vector4i(12, 2, 2, 2),
		1
	)

	test(
		"Remplissage historique",
		tilemap.get_tile_count() == 84
	)


	# TEST 13 : stockage personnalise

	test(
		"Stockage personnalise",
		tilemap.get_custom_geometry_count() == 1
	)


	# TEST 14 : effacement complet

	tilemap.clear()

	test(
		"Effacement complet",
		tilemap.get_tile_count() == 0
		and tilemap.get_custom_geometry_count() == 0
	)


	print("=== FIN DES TESTS ===")


func test(label: String, success: bool) -> void:

	if success:
		print("[OK] ", label)
	else:
		push_error("[ERREUR] " + label)
