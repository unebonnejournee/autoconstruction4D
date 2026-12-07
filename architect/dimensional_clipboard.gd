extends RefCounted

const Rotation = preload("res://core4d/tile_rotation4d.gd")
const Geometry = preload("res://core4d/tile_geometry4d.gd")

const LIMIT := 100000
var cells: Dictionary = {}
var props: Array[Dictionary] = []
var region: Dictionary = {}
var source_w := 0
var ready := false
var revision := 0
var cached_origin := Vector4i.ZERO
var include_props := true

func inside(p: Vector4i, bounds: Dictionary) -> bool:
	var lo: Vector4i = bounds["lo"]
	var hi: Vector4i = bounds["hi"]
	for i in range(4):
		if p[i] < lo[i] or p[i] > hi[i]:
			return false
	return true

func capture(tilemap, manager, w: int, bounds: Dictionary, with_props: bool) -> void:
	revision += 1
	cells.clear()
	props.clear()
	region = bounds.duplicate(true)
	source_w = w if bounds.is_empty() else int(bounds["lo"].w)
	include_props = with_props
	for key in tilemap.get_all_tiles():
		var p: Vector4i = key
		if (p.w == w if bounds.is_empty() else inside(p,bounds)):
			var data := {"id":tilemap.get_tile(p)}
			if tilemap.custom_geometry.has(p):
				data["geometry"] = tilemap.custom_geometry[p].duplicate(true)
			cells[p] = data
	if with_props:
		for record in manager.records:
			var p: Vector4i = record["support"]
			if (p.w == w if bounds.is_empty() else inside(p,bounds)):
				var copy: Dictionary = record.duplicate()
				copy.erase("node")
				props.append(copy)
	cached_origin = compute_origin()
	ready = true

func description() -> String:
	var end_w: int = source_w if region.is_empty() else int(region["hi"].w)
	return "%d tiles / %d props\nSource W : %d a %d" % [cells.size(),props.size(),source_w,end_w]

func apply(tilemap, manager, first: int, last: int, mode: int, offset: Vector4i = Vector4i.ZERO) -> String:
	if not ready:
		return "Presse-papiers vide"
	var start := mini(first,last)
	var finish := maxi(first,last)
	var count := finish-start+1
	if count > 1000 or float(count)*float(cells.size()+props.size()) > LIMIT:
		return "Collage trop grand"
	var span := 0 if region.is_empty() else int(region["hi"].w)-source_w
	if finish+span > 1000000:
		return "Limite W depassee"
	# Plan all writes before modifying the world, including overlapping copies.
	var writes: Dictionary = {}
	var deletes: Dictionary = {}
	var new_props: Array[Dictionary] = []
	for w in range(start,finish+1):
		var shift := Vector4i(offset.x,offset.y,offset.z,w-source_w)
		if mode == 2:
			var target := region.duplicate(true)
			if not target.is_empty():
				target["lo"] += shift
				target["hi"] += shift
			for key in tilemap.get_all_tiles():
				var p: Vector4i = key
				if (p.w == w if target.is_empty() else inside(p,target)):
					deletes[p] = true
		for key in cells:
			var p: Vector4i = key + shift
			if mode == 3:
				if tilemap.has_tile(p):
					deletes[p] = true
			elif mode != 1 or not tilemap.has_tile(p):
				writes[p] = cells[key]
		if mode != 3:
			for record in props:
				var copy: Dictionary = record.duplicate(true)
				copy["support"] += shift
				copy["position"] += Vector4(shift.x,shift.y,shift.z,shift.w)
				new_props.append(copy)
	if deletes.size()+writes.size()+new_props.size() > LIMIT:
		return "Collage trop grand"
	for p in deletes.keys()+writes.keys():
		if tilemap.edit_locks.has(p): return "Collage refuse : groupe verrouille"
	for p in deletes:
		tilemap.remove_tile(p)
	for p in writes:
		var data: Dictionary = writes[p]
		tilemap.set_tile(p,data["id"])
		if data.has("geometry"):
			tilemap.custom_geometry[p] = data["geometry"].duplicate(true)
	# Remove unsupported or obstructed props; replacement also clears props on replaced supports.
	for i in range(manager.records.size()-1,-1,-1):
		var record: Dictionary = manager.records[i]
		var p: Vector4i = record["support"]
		var n: Vector3 = record["normal"]
		var adjacent := p+Vector4i(roundi(n.x),roundi(n.y),roundi(n.z),0)
		if (deletes.has(p) or writes.has(p) or writes.has(adjacent)) and (not tilemap.has_tile(p) or tilemap.has_tile(adjacent) or (mode == 2 and include_props and deletes.has(p))):
			var node: Node3D = record["node"]
			manager.remove_child(node)
			node.queue_free()
			manager.records.remove_at(i)
	var added := 0
	for record in new_props:
		var p: Vector4i = record["support"]
		var n: Vector3 = record["normal"]
		if not tilemap.has_tile(p) or tilemap.has_tile(p+Vector4i(roundi(n.x),roundi(n.y),roundi(n.z),0)):
			continue
		var occupied := false
		for existing in manager.records:
			if existing["support"] == p and existing["normal"] == n:
				occupied = true
				break
		if occupied:
			continue
		var node: Node3D = manager.model(record,false)
		manager.add_child(node)
		record["node"] = node
		manager.records.append(record)
		added += 1
	if mode == 3:
		return "Soustraction : %d tiles supprimees" % deletes.size() if not deletes.is_empty() else "Soustraction : aucune tile commune"
	return "%d ecritures / %d suppressions / %d props" % [writes.size(),deletes.size(),added]

func origin() -> Vector4i:
	return cached_origin

func compute_origin() -> Vector4i:
	if not region.is_empty():
		return region["lo"]
	var result := Vector4i(0,0,0,source_w)
	var first := true
	for p in cells:
		if first:
			result = p
			first = false
		else:
			for i in range(3):
				result[i] = mini(result[i],p[i])
	return result

func copy_from(source) -> void:
	revision += 1
	cells = source.cells.duplicate(true)
	props.assign(source.props.duplicate(true))
	region = source.region.duplicate(true)
	source_w = source.source_w
	ready = source.ready
	cached_origin = source.origin()
	include_props = source.include_props

func rotate_copy(plane: int, turns: int) -> void:
	if not ready or cells.is_empty():
		return
	# Props are mounted to vertical walls or horizontal floors. Keep those mounts valid.
	if not props.is_empty() and plane != 1:
		return
	var pivot := cached_origin
	var rotated: Dictionary = {}
	var low := Vector4i(2147483647,2147483647,2147483647,2147483647)
	var high := -low
	var bounds_points: Array = cells.keys()
	if not region.is_empty():
		bounds_points = []
		for mask in range(16):
			var corner: Vector4i = region["lo"]
			for axis in range(4):
				if mask & (1 << axis):
					corner[axis] = region["hi"][axis]
			bounds_points.append(corner)
	for p in bounds_points:
		var q := Vector4i(Rotation.rotate_vector(Vector4(p-pivot),plane,turns))
		for axis in range(4):
			low[axis] = mini(low[axis],q[axis])
			high[axis] = maxi(high[axis],q[axis])
	for p in cells:
		var q := pivot + Vector4i(Rotation.rotate_vector(Vector4(p-pivot),plane,turns)) - low
		var data: Dictionary = cells[p].duplicate(true)
		if data.has("geometry") or data["id"] != 1:
			var planes: Array[Dictionary] = []
			planes.assign(data.get("geometry",Geometry.get_planes(data["id"])))
			data["geometry"] = Rotation.rotate_planes(planes,plane,turns)
		rotated[q] = data
	for record in props:
		var support: Vector4i = record["support"]
		var pos: Vector4 = record["position"]
		var normal: Vector3 = record["normal"]
		var n := Rotation.rotate_vector(Vector4(normal.x,normal.y,normal.z,0),plane,turns)
		record["support"] = pivot + Vector4i(Rotation.rotate_vector(Vector4(support-pivot),plane,turns)) - low
		record["position"] = Vector4(pivot-low) + Rotation.rotate_vector(pos-Vector4(pivot),plane,turns)
		record["normal"] = Vector3(n.x,n.y,n.z)
		if normal == Vector3.UP:
			record["turns"] = posmod(int(record["turns"])-turns,4)
	cells = rotated
	if not region.is_empty():
		region = {"lo":pivot,"hi":pivot+high-low}
	revision += 1
