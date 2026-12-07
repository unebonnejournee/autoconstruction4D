
class_name Player4D
extends CharacterBody3D


# ==========================================
# PARAMETRES DE DEPLACEMENT
# ==========================================

const SPEED: float = 4.0
const SPRINT_MULTIPLIER: float = 2.0
const JUMP_FORCE: float = 7.5
const GRAVITY: float = 18.0

const TURN_SPEED: float = 15.0


# ==========================================
# PARAMETRES DES PENTES
# ==========================================

const MAX_FLOOR_ANGLE: float = 55.0
const FLOOR_SNAP: float = 0.40
const FLOOR_CONSTANT_SPEED: bool = true
const FLOOR_STOP_ON_SLOPE: bool = true
const MAX_SLIDES: int = 12
const COLLISION_MARGIN: float = 0.001


# ==========================================
# APPARENCE
# ==========================================

const BODY_SIZE := Vector3(
	0.6, 1.6, 0.6
)

const PLAYER_COLOR := Color(
	0.10, 0.85, 0.75
)


# ==========================================
# ETAT DU JOUEUR
# ==========================================

var world_position4d := Vector4.ZERO

var movement_locked: bool = false

var visual_root: Node3D

var jump_was_pressed: bool = false


# ==========================================
# INITIALISATION
# ==========================================

func _ready() -> void:

	configure_physics()

	create_collision()

	create_visual()


# ==========================================
# CONFIGURATION PHYSIQUE
# ==========================================

func configure_physics() -> void:

	motion_mode = MOTION_MODE_GROUNDED

	up_direction = Vector3.UP

	floor_max_angle = deg_to_rad(
		MAX_FLOOR_ANGLE
	)

	floor_snap_length = FLOOR_SNAP

	floor_constant_speed = \
		FLOOR_CONSTANT_SPEED

	floor_stop_on_slope = \
		FLOOR_STOP_ON_SLOPE

	floor_block_on_wall = true

	max_slides = MAX_SLIDES

	safe_margin = COLLISION_MARGIN


# ==========================================
# COLLISION DU PERSONNAGE
# ==========================================

func create_collision() -> void:

	var collision := CollisionShape3D.new()

	collision.name = "PlayerCollision"

	var shape := CapsuleShape3D.new()

	shape.radius = 0.30
	shape.height = 1.60

	collision.shape = shape

	add_child(collision)


# ==========================================
# APPARENCE DU PERSONNAGE
# ==========================================

func create_visual() -> void:

	visual_root = Node3D.new()

	visual_root.name = "Visual"

	add_child(visual_root)

	var material := StandardMaterial3D.new()

	material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	material.albedo_color = PLAYER_COLOR

	# Torse.

	create_part(
		Vector3(0.42, 0.65, 0.30),
		Vector3(0.0, 0.0, 0.0),
		material
	)

	# Tete.

	create_part(
		Vector3(0.38, 0.38, 0.38),
		Vector3(0.0, 0.53, 0.0),
		material
	)

	# Jambe gauche.

	create_part(
		Vector3(0.18, 0.45, 0.22),
		Vector3(-0.12, -0.55, 0.0),
		material
	)

	# Jambe droite.

	create_part(
		Vector3(0.18, 0.45, 0.22),
		Vector3(0.12, -0.55, 0.0),
		material
	)

	# Visage.

	var face_material := StandardMaterial3D.new()

	face_material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	face_material.albedo_color = Color(
		0.25, 0.22, 0.18
	)

	create_part(
		Vector3(0.24, 0.08, 0.025),
		Vector3(0.0, 0.56, -0.195),
		face_material
	)


func create_part(
	part_size: Vector3,
	part_position: Vector3,
	material: StandardMaterial3D
) -> void:

	var part := MeshInstance3D.new()

	var mesh := BoxMesh.new()

	mesh.size = part_size

	part.mesh = mesh

	part.position = part_position

	part.material_override = material

	part.cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	visual_root.add_child(part)


# ==========================================
# DIRECTION DU DEPLACEMENT
# RELATIVE A LA CAMERA
# ==========================================

func get_movement_direction() -> Vector3:

	var input_direction := Vector2.ZERO

	if Input.is_key_pressed(KEY_Z):
		input_direction.y += 1.0

	if Input.is_key_pressed(KEY_S):
		input_direction.y -= 1.0

	if Input.is_key_pressed(KEY_Q):
		input_direction.x -= 1.0

	if Input.is_key_pressed(KEY_D):
		input_direction.x += 1.0

	if input_direction == Vector2.ZERO:
		return Vector3.ZERO

	input_direction = input_direction.normalized()

	var camera: Camera3D = \
		get_viewport().get_camera_3d()

	var forward := Vector3.FORWARD

	var right := Vector3.RIGHT

	if camera != null:

		forward = -camera.global_transform.basis.z

		right = camera.global_transform.basis.x

		forward.y = 0.0
		right.y = 0.0

		forward = forward.normalized()
		right = right.normalized()

	var direction: Vector3 = (
		forward * input_direction.y
		+ right * input_direction.x
	)

	return direction.normalized()


# ==========================================
# ROTATION VISUELLE DU PERSONNAGE
# ==========================================

func update_visual_rotation(
	direction: Vector3,
	delta: float
) -> void:

	if direction.length_squared() < 0.000001:
		return

	var target_angle: float = atan2(
		-direction.x,
		-direction.z
	)

	visual_root.rotation.y = lerp_angle(

		visual_root.rotation.y,

		target_angle,

		1.0 - exp(-TURN_SPEED * delta)
	)


# ==========================================
# INFORMATIONS SUR LE SOL
# ==========================================

func get_ground_angle() -> float:

	if not is_on_floor():
		return 0.0

	return rad_to_deg(
		get_floor_angle(Vector3.UP)
	)


func get_ground_normal() -> Vector3:

	if not is_on_floor():
		return Vector3.UP

	return get_floor_normal()


# ==========================================
# BOUCLE PHYSIQUE
# ==========================================

func _physics_process(delta: float) -> void:

	var jump_pressed: bool = \
		Input.is_key_pressed(KEY_SPACE)

	if movement_locked:

		jump_was_pressed = jump_pressed

		velocity = Vector3.ZERO

		return

	var direction: Vector3 = \
		get_movement_direction()

	var grounded: bool = is_on_floor()

	# Deplacement horizontal.
	# Godot adapte ensuite le mouvement
	# a la normale de la pente.

	var movement_speed: float = SPEED

	if Input.is_key_pressed(KEY_SHIFT):
		movement_speed *= SPRINT_MULTIPLIER

	velocity.x = direction.x * movement_speed

	velocity.z = direction.z * movement_speed

	# Gravite.

	if grounded:

		velocity.y = 0.0

	else:

		velocity.y -= GRAVITY * delta

	# Saut uniquement lors d'un nouvel appui.

	if (
		grounded
		and jump_pressed
		and not jump_was_pressed
	):

		velocity.y = JUMP_FORCE

	jump_was_pressed = jump_pressed

	# Resolution des collisions
	# et adaptation aux plans inclines.

	move_and_slide()

	# Orientation visuelle.

	update_visual_rotation(
		direction,
		delta
	)
