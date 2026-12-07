
extends Node

const Geometry = preload(
    "res://core4d/tile_geometry4d.gd"
)

const Rotation = preload(
    "res://core4d/tile_rotation4d.gd"
)

const Section = preload(
    "res://core4d/section4d.gd"
)

const TileMapScript = preload(
    "res://core4d/tilemap4d.gd"
)

const TOLERANCE: float = 0.0001

var passed: int = 0
var failed: int = 0


func _ready() -> void:

	print("=== BABEL SECTION TEST ===")

	var origin := Vector4i.ZERO
	var pivot := Vector4.ZERO

	var cube = Geometry.get_planes(
		Geometry.Type.CUBE
	)

	var ramp = Geometry.get_planes(
		Geometry.Type.RAMP
	)


	# TEST 1 : cube classique

	var result = Section.intersect(
		cube,
		origin,
		pivot,
		0.0
	)

	test(
		"Cube : section valide",
		result["valid"]
	)


	# TEST 2 : huit sommets

	test(
		"Cube : huit sommets",
		result["vertices"].size() == 8
	)


	# TEST 3 : dimensions unitaires

	var bounds: AABB = Section.get_bounds(
		result["vertices"]
	)

	test(
		"Cube : dimensions unitaires",
		bounds.size.is_equal_approx(Vector3.ONE)
	)


	# TEST 4 : rotation a 45 degres

	result = Section.intersect(
		cube,
		origin,
		pivot,
		deg_to_rad(45.0)
	)

	bounds = Section.get_bounds(
		result["vertices"]
	)

	test(
		"Cube 45 degres : largeur racine de 2",
		near(bounds.size.x, sqrt(2.0))
	)


	# TEST 5 : rotation a 90 degres

	result = Section.intersect(
		cube,
		origin,
		pivot,
		deg_to_rad(90.0)
	)

	bounds = Section.get_bounds(
		result["vertices"]
	)

	test(
		"Cube 90 degres : dimensions unitaires",
		bounds.size.is_equal_approx(Vector3.ONE)
	)


	# TEST 6 : cube hors de la coupe

	result = Section.intersect(
		cube,
		Vector4i(0, 0, 0, 2),
		pivot,
		0.0
	)

	test(
		"Cube hors de la coupe",
		not result["valid"]
	)


	# TEST 7 : rampe classique

	result = Section.intersect(
		ramp,
		origin,
		pivot,
		0.0
	)

	test(
		"Rampe X : section valide",
		result["valid"]
	)


	# TEST 8 : six sommets du prisme

	test(
		"Rampe X : six sommets",
		result["vertices"].size() == 6
	)


	# TEST 9 : tous les sommets respectent Y <= X

	var correct: bool = true

	for v in result["vertices"]:

		if v.y > v.x + TOLERANCE:
			correct = false

	test(
		"Rampe X : inclinaison correcte",
		correct
	)


	# TEST 10 : rotation de la rampe vers W

	var ramp_w = Rotation.rotate_planes(
		ramp,
		Rotation.RotationPlane.XW,
		1
	)

	result = Section.intersect(
		ramp_w,
		origin,
		pivot,
		0.0
	)

	bounds = Section.get_bounds(
		result["vertices"]
	)

	test(
		"Rampe W : demi-cube a W = 0",
		result["valid"]
		and near(bounds.size.y, 0.5)
	)


	# TEST 11 : deplacement positif selon W

	result = Section.intersect(
		ramp_w,
		origin,
		Vector4(0, 0, 0, 0.25),
		0.0
	)

	bounds = Section.get_bounds(
		result["vertices"]
	)

	test(
		"Rampe W : hauteur 0.75",
		result["valid"]
		and near(bounds.size.y, 0.75)
	)


	# TEST 12 : deplacement negatif selon W

	result = Section.intersect(
		ramp_w,
		origin,
		Vector4(0, 0, 0, -0.25),
		0.0
	)

	bounds = Section.get_bounds(
		result["vertices"]
	)

	test(
		"Rampe W : hauteur 0.25",
		result["valid"]
		and near(bounds.size.y, 0.25)
	)


	# TEST 13 : rotation du joueur vers W

	result = Section.intersect(
		ramp_w,
		origin,
		pivot,
		deg_to_rad(90.0)
	)

	test(
		"Rampe W visible apres rotation",
		result["valid"]
		and result["vertices"].size() == 6
	)


	# TEST 14 : section sans volume

	result = Section.intersect(
		ramp_w,
		origin,
		Vector4(0, 0, 0, -0.5),
		0.0
	)

	test(
		"Section de volume nul rejetee",
		not result["valid"]
	)


	# TEST 15 : position non nulle

	result = Section.intersect(
		cube,
		Vector4i(3, 5, 2, 0),
		pivot,
		0.0
	)

	bounds = Section.get_bounds(
		result["vertices"]
	)

	test(
		"Position spatiale correcte",
		result["valid"]
		and bounds.get_center().is_equal_approx(
			Vector3(3, 5, 2)
		)
	)


	# TEST 16 : integration avec TileMap4D

	var tilemap = TileMapScript.new()

	var cell := Vector4i(2, 3, 4, 1)

	tilemap.set_parametric_tile(
		cell,
		Vector4i(-2, 0, 0, 0),
		Vector4i(0, 0, 0, 4)
	)

	result = Section.intersect(
		tilemap.get_tile_planes(cell),
		cell,
		Vector4(2, 3, 4, 1.25),
		0.0
	)

	bounds = Section.get_bounds(
		result["vertices"]
	)

	test(
		"TileMap : section parametrique",
		result["valid"]
		and near(bounds.size.y, 0.75)
	)


	print("=== FIN DES TESTS ===")

	print(
		"Reussis : ", passed,
        " / 16"
	)

	print("Echecs : ", failed)


func near(a: float, b: float) -> bool:

	return absf(a - b) < TOLERANCE


func test(label: String, success: bool) -> void:

	if success:

		passed += 1
		print("[OK] ", label)

	else:

		failed += 1
		push_error("[ERREUR] " + label)
