extends Node
const Bridge = preload("res://architect/world_bridge.gd")
const Compiler = preload("res://world/world_compiler.gd")
const MapScript = preload("res://core4d/tilemap4d.gd")
const Document = preload("res://architect/world_document.gd")
const EditorProps = preload("res://architect/editor_props.gd")
const GameProps = preload("res://props/prop_manager.gd")
const GameNPC = preload("res://npc/npc_manager.gd")

const TOLERANCE := 0.00001

func check_field(label: String, expected: Variant, actual: Variant, equal: bool) -> bool:
	if not equal:
		print("[DETAIL] %s : attendu=%s ; obtenu=%s" % [label, str(expected), str(actual)])
	return equal

func check_restored(editor, expected: Array, transforms: Array[Transform3D], doc) -> bool:
	if editor.records.size() != expected.size():
		return check_field("Nombre de props", expected.size(), editor.records.size(), false)
	var ok := true
	for i in range(expected.size()):
		var e: Dictionary = expected[i]
		var r: Dictionary = editor.records[i]
		var prefix := "Prop %d / " % i
		var support: Vector4i = doc.vi(e["support"])
		var position: Vector4 = doc.vf(e["position"])
		var n: Array = e["normal"]
		var normal := Vector3(float(n[0]), float(n[1]), float(n[2]))
		var actual_position: Vector4 = r["position"]
		var actual_normal: Vector3 = r["normal"]
		ok = check_field(prefix+"support", support, r["support"], support == r["support"]) and ok
		ok = check_field(prefix+"position", position, actual_position, position.distance_to(actual_position) <= TOLERANCE) and ok
		ok = check_field(prefix+"normale", normal, actual_normal, normal.distance_to(actual_normal) <= TOLERANCE) and ok
		for field in ["kind", "turns"]:
			ok = check_field(prefix+field, int(e[field]), r[field], int(e[field]) == int(r[field])) and ok
		var node: Node3D = r.get("node")
		if not is_instance_valid(node) or node.get_parent() != editor:
			print("[DETAIL] %s modele absent ou mal rattache" % prefix)
			ok = false
			continue
		var target: Transform3D = transforms[i]
		var actual: Transform3D = node.transform
		ok = check_field(prefix+"origine 3D", target.origin, actual.origin, target.origin.distance_to(actual.origin) <= TOLERANCE) and ok
		for axis in range(3):
			var a: Vector3 = target.basis[axis]
			var b: Vector3 = actual.basis[axis]
			ok = check_field(prefix+"base "+str(axis), a, b, a.distance_to(b) <= TOLERANCE) and ok
	return ok

func _ready() -> void:
	var map = MapScript.new()
	var bridge = Bridge.new()
	var doc = Document.new()
	var editor = EditorProps.new()
	add_child(editor)
	var checks: Dictionary = {}
	var actors: Array = [{"p":[0,1.35,0,0]},{"p":[3,1.35,0,2]}]
	var spawn := Vector4(0,1.35,0,0)
	for i in range(3):
		var support := Vector4i(i*3,0,0,i)
		map.set_tile(support,1)
		var n := Vector3.UP if i == 2 else Vector3.BACK
		var anchor := Vector4(support)+Vector4(n.x,n.y,n.z,0)*0.5
		var record := {"support":support,"normal":n,"position":anchor,"kind":i,"turns":i}
		var node: Node3D = editor.model(record,false)
		editor.add_child(node)
		record["node"] = node
		editor.records.append(record)
	var transforms: Array[Transform3D] = []
	for record in editor.records:
		var node: Node3D = record["node"]
		transforms.append(node.transform)
	var snapshot: Dictionary = doc.snapshot(map,editor,[],actors,spawn)
	var decoded: Variant = JSON.parse_string(JSON.stringify(snapshot,"",true,true))
	checks["Document valide"] = doc.valid(decoded)
	if not checks["Document valide"]:
		push_error("Document JSON invalide : test interrompu")
		return
	doc.restore(decoded,map,editor)
	checks["Trois props restaures"] = editor.records.size() == 3
	checks["Positions et orientations restaurees"] = check_restored(editor,snapshot["props"],transforms,doc)
	var slices_ok := true
	for w in range(3):
		editor.set_slice(w)
		slices_ok = slices_ok and editor.visible_count() == 1 and w < editor.records.size() and editor.records[w]["node"].visible
	checks["Visibilite W"] = slices_ok
	var path := "user://entity_persistence_test.json"
	checks["Export World"] = bridge.save_world(path,map,editor.records,actors,spawn)
	var compiler = Compiler.new()
	var loaded = MapScript.new()
	checks["Relecture World"] = compiler.load_world(path,loaded)
	checks["Modes manuels conserves"] = compiler.placements.size() == 3 and compiler.zones.size() == 2
	var props = GameProps.new()
	add_child(props)
	props.initialize(loaded,compiler.placements)
	checks["Trois props instancies"] = props.get_total_count() == 3
	var anchors_ok: bool = props.get_total_count() == 3
	for i in range(mini(props.props.size(),editor.records.size())):
		anchors_ok = anchors_ok and props.props[i].get("anchor4d") == editor.records[i]["position"] and props.props[i]["orientation"] == i
	checks["Ancrages et rotations exacts"] = anchors_ok
	var npcs = GameNPC.new()
	add_child(npcs)
	npcs.initialize(loaded,spawn,compiler.zones)
	checks["Deux PNJ instancies"] = npcs.get_total_count() == 2
	var positions_ok: bool = npcs.get_total_count() == 2
	for i in range(mini(npcs.npcs.size(),actors.size())):
		positions_ok = positions_ok and npcs.npcs[i].world_position4d == doc.vf(actors[i]["p"])
	checks["Positions PNJ exactes"] = positions_ok
	var passed := 0
	for key in checks:
		print("[OK] " if checks[key] else "[ECHEC] ",key)
		if checks[key]: passed += 1
	print("BABEL Entity Persistence : %d / %d" % [passed,checks.size()])
	if passed != checks.size(): push_error("Echec du test Entity Persistence")
