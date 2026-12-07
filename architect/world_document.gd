extends RefCounted

func snapshot(tilemap, manager, objects: Array, actors: Array, spawn: Vector4) -> Dictionary:
	var cells: Array = []
	for key in tilemap.get_all_tiles():
		var p: Vector4i = key
		var planes: Array = []
		for plane in tilemap.custom_geometry.get(p, []):
			var n: Vector4 = plane["normal"]
			planes.append([n.x,n.y,n.z,n.w,plane["distance"]])
		cells.append({"p": [p.x,p.y,p.z,p.w], "id":tilemap.get_tile(p), "planes":planes})
	var result := metadata(manager,objects,actors,spawn)
	result["cells"] = cells
	return result

func metadata(manager, objects: Array, actors: Array, spawn: Vector4) -> Dictionary:
	var props: Array = []
	for r in manager.records:
		var p: Vector4i = r["support"]
		var n: Vector3 = r["normal"]
		var v: Vector4 = r["position"]
		props.append({"support":[p.x,p.y,p.z,p.w],"normal":[n.x,n.y,n.z],"position":[v.x,v.y,v.z,v.w],"kind":r["kind"],"turns":r["turns"]})
	return {"format":"BABEL-Architect", "version":1,"props":props,"objects":objects.duplicate(true),"actors":actors.duplicate(true),"spawn":[spawn.x,spawn.y,spawn.z,spawn.w]}

func vi(a: Array) -> Vector4i:
	return Vector4i(int(a[0]),int(a[1]),int(a[2]),int(a[3]))

func vf(a: Array) -> Vector4:
	return Vector4(float(a[0]),float(a[1]),float(a[2]),float(a[3]))

func restore(data: Dictionary,tilemap,manager) -> void:
	tilemap.clear()
	for c in data["cells"]:
		var p := vi(c["p"])
		tilemap.set_tile(p,int(c["id"]))
		var planes: Array[Dictionary] = []
		for a in c["planes"]:
			planes.append({"normal":Vector4(a[0],a[1],a[2],a[3]),"distance":float(a[4])})
		if not planes.is_empty():
			tilemap.custom_geometry[p] = planes
	restore_props(data,manager)

func restore_props(data: Dictionary, manager) -> void:
	for r in manager.records:
		var node: Node3D = r["node"]
		manager.remove_child(node)
		node.queue_free()
	manager.records.clear()
	for r in data["props"]:
		var n: Array = r["normal"]
		var record := {"support":vi(r["support"]),"normal":Vector3(n[0],n[1],n[2]),"position":vf(r["position"]),"kind":int(r["kind"]),"turns":int(r["turns"])}
		var node: Node3D = manager.model(record,false)
		manager.add_child(node)
		record["node"] = node
		manager.records.append(record)

func valid(data: Variant) -> bool:
	if not data is Dictionary or data.get("format") != "BABEL-Architect" or data.get("version") != 1:
		return false
	for k in ["cells","props","objects","actors","spawn"]:
		if not data.get(k) is Array:
			return false
	if data["spawn"].size()!=4 or data["cells"].size()>1000000:
		return false
	for c in data["cells"]:
		if not c is Dictionary or not c.get("p") is Array or c["p"].size()!=4 or not c.has("id") or not c.get("planes") is Array:
			return false
		for p in c["planes"]:
			if not p is Array or p.size()!=5:
				return false
	for r in data["props"]:
		if not r is Dictionary:
			return false
		for k in ["support","position","normal"]:
			if not r.get(k) is Array or r[k].size() != (3 if k=="normal" else 4):
				return false
		if not r.has("kind") or not r.has("turns"):
			return false
	if data.has("groups"):
		if not data["groups"] is Array: return false
		var ids: Dictionary = {}
		for g in data["groups"]:
			if not g is Dictionary or not g.get("id") is String or ids.has(g["id"]) or not g.get("name") is String or not g.get("cells") is Array or not g.get("pivot") is Array or g["pivot"].size()!=4 or not g.get("hidden") is bool or not g.get("locked") is bool: return false
			ids[g["id"]] = true
			for a in g["cells"]:
				if not a is Array or a.size()!=4: return false
	return true
