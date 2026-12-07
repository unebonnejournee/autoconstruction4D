
class_name PropLibrary
extends RefCounted


enum PropType {
	LAMP,
	TUBE,
	BEACON
}

enum MountType {
	WALL,
	FLOOR
}


const FRAME_COLOR := Color(0.12, 0.13, 0.14)

const LAMP_COLOR := Color(1.0, 0.85, 0.60)

const TUBE_COLOR := Color(0.65, 0.85, 1.0)

const BEACON_COLOR := Color(1.0, 0.15, 0.06)


# ==========================================
# DEFINITIONS
# ==========================================

static func get_definition(prop_type: int) -> Dictionary:

	match prop_type:

		PropType.LAMP:
			return {
				"name": "LAMP",
				"mount": MountType.WALL,
				"size": Vector3(0.55, 0.40, 0.45),
				"color": LAMP_COLOR,
				"range": 7.0,
				"power": 1.2,
				"light_enabled": true,
				"collision": false
			}

		PropType.TUBE:
			return {
				"name": "TUBE",
				"mount": MountType.WALL,
				"size": Vector3(0.24, 1.8, 0.24),
				"color": TUBE_COLOR,
				"range": 8.0,
				"power": 1.2,
				"light_enabled": true,
				"collision": false
			}

		PropType.BEACON:
			return {
				"name": "BEACON",
				"mount": MountType.FLOOR,
				"size": Vector3(0.35, 1.25, 0.35),
				"color": BEACON_COLOR,
				"range": 4.5,
				"power": 0.9,
				"light_enabled": true,
				"collision": false
			}

	return {}


# ==========================================
# MATERIAUX
# ==========================================

static func create_material(
	color: Color,
	luminous: bool = false
) -> StandardMaterial3D:

	var material := StandardMaterial3D.new()

	material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	material.albedo_color = color

	if luminous:

		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.5

	return material


# ==========================================
# GEOMETRIE
# ==========================================

static func create_box(
	root: Node3D,
	part_size: Vector3,
	part_position: Vector3,
	color: Color,
	luminous: bool = false
) -> void:

	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()

	mesh.size = part_size

	instance.mesh = mesh
	instance.position = part_position

	instance.material_override = \
		create_material(color, luminous)

	instance.cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	root.add_child(instance)


static func create_prop(prop_type: int) -> Node3D:

	var root := Node3D.new()

	match prop_type:

		PropType.LAMP:
			create_lamp(root)

		PropType.TUBE:
			create_tube(root)

		PropType.BEACON:
			create_beacon(root)

	return root


# ==========================================
# LUMIERE MURALE
# ==========================================

# La face avant du modele correspond a +Z.
# La face arriere est fixee au mur.

static func create_lamp(root: Node3D) -> void:

	# Plaque murale.

	create_box(
		root,
		Vector3(0.55, 0.40, 0.08),
		Vector3(0.0, 0.0, -0.185),
		FRAME_COLOR
	)

	# Boitier.

	create_box(
		root,
		Vector3(0.50, 0.22, 0.37),
		Vector3(0.0, 0.07, 0.04),
		FRAME_COLOR
	)

	# Surface lumineuse.

	create_box(
		root,
		Vector3(0.44, 0.08, 0.30),
		Vector3(0.0, -0.08, 0.04),
		LAMP_COLOR,
		true
	)


# ==========================================
# TUBE LUMINEUX
# ==========================================

static func create_tube(root: Node3D) -> void:

	# Support mural.

	create_box(
		root,
		Vector3(0.24, 1.8, 0.08),
		Vector3(0.0, 0.0, -0.08),
		FRAME_COLOR
	)

	# Tube.

	create_box(
		root,
		Vector3(0.12, 1.55, 0.12),
		Vector3(0.0, 0.0, 0.04),
		TUBE_COLOR,
		true
	)

	# Extremite haute.

	create_box(
		root,
		Vector3(0.24, 0.12, 0.24),
		Vector3(0.0, 0.84, 0.0),
		FRAME_COLOR
	)

	# Extremite basse.

	create_box(
		root,
		Vector3(0.24, 0.12, 0.24),
		Vector3(0.0, -0.84, 0.0),
		FRAME_COLOR
	)


# ==========================================
# BALISE
# ==========================================

static func create_beacon(root: Node3D) -> void:

	# Socle : limite basse a -0.625.

	create_box(
		root,
		Vector3(0.35, 0.15, 0.35),
		Vector3(0.0, -0.55, 0.0),
		FRAME_COLOR
	)

	# Support vertical.

	create_box(
		root,
		Vector3(0.12, 0.9, 0.12),
		Vector3(0.0, -0.1, 0.0),
		FRAME_COLOR
	)

	# Boitier superieur.

	create_box(
		root,
		Vector3(0.30, 0.30, 0.30),
		Vector3(0.0, 0.475, 0.0),
		FRAME_COLOR
	)

	# Signal lumineux.

	create_box(
		root,
		Vector3(0.28, 0.18, 0.32),
		Vector3(0.0, 0.475, 0.0),
		BEACON_COLOR,
		true
	)
