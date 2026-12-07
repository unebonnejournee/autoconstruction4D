
extends Node3D


# ==========================================
# MODULES
# ==========================================

const TileMapScript = preload(
    "res://core4d/tilemap4d.gd"
)

const TransformScript = preload(
    "res://core4d/transform4d.gd"
)

const RendererScript = preload(
    "res://core4d/slice_renderer.gd"
)

const WindowScript = preload(
    "res://core4d/render_window.gd"
)

const PlayerScript = preload(
    "res://player/player4d.gd"
)

const Lighting = preload(
    "res://core4d/lighting4d.gd"
)

const NPCManagerScript = preload(
    "res://npc/npc_manager.gd"
)

const WorldBuilderScript = preload(
    "res://world/world_builder.gd"
)

const SectionScript = preload(
    "res://core4d/section4d.gd"
)

const PropManagerScript = preload(
    "res://props/prop_manager.gd"
)


# ==========================================
# VERSION
# ==========================================

const VERSION: String = "0.08.02"

signal playtest_exit_requested
var embedded_playtest: bool = false

# Called before entering the scene tree; the compiled map belongs to this session.
func configure_playtest(compiled_map, compiler) -> void:
	embedded_playtest = true
	tilemap = compiled_map
	world_spawn = compiler.spawn
	respawn_height = compiler.respawn_height
	world_placements = compiler.placements.duplicate(true)
	world_zones = compiler.zones.duplicate(true)


# ==========================================
# MONDE
# ==========================================

var world_placements: Variant = null
var world_zones: Variant = null

var world_spawn := Vector4(
	-24.0, 1.35, -8.0, 0.0
)

var respawn_height: float = -15.0


# ==========================================
# ROTATIONS 4D
# ==========================================

const ROTATION_DURATION: float = 1.0
const ROTATION_STEPS: int = 16


# ==========================================
# CAMERA
# ==========================================

const CAMERA_DISTANCE: float = 22.0

const CAMERA_SIZE: float = 17.0

const CAMERA_MIN_SIZE: float = 0.5

const CAMERA_MAX_SIZE: float = 60.0

const CAMERA_SENSITIVITY: float = 0.003

const CAMERA_ZOOM_SPEED: float = 1.0

const CAMERA_ZOOM_SMOOTHNESS: float = 15.0

const CAMERA_MIN_PITCH: float = -89.0

const CAMERA_MAX_PITCH: float = 89.0

const CAMERA_DEFAULT_YAW: float = 35.0

const CAMERA_DEFAULT_PITCH: float = 30.0

const CAMERA_TARGET_HEIGHT: float = 0.5

const TRACKPAD_ZOOM_SPEED: float = 0.8

const TRACKPAD_PINCH_SPEED: float = 1.0


# ==========================================
# DECOUPE DYNAMIQUE
# ==========================================

const DYNAMIC_CUT_ENABLED: bool = true

const DYNAMIC_CUT_ANGLE: float = -5.0

const DYNAMIC_CUT_OFFSET: float = 0.05

const DYNAMIC_CUT_FREQUENCY: float = 30.0


# ==========================================
# MODULES INSTANCIES
# ==========================================

var tilemap = TileMapScript.new()

var transform4d = TransformScript.new()

var render_window = WindowScript.new()

var renderer: RendererScript

var player: PlayerScript

var npc_manager: NPCManagerScript

var prop_manager: PropManagerScript

var camera: Camera3D

var info_label: Label


# ==========================================
# ETAT DU MONDE
# ==========================================

var world_tile_count: int = 0

var hidden_coordinate: float = 0.0

var last_cell := Vector3i.ZERO

var status_message: String = ""


# ==========================================
# ETAT DES ROTATIONS
# ==========================================

var rotating: bool = false

var rotation_start: float = 0.0

var rotation_target: float = 0.0

var rotation_elapsed: float = 0.0

var visual_angle: float = 0.0

var target_orientation: int = 0

var rotation_pivot := Vector4.ZERO

var rotation_anchor := Vector3.ZERO


# ==========================================
# ETAT DE LA CAMERA
# ==========================================

var camera_yaw: float = deg_to_rad(
	CAMERA_DEFAULT_YAW
)

var camera_pitch: float = deg_to_rad(
	CAMERA_DEFAULT_PITCH
)

var camera_zoom: float = CAMERA_SIZE

var camera_zoom_target: float = CAMERA_SIZE

var last_zoom_event: String = "Aucun"


# ==========================================
# ETAT DE L'ECLAIRAGE
# ==========================================

var lighting_elapsed: float = 0.0

var last_light_position := Vector4.ZERO

var lighting_initialized: bool = false


# ==========================================
# ETAT DE LA DECOUPE DYNAMIQUE
# ==========================================

var dynamic_cut_elapsed: float = 0.0

var dynamic_cut_allowed: bool = \
	DYNAMIC_CUT_ENABLED

var dynamic_cut_active: bool = false

var dynamic_cut_height: float = 0.0


# ==========================================
# INITIALISATION
# ==========================================

func _ready() -> void:
	setup_time_debug()

	create_environment()

	create_interface()

	create_world()


	# --------------------------------------
	# RENDERER
	# --------------------------------------

	renderer = RendererScript.new()

	renderer.name = "SliceRenderer"

	add_child(renderer)


	# --------------------------------------
	# JOUEUR
	# --------------------------------------

	player = PlayerScript.new()

	player.name = "Player"

	add_child(player)


	# --------------------------------------
	# CAMERA
	# --------------------------------------

	create_camera()

	reset_player()


	# --------------------------------------
	# PNJ
	# --------------------------------------

	npc_manager = NPCManagerScript.new()

	npc_manager.name = "NPCManager"

	add_child(npc_manager)

	npc_manager.initialize(
		tilemap,
		world_spawn,
		world_zones
	)

	npc_manager.update_projection(

		0.0,

		player.world_position4d,

		player.position,

		visual_angle,

		render_window.window_radius,

		false
	)


	# --------------------------------------
	# PROPS
	# --------------------------------------

	prop_manager = PropManagerScript.new()

	prop_manager.name = "PropManager"

	add_child(prop_manager)

	prop_manager.initialize(tilemap, world_placements)

	update_props(0.0)


	# --------------------------------------
	# FINALISATION
	# --------------------------------------

	Input.mouse_mode = \
		Input.MOUSE_MODE_CAPTURED

	update_interface()

	print("")
	print("==============================")
	print("BABEL ENGINE ", VERSION)
	print("==============================")

	print(
		"Tiles : ",
		world_tile_count
	)

	print(
		"Geometries personnalisees : ",
		tilemap.get_custom_geometry_count()
	)

	print(
		"PNJ : ",
		npc_manager.get_total_count()
	)

	print(
		"Props : ",
		prop_manager.get_total_count()
	)

	print(
		"Placements refuses : ",
		prop_manager.get_rejected_count()
	)

	print(
		"Mode lumineux : ",
		prop_manager.get_light_mode_name()
	)

	print(
		"Spawn : ",
		world_spawn
	)

	print("==============================")


# ==========================================
# ENVIRONNEMENT
# ==========================================

func create_environment() -> void:

	var world_environment := \
		WorldEnvironment.new()

	var environment := Environment.new()

	environment.background_mode = \
		Environment.BG_COLOR

	environment.background_color = \
		Color.BLACK

	environment.ambient_light_source = \
		Environment.AMBIENT_SOURCE_DISABLED

	world_environment.environment = \
		environment

	add_child(world_environment)


# ==========================================
# CONSTRUCTION DU MONDE
# ==========================================

func create_world() -> void:
	if embedded_playtest:
		world_tile_count = tilemap.get_tile_count()
		print("BABEL Playtest : monde Architect en memoire")
		return

	var compiler = preload("res://world/world_compiler.gd").new()
	var world_path: String = compiler.WORLD_PATH
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--babel-world="):
			world_path = argument.trim_prefix("--babel-world=")
	if compiler.load_world(world_path, tilemap):
		world_spawn = compiler.spawn
		respawn_height = compiler.respawn_height
		world_placements = compiler.placements
		world_zones = compiler.zones
		if not compiler.ecosystem_props.is_empty() or not compiler.ecosystem_zones.is_empty():
			push_warning("World avec ecosysteme : utiliser Architect F9 ou ecosystem_world.tscn pour les entites experimentales")
		print("BABEL World Format v1 charge")
	else:
		push_error("BABEL World Format : " + compiler.error_message + " — retour au monde historique")
		var builder = WorldBuilderScript.new()
		builder.build(tilemap)

	world_tile_count = \
		tilemap.get_tile_count()


# ==========================================
# CREATION DE LA CAMERA
# ==========================================

func create_camera() -> void:

	camera = Camera3D.new()

	camera.name = "Camera"
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	camera.projection = \
		Camera3D.PROJECTION_ORTHOGONAL

	camera.size = CAMERA_SIZE

	camera.current = true

	add_child(camera)

	update_camera()


# ==========================================
# ACTUALISATION DE LA CAMERA
# ==========================================

func update_camera() -> void:

	if not is_instance_valid(camera):

		return

	if not is_instance_valid(player):

		return

	var target: Vector3 = (

		player.get_global_transform_interpolated().origin

		+ Vector3(
			0.0,
			CAMERA_TARGET_HEIGHT,
			0.0
		)
	)

	var offset := Vector3(

		sin(camera_yaw)
		* cos(camera_pitch),

		sin(camera_pitch),

		cos(camera_yaw)
		* cos(camera_pitch)
	)

	offset *= CAMERA_DISTANCE

	camera.position = target + offset

	camera.look_at(
		target,
		Vector3.UP
	)

	camera.size = camera_zoom


# ==========================================
# REINITIALISATION DE LA CAMERA
# ==========================================

func reset_camera() -> void:

	camera_yaw = deg_to_rad(
		CAMERA_DEFAULT_YAW
	)

	camera_pitch = deg_to_rad(
		CAMERA_DEFAULT_PITCH
	)

	camera_zoom = CAMERA_SIZE

	camera_zoom_target = CAMERA_SIZE

	update_camera()

	force_dynamic_cut_update()

	update_props(0.0)


# ==========================================
# ZOOM PROGRESSIF
# ==========================================

func update_camera_zoom(
	delta: float
) -> void:

	camera_zoom = lerpf(

		camera_zoom,

		camera_zoom_target,

		1.0 - exp(
			-CAMERA_ZOOM_SMOOTHNESS
			* delta
		)
	)


func change_zoom(
	amount: float
) -> void:

	camera_zoom_target = clampf(

		camera_zoom_target + amount,

		CAMERA_MIN_SIZE,

		CAMERA_MAX_SIZE
	)


# ==========================================
# DECOUPE DYNAMIQUE
# ==========================================

func force_dynamic_cut_update() -> void:
	var perf_start: int = Time.get_ticks_usec()
	force_dynamic_cut_update_impl()
	perf_record("Transparence tiles", Time.get_ticks_usec() - perf_start)


func force_dynamic_cut_update_impl() -> void:
	if not is_instance_valid(player) or not is_instance_valid(renderer) or not is_instance_valid(camera):
		return
	dynamic_cut_active = dynamic_cut_allowed
	renderer.update_occlusion(dynamic_cut_allowed, camera.global_position, player.global_position)
	dynamic_cut_elapsed = 0.0


func update_dynamic_cut(delta: float) -> void:
	dynamic_cut_elapsed += delta
	if dynamic_cut_elapsed >= 1.0 / DYNAMIC_CUT_FREQUENCY:
		force_dynamic_cut_update()


func toggle_dynamic_cut() -> void:

	dynamic_cut_allowed = \
		not dynamic_cut_allowed

	force_dynamic_cut_update()

	update_props(0.0)


# ==========================================
# ECLAIRAGE DU JOUEUR
# ==========================================

func force_lighting_update() -> void:
	var perf_start: int = Time.get_ticks_usec()
	force_lighting_update_impl()
	perf_record("Eclairage", Time.get_ticks_usec() - perf_start)


func force_lighting_update_impl() -> void:

	renderer.update_lighting(

		player.world_position4d,

		player.position
	)

	last_light_position = \
		player.world_position4d

	lighting_elapsed = 0.0

	lighting_initialized = true


func update_lighting(
	delta: float
) -> void:

	lighting_elapsed += delta

	if lighting_elapsed < \
		1.0 / Lighting.UPDATE_FREQUENCY:

		return

	lighting_elapsed = 0.0

	var distance_squared: float = (

		player.world_position4d

		- last_light_position

	).length_squared()

	if (

		not lighting_initialized

		or distance_squared >= 0.000001
	):

		force_lighting_update()


# ==========================================
# INTERFACE
# ==========================================

func create_interface() -> void:

	var canvas := CanvasLayer.new()

	canvas.name = "Interface"

	add_child(canvas)

	info_label = Label.new()

	info_label.name = "DebugInfo"

	info_label.position = Vector2(
		20.0,
		20.0
	)

	info_label.add_theme_font_size_override(
		"font_size",
		17
	)

	info_label.mouse_filter = \
		Control.MOUSE_FILTER_IGNORE

	canvas.add_child(info_label)
	perf_create_panel(canvas)


# ==========================================
# IDENTIFICATION DU SECTEUR
# ==========================================

func get_current_zone() -> String:

	var altitude: float = \
		player.world_position4d.y

	if altitude < 18.5:

		return "Les fondations"

	elif altitude < 38.5:

		return "Le puits"

	elif altitude < 58.5:

		return "La fracture"

	elif altitude < 72.5:

		return "Les diagonales"

	elif altitude < 90.5:

		return "La cathedrale"

	elif altitude < 108.5:

		return "Les strates"

	elif altitude < 128.5:

		return "Le labyrinthe"

	elif altitude < 150.5:

		return "L'inversion"

	return "Le seuil"


# ==========================================
# ACTUALISATION DU HUD
# ==========================================

func update_interface() -> void:

	if not is_instance_valid(player):

		return

	if not is_instance_valid(renderer):

		return

	var p: Vector4 = \
		player.world_position4d

	var rotation_state: String = \
		"EN COURS" if rotating else "STABLE"

	var cut_state: String = "OFF"

	if dynamic_cut_allowed:

		cut_state = (
            "ACTIVE"
			if dynamic_cut_active
			else "AUTO"
		)


	# --------------------------------------
	# STATISTIQUES PNJ
	# --------------------------------------

	var npc_total: int = 0

	var npc_visible: int = 0

	if is_instance_valid(npc_manager):

		npc_total = \
			npc_manager.get_total_count()

		npc_visible = \
			npc_manager.get_visible_count()


	# --------------------------------------
	# STATISTIQUES PROPS
	# --------------------------------------

	var prop_total: int = 0

	var prop_visible: int = 0

	var prop_lights: int = 0

	var prop_rejected: int = 0

	var prop_light_mode: String = "INACTIF"

	if is_instance_valid(prop_manager):

		prop_total = \
			prop_manager.get_total_count()

		prop_visible = \
			prop_manager.get_visible_count()

		prop_lights = \
			prop_manager.get_light_count()

		prop_rejected = \
			prop_manager.get_rejected_count()

		prop_light_mode = \
			prop_manager.get_light_mode_name()


	# --------------------------------------
	# AFFICHAGE
	# --------------------------------------

	info_label.text = (

		"BABEL ENGINE " + VERSION

		+ "\nFPS : "
		+ str(Engine.get_frames_per_second())

		+ "\n"

		+ "\n--- ARCHITECTURE ---"

		+ "\nSecteur : "
		+ get_current_zone()

		+ "\nAltitude : "
		+ str(snappedf(p.y, 0.01))

		+ "\nTiles monde : "
		+ str(world_tile_count)

		+ "\n"

		+ "\n--- ESPACE 4D ---"

		+ "\nX : "
		+ str(snappedf(p.x, 0.01))

		+ "  Y : "
		+ str(snappedf(p.y, 0.01))

		+ "\nZ : "
		+ str(snappedf(p.z, 0.01))

		+ "  W : "
		+ str(snappedf(p.w, 0.01))

		+ "\nAngle : "
		+ str(snappedf(visual_angle, 0.1))
		+ " deg"

		+ "\nAxes : "
		+ str(transform4d.get_visible_axes())

		+ "\nRotation : "
		+ rotation_state

		+ "\n"

		+ "\n--- FENETRE GLISSANTE ---"

		+ "\nTaille : "
		+ str((render_window.window_radius * 2 + 1))
		+ " x "
		+ str((render_window.window_radius * 2 + 1))
		+ " x "
		+ str((render_window.window_radius * 2 + 1))

		+ "\nTiles actives : "
		+ str(renderer.get_active_count())

		+ "\nTiles visibles : "
		+ str(renderer.get_visible_count())

		+ "\nTiles translucides : "
		+ str(renderer.get_hidden_count())

		+ "\nPool : "
		+ str(renderer.get_pool_count())

		+ "\nObjets crees : "
		+ str(renderer.created)

		+ "\nEntrees / Sorties : "
		+ str(renderer.entered)
		+ " / "
		+ str(renderer.exited)

		+ "\n"

		+ "\n--- GEOMETRIE ---"

		+ "\nPrimitives complexes : "
		+ str(renderer.get_complex_count())

		+ "\nMaillages generes : "
		+ str(renderer.geometry_builds)

		+ "\nCache : "
		+ str(renderer.get_cache_count())

		+ "\nCache hits : "
		+ str(renderer.cache_hits)

		+ "\n"

		+ "\n--- POPULATION ---"

		+ "\nPNJ : "
		+ str(npc_visible)
		+ " / "
		+ str(npc_total)

		+ "\n"

		+ "\n--- PROPS ---"

		+ "\nProps : "
		+ str(prop_visible)
		+ " / "
		+ str(prop_total)

		+ "\nPlacements refuses : "
		+ str(prop_rejected)

		+ "\nLumieres actives : "
		+ str(prop_lights)

		+ "\nMode lumineux : "
		+ prop_light_mode

		+ "\n"

		+ "\n--- ECLAIRAGE ---"

		+ "\nMateriaux : "
		+ str(renderer.get_material_count())

		+ "\nActualisations : "
		+ str(renderer.lighting_updates)

		+ "\nChangements : "
		+ str(renderer.material_changes)

		+ "\n"

		+ "\n--- CAMERA ---"

		+ "\nZoom : "
		+ str(snappedf(camera_zoom, 0.01))

		+ "\nInclinaison : "
		+ str(
			snappedf(
				rad_to_deg(camera_pitch),
				0.1
			)
		)

		+ "\nTransparence : "
		+ cut_state

		+ "\nZoom event : "
		+ last_zoom_event

		+ "\n"

		+ "\n--- COMMANDES ---"

		+ "\nZ Q S D : Deplacement"

		+ "\nESPACE : Saut"

		+ "\nA / E : Rotation 4D"

		+ "\nSouris : Camera"

		+ "\nMolette / +/- : Zoom"

		+ "\nL : Mode lumineux"

		+ "\nV : Transparence dynamique"

		+ "\nC : Reset camera"

		+ "\nR : Reset joueur"

		+ "\nECHAP : Liberer souris"
	)

	if not status_message.is_empty():

		info_label.text += (

            "\n\n--- STATUT ---\n"

			+ status_message
		)


# ==========================================
# SYNCHRONISATION 3D -> 4D
# ==========================================

func sync_world_position() -> void:

	var local_position := Vector4(

		player.position.x,

		player.position.y,

		player.position.z,

		hidden_coordinate
	)

	player.world_position4d = \
		transform4d.local_to_world_float(
			local_position
		)


# ==========================================
# FENETRE GLISSANTE
# ==========================================

func refresh_window(cached_sections: Dictionary = {}) -> void:
	var perf_start: int = Time.get_ticks_usec()
	refresh_window_impl(cached_sections)
	perf_record("Fenetre totale", Time.get_ticks_usec() - perf_start)


func refresh_window_impl(cached_sections: Dictionary = {}) -> void:

	renderer.set_light_position(

		player.world_position4d,

		player.position
	)

	var angle: float = deg_to_rad(

		float(
			transform4d.get_angle()
		)
	)

	var sections: Dictionary = cached_sections
	if not cached_sections.is_empty():
		render_window.invalidate_stable_cache()
	if sections.is_empty():
		var section_start: int = Time.get_ticks_usec()
		sections = render_window.get_stable_sections(tilemap, player.world_position4d, angle, player.position)
		perf_record("Sections 4D", Time.get_ticks_usec() - section_start)

	perf_update_sections(
		sections,
		true
	)

	last_cell = render_window.get_cell(
		player.position
	)

	force_lighting_update()

	force_dynamic_cut_update()


func check_window() -> void:

	var current_cell: Vector3i = \
		render_window.get_cell(
			player.position
		)

	if current_cell != last_cell:

		refresh_window()


# ==========================================
# VERIFICATION DES COLLISIONS
# AVANT ROTATION
# ==========================================

func can_occupy(
	position3d: Vector3,
	sections: Dictionary
) -> bool:

	var half_size: Vector3 = \
		PlayerScript.BODY_SIZE * 0.5

	var tolerance: float = 0.001

	for key in sections:

		var data: Dictionary = \
			sections[key]

		var center: Vector3 = \
			data["position"]

		var size: Vector3 = data.get(

			"size",

			Vector3(
				data["width"],
				1.0,
				1.0
			)
		)

		var tile_half: Vector3 = \
			size * 0.5

		var distance: Vector3 = (
			position3d - center
		).abs()

		if (

			distance.x >=
			half_size.x + tile_half.x
			- tolerance

			or distance.y >=
			half_size.y + tile_half.y
			- tolerance

			or distance.z >=
			half_size.z + tile_half.z
			- tolerance
		):

			continue

		var kind: int = data.get(
			"kind",
			0
		)

		if kind == 0:

			return false

		if intersects_complex_tile(

			position3d,

			half_size,

			data
		):

			return false

	return true


# ==========================================
# COLLISION AVEC PRIMITIVE COMPLEXE
# ==========================================

func intersects_complex_tile(
	player_center: Vector3,
	half_size: Vector3,
	data: Dictionary
) -> bool:

	var section: Dictionary = \
		data["section"]

	var tile_center: Vector3 = \
		data["position"]

	var center: Vector3 = (
		player_center - tile_center
	)

	var half: Vector3 = (

		half_size

		- Vector3.ONE * 0.001
	)

	var planes: Array[Dictionary] = []

	for plane in section["planes"]:

		planes.append(plane.duplicate())


	# Limite droite.

	planes.append({

		"normal": Vector3.RIGHT,

		"distance": center.x + half.x
	})


	# Limite gauche.

	planes.append({

		"normal": Vector3.LEFT,

		"distance": -center.x + half.x
	})


	# Limite haute.

	planes.append({

		"normal": Vector3.UP,

		"distance": center.y + half.y
	})


	# Limite basse.

	planes.append({

		"normal": Vector3.DOWN,

		"distance": -center.y + half.y
	})


	# Limite arriere.

	planes.append({

		"normal": Vector3.BACK,

		"distance": center.z + half.z
	})


	# Limite avant.

	planes.append({

		"normal": Vector3.FORWARD,

		"distance": -center.z + half.z
	})

	var vertices: PackedVector3Array = \
		SectionScript.compute_vertices(
			planes
		)

	return SectionScript.has_volume(
		vertices
	)


# ==========================================
# DEMARRAGE D'UNE ROTATION 4D
# ==========================================

const RotationJobs = preload("res://core4d/rotation_jobs.gd")
var rotation_jobs = RotationJobs.new()
const HybridCubes = preload("res://core4d/hybrid_cubes.gd")
var hybrid_enabled := true
var hybrid_active := false
var hybrid_mesh: HybridCubes

func stop_hybrid() -> void:
	if is_instance_valid(hybrid_mesh):
		renderer.materials.erase(hybrid_mesh.shader_material)
		hybrid_mesh.hide()
		hybrid_mesh.queue_free()
		hybrid_mesh = null
	hybrid_active = false

func begin_hybrid(data: Dictionary) -> void:
	hybrid_mesh = HybridCubes.new()
	renderer.add_child(hybrid_mesh)
	hybrid_mesh.hide()
	var prepare_start := Time.get_ticks_usec()
	hybrid_mesh.publish(data, rotation_pivot, rotation_anchor, renderer.materials[0], render_window.window_radius)
	perf_record("Preparation GPU", Time.get_ticks_usec() - prepare_start)
	renderer.materials.append(hybrid_mesh.shader_material)
	hybrid_mesh.set_angle(rotation_start)
	hybrid_active = true
	if not hybrid_mesh.has_complex:
		for cell in renderer.chunks:
			renderer.chunks[cell]["opaque"].hide()
		hybrid_mesh.show()
		renderer.chunk_members.clear()

const RotationPreparation = preload("res://core4d/rotation_preparation.gd")
var rotation_preparation = RotationPreparation.new()
var preparation_destination := Vector3.ZERO

var rotation_destination_sections: Dictionary = {}
var rotation_upload_angle: float = 0.0
var rotation_next_step: int = 1
var rotation_published_step: int = 0
var rotation_last_publish_usec: int = 0

func start_rotation(
	step: int
) -> void:

	if rotating:

		return

	sync_world_position()

	var old_orientation: int = \
		transform4d.orientation

	target_orientation = posmod(

		old_orientation + step,

		4
	)


	# --------------------------------------
	# TEST DE LA TRANCHE DE DESTINATION
	# --------------------------------------

	transform4d.orientation = \
		target_orientation

	var future_local: Vector4 = \
		transform4d.world_to_local_float(

			player.world_position4d
		)

	var future_position := Vector3(

		future_local.x,

		future_local.y,

		future_local.z
	)

	var future_angle: float = deg_to_rad(

		float(target_orientation * 90)
	)

	transform4d.orientation = old_orientation
	rotating = true
	player.movement_locked = true
	player.velocity = Vector3.ZERO
	rotation_pivot = player.world_position4d
	rotation_anchor = player.position
	rotation_start = float(old_orientation * 90)
	rotation_target = rotation_start + float(step * 90)
	preparation_destination = future_position
	rotation_preparation.submit(tilemap, rotation_pivot, rotation_anchor, future_position, future_angle, render_window.window_radius, hybrid_enabled)
	status_message = "PREPARATION 4D"

func activate_prepared_rotation() -> void:
	rotation_preparation.join()
	perf_record("Preparation rotation (latence)", Time.get_ticks_usec() - rotation_preparation.started)
	var data: Dictionary = rotation_preparation.result
	rotation_preparation.result = {}
	var future_sections: Dictionary = data["sections"]
	if not can_occupy(preparation_destination, future_sections):
		rotating = false
		player.movement_locked = false
		status_message = "ROTATION BLOQUEE : OBSTACLE"
		return
	rotation_destination_sections = future_sections
	renderer.disable_collisions()
	renderer.previous_stable = false
	rotation_next_step = 1
	rotation_published_step = 0
	rotation_last_publish_usec = Time.get_ticks_usec()

	rotation_elapsed = 0.0

	visual_angle = rotation_start
	if hybrid_enabled:
		begin_hybrid(data["geometry"])
		if hybrid_mesh.has_complex:
			rotation_next_step = 0
			rotation_published_step = -1
			rotation_jobs.begin(tilemap, rotation_anchor, true, render_window.window_radius)
	else:
		rotation_jobs.begin(tilemap, rotation_anchor, false, render_window.window_radius)

	force_lighting_update()

	status_message = "ROTATION 4D"


# ==========================================
# ANIMATION DE LA ROTATION
# ==========================================

func update_rotation(delta: float) -> void:
	var perf_start: int = Time.get_ticks_usec()
	update_rotation_impl(delta)
	perf_record("Rotation totale", Time.get_ticks_usec() - perf_start)


func record_rotation_publication() -> void:
	visual_angle = rotation_upload_angle
	if hybrid_active:
		hybrid_mesh.set_angle(visual_angle)
		hybrid_mesh.show()
	rotation_published_step += 1
	var now: int = Time.get_ticks_usec()
	perf_record("Intervalle sections 4D", now - rotation_last_publish_usec)
	rotation_last_publish_usec = now


func update_rotation_impl(delta: float) -> void:
	if rotation_preparation.task != -1:
		if rotation_preparation.ready():
			activate_prepared_rotation()
		return
	rotation_elapsed += delta
	if hybrid_active and not hybrid_mesh.has_complex:
		var t_gpu := clampf(rotation_elapsed / ROTATION_DURATION, 0.0, 1.0)
		visual_angle = lerpf(rotation_start, rotation_target, t_gpu*t_gpu*(3.0-2.0*t_gpu))
		hybrid_mesh.set_angle(visual_angle)
		if t_gpu >= 1.0:
			finish_rotation()
		return
	if renderer.rotation_upload_pending:
		var upload_start: int = Time.get_ticks_usec()
		if renderer.upload_rotation_step():
			record_rotation_publication()
		perf_record("Upload rotation (budget)", Time.get_ticks_usec() - upload_start)
	if not renderer.rotation_upload_pending and rotation_jobs.poll():
		rotation_upload_angle = rad_to_deg(rotation_jobs.angle)
		renderer.stage_rotation_chunks(rotation_jobs.cells, rotation_jobs.outputs)
		perf_record("Workers rotation (latence)", rotation_jobs.elapsed_usec)
		var upload_start: int = Time.get_ticks_usec()
		if renderer.upload_rotation_step():
			record_rotation_publication()
		perf_record("Upload rotation (budget)", Time.get_ticks_usec() - upload_start)
	if rotation_jobs.busy():
		return
	# Never skip a sample to catch up with wall time. One sample may be
	# computed ahead while the previous complete section is uploaded.
	if rotation_next_step >= ROTATION_STEPS:
		if not renderer.rotation_upload_pending and rotation_published_step == ROTATION_STEPS - 1 and rotation_elapsed >= ROTATION_DURATION:
			finish_rotation()
		return
	var t: float = float(rotation_next_step) / float(ROTATION_STEPS)
	if rotation_elapsed < maxf(0.0, t * ROTATION_DURATION - ROTATION_DURATION / float(ROTATION_STEPS)):
		return
	var eased: float = t * t * (3.0 - 2.0 * t)
	var angle: float = deg_to_rad(lerpf(rotation_start, rotation_target, eased))
	rotation_jobs.submit(tilemap, rotation_pivot, angle, rotation_anchor)
	rotation_next_step += 1


# ==========================================
# FIN DE LA ROTATION
# ==========================================

func finish_rotation() -> void:
	stop_hybrid()
	rotation_jobs.close()
	renderer.discard_rotation_upload()

	transform4d.orientation = \
		target_orientation

	visual_angle = float(
		transform4d.get_angle()
	)

	var local_position: Vector4 = \
		transform4d.world_to_local_float(

			rotation_pivot
		)

	hidden_coordinate = \
		local_position.w

	player.position = Vector3(

		local_position.x,

		local_position.y,

		local_position.z
	)

	player.world_position4d = \
		rotation_pivot

	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()

	refresh_window(rotation_destination_sections)
	rotation_destination_sections = {}

	rotating = false

	player.movement_locked = false

	status_message = ""

	update_camera()

	# Les props seront actualises dans
	# _process() apres les PNJ.


# ==========================================
# REINITIALISATION DU JOUEUR
# ==========================================

func _exit_tree() -> void:
	reset_debug_time()
	rotation_preparation.cancel()
	rotation_jobs.close()


func reset_player() -> void:
	rotation_preparation.cancel()
	benchmark_cancel()
	stop_hybrid()
	rotation_jobs.close()
	renderer.discard_rotation_upload()
	rotation_destination_sections = {}

	rotating = false

	transform4d.reset()

	visual_angle = 0.0

	rotation_elapsed = 0.0

	player.movement_locked = false

	player.world_position4d = world_spawn

	hidden_coordinate = world_spawn.w

	player.position = Vector3(

		world_spawn.x,

		world_spawn.y,

		world_spawn.z
	)

	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()

	status_message = ""

	lighting_initialized = false

	refresh_window()


	# --------------------------------------
	# VERIFICATION DU world_spawn
	# --------------------------------------

	var spawn_sections: Dictionary = \
		perf_get_sections(

			tilemap,

			world_spawn,

			0.0,

			player.position
		)

	if can_occupy(

		player.position,

		spawn_sections
	):

		print(
            "[OK] Position du joueur libre"
		)

	else:

		status_message = \
            "ERREUR : world_spawn OBSTRUE"

		push_error(status_message)

	update_camera()


	# --------------------------------------
	# ACTUALISATION DES PNJ
	# --------------------------------------

	if is_instance_valid(npc_manager):

		npc_manager.update_projection(

			0.0,

			player.world_position4d,

			player.position,

			visual_angle,

			render_window.window_radius,

			false
		)


	# --------------------------------------
	# ACTUALISATION DES PROPS
	# --------------------------------------

	update_props(0.0)


# ==========================================
# ACTUALISATION DES PNJ
# ==========================================

func update_npcs(
	delta: float,
	rotation_in_progress: bool
) -> void:

	if not is_instance_valid(npc_manager):

		return

	npc_manager.update_simulation(

		delta,

		rotation_in_progress
	)

	npc_manager.update_projection(

		delta,

		player.world_position4d,

		player.position,

		visual_angle,

		render_window.window_radius,

		rotating
	)


# ==========================================
# ACTUALISATION DES PROPS
# ==========================================

func update_props(delta: float) -> void:
	var perf_start: int = Time.get_ticks_usec()
	update_props_impl(delta)
	perf_record("Props + lumiere PNJ", Time.get_ticks_usec() - perf_start)


func update_props_impl(delta: float) -> void:

	if not is_instance_valid(prop_manager):

		return

	if not is_instance_valid(player):

		return

	if not is_instance_valid(renderer):

		return


	# --------------------------------------
	# PROJECTION ET ECLAIRAGE ARCHITECTURAL
	# --------------------------------------

	prop_manager.update_projection(

		delta,

		player.world_position4d,

		player.position,

		visual_angle,

		render_window.window_radius,

		renderer,

		rotating,

		false,

		0.0
	)


	prop_manager.update_occlusion(dynamic_cut_allowed, camera.global_position, player.global_position)

	# --------------------------------------
	# ECLAIRAGE COMBINE DES PNJ
	# --------------------------------------

	if is_instance_valid(npc_manager):

		prop_manager.update_npc_lighting(

			npc_manager,

			player.world_position4d
		)


# ==========================================
# CHANGEMENT DU MODE LUMINEUX
# ==========================================

func toggle_light_mode() -> void:

	if not is_instance_valid(prop_manager):

		return

	prop_manager.toggle_light_mode()

	update_props(0.0)

	update_interface()

	print(
		"Mode lumineux : ",
		prop_manager.get_light_mode_name()
	)


# ==========================================
# BOUCLE PRINCIPALE
# ==========================================

func _process(
	delta: float
) -> void:

	var rotation_in_progress: bool = \
		rotating


	# --------------------------------------
	# MONDE 4D
	# --------------------------------------

	if rotating:

		update_rotation(delta)

	else:

		sync_world_position()

		check_window()

		update_lighting(delta)

		if player.position.y < respawn_height:

			reset_player()


	# --------------------------------------
	# CAMERA
	# --------------------------------------

	update_camera_zoom(delta)

	update_camera()


	# --------------------------------------
	# DECOUPE DYNAMIQUE
	# --------------------------------------

	update_dynamic_cut(delta)


	# --------------------------------------
	# PNJ
	# --------------------------------------

	update_npcs(

		delta,

		rotation_in_progress
	)


	# --------------------------------------
	# PROPS ET LUMIERES
	# --------------------------------------

	# Actualisation immediate apres une
	# rotation dimensionnelle.

	if rotation_in_progress and not rotating:

		update_props(0.0)

	else:

		update_props(delta)


	# --------------------------------------
	# INTERFACE
	# --------------------------------------

	update_interface()
	perf_tick(delta)


# ==========================================
# COMMANDES CLAVIER
# ==========================================

func _unhandled_key_input(
	event: InputEvent
) -> void:

	if not event is InputEventKey:

		return

	if not event.pressed:

		return

	if event.echo:

		return


	# --------------------------------------
	# ZOOM CLAVIER
	# --------------------------------------

	if (

		event.unicode == 43

		or event.keycode == KEY_KP_ADD
	):

		change_zoom(
			-CAMERA_ZOOM_SPEED
		)

		last_zoom_event = "Clavier +"

		return

	if (

		event.unicode == 45

		or event.keycode == KEY_KP_SUBTRACT
	):

		change_zoom(
			CAMERA_ZOOM_SPEED
		)

		last_zoom_event = "Clavier -"

		return


	# --------------------------------------
	# AUTRES COMMANDES
	# --------------------------------------

	match event.keycode:

		KEY_U:
			change_render_radius(-5)
		KEY_I:
			change_render_radius(5)
		KEY_O:
			benchmark_start()
		KEY_P:
			benchmark_clear()
		KEY_F4:
			if not rotating:
				hybrid_enabled = not hybrid_enabled
				benchmark_cancel()
				status_message = "HYBRIDE GPU" if hybrid_enabled else "CPU"

		KEY_F3:
			perf_panel.visible = not perf_panel.visible
			info_label.visible = not perf_panel.visible

		KEY_A:

			start_rotation(-1)

		KEY_E:

			start_rotation(1)

		KEY_R:

			reset_player()

		KEY_C:

			reset_camera()

		KEY_V:

			toggle_dynamic_cut()

		KEY_L:

			toggle_light_mode()

		KEY_ESCAPE:

			release_mouse()


# ==========================================
# SOURIS ET TRACKPAD
# ==========================================

func _input(
	event: InputEvent
) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_F10,KEY_F1,KEY_F2]:
			if event.keycode == KEY_F10:
				time_debug_panel.visible = not time_debug_panel.visible
				if time_debug_panel.visible: release_mouse()
			elif event.keycode == KEY_F1:
				set_debug_time((debug_time_index+1)%DEBUG_SPEEDS.size())
			else: set_debug_time(0)
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(time_debug_panel) and time_debug_panel.visible and event is InputEventMouseButton and time_debug_panel.get_global_rect().has_point(event.position): return
	if embedded_playtest and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_F9]:
			get_viewport().set_input_as_handled()
			playtest_exit_requested.emit()
			return


	# --------------------------------------
	# ROTATION DE LA CAMERA
	# --------------------------------------

	if event is InputEventMouseMotion:

		if Input.mouse_mode == \
			Input.MOUSE_MODE_CAPTURED:

			camera_yaw -= (

				event.relative.x

				* CAMERA_SENSITIVITY
			)

			camera_pitch += (

				event.relative.y

				* CAMERA_SENSITIVITY
			)

			camera_yaw = fposmod(

				camera_yaw,

				TAU
			)

			camera_pitch = clampf(

				camera_pitch,

				deg_to_rad(
					CAMERA_MIN_PITCH
				),

				deg_to_rad(
					CAMERA_MAX_PITCH
				)
			)

		return


	# --------------------------------------
	# TRACKPAD : DEFILEMENT
	# --------------------------------------

	if event is InputEventPanGesture:

		change_zoom(

			event.delta.y

			* TRACKPAD_ZOOM_SPEED
		)

		last_zoom_event = "Trackpad pan"

		return


	# --------------------------------------
	# TRACKPAD : PINCEMENT
	# --------------------------------------

	if event is InputEventMagnifyGesture:

		if event.factor > 0.0:

			camera_zoom_target /= pow(

				event.factor,

				TRACKPAD_PINCH_SPEED
			)

			camera_zoom_target = clampf(

				camera_zoom_target,

				CAMERA_MIN_SIZE,

				CAMERA_MAX_SIZE
			)

			last_zoom_event = \
                "Trackpad pinch"

		return


	# --------------------------------------
	# BOUTONS DE SOURIS
	# --------------------------------------

	if event is InputEventMouseButton:

		if not event.pressed:

			return

		var factor: float = event.factor

		if factor <= 0.0:

			factor = 1.0

		match event.button_index:

			MOUSE_BUTTON_LEFT:

				Input.mouse_mode = \
					Input.MOUSE_MODE_CAPTURED

			MOUSE_BUTTON_WHEEL_UP:

				change_zoom(

					-CAMERA_ZOOM_SPEED

					* factor
				)

				last_zoom_event = \
                    "Molette haut"

			MOUSE_BUTTON_WHEEL_DOWN:

				change_zoom(

					CAMERA_ZOOM_SPEED

					* factor
				)

				last_zoom_event = \
                    "Molette bas"


# ==========================================
# LIBERATION DE LA SOURIS
# ==========================================

func release_mouse() -> void:

	Input.mouse_mode = \
		Input.MOUSE_MODE_VISIBLE


# ==========================================
# PERTE DU FOCUS
# ==========================================

func _notification(
	what: int
) -> void:

	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:

		release_mouse()


# Performance monitor: CPU wall-clock timings, sampled every second.
var perf_panel: PanelContainer
var perf_label: Label
var perf_elapsed: float = 0.0
var perf_frames: int = 0
var perf_stats: Dictionary = {}
var perf_intervals: Array[float] = []
var perf_last_frame_usec: int = 0

func perf_record(label: String, usec: int) -> void:
	var entry: Vector3 = perf_stats.get(label, Vector3.ZERO)
	entry.x += float(usec)
	entry.y = maxf(entry.y, float(usec))
	entry.z += 1.0
	perf_stats[label] = entry

func perf_get_sections(map, pivot: Vector4, angle: float, anchor: Vector3) -> Dictionary:
	var start: int = Time.get_ticks_usec()
	var result: Dictionary = render_window.get_sections(map, pivot, angle, anchor)
	perf_record("Sections 4D", Time.get_ticks_usec() - start)
	return result

func perf_update_sections(sections: Dictionary, collisions: bool) -> void:
	var start: int = Time.get_ticks_usec()
	renderer.greedy_orientation = transform4d.orientation
	renderer.update_sections(sections, collisions)
	perf_record("Rendu + collisions", Time.get_ticks_usec() - start)

func perf_create_panel(canvas: CanvasLayer) -> void:
	perf_panel = PanelContainer.new()
	perf_panel.position = Vector2(20, 20)
	perf_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.045, 0.06, 0.94)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	perf_panel.add_theme_stylebox_override("panel", style)
	canvas.add_child(perf_panel)
	perf_label = Label.new()
	perf_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	perf_label.add_theme_font_size_override("font_size", 15)
	perf_panel.add_child(perf_label)
	perf_label.text = "BABEL PERFORMANCE — mesure en cours"
	perf_panel.hide()

func perf_tick(delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	benchmark_tick(now)
	if perf_last_frame_usec > 0:
		perf_intervals.append(float(now - perf_last_frame_usec) / 1000.0)
		if perf_intervals.size() > 300:
			perf_intervals.pop_front()
	perf_last_frame_usec = now
	perf_elapsed += delta
	perf_frames += 1
	if perf_elapsed < 1.0:
		return
	var fps: float = Performance.get_monitor(Performance.TIME_FPS)
	var lines := PackedStringArray()
	lines.append("BABEL " + VERSION + " — PERFORMANCE [F3]")
	lines.append("F4 : %s | candidats GPU : %d" % ["HYBRIDE" if hybrid_enabled else "CPU", hybrid_mesh.cells.size() if is_instance_valid(hybrid_mesh) else 0])
	lines.append("Rayon %d | U - / I + | O mesure | P effacer" % render_window.window_radius)
	lines.append_array(benchmark_lines())
	lines.append("FPS %.0f | Intervalle moyen %.2f ms" % [fps, 1000.0 * perf_elapsed / maxf(1.0, float(perf_frames))])
	if not perf_intervals.is_empty():
		var ordered: Array[float] = perf_intervals.duplicate()
		ordered.sort()
		var tail_count: int = maxi(1, ceili(float(ordered.size()) * 0.01))
		var tail_sum: float = 0.0
		for i in range(ordered.size() - tail_count, ordered.size()):
			tail_sum += ordered[i]
		var slow: int = 0
		var very_slow: int = 0
		for ms in ordered:
			if ms > 16.67:
				slow += 1
			if ms > 33.33:
				very_slow += 1
		lines.append("Max %.2f ms | 1%% low %.1f FPS" % [ordered.back(), 1000.0 * tail_count / maxf(tail_sum, 0.001)])
		lines.append("300 images max : >16.67 ms %d | >33.33 ms %d" % [slow, very_slow])
	lines.append("Tiles %d | Pool %d | Cache %d" % [renderer.get_active_count(), renderer.get_pool_count(), renderer.get_cache_count()])
	lines.append("Draw calls %.0f | Primitives %.0f" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	lines.append("VRAM rapportee %.1f Mio" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
	lines.append("Mesures : moyenne/appel | max | appels")
	for key in ["Sections 4D", "Rendu + collisions", "Fenetre totale", "Rotation totale", "Workers rotation (latence)", "Upload rotation (budget)", "Intervalle sections 4D", "Preparation GPU", "Preparation rotation (latence)", "Eclairage", "Transparence tiles", "Props + lumiere PNJ"]:
		var entry: Vector3 = perf_stats.get(key, Vector3.ZERO)
		if entry.z > 0.0:
			lines.append("%s : %.2f | %.2f ms | %d" % [key, entry.x / entry.z / 1000.0, entry.y / 1000.0, int(entry.z)])
		else:
			lines.append("%s : —" % key)
	lines.append("Chunks %d | Reconstructions %d" % [renderer.chunks.size(), renderer.chunk_builds])
	if not rotating:
		var greedy: Vector2i = renderer.get_greedy_stats()
		var reduction: float = 100.0 * (1.0 - float(greedy.y) / float(maxi(greedy.x, 1))) if greedy.x > 0 else 0.0
		lines.append("Greedy cubes : %d -> %d triangles | -%.1f%%" % [greedy.x * 2, greedy.y * 2, reduction])
	else:
		lines.append("Greedy : suspendu pendant rotation")
	lines.append("Buffer arriere %d | Permutations %d | Upload %d/%d" % [renderer.rotation_back.size(), renderer.rotation_swaps, renderer.rotation_upload_cursor, renderer.rotation_upload_cells.size()])
	lines.append("Index faces : %.2f ms | Meshes cubes : %.2f ms" % [renderer.perf_index_usec / 1000.0, renderer.perf_cube_usec / 1000.0])
	lines.append("Chunks / seconde : %d | total %.2f ms | max %.2f ms" % [renderer.perf_chunk_count, renderer.perf_chunk_usec / 1000.0, renderer.perf_chunk_max_usec / 1000.0])
	lines.append("Index/meshes : cumuls sur la periode")
	if perf_panel.visible:
		perf_label.text = "\n".join(lines)
	perf_stats.clear()
	renderer.perf_index_usec = 0
	renderer.perf_cube_usec = 0
	renderer.perf_chunk_count = 0
	renderer.perf_chunk_usec = 0
	renderer.perf_chunk_max_usec = 0
	perf_elapsed = 0.0
	perf_frames = 0


# Mesures manuelles comparables : 2 s de chauffe, puis 10 s reelles.
var benchmark_started: int = 0
var benchmark_previous: int = 0
var benchmark_samples: Array[float] = []
var benchmark_results: Dictionary = {}
var benchmark_primitives: float = 0.0
var benchmark_draws: float = 0.0
var benchmark_vram: float = 0.0

func benchmark_cancel() -> void:
	benchmark_started = 0
	benchmark_previous = 0
	benchmark_samples.clear()

func change_render_radius(step: int) -> void:
	if rotating:
		status_message = "ATTENDRE FIN ROTATION"
		return
	var next_radius: int = clampi(render_window.window_radius + step, 10, 30)
	if next_radius == render_window.window_radius:
		return
	benchmark_cancel()
	sync_world_position()
	render_window.set_window_radius(next_radius)
	refresh_window()
	update_props(0.0)
	update_npcs(0.0, false)
	perf_intervals.clear()
	perf_stats.clear()
	perf_last_frame_usec = 0
	perf_elapsed = 0.0
	perf_frames = 0
	status_message = "RAYON %d" % next_radius

func benchmark_start() -> void:
	if rotating:
		return
	benchmark_cancel()
	benchmark_started = Time.get_ticks_usec()
	benchmark_primitives = 0.0
	benchmark_draws = 0.0
	benchmark_vram = 0.0
	perf_panel.show()
	info_label.hide()

func benchmark_clear() -> void:
	benchmark_cancel()
	benchmark_results.clear()

func benchmark_tick(now: int) -> void:
	if benchmark_started == 0:
		return
	if now - benchmark_started < 2000000:
		return
	if benchmark_previous == 0:
		benchmark_previous = now
		return
	benchmark_samples.append(float(now - benchmark_previous) / 1000.0)
	benchmark_previous = now
	benchmark_primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	benchmark_draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	benchmark_vram = maxf(benchmark_vram, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	if now - benchmark_started < 12000000:
		return
	benchmark_samples.sort()
	var count: int = benchmark_samples.size()
	var total: float = 0.0
	var tail: float = 0.0
	var tail_count: int = maxi(1, ceili(count * 0.01))
	for i in range(count):
		total += benchmark_samples[i]
		if i >= count - tail_count:
			tail += benchmark_samples[i]
	var mode: String = "GPU" if hybrid_enabled else "CPU"
	var key: String = "%02d %s" % [render_window.window_radius, mode]
	benchmark_results[key] = "%s : %.1f FPS | 1%% %.1f | max %.1f ms | prim %.0f | DC %.0f | VRAM %.1f" % [key, count * 1000.0 / maxf(total, 0.001), tail_count * 1000.0 / maxf(tail, 0.001), benchmark_samples.back(), benchmark_primitives / count, benchmark_draws / count, benchmark_vram]
	print("BABEL BENCHMARK ", benchmark_results[key])
	benchmark_cancel()

func benchmark_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	if benchmark_started != 0:
		var seconds: float = float(Time.get_ticks_usec() - benchmark_started) / 1000000.0
		lines.append("Benchmark : chauffe" if seconds < 2.0 else "Benchmark : %.1f / 10 s" % (seconds - 2.0))
	var keys: Array = benchmark_results.keys()
	keys.sort()
	for key in keys:
		lines.append(benchmark_results[key])
	return lines


const DEBUG_SPEEDS := [1,2,5,10,20]
var debug_time_index: int = 0
var debug_original_ticks: int = 60
var debug_original_steps: int = 8
var time_debug_panel: HBoxContainer
var time_debug_label: Label

func setup_time_debug() -> void:
	debug_original_ticks = Engine.physics_ticks_per_second
	debug_original_steps = Engine.max_physics_steps_per_frame
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	time_debug_panel = HBoxContainer.new()
	layer.add_child(time_debug_panel)
	time_debug_panel.position = Vector2(16,16)
	for i in range(DEBUG_SPEEDS.size()):
		var button := Button.new()
		button.text = "x%d" % DEBUG_SPEEDS[i]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(set_debug_time.bind(i))
		time_debug_panel.add_child(button)
	time_debug_label = Label.new()
	time_debug_panel.add_child(time_debug_label)
	time_debug_label.text = "DEBUG x1"
	time_debug_panel.hide()

func set_debug_time(index: int) -> void:
	debug_time_index = index
	var factor: int = DEBUG_SPEEDS[index]
	Engine.physics_ticks_per_second = debug_original_ticks * factor
	Engine.max_physics_steps_per_frame = maxi(debug_original_steps, factor*4)
	Engine.time_scale = float(factor)
	time_debug_label.text = "DEBUG x%d" % factor

func reset_debug_time() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = debug_original_ticks
	Engine.max_physics_steps_per_frame = debug_original_steps
