extends Window

signal accepted(planes: Array[Dictionary], points: Array[Vector3])
const Section = preload("res://core4d/section4d.gd")
const Builder = preload("res://core4d/mesh_builder4d.gd")
const Geometry = preload("res://core4d/tile_geometry4d.gd")
var points: Array[Vector3] = []
var view: SubViewport
var camera: Camera3D
var surface: MeshInstance3D
var handles: Array[MeshInstance3D] = []
var selected := -1
var axis := 1
var dragging := false
var start_mouse := Vector2.ZERO
var start_point := Vector3.ZERO
var yaw := 0.65
var pitch := 0.45
var info: Label
var save_button: Button
var planes: Array[Dictionary] = []

static func hull(vertices: Array[Vector3]) -> Array[Dictionary]:
	var result: Array[Dictionary] = Geometry.cell_bounds()
	for i in range(vertices.size()):
		for j in range(i+1,vertices.size()):
			for k in range(j+1,vertices.size()):
				var n := (vertices[j]-vertices[i]).cross(vertices[k]-vertices[i])
				if n.length() < 0.00001:
					continue
				n = n.normalized()
				var d := n.dot(vertices[i])
				var positive := false
				var negative := false
				for p in vertices:
					positive = positive or n.dot(p)-d > 0.00001
					negative = negative or n.dot(p)-d < -0.00001
				if positive and negative:
					continue
				if positive:
					n = -n
					d = -d
				var normal := Vector4(n.x,n.y,n.z,0)
				var duplicate := false
				for plane in result:
					if (normal-plane["normal"]).length() < 0.00001 and absf(d-float(plane.distance)) < 0.00001:
						duplicate = true
				if not duplicate:
					result.append(Geometry.plane(normal,d))
	return result

func reset_points() -> void:
	points.clear()
	for x in [-0.5,0.5]:
		for y in [-0.5,0.5]:
			for z in [-0.5,0.5]:
				points.append(Vector3(x,y,z))

func _ready() -> void:
	title = "BABEL · Editeur de primitive"
	size = Vector2i(760,620)
	min_size = Vector2i(480,400)
	transient = true
	exclusive = true
	close_requested.connect(queue_free)
	if points.size() != 8:
		reset_points()
	var layout := VBoxContainer.new()
	add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var toolbar := HBoxContainer.new()
	layout.add_child(toolbar)
	for i in range(3):
		var button := Button.new()
		button.text = ["X","Y","Z"][i]
		button.toggle_mode = true
		button.button_pressed = i == axis
		toolbar.add_child(button)
		button.pressed.connect(func():
			axis = i
			for j in range(3):
				toolbar.get_child(j).set_pressed_no_signal(j == axis)
		)
	var reset := Button.new()
	reset.text = "Cube initial"
	toolbar.add_child(reset)
	reset.pressed.connect(func(): reset_points(); refresh())
	var container := SubViewportContainer.new()
	container.stretch = true
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(container)
	view = SubViewport.new()
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(view)
	container.gui_input.connect(pointer)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.2
	view.add_child(camera)
	camera.current = true
	var light := DirectionalLight3D.new()
	view.add_child(light)
	light.rotation_degrees = Vector3(-45,-35,0)
	surface = MeshInstance3D.new()
	view.add_child(surface)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.35,0.58,0.85)
	surface.material_override = material
	for i in range(8):
		var node := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.035
		ball.height = 0.07
		node.mesh = ball
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = true
		node.material_override = mat
		view.add_child(node)
		handles.append(node)
	info = Label.new()
	layout.add_child(info)
	save_button = Button.new()
	save_button.text = "Utiliser la primitive"
	layout.add_child(save_button)
	save_button.pressed.connect(func(): accepted.emit(planes.duplicate(true),points.duplicate()); queue_free())
	update_camera()
	refresh()

func update_camera() -> void:
	camera.position = Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*3.0
	camera.look_at(Vector3.ZERO)

func refresh() -> void:
	planes = hull(points)
	var section: Dictionary = Section.intersect(planes,Vector4i.ZERO,Vector4.ZERO,0.0)
	var valid: bool = section.get("valid",false) and planes.size() <= 32
	var full_dimension := false
	for i in range(1,points.size()):
		for j in range(i+1,points.size()):
			for k in range(j+1,points.size()):
				if absf((points[i]-points[0]).cross(points[j]-points[0]).dot(points[k]-points[0])) > 0.00001:
					full_dimension = true
	valid = valid and full_dimension
	surface.mesh = Builder.build_mesh(section) if valid else null
	for i in range(8):
		handles[i].position = points[i]
		var mat: StandardMaterial3D = handles[i].material_override
		mat.albedo_color = Color.ORANGE if i == selected else Color.WHITE
	save_button.disabled = not valid
	info.text = "Glisser un sommet sur %s · clic droit : orbite · pas 0,25%s" % [["X","Y","Z"][axis],"" if valid else " · volume invalide"]

func pointer(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			selected = -1
			var best := 20.0
			for i in range(8):
				var distance := camera.unproject_position(points[i]).distance_to(event.position)
				if distance < best:
					best = distance
					selected = i
			dragging = selected >= 0
			if dragging:
				start_mouse = event.position
				start_point = points[selected]
			refresh()
		else:
			dragging = false
	elif event is InputEventMouseMotion:
		if dragging and selected >= 0:
			var direction := Vector3.ZERO
			direction[axis] = 1.0
			var projected := camera.unproject_position(start_point+direction)-camera.unproject_position(start_point)
			if projected.length_squared() > 1.0:
				var delta: float = (event.position-start_mouse).dot(projected)/projected.length_squared()
				var p := start_point
				p[axis] = clampf(snappedf(start_point[axis]+delta,0.25),-0.5,0.5)
				points[selected] = p
				refresh()
		elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			yaw -= event.relative.x*0.01
			pitch = clampf(pitch+event.relative.y*0.01,-1.4,1.4)
			update_camera()
