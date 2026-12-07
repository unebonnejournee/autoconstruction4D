
extends Node3D


# ==========================================
# MODULES
# ==========================================

const Lighting = preload(
    "res://core4d/lighting4d.gd"
)


# ==========================================
# PARAMETRES
# ==========================================

const BODY_SIZE := Vector3(
	0.6,
	1.6,
	0.6
)

const NPC_COLOR := Color(
	0.45,
	0.65,
	0.55
)

const FACE_COLOR := Color(
	0.20,
	0.25,
	0.22
)

const TURN_SPEED: float = 10.0

const MIN_LIGHT: float = 0.02

const PROP_LIGHT_MULTIPLIER: float = 1.0

const PLAYER_LIGHT_MULTIPLIER: float = 1.0


# ==========================================
# ETAT DU PNJ
# ==========================================

var kind := 0
var world_position4d := Vector4.ZERO

var direction4d := Vector4.ZERO

var speed: float = 1.5

var direction_timer: float = 0.0

var pause_timer: float = 0.0

var vertical_velocity: float = 0.0

var visual_root: Node3D

var body_material: StandardMaterial3D

var face_material: StandardMaterial3D


# ==========================================
# INITIALISATION
# ==========================================

func _ready() -> void:

	create_visual()


# ==========================================
# MATERIAUX
# ==========================================

func create_material(
	color: Color
) -> StandardMaterial3D:

	var material := StandardMaterial3D.new()

	material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	material.albedo_color = color

	return material


# ==========================================
# MODELE DU PNJ
# ==========================================

func create_visual() -> void:

	visual_root = Node3D.new()

	visual_root.name = "Visual"

	add_child(visual_root)

	body_material = create_material(body_color())

	face_material = create_material(FACE_COLOR)


	# Corps.

	create_part(
		Vector3(0.42, 0.65, 0.30),
		Vector3.ZERO,
		body_material
	)

	# Tete.

	create_part(
		Vector3(0.38, 0.38, 0.38),
		Vector3(0.0, 0.53, 0.0),
		body_material
	)

	# Visage.

	create_part(
		Vector3(0.24, 0.08, 0.025),
		Vector3(0.0, 0.56, -0.195),
		face_material
	)

	# Jambe gauche.

	create_part(
		Vector3(0.18, 0.45, 0.22),
		Vector3(-0.12, -0.55, 0.0),
		body_material
	)

	# Jambe droite.

	create_part(
		Vector3(0.18, 0.45, 0.22),
		Vector3(0.12, -0.55, 0.0),
		body_material
	)

	# Bras gauche.

	create_part(
		Vector3(0.12, 0.50, 0.18),
		Vector3(-0.27, -0.02, 0.0),
		body_material
	)

	# Bras droit.

	create_part(
		Vector3(0.12, 0.50, 0.18),
		Vector3(0.27, -0.02, 0.0),
		body_material
	)

	visual_root.scale = [Vector3.ONE,Vector3(1.2,1.0,1.2),Vector3(1.35,0.7,1.35)][clampi(kind,0,2)]
	update_light(0.0)


func create_part(
	part_size: Vector3,
	part_position: Vector3,
	material: StandardMaterial3D
) -> void:

	var instance := MeshInstance3D.new()

	var mesh := BoxMesh.new()

	mesh.size = part_size

	instance.mesh = mesh

	instance.position = part_position

	instance.material_override = material

	instance.cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	visual_root.add_child(instance)


# ==========================================
# ORIENTATION DU PERSONNAGE
# ==========================================

func update_facing(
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
# ECLAIRAGE HISTORIQUE
# ==========================================

# Cette fonction est conservee pour assurer
# la compatibilite avec npc_manager.gd.

func update_light(brightness: float) -> void:

	var level: float = clampf(
		brightness,
		MIN_LIGHT,
		1.0
	)

	apply_light_color(
		Color(level, level, level, 1.0)
	)


# ==========================================
# ECLAIRAGE COMBINE
# ==========================================

func update_combined_light(
	player4d: Vector4,
	prop_light: Color
) -> void:

	var light_position: Vector4 = \
		Lighting.get_light_position(player4d)

	var distance: float = \
		world_position4d.distance_to(light_position)

	var player_brightness: float = 0.0

	if distance < Lighting.LIGHT_RANGE:

		player_brightness = clampf(

			pow(

				maxf(
					1.0 - distance / Lighting.LIGHT_RANGE,
					0.0
				),

				Lighting.LIGHT_ATTENUATION
			)

			* Lighting.LIGHT_POWER,

			0.0,

			1.0
		)

	var player_color: Color = Lighting.LIGHT_COLOR

	var combined := Color(

		MIN_LIGHT
		+ player_color.r
		* player_brightness
		* PLAYER_LIGHT_MULTIPLIER
		+ prop_light.r
		* PROP_LIGHT_MULTIPLIER,

		MIN_LIGHT
		+ player_color.g
		* player_brightness
		* PLAYER_LIGHT_MULTIPLIER
		+ prop_light.g
		* PROP_LIGHT_MULTIPLIER,

		MIN_LIGHT
		+ player_color.b
		* player_brightness
		* PLAYER_LIGHT_MULTIPLIER
		+ prop_light.b
		* PROP_LIGHT_MULTIPLIER,

		1.0
	)

	apply_light_color(combined)


# ==========================================
# APPLICATION AUX MATERIAUX
# ==========================================

func apply_light_color(
	illumination: Color
) -> void:

	if body_material == null:

		return

	body_material.albedo_color = Color(

		clampf(
			body_color().r * illumination.r,
			0.0,
			1.0
		),

		clampf(
			body_color().g * illumination.g,
			0.0,
			1.0
		),

		clampf(
			body_color().b * illumination.b,
			0.0,
			1.0
		),

		1.0
	)

	face_material.albedo_color = Color(

		clampf(
			FACE_COLOR.r * illumination.r,
			0.0,
			1.0
		),

		clampf(
			FACE_COLOR.g * illumination.g,
			0.0,
			1.0
		),

		clampf(
			FACE_COLOR.b * illumination.b,
			0.0,
			1.0
		),

		1.0
	)

func body_color() -> Color:
	return [NPC_COLOR,Color(0.85,0.55,0.25),Color(0.55,0.8,0.35)][clampi(kind,0,2)]
