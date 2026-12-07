extends Node3D

# Temporary editor representation; no dependency on unverified game prop API.
var catalog = preload("res://ecosystem/catalog.gd").new()
var visibility = preload("res://ecosystem/visibility.gd").new()
var records: Array[Dictionary] = []
var kind: int = 0
var turns: int = 0
var active_w: int = 0
var ghost: Node3D
var ghost_key := ""
var imported_root: Node3D
var imported_key := ""

func rotate_prop() -> void:
	turns = posmod(turns + 1, 4)

func hide_ghost() -> void:
	if is_instance_valid(ghost):
		remove_child(ghost)
		ghost.queue_free()
		ghost = null
	ghost_key = ""

func candidate(hit: Dictionary, tilemap, w: int) -> Dictionary:
	if not hit.get("valid", false):
		return {}
	var support: Vector4i = hit["cell"]
	var adjacent: Vector4i = hit["adjacent"]
	var delta: Vector4i = adjacent - support
	var normal := Vector3(delta.x, delta.y, delta.z)
	if support.w != w or tilemap.has_tile(adjacent):
		return {}
	var mount: String = catalog.mount(kind)
	if mount=="floor" and normal!=Vector3.UP: return {}
	if mount=="ceiling" and normal!=Vector3.DOWN: return {}
	if mount=="wall" and absf(normal.y)>0.5: return {}
	for record in records:
		if record["support"] == support and record["normal"] == normal:
			return {}
	var center := Vector3(support.x, support.y, support.z) + normal * 0.5
	return {"kind":kind,"support":support,"normal":normal,"position":Vector4(center.x,center.y,center.z,w),"turns":turns}

func part(parent: Node3D, size: Vector3, offset: Vector3, color: Color, previewing: bool) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = offset
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if previewing:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		color = Color(0.25,0.65,1,0.45)
	material.albedo_color = color
	instance.material_override = material if previewing else visibility.material(color,true)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

func model(record: Dictionary, previewing: bool) -> Node3D:
	var root := Node3D.new()
	var p: Vector4 = record["position"]
	var normal: Vector3 = record["normal"]
	root.position = Vector3(p.x,p.y,p.z)
	# Local +Z points away from support. Local Y is vertical for wall props.
	var up := Vector3.UP if absf(normal.y) < 0.5 else Vector3.FORWARD
	var right := up.cross(normal).normalized()
	root.basis = Basis(right,normal.cross(right).normalized(),normal)
	root.rotate_object_local(Vector3.BACK,float(record["turns"])*PI/2.0)
	if int(record["kind"])>=catalog.FIRST:
		root.basis=catalog.orientation(normal,int(record["turns"]))
		var data: Dictionary=catalog.build(int(record["kind"]))
		for b in data.parts: part(root,b.size,b.offset,b.color,previewing)
		return root
	var dark := Color(0.23,0.26,0.29)
	match int(record["kind"]):
		0:
			part(root,Vector3(0.42,0.24,0.12),Vector3(0,0,0.06),dark,previewing)
			part(root,Vector3(0.34,0.14,0.08),Vector3(0,0,0.15),Color(1,0.82,0.48),previewing)
		1:
			part(root,Vector3(0.16,0.8,0.09),Vector3(0,0,0.045),dark,previewing)
			part(root,Vector3(0.09,0.68,0.08),Vector3(0,0,0.12),Color(0.65,0.9,1),previewing)
		2:
			part(root,Vector3(0.28,0.28,0.08),Vector3(0,0,0.04),dark,previewing)
			part(root,Vector3(0.08,0.08,0.45),Vector3(0,0,0.3),dark,previewing)
			part(root,Vector3(0.2,0.2,0.18),Vector3(0,0,0.59),Color(1,0.2,0.1),previewing)
	return root

func preview(hit: Dictionary, tilemap, w: int, removing: bool) -> void:
	if removing:
		hide_ghost()
		return
	var record := candidate(hit,tilemap,w)
	if record.is_empty():
		hide_ghost()
		return
	var key := str(record)
	if key == ghost_key and is_instance_valid(ghost):
		ghost.show()
		return
	hide_ghost()
	ghost_key = key
	ghost = model(record,true)
	add_child(ghost)

func place(hit: Dictionary, tilemap, w: int) -> bool:
	var record := candidate(hit,tilemap,w)
	if record.is_empty():
		return false
	var node := model(record,false)
	add_child(node)
	record["node"] = node
	records.append(record)
	return true

func set_slice(w: int) -> void:
	active_w = w
	hide_ghost()
	for record in records:
		var node: Node3D = record["node"]
		var support: Vector4i = record["support"]
		node.visible = support.w == w

func visible_count() -> int:
	var count := 0
	for record in records:
		var support: Vector4i = record["support"]
		if support.w == active_w:
			count += 1
	return count

func remove_at(origin: Vector3, direction: Vector3) -> bool:
	var best := INF
	var index := -1
	for i in range(records.size()):
		var record: Dictionary = records[i]
		var support: Vector4i = record["support"]
		if support.w != active_w:
			continue
		var node: Node3D = record["node"]
		if not node.visible: continue
		for child in node.get_children():
			var mesh_node := child as MeshInstance3D
			if mesh_node == null:
				continue
			var inverse := mesh_node.global_transform.affine_inverse()
			var local_origin := inverse * origin
			var local_direction := inverse.basis * direction
			var hit: Variant = mesh_node.get_aabb().intersects_ray(local_origin,local_direction)
			if hit == null:
				continue
			var point: Vector3 = mesh_node.global_transform * Vector3(hit)
			if visibility.region(point): continue
			var distance := (point-origin).dot(direction)
			if distance >= 0.0 and distance < best:
				best = distance
				index = i
	if index < 0:
		return false
	var node: Node3D = records[index]["node"]
	remove_child(node)
	node.queue_free()
	records.remove_at(index)
	return true

func show_imported(requests: Array, w: int) -> void:
	var key := str(requests)+str(w)
	if key == imported_key:
		return
	imported_key = key
	if is_instance_valid(imported_root):
		remove_child(imported_root)
		imported_root.queue_free()
	imported_root = Node3D.new()
	add_child(imported_root)
	for request in requests:
		var a: Array = request["position"]
		if roundi(a[3]) != w:
			continue
		var record := {"position":Vector4(a[0],a[1],a[2],a[3]),"normal":Vector3(request["normal"][0],request["normal"][1],request["normal"][2]) if request.has("normal") else (Vector3.UP if catalog.mount(int(request["type"]))=="floor" else Vector3.BACK),"kind":int(request["type"]),"turns":int(request.get("orientation",0))}
		imported_root.add_child(model(record,false))
