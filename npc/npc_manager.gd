
extends Node3D

const Visibility = preload("res://core4d/entity_visibility.gd")


# ==========================================
# MODULES
# ==========================================

const NPCScript = preload(
    "res://npc/npc4d.gd"
)

const Behavior = preload(
    "res://npc/npc_behavior.gd"
)

const Lighting = preload(
    "res://core4d/lighting4d.gd"
)


# ==========================================
# PARAMETRES
# ==========================================

const NPC_COUNT: int = 20

const SPAWN_RADIUS: int = 10
const SPAWN_W_RADIUS: int = 2

const NPC_SLICE_THICKNESS: float = 1.2

const SIMULATION_FREQUENCY: float = 30.0
const LIGHT_UPDATE_FREQUENCY: float = 10.0

const MAX_SPAWN_ATTEMPTS: int = 150

const RESPAWN_HEIGHT: float = -15.0

const MIN_NPC_DISTANCE: float = 0.8
const MIN_PLAYER_DISTANCE: float = 5.0

# Distance de chute avant reinitialisation
# dans le secteur d'origine.

const MAX_FALL_DISTANCE: float = 25.0


# ==========================================
# REPARTITION ARCHITECTURALE
# ==========================================

const SPAWN_ZONES = [

	{
		"name": "Les fondations",
		"center": Vector4(0.0, 1.35, 0.0, 0.0),
		"count": 5,
		"radius": 20
	},

	{
		"name": "Le puits",
		"center": Vector4(0.0, 19.35, -22.0, 0.0),
		"count": 4,
		"radius": 10
	},

	{
		"name": "La fracture",
		"center": Vector4(-20.0, 39.35, 0.0, 0.0),
		"count": 3,
		"radius": 10
	},

	{
		"name": "Les diagonales",
		"center": Vector4(0.0, 59.35, -10.0, 0.0),
		"count": 2,
		"radius": 10
	},

	{
		"name": "La cathedrale",
		"center": Vector4(0.0, 73.35, -22.0, 0.0),
		"count": 2,
		"radius": 8
	},

	{
		"name": "Les strates",
		"center": Vector4(0.0, 91.35, -12.0, 0.0),
		"count": 1,
		"radius": 8
	},

	{
		"name": "Le labyrinthe",
		"center": Vector4(0.0, 109.35, 0.0, 0.0),
		"count": 1,
		"radius": 12
	},

	{
		"name": "L'inversion",
		"center": Vector4(0.0, 129.35, 0.0, 0.0),
		"count": 1,
		"radius": 10
	},

	{
		"name": "Le seuil",
		"center": Vector4(0.0, 151.35, 0.0, 0.0),
		"count": 1,
		"radius": 8
	}
]


# ==========================================
# ETAT
# ==========================================

var npcs: Array[Node3D] = []

var tilemap

var player_spawn := Vector4.ZERO

var simulation_elapsed: float = 0.0
var light_elapsed: float = 0.0

var visible_count: int = 0


# ==========================================
# INITIALISATION
# ==========================================

func initialize(
	target_tilemap,
	center: Vector4,
	world_zones: Variant = null
) -> void:

	tilemap = target_tilemap
	player_spawn = center

	clear_population()

	print("")
	print("=== POPULATION BABEL ===")

	var source: Array = SPAWN_ZONES if world_zones == null else world_zones
	var expected_count: int = 0
	for zone in source:

		var zone_name: String = zone["name"]
		var zone_count: int = zone["count"]
		expected_count += zone_count

		var spawned: int = 0

		for i in range(zone_count):

			if spawn_npc_in_zone(zone, i):

				spawned += 1

		print(
			zone_name,
			" : ",
			spawned,
			" / ",
			zone_count,
			" PNJ"
		)

	print("PNJ refuses : ",expected_count-npcs.size())
	print(
		"Population totale : ",
		npcs.size(),
		" / ",
		expected_count
	)


# ==========================================
# NETTOYAGE
# ==========================================

func clear_population() -> void:

	for npc in npcs:

		if is_instance_valid(npc):

			npc.queue_free()

	npcs.clear()

	visible_count = 0

	simulation_elapsed = 0.0
	light_elapsed = 0.0


# ==========================================
# CREATION D'UN PNJ
# ==========================================

func spawn_npc_in_zone(
	zone: Dictionary,
	index: int
) -> bool:

	var center: Vector4 = zone["center"]

	var radius: int = zone["radius"]

	var preferred_w: float = center.w

	# Alterne les PNJ visibles dans
	# la tranche principale et ceux
	# presents dans les tranches voisines.

	if index % 2 != 0:

		preferred_w += float(
			randi_range(
				-SPAWN_W_RADIUS,
				SPAWN_W_RADIUS
			)
		)

	var manual: bool = zone.get("placement", "procedural") == "manual"
	var spawn_position: Vector4 = center if manual else find_spawn(center,preferred_w,radius)
	if manual and not Behavior.can_occupy(tilemap,center):
		push_warning("PNJ manuel dans une cellule occupee, conserve : %s" % str(center))

	# Seconde tentative dans W = 0.

	if spawn_position == Vector4.INF:

		spawn_position = find_spawn(
			center,
			center.w,
			radius
		)

	if spawn_position == Vector4.INF:

		push_warning(
			"Aucun spawn disponible : "
			+ str(zone["name"])
		)

		return false

	var npc = NPCScript.new()

	npc.name = "NPC_" + str(npcs.size() + 1)

	npc.world_position4d = spawn_position
	npc.kind = int(zone.get("type",0))

	# Memorisation du secteur d'origine.

	npc.set_meta("manual_placement",manual)
	npc.set_meta(
		"home_position",
		spawn_position
	)

	npc.set_meta(
		"home_center",
		center
	)

	npc.set_meta(
		"home_radius",
		radius
	)

	npc.set_meta(
		"home_zone",
		zone["name"]
	)

	add_child(npc)

	Behavior.initialize(npc)

	npc.visible = false

	npcs.append(npc)

	return true


# ==========================================
# RECHERCHE D'UNE POSITION LIBRE
# ==========================================

func find_spawn(
	center: Vector4,
	preferred_w: float,
	radius: int = SPAWN_RADIUS,
	ignored_npc: Node3D = null
) -> Vector4:

	for attempt in range(MAX_SPAWN_ATTEMPTS):

		var x: float = (
			center.x
			+ float(randi_range(-radius, radius))
		)

		var z: float = (
			center.z
			+ float(randi_range(-radius, radius))
		)

		var candidate := Vector4(
			x,
			center.y,
			z,
			preferred_w
		)

		# Evite les volumes occupes.

		if not Behavior.can_occupy(
			tilemap,
			candidate
		):

			continue

		# Verifie la presence d'un sol.

		if not Behavior.has_ground(
			tilemap,
			candidate
		):

			continue

		# Evite la zone de depart du joueur.

		if candidate.distance_to(
			player_spawn
		) < MIN_PLAYER_DISTANCE:

			continue

		# Evite la superposition des PNJ.

		if not is_spawn_separated(
			candidate,
			ignored_npc
		):

			continue

		return candidate

	return Vector4.INF


func is_spawn_separated(
	candidate: Vector4,
	ignored_npc: Node3D = null
) -> bool:

	for npc in npcs:

		if npc == ignored_npc:

			continue

		if candidate.distance_to(
			npc.world_position4d
		) < MIN_NPC_DISTANCE:

			return false

	return true


# ==========================================
# REAPPARITION
# ==========================================

func respawn_npc(npc) -> void:

	var home_position: Vector4 = npc.get_meta(
		"home_position",
		player_spawn
	)

	var home_center: Vector4 = npc.get_meta(
		"home_center",
		home_position
	)

	var home_radius: int = npc.get_meta(
		"home_radius",
		SPAWN_RADIUS
	)

	var new_position: Vector4 = home_position if npc.get_meta("manual_placement",false) else find_spawn(home_center,home_position.w,home_radius,npc)

	if new_position == Vector4.INF:

		new_position = home_position

	npc.world_position4d = new_position

	npc.vertical_velocity = 0.0

	Behavior.initialize(npc)


# ==========================================
# SIMULATION
# ==========================================

func update_simulation(
	delta: float,
	rotating: bool
) -> void:

	if rotating:

		return

	simulation_elapsed += delta

	var interval: float = (
		1.0 / SIMULATION_FREQUENCY
	)

	if simulation_elapsed < interval:

		return

	var simulation_delta: float = minf(
		simulation_elapsed,
		0.1
	)

	simulation_elapsed = 0.0

	for npc in npcs:

		Behavior.update(
			npc,
			tilemap,
			simulation_delta
		)

		var home_position: Vector4 = npc.get_meta(
			"home_position",
			player_spawn
		)

		var fall_limit: float = maxf(
			RESPAWN_HEIGHT,
			home_position.y - MAX_FALL_DISTANCE
		)

		if npc.world_position4d.y < fall_limit:

			respawn_npc(npc)


# ==========================================
# PROJECTION 4D -> 3D
# ==========================================

func update_projection(
	delta: float,
	player_position4d: Vector4,
	player_position3d: Vector3,
	visual_angle: float,
	window_radius: int,
	_rotating: bool
) -> void:

	var angle: float = deg_to_rad(
		visual_angle
	)

	var c: float = cos(angle)
	var s: float = sin(angle)

	visible_count = 0

	light_elapsed += delta

	var update_light: bool = (
		light_elapsed
		>= 1.0 / LIGHT_UPDATE_FREQUENCY
	)

	if update_light:

		light_elapsed = 0.0

	var light_position: Vector4 = (
		Lighting.get_light_position(
			player_position4d
		)
	)

	var radius: float = (
		float(window_radius) + 0.5
	)

	for npc in npcs:

		var relative: Vector4 = (
			npc.world_position4d
			- player_position4d
		)

		# Rotation dans le plan XW.

		var local_x: float = (
			relative.x * c
			+ relative.w * s
		)

		var local_w: float = (
			-relative.x * s
			+ relative.w * c
		)

		# Verifie si le PNJ appartient
		# a la tranche visible.

		var inside_slice: bool = (
			absf(local_w)
			<= NPC_SLICE_THICKNESS * 0.5
		)

		# Verifie la fenetre glissante.

		var inside_window: bool = (
			absf(local_x) <= radius
			and absf(relative.y) <= radius
			and absf(relative.z) <= radius
		)

		var should_be_visible: bool = (
			inside_slice
			and inside_window
		)

		var was_visible: bool = npc.visible

		var coverage: float = Visibility.update(npc, should_be_visible, delta)

		if not npc.visible:

			continue

		visible_count += 1

		npc.position = (
			player_position3d
			+ Vector3(
				local_x,
				relative.y,
				relative.z
			)
		)

		# Orientation du PNJ.

		var direction4d: Vector4 = (
			npc.direction4d
		)

		var direction3d := Vector3(
			direction4d.x * c
			+ direction4d.w * s,
			direction4d.y,
			direction4d.z
		)

		npc.update_facing(
			direction3d,
			delta
		)

		# Eclairage 4D.

		if update_light or not was_visible:

			var difference: Vector4 = (
				npc.world_position4d
				- light_position
			)

			var distance: float = (
				difference.length()
			)

			var brightness: float = 0.0

			if distance < Lighting.LIGHT_RANGE:

				brightness = (
					1.0
					- distance / Lighting.LIGHT_RANGE
				)

				brightness = pow(
					brightness,
					Lighting.LIGHT_ATTENUATION
				)

				brightness *= Lighting.LIGHT_POWER

				brightness = clampf(
					brightness,
					0.0,
					1.0
				)

			npc.update_light(brightness)

		Visibility.apply(npc, coverage)


# ==========================================
# STATISTIQUES
# ==========================================

func get_total_count() -> int:

	return npcs.size()


func get_visible_count() -> int:

	return visible_count
