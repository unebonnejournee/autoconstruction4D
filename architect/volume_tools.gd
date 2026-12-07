extends RefCounted

const MAX_TILES: int = 100000

func bounds(a: Vector4i, b: Vector4i) -> Dictionary:
	var lo := Vector4i(mini(a.x,b.x),mini(a.y,b.y),mini(a.z,b.z),mini(a.w,b.w))
	var hi := Vector4i(maxi(a.x,b.x),maxi(a.y,b.y),maxi(a.z,b.z),maxi(a.w,b.w))
	var size4 := hi - lo + Vector4i(1,1,1,1)
	var count: float = float(size4.x)*size4.y*size4.z*size4.w
	return {"lo":lo,"hi":hi,"size":size4,"count":count,"valid":count <= MAX_TILES}

func from_dimensions(origin: Vector4i, dimensions: Vector4i) -> Dictionary:
	return bounds(origin, origin + dimensions - Vector4i(1,1,1,1))

func apply(tilemap, volume: Dictionary, removing: bool, primitive: int = 1, turns: Array[int] = [], parametric: bool = false, bottom: Vector4i = Vector4i.ZERO, top: Vector4i = Vector4i.ZERO, visual: Array = []) -> int:
	if not volume.get("valid",false):
		return 0
	var lo: Vector4i = volume["lo"]
	var hi: Vector4i = volume["hi"]
	var changed: int = 0
	for w in range(lo.w,hi.w+1):
		for y in range(lo.y,hi.y+1):
			for z in range(lo.z,hi.z+1):
				for x in range(lo.x,hi.x+1):
					var cell := Vector4i(x,y,z,w)
					if removing:
						if tilemap.has_tile(cell) and not tilemap.edit_locks.has(cell):
							tilemap.remove_tile(cell)
							changed += 1
					elif not tilemap.has_tile(cell):
						if parametric:
							if visual.is_empty():
								tilemap.set_parametric_tile(cell,bottom,top)
							else:
								tilemap.set_visual_tile(cell,visual)
						else:
							tilemap.set_tile(cell,primitive)
						if primitive != 1 or parametric:
							for plane in turns:
								tilemap.rotate_tile(cell,plane,1)
						changed += 1
	return changed
