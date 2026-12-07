extends Node3D

const SectionScript = preload("res://core4d/section4d.gd")
const Builder = preload("res://core4d/mesh_builder4d.gd")
const GeometryScript = preload("res://core4d/tile_geometry4d.gd")
var cache_key := ""
var material := StandardMaterial3D.new()

func _ready() -> void:
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.25,0.65,1,0.45)
	hide()

func reset_geometry(key: String) -> bool:
	if key == cache_key:
		return false
	cache_key = key
	for child in get_children():
		remove_child(child)
		child.queue_free()
	return true

func add_mesh(mesh: Mesh, offset: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.position = offset

func mesh_for(planes: Array[Dictionary]) -> ArrayMesh:
	return Builder.build_mesh(SectionScript.intersect(planes,Vector4i.ZERO,Vector4.ZERO,0.0))

func show_brush(volume: Dictionary, w: int, planes: Array[Dictionary], removing: bool) -> void:
	var lo: Vector4i = volume["lo"]
	var size4: Vector4i = volume["size"]
	if w < lo.w or w >= lo.w+size4.w:
		return
	if reset_geometry(str([size4,planes])):
		var mesh := mesh_for(planes)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = size4.x*size4.y*size4.z
		var i := 0
		for x in range(size4.x):
			for y in range(size4.y):
				for z in range(size4.z):
					multi.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,y,z)))
					i += 1
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.material_override = material
		add_child(node)
	position = Vector3(lo.x,lo.y,lo.z)
	material.albedo_color = Color(1,0.25,0.15,0.45) if removing else Color(0.25,0.65,1,0.45)
	show()

func show_clipboard(clipboard, target: Vector4i, removing: bool, prop_manager = null) -> void:
	var origin: Vector4i = clipboard.origin()
	# Clipboard revision is updated on each capture; cursor translation is cheap.
	if reset_geometry("clipboard:"+str(clipboard.revision)+":"+str(removing)+":"+str(prop_manager != null)):
		var groups: Dictionary = {}
		for p in clipboard.cells:
			if p.w != origin.w:
				continue
			var data: Dictionary = clipboard.cells[p]
			var planes: Array[Dictionary] = []
			planes.assign(data.get("geometry",GeometryScript.get_planes(data["id"])))
			var key := str(planes)
			if not groups.has(key):
				groups[key] = {"mesh":mesh_for(planes),"offsets":[]}
			groups[key]["offsets"].append(Vector3(p.x-origin.x,p.y-origin.y,p.z-origin.z))
		for group in groups.values():
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = group["mesh"]
			multi.instance_count = group["offsets"].size()
			for i in range(multi.instance_count):
				multi.set_instance_transform(i,Transform3D(Basis.IDENTITY,group["offsets"][i]))
			var node := MultiMeshInstance3D.new()
			node.multimesh = multi
			node.material_override = material
			add_child(node)
		if prop_manager != null and not removing:
			for record in clipboard.props:
				var support: Vector4i = record["support"]
				if support.w != origin.w:
					continue
				var prop: Node3D = prop_manager.model(record,true)
				add_child(prop)
				prop.position -= Vector3(origin.x,origin.y,origin.z)
	position = Vector3(target.x,target.y,target.z)
	material.albedo_color = Color(1,0.25,0.15,0.45) if removing else Color(0.25,0.65,1,0.45)
	show()

func show_actor(target: Vector4i, kind: int = 0) -> void:
	if reset_geometry("actor"+str(kind)):
		var mesh := CapsuleMesh.new()
		mesh.radius = [0.3,0.38,0.45][kind]
		mesh.height = [1.6,1.8,1.1][kind]
		add_mesh(mesh,Vector3.ZERO)
	position = Vector3(target.x,target.y+0.85,target.z)
	material.albedo_color = Color(0.25,0.65,1,0.45)
	show()


func show_ecosystem_actor(target: Vector4i, kind: int, h: float, catalog) -> void:
	if reset_geometry("ecosystem_actor:"+str([kind,h])):
		var a: Dictionary=catalog.add_agent("PNJ",kind,Vector4.ZERO,h,h*(0.15 if kind==2 else 0.18),0.48,false)
		for b in a.parts:
			var mesh := BoxMesh.new()
			mesh.size=b.size
			add_mesh(mesh,b.offset)
			get_child(get_child_count()-1).basis=b.get("basis",Basis.IDENTITY)
	position=Vector3(target.x,target.y-0.5,target.z)
	material.albedo_color=Color(0.25,0.65,1,0.45)
	show()
