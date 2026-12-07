extends Node
const Bridge = preload("res://architect/world_bridge.gd")
const Compiler = preload("res://world/world_compiler.gd")
const MapScript = preload("res://core4d/tilemap4d.gd")

func _ready() -> void:
	var bridge = Bridge.new()
	var original = MapScript.new()
	if not bridge.import_world(Compiler.WORLD_PATH, original):
		push_error(bridge.error_message)
		return
	var compiler = Compiler.new()
	var copy = MapScript.new()
	var unchanged: Dictionary = bridge.export_document(original, [], [], compiler.vector4(bridge.source["spawn"]))
	var checks: Dictionary = {}
	checks["Instructions historiques"] = unchanged == bridge.source
	checks["Compilation sans modification"] = compiler.compile_document(unchanged,copy)
	checks["Geometrie historique"] = original.tiles == copy.tiles and original.custom_geometry == copy.custom_geometry
	var removed: Vector4i = original.tiles.keys()[0]
	original.remove_tile(removed)
	var p := Vector4i(500,500,500,3)
	original.set_parametric_tile(p,Vector4i(-2,0,0,0),Vector4i(0,1,0,0))
	original.rotate_tile(p,3,1)
	original.fill_box(p+Vector4i(1,0,0,0),p+Vector4i(5,0,0,0),1)
	var path := "user://architect_bridge_test.json"
	checks["Export modifie"] = bridge.save_world(path,original,[],[],Vector4(500,502,500,3))
	checks["Relecture JSON"] = compiler.load_world(path,copy)
	checks["Geometrie modifiee"] = original.tiles == copy.tiles and original.custom_geometry == copy.custom_geometry
	checks["Props et zones historiques"] = compiler.document.get("props") == bridge.source["props"] and compiler.document.get("npc_zones") == bridge.source["npc_zones"]
	var passed := 0
	for key in checks:
		print("[OK] " if checks[key] else "[ECHEC] ",key)
		if checks[key]: passed += 1
	print("BABEL Architect Bridge : %d / %d" % [passed,checks.size()])
	if passed != checks.size(): push_error("Echec du test Architect Bridge")
