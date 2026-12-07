
class_name PropPlacements
extends RefCounted


const Library = preload(
    "res://props/prop_library.gd"
)

const LAMP = Library.PropType.LAMP
const TUBE = Library.PropType.TUBE
const BEACON = Library.PropType.BEACON


static func placement(
	prop_type: int,
	position: Vector4,
	search_radius: int = 4,
	orientation: int = 0
) -> Dictionary:

	return {
		"type": prop_type,
		"position": position,
		"search_radius": search_radius,
		"orientation": orientation
	}


static func get_placements() -> Array[Dictionary]:

	var result: Array[Dictionary] = []


	# ======================================
	# SPAWN
	# ======================================

	result.append(
		placement(
			BEACON,
			Vector4(-24, 1.125, -10, 0)
		)
	)

	result.append(
		placement(
			TUBE,
			Vector4(-27, 2.5, -8, 0),
			5
		)
	)

	result.append(
		placement(
			LAMP,
			Vector4(-28, 3, -6, 0),
			4
		)
	)


	# ======================================
	# 01 - LES FONDATIONS
	# ======================================

	for z in range(-20, 21, 8):

		result.append(
			placement(
				TUBE,
				Vector4(-27, 2.5, z, 0)
			)
		)

		result.append(
			placement(
				TUBE,
				Vector4(27, 2.5, z, 0)
			)
		)

	for x in range(-20, 21, 10):

		result.append(
			placement(
				BEACON,
				Vector4(x, 1.125, -12, 0)
			)
		)


	# ======================================
	# 02 - LE PUITS
	# ======================================

	for z in [-22, -10, 10, 22]:

		result.append(
			placement(
				LAMP,
				Vector4(-24, 21, z, 0)
			)
		)

		result.append(
			placement(
				TUBE,
				Vector4(24, 21, z, 0)
			)
		)


	# ======================================
	# 03 - LA FRACTURE
	# ======================================

	for x in [-25, -15, 15, 25]:

		result.append(
			placement(
				BEACON,
				Vector4(x, 39.125, -15, 0)
			)
		)


	# ======================================
	# 04 - LES DIAGONALES
	# ======================================

	for x in range(-30, 31, 15):

		result.append(
			placement(
				BEACON,
				Vector4(x, 59.125, -14, 0)
			)
		)


	# ======================================
	# 05 - LA CATHEDRALE
	# ======================================

	for x in [-26, -18, 18, 26]:

		result.append(
			placement(
				TUBE,
				Vector4(x, 75, -24, 0),
				4
			)
		)

		result.append(
			placement(
				BEACON,
				Vector4(x, 73.125, -20, 0)
			)
		)


	# ======================================
	# 06 - LES STRATES
	# ======================================

	for x in [-20, 0, 20]:

		result.append(
			placement(
				BEACON,
				Vector4(x, 91.125, -15, 0)
			)
		)


	# ======================================
	# 07 - LE LABYRINTHE
	# ======================================

	for x in [-24, -8, 8, 24]:

		result.append(
			placement(
				LAMP,
				Vector4(x, 111, -15, 0),
				4
			)
		)


	# ======================================
	# 08 - L'INVERSION
	# ======================================

	for w in range(-4, 5, 2):

		result.append(
			placement(
				BEACON,
				Vector4(0, 129.125, -12, w)
			)
		)


	# ======================================
	# 09 - LE SEUIL
	# ======================================

	for x in [-9, 8]:

		result.append(
			placement(
				LAMP,
				Vector4(x, 153, 8, 0),
				4
			)
		)


	# ======================================
	# TRANCHES VOISINES
	# ======================================

	for w in [-2, 2]:

		for x in [-15, 0, 15]:

			result.append(
				placement(
					BEACON,
					Vector4(x, 1.125, 4, w)
				)
			)

	return result
