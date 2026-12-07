
extends RefCounted


# ==========================================
# PARAMETRES LUMINEUX — BABEL 0.03.4
# ==========================================

const LIGHT_RANGE: float = 14.0
const LIGHT_POWER: float = 2.2
const LIGHT_ATTENUATION: float = 1.4
const LIGHT_LEVELS: int = 20
const UPDATE_FREQUENCY: float = 10.0
const LIGHT_HEIGHT: float = 1.3
const FACE_MINIMUM: float = 0.05

const LIGHT_COLOR := Color(1.0, 0.95, 0.85)
const BASE_COLOR := Color(0.65, 0.65, 0.65)

const LIGHT_RANGE_SQUARED: float = (
	LIGHT_RANGE * LIGHT_RANGE
)


# ==========================================
# POSITION DE LA SOURCE LUMINEUSE
# ==========================================

static func get_light_position(
	player_position: Vector4
) -> Vector4:

	return player_position + Vector4(
		0.0,
		LIGHT_HEIGHT,
		0.0,
		0.0
	)


# ==========================================
# CALCUL DE LA LUMINOSITE 4D
# ==========================================

static func get_brightness(
	tile_position: Vector4i,
	light_position: Vector4
) -> float:

	var tile := Vector4(
		float(tile_position.x),
		float(tile_position.y),
		float(tile_position.z),
		float(tile_position.w)
	)

	var difference: Vector4 = tile - light_position

	var distance_squared: float = (
		difference.length_squared()
	)

	# Eviter les calculs inutiles
	# pour les tiles hors de portee.

	if distance_squared >= LIGHT_RANGE_SQUARED:
		return 0.0

	var distance: float = sqrt(distance_squared)

	var brightness: float = (
		1.0 - distance / LIGHT_RANGE
	)

	brightness = pow(
		brightness,
		LIGHT_ATTENUATION
	)

	brightness *= LIGHT_POWER

	return clampf(brightness, 0.0, 1.0)


# ==========================================
# QUANTIFICATION LUMINEUSE
# ==========================================

static func get_level(
	tile_position: Vector4i,
	light_position: Vector4
) -> int:

	var brightness: float = get_brightness(
		tile_position,
		light_position
	)

	return clampi(
		roundi(brightness * float(LIGHT_LEVELS - 1)),
		0,
		LIGHT_LEVELS - 1
	)


static func level_to_brightness(level: int) -> float:

	return float(level) / float(LIGHT_LEVELS - 1)
