
extends RefCounted

# ==========================================
# MODULES
# ==========================================

const Geometry = preload("res://core4d/tile_geometry4d.gd")
const Rotation = preload("res://core4d/tile_rotation4d.gd")

# ==========================================
# PARAMETRES
# ==========================================

const WORLD_HEIGHT: int = 150

const W_MIN: int = -2
const W_MAX: int = 2

const AIR: int = Geometry.Type.AIR
const SOLID: int = Geometry.Type.CUBE
const HALF: int = Geometry.Type.HALF_CUBE
const QUARTER: int = Geometry.Type.QUARTER_CUBE

const RAMP: int = Geometry.Type.RAMP
const RAMP_LOW: int = Geometry.Type.RAMP_LOW
const RAMP_HIGH: int = Geometry.Type.RAMP_HIGH
const RAMP_INVERTED: int = Geometry.Type.RAMP_INVERTED
const RAMP_SUSPENDED: int = Geometry.Type.RAMP_SUSPENDED
const DOUBLE_SLOPE: int = Geometry.Type.DOUBLE_SLOPE

var tilemap


# ==========================================
# CONSTRUCTION GENERALE
# ==========================================

func build(target_tilemap) -> void:

	tilemap = target_tilemap
	tilemap.clear()

	create_foundations()
	create_shaft()
	create_fracture()
	create_diagonals()
	create_cathedral()
	create_strata()
	create_labyrinth()
	create_inversion()
	create_threshold()

	create_vertical_connections()
	create_dimensional_connections()

	# Toujours construire cette zone en dernier.
	create_spawn_zone()

	print("BABEL : megastructure construite")
	print("Nombre de tiles : ", tilemap.get_tile_count())


# ==========================================
# OUTILS ARCHITECTURAUX
# ==========================================

func box(
	x1: int, y1: int, z1: int,
	x2: int, y2: int, z2: int,
	w1: int = W_MIN,
	w2: int = W_MAX,
	tile_id: int = SOLID
) -> void:

	tilemap.fill_box(
		Vector4i(
			mini(x1, x2),
			mini(y1, y2),
			mini(z1, z2),
			mini(w1, w2)
		),
		Vector4i(
			maxi(x1, x2),
			maxi(y1, y2),
			maxi(z1, z2),
			maxi(w1, w2)
		),
		tile_id
	)


func carve(
	x1: int, y1: int, z1: int,
	x2: int, y2: int, z2: int,
	w1: int = W_MIN,
	w2: int = W_MAX
) -> void:

	box(
		x1, y1, z1,
		x2, y2, z2,
		w1, w2,
		AIR
	)


func platform(
	x1: int, x2: int,
	z1: int, z2: int,
	y: int,
	w1: int = W_MIN,
	w2: int = W_MAX,
	tile_id: int = SOLID
) -> void:

	box(
		x1, y, z1,
		x2, y, z2,
		w1, w2,
		tile_id
	)


func pillar(
	x: int,
	z: int,
	y1: int,
	y2: int,
	size: int = 2,
	w1: int = W_MIN,
	w2: int = W_MAX
) -> void:

	box(
		x, y1, z,
		x + size - 1,
		y2,
		z + size - 1,
		w1, w2
	)


# ==========================================
# PLATEFORME ANNULAIRE
# ==========================================

func ring_platform(
	radius: int,
	void_radius: int,
	y: int,
	w1: int = W_MIN,
	w2: int = W_MAX
) -> void:

	platform(
		-radius, radius,
		-radius, -void_radius - 1,
		y, w1, w2
	)

	platform(
		-radius, radius,
		void_radius + 1, radius,
		y, w1, w2
	)

	platform(
		-radius, -void_radius - 1,
		-void_radius, void_radius,
		y, w1, w2
	)

	platform(
		void_radius + 1, radius,
		-void_radius, void_radius,
		y, w1, w2
	)


# ==========================================
# ORIENTATION DES RAMPES
# ==========================================

func orient_ramp(
	key: Vector4i,
	direction: Vector2i
) -> void:

	var turns: int = 0

	if direction == Vector2i(1, 0):
		turns = 0

	elif direction == Vector2i(0, 1):
		turns = 1

	elif direction == Vector2i(-1, 0):
		turns = 2

	elif direction == Vector2i(0, -1):
		turns = 3

	if turns != 0:

		tilemap.rotate_tile(
			key,
			Rotation.RotationPlane.XZ,
			turns
		)


# ==========================================
# RAMPE CONTINUE
# ==========================================

func ramp(
	start: Vector3i,
	direction: Vector2i,
	rise: int,
	width: int = 3,
	gentle: bool = true,
	suspended: bool = false,
	w1: int = W_MIN,
	w2: int = W_MAX
) -> void:

	if abs(direction.x) + abs(direction.y) != 1:
		return

	if rise <= 0 or width <= 0:
		return

	var steps_per_unit: int = 2 if gentle else 1

	var length: int = rise * steps_per_unit

	var perpendicular := Vector2i(
		-direction.y,
		direction.x
	)

	var half_width: int = floori(width / 2.0)

	for step in range(length):

		var level: int = floori(
			float(step) / steps_per_unit
		)

		var tile_y: int = start.y + level + 1

		var tile_type: int = RAMP

		if gentle:

			tile_type = (
				RAMP_LOW
				if step % 2 == 0
				else RAMP_HIGH
			)

		for offset in range(
			-half_width,
			width - half_width
		):

			var x: int = (
				start.x
				+ direction.x * step
				+ perpendicular.x * offset
			)

			var z: int = (
				start.z
				+ direction.y * step
				+ perpendicular.y * offset
			)

			for w in range(w1, w2 + 1):

				var key := Vector4i(
					x, tile_y, z, w
				)

				# Degagement au-dessus de la rampe.

				carve(
					x, tile_y + 1, z,
					x, tile_y + 4, z,
					w, w
				)

				if suspended:

					var slope: int = 2 if gentle else 4

					var top_height: int = 0

					if gentle:

						top_height = (
							-1
							if step % 2 == 0
							else 1
						)

					tilemap.set_parametric_tile(
						key,
						Vector4i(
							top_height - 1,
							slope, 0, 0
						),
						Vector4i(
							top_height,
							slope, 0, 0
						)
					)

				else:

					tilemap.set_tile(
						key,
						tile_type
					)

					if level > 0:

						box(
							x, start.y + 1, z,
							x, tile_y - 1, z,
							w, w
						)

				orient_ramp(key, direction)

	# Palier superieur.

	var end_x: int = start.x + direction.x * length
	var end_z: int = start.z + direction.y * length
	var end_y: int = start.y + rise

	for offset in range(
		-half_width,
		width - half_width
	):

		for depth in range(3):

			var x: int = (
				end_x
				+ direction.x * depth
				+ perpendicular.x * offset
			)

			var z: int = (
				end_z
				+ direction.y * depth
				+ perpendicular.y * offset
			)

			platform(
				x, x,
				z, z,
				end_y,
				w1, w2
			)

			carve(
				x, end_y + 1, z,
				x, end_y + 4, z,
				w1, w2
			)


# ==========================================
# CONTREFORTS INCLINES
# ==========================================

func buttress(
	x: int,
	y: int,
	z: int,
	height: int,
	direction: Vector2i,
	w1: int = W_MIN,
	w2: int = W_MAX
) -> void:

	for level in range(height):

		var px: int = x + direction.x * level
		var pz: int = z + direction.y * level

		box(
			px, y, pz,
			px, y + level, pz,
			w1, w2
		)

		for w in range(w1, w2 + 1):

			var key := Vector4i(
				px, y + level + 1, pz, w
			)

			tilemap.set_tile(key, RAMP)
			orient_ramp(key, direction)


# ==========================================
# 01 - LES FONDATIONS
# ALTITUDE 0
# ==========================================

func create_foundations() -> void:

	box(
		-30, -2, -24,
		30, 0, 24,
		-6, 6
	)

	# Foret de piliers.

	for x in range(-27, 28, 9):

		for z in range(-21, 22, 10):

			if z >= -12 and z <= -4:
				continue

			var height: int = 10 + posmod(x + z, 7)

			pillar(
				x, z,
				1, height,
				3
			)

	# Murs monumentaux.

	box(-30, 1, -24, -28, 17, 24)
	box(28, 1, -24, 30, 17, 24)

	# Contreforts.

	for z in range(3, 20, 8):

		buttress(
			-27, 1, z,
			7,
			Vector2i(1, 0)
		)

		buttress(
			27, 1, z,
			7,
			Vector2i(-1, 0)
		)

	# Plateformes fines.

	platform(
		-20, -8,
		5, 9,
		2,
		W_MIN, W_MAX,
		HALF
	)

	platform(
		8, 20,
		5, 9,
		3,
		W_MIN, W_MAX,
		QUARTER
	)

	ramp(
		Vector3i(-18, 0, 7),
		Vector2i(1, 0),
		2, 3,
		true, false
	)


# ==========================================
# 02 - LE PUITS
# ALTITUDE 18
# ==========================================

func create_shaft() -> void:

	ring_platform(27, 15, 18)

	box(-27, 19, -27, -25, 37, 27)
	box(25, 19, -27, 27, 37, 27)

	for x in [-17, 16]:

		for z in [-17, 16]:

			pillar(
				x, z,
				1, 38,
				2
			)

	platform(
		-24, -4,
		-2, 2,
		24,
		W_MIN, W_MAX,
		HALF
	)

	platform(
		4, 24,
		-2, 2,
		30,
		W_MIN, W_MAX,
		HALF
	)


# ==========================================
# 03 - LA FRACTURE
# ALTITUDE 38
# ==========================================

func create_fracture() -> void:

	platform(-34, -6, -22, 22, 38)
	platform(6, 34, -22, 22, 38)

	platform(-6, 6, -9, -5, 38)

	platform(
		-30, -12,
		10, 13,
		43,
		W_MIN, W_MAX,
		QUARTER
	)

	platform(
		12, 30,
		10, 13,
		48,
		W_MIN, W_MAX,
		HALF
	)

	box(-32, 39, 15, -25, 51, 22)
	box(25, 39, 12, 33, 54, 22)


# ==========================================
# 04 - LES DIAGONALES
# ALTITUDE 58
# ==========================================

func create_diagonals() -> void:

	platform(-38, 38, -16, -3, 58)
	platform(-38, -20, 0, 16, 58)
	platform(20, 38, 0, 16, 58)

	ramp(
		Vector3i(-32, 58, 8),
		Vector2i(1, 0),
		8, 3,
		true, true
	)

	ramp(
		Vector3i(32, 58, 12),
		Vector2i(-1, 0),
		8, 3,
		true, true
	)

	buttress(
		-35, 40, 15,
		17,
		Vector2i(1, 0)
	)

	buttress(
		35, 40, 15,
		17,
		Vector2i(-1, 0)
	)


# ==========================================
# 05 - LA CATHEDRALE
# ALTITUDE 72
# ==========================================

func create_cathedral() -> void:

	ring_platform(30, 13, 72)

	for x in [-26, -18, 18, 26]:

		for z in range(-25, 26, 10):

			pillar(
				x, z,
				59, 107,
				2
			)

	# Nervures sous les plateformes.

	for z in range(-20, 21, 10):

		for x in range(-25, -13):

			for w in range(W_MIN, W_MAX + 1):

				var key := Vector4i(x, 71, z, w)

				tilemap.set_tile(
					key,
					RAMP_INVERTED
				)

		for x in range(14, 26):

			for w in range(W_MIN, W_MAX + 1):

				var key := Vector4i(x, 71, z, w)

				tilemap.set_tile(
					key,
					RAMP_INVERTED
				)

				tilemap.rotate_tile(
					key,
					Rotation.RotationPlane.XZ,
					2
				)


# ==========================================
# 06 - LES STRATES
# ALTITUDE 90
# ==========================================

func create_strata() -> void:

	platform(-30, 30, -22, -3, 90)

	platform(
		-25, 25,
		3, 18,
		94,
		W_MIN, W_MAX,
		HALF
	)

	platform(
		-18, 18,
		5, 22,
		98,
		W_MIN, W_MAX,
		QUARTER
	)

	platform(
		-10, 10,
		0, 18,
		102,
		W_MIN, W_MAX,
		HALF
	)

	ramp(
		Vector3i(-24, 90, 0),
		Vector2i(0, 1),
		4, 3,
		true, true
	)

	ramp(
		Vector3i(-16, 94, 10),
		Vector2i(1, 0),
		4, 3,
		true, true
	)

	ramp(
		Vector3i(12, 98, 12),
		Vector2i(-1, 0),
		4, 3,
		true, true
	)


# ==========================================
# 07 - LE LABYRINTHE
# ALTITUDE 108
# ==========================================

func create_labyrinth() -> void:

	platform(-26, 26, -20, 20, 108)

	for x in range(-24, 25, 8):

		var gap: int = posmod(x, 12)

		box(
			x, 109, -19,
			x + 1, 115, gap - 4
		)

		box(
			x, 109, gap + 2,
			x + 1, 115, 19
		)

	platform(
		-24, -8,
		4, 18,
		112,
		W_MIN, W_MAX,
		HALF
	)

	platform(
		8, 24,
		4, 18,
		113,
		W_MIN, W_MAX,
		QUARTER
	)

	for x in range(-20, 21, 5):

		for w in range(W_MIN, W_MAX + 1):

			tilemap.set_tile(
				Vector4i(x, 109, 16, w),
				DOUBLE_SLOPE
			)


# ==========================================
# 08 - L'INVERSION
# ALTITUDE 128
# ==========================================

func create_inversion() -> void:

	platform(
		-24, 24,
		-18, 18,
		128,
		-4, 4
	)

	box(
		-20, 129, 5,
		-8, 140, 14,
		-4, -2
	)

	box(
		8, 129, 5,
		20, 140, 14,
		2, 4
	)

	for x in range(-18, 19, 6):

		for w in range(-4, 5):

			var key := Vector4i(x, 129, 12, w)

			tilemap.set_tile(key, HALF)

			tilemap.rotate_tile(
				key,
				Rotation.RotationPlane.YW,
				1
			)


# ==========================================
# 09 - LE SEUIL
# ALTITUDE 150
# ==========================================

func create_threshold() -> void:

	platform(
		-12, 12,
		-12, 12,
		150,
		-1, 1
	)

	for x in [-9, 8]:

		for z in [-9, 8]:

			pillar(
				x, z,
				151, 164,
				2,
				-1, 1
			)

	box(
		-4, 151, 8,
		-3, 159, 9,
		-1, 1
	)

	box(
		3, 151, 8,
		4, 159, 9,
		-1, 1
	)

	box(
		-4, 159, 8,
		4, 160, 9,
		-1, 1
	)

	platform(
		-2, 2,
		-2, 2,
		151,
		-1, 1,
		HALF
	)


# ==========================================
# CONNEXIONS VERTICALES
# ==========================================

func create_vertical_connections() -> void:

	# Fondations -> Puits.

	ramp(
		Vector3i(-20, 0, -8),
		Vector2i(1, 0),
		18, 5,
		true, true
	)

	# Puits -> Fracture.

	ramp(
		Vector3i(22, 18, -20),
		Vector2i(-1, 0),
		20, 3,
		true, true
	)

	# Fracture -> Diagonales.

	ramp(
		Vector3i(-22, 38, -8),
		Vector2i(1, 0),
		20, 5,
		true, true
	)

	# Diagonales -> Cathedrale.

	ramp(
		Vector3i(18, 58, -10),
		Vector2i(-1, 0),
		14, 3,
		true, true
	)

	# Cathedrale -> Strates.

	ramp(
		Vector3i(-18, 72, -20),
		Vector2i(1, 0),
		18, 3,
		true, true
	)

	# Strates -> Labyrinthe.

	ramp(
		Vector3i(20, 90, -8),
		Vector2i(-1, 0),
		18, 3,
		true, true
	)

	# Labyrinthe -> Inversion.

	ramp(
		Vector3i(-20, 108, -8),
		Vector2i(1, 0),
		20, 3,
		true, true
	)

	# Inversion -> Seuil.

	ramp(
		Vector3i(20, 128, -8),
		Vector2i(-1, 0),
		22, 3,
		false, true,
		-1, 1
	)


# ==========================================
# CONNEXIONS DIMENSIONNELLES
# ==========================================

func create_dimensional_connections() -> void:

	platform(
		-18, 18,
		-10, 10,
		38,
		3, 5
	)

	platform(
		-12, 12,
		-8, 8,
		58,
		-5, -3
	)

	platform(
		-15, 15,
		-10, 10,
		90,
		3, 5,
		HALF
	)

	dimensional_ramp(
		Vector4i(-8, 0, 5, -3),
		6, 3
	)

	dimensional_ramp(
		Vector4i(12, 38, 8, -3),
		6, 3
	)

	dimensional_ramp(
		Vector4i(-10, 72, 10, -3),
		6, 3
	)

	dimensional_ramp(
		Vector4i(0, 128, 8, -4),
		8, 3
	)


# ==========================================
# RAMPE SELON W
# ==========================================

func dimensional_ramp(
	start: Vector4i,
	length: int,
	width: int
) -> void:

	var half_width: int = floori(width / 2.0)

	for step in range(length):

		var w: int = start.w + step
		var y: int = start.y + step + 1

		for offset in range(
			-half_width,
			width - half_width
		):

			var z: int = start.z + offset

			for x in range(
				start.x - 1,
				start.x + 2
			):

				var key := Vector4i(x, y, z, w)

				tilemap.set_tile(key, RAMP)

				tilemap.rotate_tile(
					key,
					Rotation.RotationPlane.XW,
					1
				)

				if step > 0:

					box(
						x, start.y + 1, z,
						x, y - 1, z,
						w, w
					)

				carve(
					x, y + 1, z,
					x, y + 4, z,
					w, w
				)

	platform(
		start.x - 1,
		start.x + 1,
		start.z - half_width,
		start.z + width - half_width - 1,
		start.y + length,
		start.w + length,
		start.w + length + 2
	)


# ==========================================
# ZONE D'APPARITION SECURISEE
# VERSION 0.06.4b.1
# ==========================================

func create_spawn_zone() -> void:

	# Position du joueur :
	# X = -24
	# Y = 1.35
	# Z = -8
	# W = 0

	# Supprime toutes les geometries
	# susceptibles de bloquer le joueur.

	carve(
		-26, 1, -11,
		-21, 6, -5,
		-2, 2
	)

	# Reconstruit un sol continu.

	platform(
		-26, -21,
		-11, -5,
		0,
		-2, 2
	)

	# Verification des cellules centrales.

	var spawn_clear: bool = true

	for y in range(1, 4):

		if tilemap.has_tile(
			Vector4i(-24, y, -8, 0)
		):

			spawn_clear = false

	if spawn_clear:

		print("[OK] Zone de spawn degagee")

	else:

		push_error(
            "La zone de spawn est obstruee"
		)
