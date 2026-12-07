
extends RefCounted


# ==========================================
# PARAMETRES COMPORTEMENT
# ==========================================

const MIN_SPEED: float = 0.15
const MAX_SPEED: float = 0.5

const MIN_DIRECTION_TIME: float = 8.0
const MAX_DIRECTION_TIME: float = 20.0

const MIN_PAUSE_TIME: float = 3.0
const MAX_PAUSE_TIME: float = 10.0

const PAUSE_PROBABILITY: float = 0.40

const GRAVITY: float = 18.0

const AVOID_VOID: bool = true

const LOOK_AHEAD: float = 0.4

const HALF_WIDTH: float = 0.3
const HALF_HEIGHT: float = 0.8

const EPSILON: float = 0.001

# ==========================================
# INITIALISATION
# ==========================================

static func initialize(npc) -> void:

	npc.speed = randf_range(
		MIN_SPEED,
		MAX_SPEED
	)

	choose_direction(npc)


# ==========================================
# DIRECTION ALEATOIRE
# ==========================================

static func choose_direction(npc) -> void:

	var angle: float = randf_range(
		0.0,
		TAU
	)

	npc.direction4d = Vector4(
		cos(angle),
		0.0,
		sin(angle),
		0.0
	)

	npc.direction_timer = randf_range(
		MIN_DIRECTION_TIME,
		MAX_DIRECTION_TIME
	)


# ==========================================
# COLLISIONS AVEC LA TILEMAP 4D
# ==========================================

static func can_occupy(
	tilemap,
	p: Vector4
) -> bool:

	var min_x: int = floori(
		p.x - HALF_WIDTH + 0.5 + EPSILON
	)

	var max_x: int = floori(
		p.x + HALF_WIDTH + 0.5 - EPSILON
	)

	var min_y: int = floori(
		p.y - HALF_HEIGHT + 0.5 + EPSILON
	)

	var max_y: int = floori(
		p.y + HALF_HEIGHT + 0.5 - EPSILON
	)

	var min_z: int = floori(
		p.z - HALF_WIDTH + 0.5 + EPSILON
	)

	var max_z: int = floori(
		p.z + HALF_WIDTH + 0.5 - EPSILON
	)

	var w: int = floori(p.w + 0.5)

	for x in range(min_x, max_x + 1):

		for y in range(min_y, max_y + 1):

			for z in range(min_z, max_z + 1):

				var cell := Vector4i(x, y, z, w)

				if tilemap.get_tile(cell) != 0:

					return false

	return true


# ==========================================
# DETECTION DU SOL
# ==========================================

static func has_ground(
	tilemap,
	p: Vector4
) -> bool:

	var probe: Vector4 = (
		p - Vector4(0.0, 0.08, 0.0, 0.0)
	)

	return not can_occupy(tilemap, probe)


# ==========================================
# GRAVITE
# ==========================================

static func update_gravity(
	npc,
	tilemap,
	delta: float
) -> void:

	if has_ground(
		tilemap,
		npc.world_position4d
	):

		npc.vertical_velocity = 0.0

		return

	npc.vertical_velocity -= GRAVITY * delta

	var remaining: float = (
		npc.vertical_velocity * delta
	)

	# Petits sous-pas pour eviter de traverser
	# une tile lors d'une chute rapide.

	while absf(remaining) > EPSILON:

		var step: float = clampf(
			remaining,
			-0.1,
			0.1
		)

		var candidate: Vector4 = (
			npc.world_position4d +
			Vector4(0.0, step, 0.0, 0.0)
		)

		if can_occupy(tilemap, candidate):

			npc.world_position4d = candidate

			remaining -= step

		else:

			npc.vertical_velocity = 0.0

			break


# ==========================================
# DEPLACEMENT AUTONOME
# ==========================================

static func update(
	npc,
	tilemap,
	delta: float
) -> void:

	update_gravity(
		npc,
		tilemap,
		delta
	)

	# Temps de pause.

	if npc.pause_timer > 0.0:

		npc.pause_timer -= delta

		return

	# Changement de direction.

	npc.direction_timer -= delta

	if npc.direction_timer <= 0.0:

		choose_direction(npc)

		if randf() < PAUSE_PROBABILITY:

			npc.pause_timer = randf_range(
				MIN_PAUSE_TIME,
				MAX_PAUSE_TIME
			)

			return

	# Position future.

	var movement: Vector4 = (
		npc.direction4d *
		npc.speed *
		delta
	)

	var candidate: Vector4 = (
		npc.world_position4d +
		movement
	)

	# Anticipation des obstacles.

	var probe: Vector4 = (
		npc.world_position4d +
		npc.direction4d * LOOK_AHEAD
	)

	if not can_occupy(tilemap, probe):

		choose_direction(npc)

		return

	# Evitement du vide.

	if AVOID_VOID:

		if not has_ground(tilemap, probe):

			choose_direction(npc)

			return

	# Validation du deplacement.

	if can_occupy(tilemap, candidate):

		npc.world_position4d = candidate

	else:

		choose_direction(npc)
