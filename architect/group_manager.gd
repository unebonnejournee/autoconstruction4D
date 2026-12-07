extends RefCounted

var groups: Dictionary = {}
var owners: Dictionary = {}
var hidden: Dictionary = {}
var locked: Dictionary = {}

func uuid() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 15) | 64
	bytes[8] = (bytes[8] & 63) | 128
	var s := bytes.hex_encode()
	return s.substr(0,8)+"-"+s.substr(8,4)+"-"+s.substr(12,4)+"-"+s.substr(16,4)+"-"+s.substr(20)

func create(cells: Array, title: String, map) -> String:
	var members: Array = []
	var seen: Dictionary = {}
	for p in cells:
		if map.has_tile(p) and not owners.has(p) and not seen.has(p):
			members.append(p)
			seen[p] = true
	if members.is_empty():
		return ""
	var id := uuid()
	groups[id] = {"name":title,"cells":members,"pivot":members[0],"hidden":false,"locked":false}
	reindex()
	return id

func reindex() -> void:
	owners.clear()
	hidden.clear()
	locked.clear()
	for id in groups:
		var g: Dictionary = groups[id]
		for p in g["cells"]:
			owners[p] = id
			if g["hidden"]: hidden[p] = true
			if g["locked"]: locked[p] = true

func encode(p: Vector4i) -> Array:
	return [p.x,p.y,p.z,p.w]

func snapshot() -> Array:
	var result: Array = []
	for id in groups:
		var g: Dictionary = groups[id]
		var cells: Array = []
		for p in g["cells"]: cells.append(encode(p))
		result.append({"id":id,"name":g["name"],"cells":cells,"pivot":encode(g["pivot"]),"hidden":g["hidden"],"locked":g["locked"]})
	return result

func decode(a: Array) -> Vector4i:
	return Vector4i(int(a[0]),int(a[1]),int(a[2]),int(a[3]))

func restore(data: Array, map) -> void:
	groups.clear()
	owners.clear()
	for g in data:
		var members: Array = []
		for a in g["cells"]:
			var p := decode(a)
			if map.has_tile(p) and not owners.has(p):
				members.append(p)
				owners[p] = g["id"]
		groups[g["id"]] = {"name":g["name"],"cells":members,"pivot":decode(g["pivot"]),"hidden":g["hidden"],"locked":g["locked"]}
	reindex()

func prune(changes: Dictionary, map) -> void:
	var changed := false
	for p in changes:
		if owners.has(p) and not map.has_tile(p):
			groups[owners[p]]["cells"].erase(p)
			changed = true
	if changed: reindex()

func translate(id: String, delta: Vector4i, duplicate: bool, map) -> String:
	if not groups.has(id) or groups[id]["locked"] or delta == Vector4i.ZERO:
		return ""
	var g: Dictionary = groups[id]
	var writes: Dictionary = {}
	for p in g["cells"]:
		var q: Vector4i = p+delta
		if map.has_tile(q) and (duplicate or owners.get(q,"") != id): return ""
		if absi(q.x)>1000000 or absi(q.y)>1000000 or absi(q.z)>1000000 or absi(q.w)>1000000: return ""
		writes[q] = map.cell_state(p)
	if writes.is_empty(): return ""
	if not duplicate:
		for p in g["cells"]: map.remove_tile(p)
	for q in writes:
		map.set_tile(q,writes[q][0])
		if not writes[q][1].is_empty(): map.custom_geometry[q] = writes[q][1]
	var target := uuid() if duplicate else id
	groups[target] = {"name":g["name"]+(" copie" if duplicate else ""),"cells":writes.keys(),"pivot":g["pivot"]+delta,"hidden":g["hidden"],"locked":false}
	reindex()
	return target
