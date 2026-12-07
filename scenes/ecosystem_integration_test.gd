extends Node

func _ready() -> void:
	var passed := 0
	var catalog = preload("res://ecosystem/catalog.gd").new()
	var valid := true
	for kind in range(catalog.FIRST,catalog.LAST+1):
		var d: Dictionary=catalog.build(kind)
		if d.parts.is_empty(): valid=false
		for part in d.parts:
			var size: Vector3=part.size
			if size.x<=0 or size.y<=0 or size.z<=0: valid=false
	passed+=int(check(valid,"Catalogue 48 types"))
	var compiler = preload("res://world/world_compiler.gd").new()
	var map = preload("res://core4d/tilemap4d.gd").new()
	var loaded: bool=compiler.load_world("res://world/ecosystem_megastructure.json",map)
	passed+=int(check(loaded,"Compilation monde : "+compiler.error_message))
	if loaded:
		passed+=int(check(compiler.ecosystem_props.size()==87 and compiler.ecosystem_zones.size()==7,"87 props et 7 PNJ"))
		var supports := true
		for r in compiler.ecosystem_props:
			if not map.has_tile(r.support): supports=false
		passed+=int(check(supports,"Supports presents"))
		var editor = preload("res://architect/editor_props.gd").new()
		add_child(editor)
		var r: Dictionary=compiler.ecosystem_props[0]
		var n: Vector4=r.normal
		var model: Node3D=editor.model({"kind":r.type,"position":r.position,"normal":Vector3(n.x,n.y,n.z),"turns":r.orientation},false)
		editor.add_child(model)
		passed+=int(check(model.get_child_count()>0,"Modele editeur"))
	var cut = preload("res://ecosystem/visibility.gd").new()
	cut.update(1,Vector3(0,0,10),Vector3.ZERO,3.0)
	passed+=int(check(cut.region(Vector3(0,0,3)) and not cut.region(Vector3(4,0,3)) and not cut.region(Vector3(0,-2,3)),"Selection traversante"))
	cut.update(0,Vector3(0,0,10),Vector3.ZERO,3.0)
	passed+=int(check(not cut.region(Vector3(0,0,3)),"Mode opaque"))
	print("ECOSYSTEM INTEGRATION TEST : %d/7" % passed)

func check(ok: bool, label_text: String) -> bool:
	print(("OK " if ok else "KO ")+label_text)
	return ok
