
extends Node3D


# ==========================================
# PARAMETRES
# ==========================================

const MIN_RADIUS: int = 16

const MAJOR_INTERVAL: int = 5

const MINOR_COLOR := Color(
	0.25, 0.28, 0.31, 1.0
)

const MAJOR_COLOR := Color(
	0.40, 0.43, 0.46, 1.0
)

const X_COLOR := Color(
	0.70, 0.25, 0.25, 1.0
)

const Z_COLOR := Color(
	0.25, 0.40, 0.75, 1.0
)


# ==========================================
# ETAT
# ==========================================

var grid_instance: MeshInstance3D

var grid_mesh: ImmediateMesh

var grid_material: StandardMaterial3D

var last_center := Vector2i.ZERO

var last_radius: int = -1

var last_height: int = 0

var last_step: int = -1


# ==========================================
# INITIALISATION
# ==========================================

func _ready() -> void:

	grid_mesh = ImmediateMesh.new()

	grid_material = StandardMaterial3D.new()

	grid_material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	grid_material.vertex_color_use_as_albedo = true

	grid_instance = MeshInstance3D.new()

	grid_instance.mesh = grid_mesh

	grid_instance.material_override = grid_material

	grid_instance.cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	add_child(grid_instance)


# ==========================================
# ACTUALISATION ADAPTATIVE
# ==========================================

func update_grid(
	camera_target: Vector3,
	camera_size: float,
	construction_y: int
) -> void:

	var step: int = 1

	# Simplification visuelle de la grille
	# lorsque la camera est tres eloignee.
	# Le placement reste toujours unitaire.

	if camera_size > 80.0:

		step = 5

	if camera_size > 250.0:

		step = 10

	var center := Vector2i(
		floori(camera_target.x / step) * step,
		floori(camera_target.z / step) * step
	)

	var radius: int = maxi(
		MIN_RADIUS,
		ceili(camera_size * 1.5)
	)

	radius = ceili(
		float(radius) / float(step)
	) * step

	if (
		center == last_center
		and radius == last_radius
		and construction_y == last_height
		and step == last_step
	):

		return

	last_center = center

	last_radius = radius

	last_height = construction_y

	last_step = step

	rebuild_grid(
		center,
		radius,
		construction_y,
		step
	)


# ==========================================
# CONSTRUCTION DES LIGNES
# ==========================================

func add_line(
	a: Vector3,
	b: Vector3,
	color: Color
) -> void:

	grid_mesh.surface_set_color(color)

	grid_mesh.surface_add_vertex(a)

	grid_mesh.surface_set_color(color)

	grid_mesh.surface_add_vertex(b)


func rebuild_grid(
	center: Vector2i,
	radius: int,
	construction_y: int,
	step: int
) -> void:

	grid_mesh.clear_surfaces()

	grid_mesh.surface_begin(
		Mesh.PRIMITIVE_LINES
	)

	var height: float = (
		float(construction_y) - 0.5 + 0.002
	)

	var min_x: int = center.x - radius

	var max_x: int = center.x + radius

	var min_z: int = center.y - radius

	var max_z: int = center.y + radius


	# --------------------------------------
	# LIGNES PARALLELES A Z
	# --------------------------------------

	for x in range(min_x, max_x + 1, step):

		var color: Color = MINOR_COLOR

		if posmod(x, MAJOR_INTERVAL * step) == 0:

			color = MAJOR_COLOR

		add_line(
			Vector3(
				float(x) - 0.5,
				height,
				float(min_z) - 0.5
			),
			Vector3(
				float(x) - 0.5,
				height,
				float(max_z) - 0.5
			),
			color
		)


	# --------------------------------------
	# LIGNES PARALLELES A X
	# --------------------------------------

	for z in range(min_z, max_z + 1, step):

		var color: Color = MINOR_COLOR

		if posmod(z, MAJOR_INTERVAL * step) == 0:

			color = MAJOR_COLOR

		add_line(
			Vector3(
				float(min_x) - 0.5,
				height,
				float(z) - 0.5
			),
			Vector3(
				float(max_x) - 0.5,
				height,
				float(z) - 0.5
			),
			color
		)


	# --------------------------------------
	# AXE X
	# --------------------------------------

	if min_z <= 0 and max_z >= 0:

		add_line(
			Vector3(min_x, height + 0.001, 0),
			Vector3(max_x, height + 0.001, 0),
			X_COLOR
		)


	# --------------------------------------
	# AXE Z
	# --------------------------------------

	if min_x <= 0 and max_x >= 0:

		add_line(
			Vector3(0, height + 0.001, min_z),
			Vector3(0, height + 0.001, max_z),
			Z_COLOR
		)

	grid_mesh.surface_end()
