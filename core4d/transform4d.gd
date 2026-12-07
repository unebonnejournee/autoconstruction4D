
class_name Transform4D
extends RefCounted

var orientation: int = 0


func rotate_right() -> void:
	orientation = posmod(orientation + 1, 4)


func rotate_left() -> void:
	orientation = posmod(orientation - 1, 4)


func reset() -> void:
	orientation = 0


func get_angle() -> int:
	return orientation * 90


func world_to_local(p: Vector4i) -> Vector4i:
	match orientation:
		0: return Vector4i(p.x, p.y, p.z, p.w)
		1: return Vector4i(p.w, p.y, p.z, -p.x)
		2: return Vector4i(-p.x, p.y, p.z, -p.w)
		3: return Vector4i(-p.w, p.y, p.z, p.x)

	return p


func local_to_world(p: Vector4i) -> Vector4i:
	match orientation:
		0: return Vector4i(p.x, p.y, p.z, p.w)
		1: return Vector4i(-p.w, p.y, p.z, p.x)
		2: return Vector4i(-p.x, p.y, p.z, -p.w)
		3: return Vector4i(p.w, p.y, p.z, -p.x)

	return p


func world_to_local_float(p: Vector4) -> Vector4:
	match orientation:
		0: return p
		1: return Vector4(p.w, p.y, p.z, -p.x)
		2: return Vector4(-p.x, p.y, p.z, -p.w)
		3: return Vector4(-p.w, p.y, p.z, p.x)

	return p


func local_to_world_float(p: Vector4) -> Vector4:
	match orientation:
		0: return p
		1: return Vector4(-p.w, p.y, p.z, p.x)
		2: return Vector4(-p.x, p.y, p.z, -p.w)
		3: return Vector4(p.w, p.y, p.z, -p.x)

	return p


func world_to_local_angle(p: Vector4, angle: float) -> Vector4:
	var c: float = cos(angle)
	var s: float = sin(angle)

	return Vector4(
		p.x * c + p.w * s,
		p.y,
		p.z,
		-p.x * s + p.w * c
	)


func get_visible_axes() -> String:
	match orientation:
		0: return "X / Y / Z"
		1: return "W / Y / Z"
		2: return "-X / Y / Z"
		3: return "-W / Y / Z"

	return ""
