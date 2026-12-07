
extends RefCounted

const EPSILON: float = 0.000001


static func intersect(
	tile: Vector4i,
	pivot: Vector4,
	angle: float,
	minimum: float,
	maximum: float
) -> Vector2:

	var c: float = cos(angle)
	var s: float = sin(angle)

	var low: float = minimum
	var high: float = maximum

	var dx: float = float(tile.x) - pivot.x
	var dw: float = float(tile.w) - pivot.w

	var offsets: Array[float] = [dx, dw]
	var directions: Array[float] = [c, s]

	for i in range(2):

		var offset: float = offsets[i]
		var direction: float = directions[i]

		if absf(direction) < EPSILON:

			if offset <= -0.5 or offset > 0.5:
				return Vector2.ZERO

			continue

		var a: float = (offset - 0.5) / direction
		var b: float = (offset + 0.5) / direction

		low = maxf(low, minf(a, b))
		high = minf(high, maxf(a, b))

		if high - low <= EPSILON:
			return Vector2.ZERO

	return Vector2(low, high)
