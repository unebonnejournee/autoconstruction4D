extends RefCounted

const ROOT := "user://world_evolution"

static func key_for(data: Dictionary) -> String:
	return JSON.stringify(data,"",true,true).sha256_text()

static func read_state(key: String) -> Dictionary:
	if key.is_empty(): return {}
	for suffix in [".bin", ".bak"]:
		var f := FileAccess.open(ROOT.path_join(key+suffix),FileAccess.READ)
		if f == null: continue
		var data: Variant = f.get_var(false)
		if data is Dictionary and data.get("version") == 1 and data.get("key") == key and data.get("cells") is Dictionary and data.get("agents") is Dictionary:
			return data
	return {}

static func write_state(key: String, cells: Dictionary, agents: Dictionary) -> bool:
	if key.is_empty(): return false
	var directory_error := DirAccess.make_dir_recursive_absolute(ROOT)
	if directory_error != OK:
		push_warning("Evolution dossier : " + error_string(directory_error))
		return false
	var path := ROOT.path_join(key)
	var f := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if f == null:
		push_warning("Evolution ouverture : " + error_string(FileAccess.get_open_error()))
		return false
	f.store_var({"version":1,"key":key,"cells":cells,"agents":agents},false)
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK: return false
	if FileAccess.file_exists(path+".bin"):
		if FileAccess.file_exists(path+".bak"): DirAccess.remove_absolute(path+".bak")
		if DirAccess.rename_absolute(path+".bin",path+".bak") != OK: return false
	var rename_error := DirAccess.rename_absolute(path+".tmp",path+".bin")
	if rename_error != OK: push_warning("Evolution renommage : " + error_string(rename_error))
	if rename_error != OK: return false
	# Verify the actual primary file, not the fallback backup.
	var check := FileAccess.open(path+".bin", FileAccess.READ)
	if check == null: return false
	var decoded: Variant = check.get_var(false)
	check.close()
	return decoded is Dictionary and decoded.get("key") == key and decoded.get("cells") == cells and decoded.get("agents") == agents

static func apply_cells(map, cells: Dictionary) -> int:
	var count := 0
	for q in cells:
		if not q is Vector4i or map.has_tile(q): continue
		var v: Variant = cells[q]
		if not v is Array or v.size()!=2 or not v[0] is int or not v[1] is Array: continue
		if v[0] < 1 or (v[0]>9 and v[0]!=100): continue
		map.set_tile(q,v[0])
		if not v[1].is_empty():
			var planes: Array[Dictionary] = []
			planes.assign(v[1])
			map.custom_geometry[q]=planes
		count+=1
	return count

static func clear_state(key: String) -> void:
	if key.is_empty(): return
	for suffix in [".bin",".bak",".tmp"]:
		var path := ROOT.path_join(key+suffix)
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
