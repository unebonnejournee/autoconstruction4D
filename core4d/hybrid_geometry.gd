extends RefCounted
const Geometry = preload("res://core4d/tile_geometry4d.gd")

static func prepare(map, pivot: Vector4, anchor: Vector3, window_radius: int) -> Dictionary:
	var cells: Array[Vector4i] = []
	var has_complex := false
	var center := Vector3i((anchor + Vector3.ONE * 0.5).floor())
	var minimum := float(center.x) - (float(window_radius) + 0.5) - anchor.x
	var maximum := float(center.x) + (float(window_radius) + 0.5) - anchor.x
	var radius := maxf(absf(minimum), absf(maximum)) + 0.71
	for x in range(floori(pivot.x-radius), ceili(pivot.x+radius)+1):
		for w in range(floori(pivot.w-radius), ceili(pivot.w+radius)+1):
			if Vector2(float(x)-pivot.x,float(w)-pivot.w).length() > radius:
				continue
			for y in range(center.y-window_radius,center.y+window_radius+1):
				for z in range(center.z-window_radius,center.z+window_radius+1):
					var key := Vector4i(x,y,z,w)
					var id: int = map.get_tile(key)
					if id == Geometry.Type.CUBE:
						cells.append(key)
					elif id != Geometry.Type.AIR:
						has_complex = true
	return {"cells": cells, "has_complex": has_complex, "arrays": build_arrays(cells), "minimum": minimum, "maximum": maximum, "center": center}

static func build_arrays(cells: Array[Vector4i]) -> Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var custom := PackedFloat32Array()
	var cardinal := PackedFloat32Array()
	var diagonal := PackedFloat32Array()
	var occupied := {}
	for cell in cells:
		occupied[cell] = true
	var indices := PackedInt32Array()
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for cell in cells:
		var yz := PackedFloat32Array()
		var xw := PackedFloat32Array()
		var corners := PackedFloat32Array()
		for offset: Vector4i in [Vector4i(0,-1,0,0),Vector4i(0,1,0,0),Vector4i(0,0,-1,0),Vector4i(0,0,1,0)]:
			yz.append(1.0 if occupied.has(cell+offset) else 0.0)
		for offset: Vector4i in [Vector4i(-1,0,0,0),Vector4i(1,0,0,0),Vector4i(0,0,0,-1),Vector4i(0,0,0,1)]:
			xw.append(1.0 if occupied.has(cell+offset) else 0.0)
		for offset: Vector4i in [Vector4i(-1,0,0,-1),Vector4i(-1,0,0,1),Vector4i(1,0,0,-1),Vector4i(1,0,0,1)]:
			corners.append(1.0 if occupied.has(cell+offset) else 0.0)
		var span := Vector2(-0.5,0.5)
		if span.y-span.x <= 0.000001:
			continue
		var center := Vector3((span.x+span.y)*0.5,cell.y,cell.z)
		for axis in range(3):
			for side in [-1,1]:
				# Y/Z neighbours share the entire XW interval at every angle.
				if axis == 1 and yz[0 if side < 0 else 1] > 0.5:
					continue
				if axis == 2 and yz[2 if side < 0 else 3] > 0.5:
					continue
				var n: Vector3 = axes[axis]*float(side)
				var u: Vector3 = axes[(axis+1)%3]
				var v: Vector3 = n.cross(u)
				var base := vertices.size()
				for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
					var p: Vector3 = (n+u*corner.x+v*corner.y)*0.5
					p.x *= span.y-span.x
					vertices.append(center+p)
					normals.append(n)
					uv.append(Vector2(cell.x,cell.w))
					uv2.append(Vector2(cell.y,cell.z))
					custom.append_array(PackedFloat32Array([center.x,center.y,center.z,center.y+0.5]))
					cardinal.append_array(xw)
					diagonal.append_array(corners)
				indices.append_array(PackedInt32Array([base,base+2,base+1,base,base+3,base+2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_CUSTOM1] = cardinal
	arrays[Mesh.ARRAY_CUSTOM2] = diagonal
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays
