extends Node3D
var work_material := ShaderMaterial.new()
func _ready() -> void:
	work_material.shader = preload("res://architect/work_light.gdshader")
const Player = preload("res://player/player4d.gd")
const Builder = preload("res://core4d/mesh_builder4d.gd")
const WindowScript = preload("res://core4d/render_window.gd")
var player: Player
var renderer: Node3D
var camera: Camera3D
var world
var render_window = WindowScript.new()
var origin := Vector4.ZERO
var anchor := Vector3.ZERO
var angle := 0.0
var turning := false
var elapsed := 0.0
var initial_angle := 0.0
var target_angle := 0.0
var last_cell := Vector3i(999999,999999,999999)
var actors: Array = []
var actor_nodes: Array[MeshInstance3D] = []
var cube_mesh := BoxMesh.new()
var cube_shape := BoxShape3D.new()
var refresh_clock := 0.0
func begin(tilemap, spawn: Vector4, npcs: Array) -> void:
	cube_mesh.size = Vector3.ONE
	cube_shape.size = Vector3.ONE
	world = tilemap
	origin = spawn
	actors = npcs
	renderer = Node3D.new()
	add_child(renderer)
	player = Player.new()
	add_child(player)
	anchor = Vector3(origin.x,origin.y,origin.z)
	player.position = anchor
	player.world_position4d = origin
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 17
	add_child(camera)
	camera.current = true
	for actor in actors:
		var node := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.6,1.6,0.6)
		node.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.4,0.7,0.6)
		node.material_override = mat
		add_child(node)
		actor_nodes.append(node)
	refresh(true)

func world_point() -> Vector4:
	var d := player.position-anchor
	return origin + Vector4(d.x*cos(angle),d.y,d.z,d.x*sin(angle))

func refresh(stable: bool) -> void:
	var p := world_point()
	player.world_position4d = p
	for node in renderer.get_children():
		renderer.remove_child(node)
		node.queue_free()
	var sections: Dictionary = render_window.get_sections(world,p,angle,player.position)
	for key in sections:
		var data: Dictionary = sections[key]
		var body := StaticBody3D.new()
		body.position = data["position"]
		var mesh := MeshInstance3D.new()
		var collision := CollisionShape3D.new()
		if data["kind"] == 0:
			mesh.mesh = cube_mesh
			mesh.scale = data["size"]
			if data["size"] == Vector3.ONE:
				collision.shape = cube_shape
			else:
				var shape := BoxShape3D.new()
				shape.size = data["size"]
				collision.shape = shape
		else:
			mesh.mesh = Builder.build_mesh(data["section"])
			collision.shape = Builder.build_collision(data["section"])
		var mat := work_material
		mesh.material_override = mat
		body.add_child(mesh)
		if stable and collision.shape != null:
			body.add_child(collision)
		else:
			collision.free()
		renderer.add_child(body)

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	if turning:
		elapsed += delta
		var t := clampf(elapsed/0.65,0,1)
		angle = lerpf(initial_angle,target_angle,smoothstep(0,1,t))
		if t>=1:
			turning = false
			angle = fposmod(target_angle,TAU)
			player.movement_locked = false
		refresh_clock += delta
		if not turning or refresh_clock >= 1.0/30.0:
			refresh_clock = 0.0
			refresh(not turning)
	else:
		var cell := Vector3i(player.position.round())
		if cell != last_cell:
			last_cell = cell
			refresh(true)
	camera.position = player.position + Vector3(12,11,16)
	camera.look_at(player.position,Vector3.UP)
	for i in range(actors.size()):
		var a: Array = actors[i]["p"]
		var offset := Vector4(a[0],a[1],a[2],a[3])-origin
		actor_nodes[i].visible = absf(-offset.x*sin(angle)+offset.w*cos(angle))<0.5
		actor_nodes[i].position = anchor+Vector3(offset.x*cos(angle)+offset.w*sin(angle),offset.y,offset.z)

func rotate_step(direction: int) -> void:
	if turning:
		return
	origin = world_point()
	anchor = player.position
	player.velocity = Vector3.ZERO
	initial_angle = angle
	target_angle = angle+direction*PI/2
	elapsed = 0
	turning = true
	player.movement_locked = true
	refresh(false)
