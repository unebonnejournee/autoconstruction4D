extends Node
const Math = preload("res://architect/drag_plane.gd")
var passed := 0
var total := 0
func check(ok: bool, label: String) -> void:
	total += 1
	if ok:
		passed += 1
	print("[OK] " if ok else "[FAIL] ",label)
func _ready() -> void:
	check(Math.choose_axis(0,Vector3i.UP)==1,"Auto XZ")
	check(Math.choose_axis(0,Vector3i.LEFT)==0,"Auto YZ")
	check(Math.choose_axis(0,Vector3i.FORWARD)==2,"Auto XY")
	check(Math.choose_axis(1,Vector3i.LEFT)==1 and Math.choose_axis(2,Vector3i.UP)==2 and Math.choose_axis(3,Vector3i.UP)==0,"Manual overrides")
	var a := Vector4i(-2,3,-4,7)
	check(Math.project(Vector3(2,10,-6),Vector3.DOWN,a,1).get("cell")==Vector4i(2,3,-6,7),"XZ projection")
	check(Math.project(Vector3(-5,8,10),Vector3.FORWARD,a,2).get("cell")==Vector4i(-5,8,-4,7),"XY projection")
	check(Math.project(Vector3(10,-5,6),Vector3.LEFT,a,0).get("cell")==Vector4i(-2,-5,6,7),"YZ projection")
	check(not Math.project(Vector3.ZERO,Vector3.RIGHT,a,1).get("valid"),"Parallel ray")
	check(not Math.project(Vector3(0,10,0),Vector3.UP,a,1).get("valid"),"Behind ray")
	print("DRAG PLANE TEST: ",passed,"/",total)
