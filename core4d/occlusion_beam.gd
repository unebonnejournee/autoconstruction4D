extends RefCounted

const STEPS: int = 1
const OPACITIES: Array[float] = [0.09375, 1.0]
const BAND_WIDTH: float = 8.0
const NEAR_RADIUS: float = 0.30
const EXPANSION_DISTANCE: float = 8.0

static func opacity_step(point: Vector3, camera_position: Vector3, target: Vector3, enabled: bool) -> int:
	if not enabled:
		return STEPS
	var axis: Vector3 = camera_position - target
	var length_axis: float = axis.length()
	if length_axis < 0.001:
		return STEPS
	axis /= length_axis
	var offset: Vector3 = point - target
	var depth: float = offset.dot(axis)
	if depth <= 0.0 or depth > length_axis:
		return STEPS
	# A narrow opening at the player expands toward the camera.
	# Exclude points behind the projected front of the player capsule.
	var front_depth: float = 0.30 + 0.50 * absf(axis.y)
	if depth <= front_depth:
		return STEPS
	var radial: float = (offset - axis * depth).length()
	var expansion: float = clampf((depth - front_depth) / EXPANSION_DISTANCE, 0.0, 1.0)
	var radius: float = lerpf(NEAR_RADIUS, BAND_WIDTH * STEPS, expansion)
	if radial >= radius:
		return STEPS
	return clampi(floori(radial / radius * STEPS), 0, STEPS - 1)

static func opacity(step: int) -> float:
	return OPACITIES[clampi(step, 0, STEPS)]
