extends Node3D
const MapScript = preload("res://core4d/tilemap4d.gd")
const Renderer = preload("res://architect/editor_renderer.gd")
const Tools = preload("res://architect/construction_tools.gd")
var passed := 0
var total := 0
func check(ok: bool, label: String) -> void:
	total += 1
	if ok:
		passed += 1
	print("[OK] " if ok else "[FAIL] ",label)
func _ready() -> void:
	var map = MapScript.new()
	var renderer = Renderer.new()
	add_child(renderer)
	var tools = Tools.new()
	for p in [Vector4i(-17,0,0,0),Vector4i(9,0,0,0),Vector4i(0,0,4,0),Vector4i(0,0,0,1)]:
		map.set_tile(p,1)
	renderer.rebuild_slice(map,0)
	for ray in [[Vector3(-40,0,0),Vector3.RIGHT],[Vector3(40,0,0),Vector3.LEFT],[Vector3(0,0,20),Vector3.FORWARD],[Vector3(0,20,4),Vector3.DOWN],[Vector3(0,20,0),Vector3.RIGHT]]:
		var old: Dictionary = tools.intersect_tiles(ray[0],ray[1],renderer.get_visible_cells())
		var hit: Dictionary = tools.intersect_spatial(ray[0],ray[1],renderer,map)
		check(old.get("valid",false)==hit.get("valid",false) and (not old.get("valid",false) or (old["cell"]==hit.get("cell") and absf(old["distance"]-hit.get("distance",INF))<0.001)),"Cube / ancien raycast "+str(ray))
	map.begin_journal()
	map.set_tile(Vector4i(0,0,0,0),2)
	var changes: Dictionary = map.end_journal()
	renderer.rebuild_slice(map,0,changes)
	var hit: Dictionary = tools.intersect_spatial(Vector3(0,3,0),Vector3.DOWN,renderer,map)
	check(hit.get("valid",false) and absf(hit.get("position",Vector3.INF).y)<0.001,"Demi-cube : hauteur exacte")
	check(tools.intersect_spatial(Vector3(-2,0.3,0),Vector3.RIGHT,renderer,map).get("cell",Vector4i(999,999,999,999)) != Vector4i.ZERO,"Demi-cube : rayon au-dessus")
	map.apply_journal(changes,false)
	renderer.rebuild_slice(map,0,changes)
	check(not tools.intersect_spatial(Vector3(0,3,0),Vector3.DOWN,renderer,map).get("valid",false),"Undo invalide le cache")
	renderer.rebuild_slice(map,1)
	check(tools.intersect_spatial(Vector3(0,3,0),Vector3.DOWN,renderer,map).get("cell",Vector4i.ZERO)==Vector4i(0,0,0,1),"Changement W")
	print("SPATIAL SELECTION TEST: ",passed,"/",total)
