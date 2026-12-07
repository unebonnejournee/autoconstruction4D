extends RefCounted

# Mode 0 auto; 1 XZ; 2 XY; 3 YZ. Return the fixed spatial axis.
static func choose_axis(mode: int, normal: Vector3i) -> int:
	if mode != 0:
		return [1,2,0][clampi(mode,1,3)-1]
	if normal.x != 0:
		return 0
	if normal.z != 0:
		return 2
	return 1

static func project(origin: Vector3, direction: Vector3, anchor: Vector4i, axis: int) -> Dictionary:
	if absf(direction[axis]) < 0.00001:
		return {"valid":false}
	# Keep the original XZ grid convention, including its half-cell offset.
	var distance: float = (float(anchor[axis])-0.5-origin[axis])/direction[axis]
	if distance < 0.0 or distance > 10000.0:
		return {"valid":false}
	var point := origin + direction*distance
	var cell := Vector4i(floori(point.x+0.5),floori(point.y+0.5),floori(point.z+0.5),anchor.w)
	cell[axis] = anchor[axis]
	return {"valid":true,"cell":cell}
