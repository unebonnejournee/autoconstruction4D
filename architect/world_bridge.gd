extends RefCounted

const Compiler = preload("res://world/world_compiler.gd")
const TileMapScript = preload("res://core4d/tilemap4d.gd")
var error_message := ""
var source: Dictionary = {}
var baseline = TileMapScript.new()

func import_world(path: String, target) -> bool:
	var compiler = Compiler.new()
	if not compiler.load_world(path, target):
		error_message = compiler.error_message
		return false
	source = compiler.document
	baseline.tiles = target.tiles.duplicate()
	baseline.custom_geometry = target.custom_geometry.duplicate(true)
	return true

func restore_source(data: Dictionary) -> bool:
	if data.is_empty():
		source = {}
		baseline.clear()
		return true
	var compiler = Compiler.new()
	var staging = TileMapScript.new()
	if not compiler.compile_document(data, staging):
		error_message = compiler.error_message
		return false
	source = compiler.document
	baseline = staging
	return true

func coords(p: Vector4i) -> Array:
	return [p.x,p.y,p.z,p.w]

func encode_cell(tilemap, p: Vector4i) -> Dictionary:
	var id: int = tilemap.get_tile(p)
	if tilemap.custom_geometry.has(p):
		var planes: Array = []
		for plane in tilemap.custom_geometry[p]:
			var n: Vector4 = plane["normal"]
			planes.append([n.x,n.y,n.z,n.w,plane["distance"]])
		return {"op":"set_cell_planes","args":[coords(p),id,planes]}
	return {"op":"set_tile","args":[coords(p),id]}

func export_document(tilemap, records: Array, actors: Array, spawn: Vector4) -> Dictionary:
	var result: Dictionary = source.duplicate(true) if not source.is_empty() else {"format":"BABEL-World","version":1,"name":"Architect","respawn_height":-15.0,"operations":[],"props":[],"npc_zones":[]}
	result["spawn"] = [spawn.x,spawn.y,spawn.z,spawn.w]
	var operations: Array = result["operations"]
	# Preserve original parametric instructions; append only changed cells.
	var removed: Array = []
	for p in baseline.tiles:
		if not tilemap.has_tile(p):
			removed.append(p)
	removed.sort_custom(cell_less)
	for p in removed:
		operations.append({"op":"set_tile","args":[coords(p),0]})
	var runs: Dictionary = {}
	var custom_cells: Array = []
	for p in tilemap.tiles:
		if baseline.get_tile(p) == tilemap.get_tile(p) and baseline.custom_geometry.get(p,[]) == tilemap.custom_geometry.get(p,[]):
			continue
		if tilemap.custom_geometry.has(p):
			custom_cells.append(p)
		else:
			var key := Vector4i(p.y,p.z,p.w,tilemap.get_tile(p))
			if not runs.has(key):
				runs[key] = []
			runs[key].append(p.x)
	custom_cells.sort_custom(cell_less)
	for p in custom_cells:
		operations.append(encode_cell(tilemap,p))
	var run_keys: Array = runs.keys()
	run_keys.sort_custom(cell_less)
	for key in run_keys:
		var xs: Array = runs[key]
		xs.sort()
		var first: int = xs[0]
		var last: int = first
		for i in range(1,xs.size()):
			var x: int = xs[i]
			if x != last+1:
				append_run(operations,key,first,last)
				first = x
			last = x
		append_run(operations,key,first,last)
	for r in records:
		var p: Vector4 = r["position"]
		result["props"].append({"position":[p.x,p.y,p.z,p.w],"type":r["kind"],"orientation":r["turns"],"search_radius":1,"placement":"manual","support":coords(r["support"]),"normal":[r["normal"].x,r["normal"].y,r["normal"].z,0]})
	for i in range(actors.size()):
		var zone := {"name":actors[i].get("name","Architect PNJ %d" % (i+1)),"center":actors[i]["p"],"type":int(actors[i].get("type",0)),"count":1,"radius":0,"placement":"manual"}
		for key in ["existence","height","extent","specialisation","attente_min","attente_max","fondu","vitesse","limite","builder_id","orientation"]:
			if actors[i].has(key): zone[key]=actors[i][key]
		result["npc_zones"].append(zone)
	return result

func append_run(operations: Array, key: Vector4i, first: int, last: int) -> void:
	operations.append({"op":"box","args":[first,key.x,key.y,last,key.x,key.y,key.z,key.z,key.w]})

func save_world(path: String, tilemap, records: Array, actors: Array, spawn: Vector4) -> bool:
	var data := export_document(tilemap,records,actors,spawn)
	var compiler = Compiler.new()
	var check = TileMapScript.new()
	if not compiler.compile_document(data,check):
		error_message = compiler.error_message
		return false
	if check.tiles != tilemap.tiles or check.custom_geometry != tilemap.custom_geometry:
		error_message = "Geometrie exportee non equivalente"
		return false
	var encoded := JSON.stringify(data, "", true, true)
	if encoded.to_utf8_buffer().size() > Compiler.MAX_WORLD_BYTES:
		error_message = "Fichier trop volumineux : %d octets (limite %d)" % [encoded.to_utf8_buffer().size(), Compiler.MAX_WORLD_BYTES]
		return false
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		error_message = "Ecriture impossible"
		return false
	file.store_string(encoded)
	file.close()
	return true

func cell_less(a: Vector4i, b: Vector4i) -> bool:
	if a.x != b.x: return a.x < b.x
	if a.y != b.y: return a.y < b.y
	if a.z != b.z: return a.z < b.z
	return a.w < b.w
