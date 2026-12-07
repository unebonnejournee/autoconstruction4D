extends Node
const Groups = preload("res://architect/group_manager.gd")
const Map = preload("res://core4d/tilemap4d.gd")
var passed := 0
func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	print("OK " if ok else "FAIL ",label)
func _ready() -> void:
	var m = Map.new()
	var g = Groups.new()
	var a := Vector4i.ZERO
	var b := Vector4i(0,0,0,1)
	m.set_tile(a,1)
	m.set_tile(b,4)
	var id: String = g.create([a,b],"Tour",m)
	check(id.length()==36 and g.owners.size()==2,"UUID / 4D")
	check(g.create([a],"Overlap",m)=="","Exclusivite")
	var saved: Array = g.snapshot()
	g.restore(JSON.parse_string(JSON.stringify(saved)),m)
	check(g.groups.has(id) and g.snapshot()==saved,"Persistance")
	g.groups[id]["locked"] = true
	g.reindex()
	m.edit_locks = g.locked
	m.remove_tile(a)
	check(m.has_tile(a),"Verrouillage")
	g.groups[id]["locked"] = false
	g.reindex()
	var d := Vector4i(3,2,-1,4)
	m.begin_journal()
	check(g.translate(id,d,false,m)==id and m.has_tile(a+d) and not m.has_tile(a),"Translation")
	var changes: Dictionary = m.end_journal()
	var after: Array = g.snapshot()
	m.apply_journal(changes,false)
	g.restore(saved,m)
	check(m.has_tile(a) and g.owners.has(a),"Undo")
	m.apply_journal(changes,true)
	g.restore(after,m)
	check(m.has_tile(a+d) and g.owners.has(a+d),"Redo")
	var copy: String = g.translate(id,d,true,m)
	check(not copy.is_empty() and copy!=id and m.has_tile(a+d+d),"Duplication")
	check(g.translate(id,d,false,m)=="","Collision")
	print("GROUP TEST: %d/9" % passed)
