
extends Node3D

const Geometry = preload(
    "res://core4d/tile_geometry4d.gd"
)

const Rotation = preload(
    "res://core4d/tile_rotation4d.gd"
)

const Section = preload(
    "res://core4d/section4d.gd"
)

const MeshBuilder = preload(
    "res://core4d/mesh_builder4d.gd"
)


# ==========================================
# PARAMETRES
# ==========================================

const ROTATION_DURATION: float = 0.65

const CAMERA_DISTANCE: float = 17.0
const CAMERA_SIZE: float = 14.0
const CAMERA_SENSITIVITY: float = 0.005

const TILE_SPACING: float = 2.3
const ROW_SPACING: float = 3.0

const TILE_COLOR := Color(
	0.65, 0.68, 0.72
)

const RAMP_W_COLOR := Color(
	0.72, 0.48, 0.25
)


# ==========================================
# VARIABLES
# ==========================================

var camera: Camera3D
var info_label: Label

var objects: Array[Dictionary] = []

var angle: float = 0.0
var start_angle: float = 0.0
var target_angle: float = 0.0

var rotation_elapsed: float = 0.0
var rotating: bool = false

var hidden_offset: float = 0.0

var camera_yaw: float = deg_to_rad(20.0)
var camera_pitch: float = deg_to_rad(35.0)
var camera_zoom: float = CAMERA_SIZE

var material: StandardMaterial3D
var special_material: StandardMaterial3D

var total_vertices: int = 0
var total_triangles: int = 0
var visible_objects: int = 0

var test_ball: RigidBody3D


# ==========================================
# INITIALISATION
# ==========================================

func _ready() -> void:

	create_environment()
	create_materials()
	create_camera()
	create_interface()

	create_demo_objects()

	refresh_geometry()
	run_tests()

	update_camera()
	update_interface()


# ==========================================
# ENVIRONNEMENT
# ==========================================

func create_environment() -> void:

	var world_environment := WorldEnvironment.new()

	var environment := Environment.new()

	environment.background_mode = \
		Environment.BG_COLOR

	environment.background_color = \
		Color(0.055, 0.055, 0.065)

	environment.ambient_light_source = \
		Environment.AMBIENT_SOURCE_COLOR

	environment.ambient_light_color = \
		Color(0.75, 0.8, 0.9)

	environment.ambient_light_energy = 0.5

	world_environment.environment = environment

	add_child(world_environment)

	var light := DirectionalLight3D.new()

	light.rotation_degrees = Vector3(
		-50.0, -35.0, 0.0
	)

	light.light_energy = 1.2
	light.shadow_enabled = true

	add_child(light)


# ==========================================
# MATERIAUX
# ==========================================

func create_materials() -> void:

	material = StandardMaterial3D.new()

	material.albedo_color = TILE_COLOR
	material.roughness = 0.85

	special_material = StandardMaterial3D.new()

	special_material.albedo_color = \
		RAMP_W_COLOR

	special_material.roughness = 0.85


# ==========================================
# CAMERA
# ==========================================

func create_camera() -> void:

	camera = Camera3D.new()

	camera.projection = \
		Camera3D.PROJECTION_ORTHOGONAL

	camera.size = CAMERA_SIZE
	camera.current = true

	add_child(camera)


func update_camera() -> void:

	var target := Vector3.ZERO

	var offset := Vector3(
		sin(camera_yaw) * cos(camera_pitch),
		sin(camera_pitch),
		cos(camera_yaw) * cos(camera_pitch)
	)

	camera.position = (
		target + offset * CAMERA_DISTANCE
	)

	camera.look_at(target, Vector3.UP)

	camera.size = camera_zoom


# ==========================================
# INTERFACE
# ==========================================

func create_interface() -> void:

	var canvas := CanvasLayer.new()

	add_child(canvas)

	info_label = Label.new()

	info_label.position = Vector2(20, 20)

	info_label.add_theme_font_size_override(
		"font_size",
		17
	)

	info_label.mouse_filter = \
		Control.MOUSE_FILTER_IGNORE

	canvas.add_child(info_label)


func update_interface() -> void:

	info_label.text = (
        "BABEL 0.06.4 - GEOMETRY LAB\n\n"
		+ "Angle XW : "
		+ str(roundi(rad_to_deg(angle)))
		+ " degres\n"
		+ "Axe masque : "
		+ str(snappedf(hidden_offset, 0.01))
		+ "\n"
		+ "Primitives visibles : "
		+ str(visible_objects)
		+ " / "
		+ str(objects.size())
		+ "\n"
		+ "Sommets geometriques : "
		+ str(total_vertices)
		+ "\n"
		+ "Triangles : "
		+ str(total_triangles)
		+ "\n"
		+ "FPS : "
		+ str(Engine.get_frames_per_second())
		+ "\n\n"
		+ "A / E : rotation 4D\n"
		+ "W / X : axe masque\n"
		+ "Clic droit + souris : camera\n"
		+ "Molette : zoom\n"
		+ "ESPACE : test collision\n"
		+ "R : reinitialiser"
	)


# ==========================================
# CREATION DES PRIMITIVES
# ==========================================

func create_demo_objects() -> void:

	var types: Array[int] = [

		Geometry.Type.CUBE,
		Geometry.Type.HALF_CUBE,
		Geometry.Type.QUARTER_CUBE,
		Geometry.Type.RAMP,
		Geometry.Type.RAMP_LOW,

		Geometry.Type.RAMP_HIGH,
		Geometry.Type.RAMP_INVERTED,
		Geometry.Type.RAMP_SUSPENDED,
		Geometry.Type.DOUBLE_SLOPE,
		Geometry.Type.RAMP
	]

	var names: Array[String] = [

		"01 - Cube",
		"02 - Demi-cube",
		"03 - Quart de cube",
		"04 - Rampe 45",
		"05 - Rampe basse",

		"06 - Rampe haute",
		"07 - Rampe inversee",
		"08 - Rampe suspendue",
		"09 - Double pente",
        "10 - Rampe W"
	]

	for i in range(types.size()):

		var planes: Array[Dictionary] = \
			Geometry.get_planes(types[i])

		if i == 9:

			planes = Rotation.rotate_planes(
				planes,
				Rotation.RotationPlane.XW,
				1
			)

		var column: int = i % 5
		var row_index: int = floori(i / 5.0)

		var position3d := Vector3(
			(float(column) - 2.0) * TILE_SPACING,
			0.0,
			(float(row_index) - 0.5) * ROW_SPACING
		)

		create_demo_object(
			planes,
			position3d,
			names[i],
			i == 9
		)


func create_demo_object(
	planes: Array[Dictionary],
	position3d: Vector3,
	object_name: String,
	special: bool
) -> void:

	var body := StaticBody3D.new()

	body.position = position3d

	add_child(body)

	var mesh_instance := MeshInstance3D.new()

	mesh_instance.material_override = \
		special_material if special else material

	body.add_child(mesh_instance)

	var collision := CollisionShape3D.new()

	body.add_child(collision)

	var label := Label3D.new()

	label.text = object_name
	label.position = Vector3(0, -0.8, 0)
	label.font_size = 40
	label.pixel_size = 0.005

	label.billboard = \
		BaseMaterial3D.BILLBOARD_ENABLED

	label.no_depth_test = true

	body.add_child(label)

	objects.append({
		"planes": planes,
		"body": body,
		"mesh_instance": mesh_instance,
		"collision": collision,
		"label": label
	})


# ==========================================
# ACTUALISATION DES GEOMETRIES
# ==========================================

func refresh_geometry() -> void:

	total_vertices = 0
	total_triangles = 0
	visible_objects = 0

	# L'axe masque tourne avec la coupe.

	var pivot := Vector4(
		-sin(angle) * hidden_offset,
		0.0,
		0.0,
		cos(angle) * hidden_offset
	)

	for object in objects:

		var planes: Array[Dictionary] = \
			object["planes"]

		var result: Dictionary = \
			Section.intersect(
				planes,
				Vector4i.ZERO,
				pivot,
				angle
			)

		var mesh_instance: MeshInstance3D = \
			object["mesh_instance"]

		var collision: CollisionShape3D = \
			object["collision"]

		if not result["valid"]:

			mesh_instance.visible = false
			mesh_instance.mesh = null
			collision.shape = null

			continue

		var generated: Dictionary = \
			MeshBuilder.build(result)

		if not generated["valid"]:

			mesh_instance.visible = false
			mesh_instance.mesh = null
			collision.shape = null

			continue

		var mesh: ArrayMesh = generated["mesh"]

		mesh_instance.mesh = mesh
		mesh_instance.visible = true

		collision.shape = generated["collision"]

		# Comme dans le moteur principal,
		# les collisions sont desactivees
		# pendant la rotation dimensionnelle.

		collision.disabled = rotating

		visible_objects += 1

		total_vertices += \
			result["vertices"].size()

		var arrays: Array = \
			mesh.surface_get_arrays(0)

		var vertices: PackedVector3Array = \
			arrays[Mesh.ARRAY_VERTEX]

		total_triangles += floori(
			vertices.size() / 3.0
		)


# ==========================================
# ROTATIONS 4D
# ==========================================

func start_rotation(direction: int) -> void:

	if rotating:
		return

	remove_test_ball()

	rotating = true

	start_angle = angle

	target_angle = (
		angle + direction * PI * 0.5
	)

	rotation_elapsed = 0.0

	for object in objects:

		var collision: CollisionShape3D = \
			object["collision"]

		collision.disabled = true


func update_rotation(delta: float) -> void:

	rotation_elapsed += delta

	var t: float = clampf(
		rotation_elapsed / ROTATION_DURATION,
		0.0,
		1.0
	)

	var eased: float = t * t * (3.0 - 2.0 * t)

	angle = lerpf(
		start_angle,
		target_angle,
		eased
	)

	if t >= 1.0:

		angle = fposmod(target_angle, TAU)
		rotating = false

	refresh_geometry()


# ==========================================
# TEST PHYSIQUE
# ==========================================

func remove_test_ball() -> void:

	if is_instance_valid(test_ball):

		test_ball.freeze = true
		test_ball.queue_free()

	test_ball = null


func create_test_ball() -> void:

	if rotating:
		return

	remove_test_ball()

	test_ball = RigidBody3D.new()

	test_ball.mass = 1.0

	# Position au-dessus de la rampe W.

	var target: StaticBody3D = \
		objects[9]["body"]

	test_ball.position = (
		target.position
		+ Vector3(0, 2.0, 0)
	)

	var sphere_mesh := SphereMesh.new()

	sphere_mesh.radius = 0.16
	sphere_mesh.height = 0.32

	var ball_material := StandardMaterial3D.new()

	ball_material.albedo_color = Color(
		0.8, 0.25, 0.15
	)

	var visual := MeshInstance3D.new()

	visual.mesh = sphere_mesh
	visual.material_override = ball_material

	test_ball.add_child(visual)

	var sphere_shape := SphereShape3D.new()

	sphere_shape.radius = 0.16

	var collision := CollisionShape3D.new()

	collision.shape = sphere_shape

	test_ball.add_child(collision)

	add_child(test_ball)


# ==========================================
# REINITIALISATION
# ==========================================

func reset_demo() -> void:

	remove_test_ball()

	rotating = false
	angle = 0.0
	hidden_offset = 0.0

	camera_yaw = deg_to_rad(20.0)
	camera_pitch = deg_to_rad(35.0)
	camera_zoom = CAMERA_SIZE

	refresh_geometry()
	update_camera()


# ==========================================
# BOUCLE PRINCIPALE
# ==========================================

func _process(delta: float) -> void:

	if rotating:
		update_rotation(delta)

	if is_instance_valid(test_ball):

		if test_ball.position.y < -10.0:
			remove_test_ball()

	update_camera()
	update_interface()


# ==========================================
# CLAVIER
# ==========================================

func _unhandled_key_input(
	event: InputEvent
) -> void:

	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	match event.keycode:

		KEY_A:
			start_rotation(-1)

		KEY_E:
			start_rotation(1)

		KEY_W:

			if not rotating:

				remove_test_ball()

				hidden_offset = clampf(
					hidden_offset + 0.1,
					-0.75,
					0.75
				)

				refresh_geometry()

		KEY_X:

			if not rotating:

				remove_test_ball()

				hidden_offset = clampf(
					hidden_offset - 0.1,
					-0.75,
					0.75
				)

				refresh_geometry()

		KEY_SPACE:
			create_test_ball()

		KEY_R:
			reset_demo()


# ==========================================
# SOURIS
# ==========================================

func _input(event: InputEvent) -> void:

	if event is InputEventMouseMotion:

		if Input.is_mouse_button_pressed(
			MOUSE_BUTTON_RIGHT
		):

			camera_yaw -= (
				event.relative.x
				* CAMERA_SENSITIVITY
			)

			camera_pitch += (
				event.relative.y
				* CAMERA_SENSITIVITY
			)

			camera_pitch = clampf(
				camera_pitch,
				deg_to_rad(-80.0),
				deg_to_rad(80.0)
			)

	if event is InputEventMouseButton:

		if not event.pressed:
			return

		if event.button_index == MOUSE_BUTTON_WHEEL_UP:

			camera_zoom = clampf(
				camera_zoom - 0.8,
				2.0,
				30.0
			)

		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:

			camera_zoom = clampf(
				camera_zoom + 0.8,
				2.0,
				30.0
			)


# ==========================================
# TESTS AUTOMATIQUES
# ==========================================

func run_tests() -> void:

	print("=== BABEL MESH TEST ===")

	var cube = Section.intersect(
		Geometry.get_planes(Geometry.Type.CUBE),
		Vector4i.ZERO,
		Vector4.ZERO,
		0.0
	)

	var cube_faces = MeshBuilder.build_faces(cube)

	test(
		"Cube : six faces",
		cube_faces.size() == 6
	)

	var cube_mesh = MeshBuilder.build_mesh(cube)

	test(
		"Cube : mesh valide",
		cube_mesh.get_surface_count() == 1
	)

	test(
		"Cube : douze triangles",
		count_triangles(cube_mesh) == 12
	)

	var cube_collision = \
		MeshBuilder.build_collision(cube)

	test(
		"Cube : huit points de collision",
		cube_collision != null
		and cube_collision.points.size() == 8
	)

	var ramp = Section.intersect(
		Geometry.get_planes(Geometry.Type.RAMP),
		Vector4i.ZERO,
		Vector4.ZERO,
		0.0
	)

	var ramp_faces = MeshBuilder.build_faces(ramp)

	test(
		"Rampe : cinq faces",
		ramp_faces.size() == 5
	)

	var ramp_mesh = MeshBuilder.build_mesh(ramp)

	test(
		"Rampe : huit triangles",
		count_triangles(ramp_mesh) == 8
	)

	var ramp_collision = \
		MeshBuilder.build_collision(ramp)

	test(
		"Rampe : six points de collision",
		ramp_collision != null
		and ramp_collision.points.size() == 6
	)

	var cube_45 = Section.intersect(
		Geometry.get_planes(Geometry.Type.CUBE),
		Vector4i.ZERO,
		Vector4.ZERO,
		deg_to_rad(45.0)
	)

	test(
		"Cube 45 : faces sans doublons",
		MeshBuilder.build_faces(cube_45).size() == 6
	)

	var empty = Section.empty_section()

	test(
		"Section vide : aucun mesh",
		MeshBuilder.build_mesh(
			empty
		).get_surface_count() == 0
	)

	test(
		"Section vide : aucune collision",
		MeshBuilder.build_collision(empty) == null
	)

	test(
		"Dix primitives visibles",
		visible_objects == 10
	)

	print("=== FIN DES TESTS ===")


func count_triangles(mesh: ArrayMesh) -> int:

	if mesh.get_surface_count() == 0:
		return 0

	var arrays: Array = mesh.surface_get_arrays(0)

	var vertices: PackedVector3Array = \
		arrays[Mesh.ARRAY_VERTEX]

	return floori(vertices.size() / 3.0)


func test(label: String, success: bool) -> void:

	if success:
		print("[OK] ", label)
	else:
		push_error("[ERREUR] " + label)
