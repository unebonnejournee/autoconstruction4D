
extends Node3D

const Visibility = preload("res://core4d/entity_visibility.gd")


# ==========================================
# MODULES
# ==========================================

const Library = preload(
    "res://props/prop_library.gd"
)

const Placements = preload(
    "res://props/prop_placements.gd"
)


# ==========================================
# MODES LUMINEUX
# ==========================================

enum LightMode {
	STRICT,
	FULL_4D
}

const DEFAULT_LIGHT_MODE: int = LightMode.STRICT

var light_mode: int = DEFAULT_LIGHT_MODE


# ==========================================
# PARAMETRES
# ==========================================

const MAX_LIGHTS: int = 8

const SLICE_THICKNESS: float = 1.0

const LIGHT_UPDATE_FREQUENCY: float = 10.0

const POSITION_EPSILON: float = 0.001

const MOUNT_GAP: float = 0.002

const MIN_PROP_DISTANCE: float = 0.8

const NORMAL_EPSILON: float = 0.0001

const SOLID_TILE: int = 1


# ==========================================
# ETAT
# ==========================================

var props: Array[Dictionary] = []

var tilemap

var visible_count: int = 0

var active_light_count: int = 0

var rejected_count: int = 0

var light_elapsed: float = 0.0

var force_refresh: bool = true

var light_positions := PackedVector4Array()

var light_colors := PackedVector4Array()

var active_sources: Array[Dictionary] = []


# ==========================================
# INITIALISATION
# ==========================================

func initialize(target_tilemap, world_placements: Variant = null) -> void:

	tilemap = target_tilemap

	light_positions.resize(MAX_LIGHTS)
	light_colors.resize(MAX_LIGHTS)

	rejected_count = 0

	var source: Array = Placements.get_placements() if world_placements == null else world_placements
	for data in source:

		if data.get("placement", "procedural") == "manual":
			add_manual_prop(data)
			continue
		var before: int = props.size()
		add_prop(
			data["position"],
			data["type"],
			data["orientation"],
			data["search_radius"]
		)

		if props.size() == before:
			push_warning("Prop procedural refuse : %s (support libre introuvable ou type invalide)" % str(data["position"]))
	print("")
	print("=== PROPS BABEL ===")
	print("Demandes : ", source.size())
	print("Props crees : ", props.size())
	print("Placements refuses : ", rejected_count)
	print("Mode : ", get_light_mode_name())


# ==========================================
# MODE D'ECLAIRAGE
# ==========================================

func toggle_light_mode() -> void:

	if light_mode == LightMode.STRICT:

		light_mode = LightMode.FULL_4D

	else:

		light_mode = LightMode.STRICT

	force_refresh = true


func get_light_mode_name() -> String:

	if light_mode == LightMode.STRICT:

		return "STRICT"

	return "4D INTEGRAL"


# ==========================================
# OUTILS DE COORDONNEES
# ==========================================

func get_cell(p: Vector4) -> Vector4i:

	return Vector4i(
		floori(p.x + 0.5),
		floori(p.y + 0.5),
		floori(p.z + 0.5),
		floori(p.w + 0.5)
	)


func cell_to_vector(cell: Vector4i) -> Vector4:

	return Vector4(
		float(cell.x),
		float(cell.y),
		float(cell.z),
		float(cell.w)
	)


func is_full_cube(cell: Vector4i) -> bool:

	if tilemap.get_tile(cell) != SOLID_TILE:

		return false

	# Les cubes avec geometrie personnalisee
	# sont ignores par prudence.

	return not tilemap.custom_geometry.has(cell)


# ==========================================
# VERIFICATION DU VOLUME LIBRE
# ==========================================

func is_position_free(
	p: Vector4,
	size: Vector4
) -> bool:

	var half: Vector4 = size * 0.5

	var min_x: int = floori(
		p.x - half.x + 0.5 + POSITION_EPSILON
	)

	var max_x: int = floori(
		p.x + half.x + 0.5 - POSITION_EPSILON
	)

	var min_y: int = floori(
		p.y - half.y + 0.5 + POSITION_EPSILON
	)

	var max_y: int = floori(
		p.y + half.y + 0.5 - POSITION_EPSILON
	)

	var min_z: int = floori(
		p.z - half.z + 0.5 + POSITION_EPSILON
	)

	var max_z: int = floori(
		p.z + half.z + 0.5 - POSITION_EPSILON
	)

	var min_w: int = floori(
		p.w - half.w + 0.5 + POSITION_EPSILON
	)

	var max_w: int = floori(
		p.w + half.w + 0.5 - POSITION_EPSILON
	)

	for x in range(min_x, max_x + 1):
		for y in range(min_y, max_y + 1):
			for z in range(min_z, max_z + 1):
				for w in range(min_w, max_w + 1):

					if tilemap.has_tile(
						Vector4i(x, y, z, w)
					):

						return false

	return true


func is_separated(p: Vector4) -> bool:

	for prop in props:

		var other: Vector4 = prop["position4d"]

		if p.distance_to(other) < MIN_PROP_DISTANCE:

			return false

	return true


# ==========================================
# DIMENSIONS SELON LA FIXATION
# ==========================================

func get_wall_size(
	size: Vector3,
	normal: Vector4
) -> Vector4:

	if absf(normal.x) > 0.5:

		return Vector4(
			size.z,
			size.y,
			size.x,
			1.0
		)

	if absf(normal.w) > 0.5:

		return Vector4(
			1.0,
			size.y,
			size.x,
			size.z
		)

	return Vector4(
		size.x,
		size.y,
		size.z,
		1.0
	)


# ==========================================
# RECHERCHE D'UN SUPPORT AU SOL
# ==========================================

func find_floor_mount(
	desired: Vector4,
	size: Vector3,
	radius: int
) -> Dictionary:

	var origin: Vector4i = get_cell(desired)

	var best: Dictionary = {}

	var best_distance: float = INF

	var volume_size := Vector4(
		size.x,
		size.y,
		size.z,
		1.0
	)

	for dx in range(-radius, radius + 1):

		for dz in range(-radius, radius + 1):

			for dy in range(-radius, radius + 1):

				var support := Vector4i(
					origin.x + dx,
					origin.y + dy,
					origin.z + dz,
					origin.w
				)

				if not is_full_cube(support):

					continue

				var p: Vector4 = cell_to_vector(support)

				p.y += 0.5 + size.y * 0.5 + MOUNT_GAP

				var distance: float = \
					p.distance_squared_to(desired)

				if distance >= best_distance:

					continue

				if not is_position_free(p, volume_size):

					continue

				if not is_separated(p):

					continue

				best_distance = distance

				best = {
					"position": p,
					"normal": Vector4.ZERO,
					"support": support
				}

	return best


# ==========================================
# RECHERCHE D'UN SUPPORT MURAL
# ==========================================

func find_wall_mount(
	desired: Vector4,
	size: Vector3,
	radius: int
) -> Dictionary:

	var origin: Vector4i = get_cell(desired)

	var best: Dictionary = {}

	var best_distance: float = INF

	# Normales possibles dans X, Z et W.
	# Y reste l'axe vertical.

	var normals: Array[Vector4] = [
		Vector4(1, 0, 0, 0),
		Vector4(-1, 0, 0, 0),
		Vector4(0, 0, 1, 0),
		Vector4(0, 0, -1, 0),
		Vector4(0, 0, 0, 1),
		Vector4(0, 0, 0, -1)
	]

	for dx in range(-radius, radius + 1):

		for dz in range(-radius, radius + 1):

			for dy in range(-radius, radius + 1):

				# Recherche locale dans W.

				for dw in range(-1, 2):

					var support := Vector4i(
						origin.x + dx,
						origin.y + dy,
						origin.z + dz,
						origin.w + dw
					)

					if not is_full_cube(support):

						continue

					var support_center: Vector4 = \
						cell_to_vector(support)

					for normal in normals:

						var p: Vector4 = (

							support_center

							+ normal * (
								0.5
								+ size.z * 0.5
								+ MOUNT_GAP
							)
						)

						var distance: float = \
							p.distance_squared_to(desired)

						if distance >= best_distance:

							continue

						var volume_size: Vector4 = \
							get_wall_size(size, normal)

						if not is_position_free(
							p,
							volume_size
						):

							continue

						if not is_separated(p):

							continue

						best_distance = distance

						best = {
							"position": p,
							"normal": normal,
							"support": support
						}

	return best


# ==========================================
# AJOUT D'UN PROP
# ==========================================

func add_prop(
	desired_position: Vector4,
	prop_type: int,
	orientation: int = 0,
	search_radius: int = 4
) -> void:

	var definition: Dictionary = \
		Library.get_definition(prop_type)

	if definition.is_empty():

		rejected_count += 1
		return

	var size: Vector3 = definition["size"]

	var mount: Dictionary = {}

	if definition["mount"] == Library.MountType.FLOOR:

		mount = find_floor_mount(
			desired_position,
			size,
			search_radius
		)

	else:

		mount = find_wall_mount(
			desired_position,
			size,
			search_radius
		)

	if mount.is_empty():

		rejected_count += 1
		return

	register_prop(prop_type, orientation, definition, mount, false)

func add_manual_prop(data: Dictionary) -> void:
	var prop_type: int = data["type"]
	var definition: Dictionary = Library.get_definition(prop_type)
	if definition.is_empty():
		rejected_count += 1
		push_warning("Prop manuel : type inconnu")
		return
	var anchor: Vector4 = data["position"]
	var normal: Vector4 = data["normal"]
	var support: Vector4i = data["support"]
	var size: Vector3 = definition["size"]
	var floor_mount: bool = definition["mount"] == Library.MountType.FLOOR
	var center: Vector4 = anchor + normal * ((size.y if floor_mount else size.z) * 0.5 + MOUNT_GAP)
	if not tilemap.has_tile(support):
		push_warning("Prop manuel sans support, conserve : %s" % str(anchor))
	register_prop(prop_type, int(data["orientation"]), definition, {"position":center,"normal":Vector4.ZERO if floor_mount else normal,"support":support}, true)
	props[-1]["anchor4d"] = anchor

func register_prop(prop_type: int, orientation: int, definition: Dictionary, mount: Dictionary, manual: bool) -> void:
	var root: Node3D = Library.create_prop(prop_type)

	root.name = (
		definition["name"]
		+ "_"
		+ str(props.size())
	)

	root.visible = false

	add_child(root)

	props.append({
		"id": props.size(),
		"manual": manual,
		"type": prop_type,
		"position4d": mount["position"],
		"normal4d": mount["normal"],
		"support": mount["support"],
		"orientation": posmod(orientation, 4),
		"definition": definition,
		"node": root
	})


# ==========================================
# PROJECTION D'UN VECTEUR 4D
# ==========================================

func project_vector(
	v: Vector4,
	c: float,
	s: float
) -> Vector3:

	return Vector3(
		v.x * c + v.w * s,
		v.y,
		v.z
	)


# ==========================================
# ORIENTATION DU MODELE
# ==========================================

func update_orientation(
	prop: Dictionary,
	c: float,
	s: float
) -> void:

	var node: Node3D = prop["node"]

	var normal4d: Vector4 = prop["normal4d"]

	# BALISE : projection de sa direction
	# horizontale de reference.

	if normal4d.length_squared() < NORMAL_EPSILON:

		var turns: int = prop["orientation"]

		var angle: float = deg_to_rad(
			float(turns * 90)
		)

		var forward4d := Vector4(
			sin(angle),
			0.0,
			cos(angle),
			0.0
		)

		var forward3d: Vector3 = project_vector(
			forward4d,
			c,
			s
		)

		if forward3d.length_squared() > NORMAL_EPSILON:

			node.rotation.y = atan2(
				forward3d.x,
				forward3d.z
			)

		return

	# LUMINAIRES : orientation suivant
	# la normale du mur.

	var normal3d: Vector3 = project_vector(
		normal4d,
		c,
		s
	)

	if normal3d.length_squared() > NORMAL_EPSILON:

		node.rotation = Vector3(0.0, atan2(normal3d.x,normal3d.z),0.0)
		if prop.get("manual",false):
			node.rotate_object_local(Vector3.BACK,float(prop["orientation"])*PI/2.0)


# ==========================================
# VISIBILITE DIMENSIONNELLE
# ==========================================

func is_inside_slice(
	prop: Dictionary,
	local_w: float,
	c: float,
	s: float
) -> bool:

	var definition: Dictionary = prop["definition"]

	var normal: Vector4 = prop["normal4d"]

	var size: Vector3 = definition["size"]

	var volume_size := Vector4(
		size.x,
		size.y,
		size.z,
		SLICE_THICKNESS
	)

	if normal.length_squared() > NORMAL_EPSILON:

		volume_size = get_wall_size(
			size,
			normal
		)

	var hidden_half: float = 0.5 * (
		absf(s) * volume_size.x
		+ absf(c) * volume_size.w
	)

	return absf(local_w) <= hidden_half


# ==========================================
# PROJECTION GENERALE
# ==========================================

func update_projection(
	delta: float,
	player4d: Vector4,
	player3d: Vector3,
	visual_angle: float,
	window_radius: int,
	renderer,
	rotating: bool,
	cut_active: bool = false,
	cut_height: float = 0.0
) -> void:

	var angle: float = deg_to_rad(visual_angle)

	var c: float = cos(angle)
	var s: float = sin(angle)

	var radius: float = float(window_radius) + 0.5

	visible_count = 0

	light_elapsed += delta

	var refresh_lights: bool = (

		force_refresh

		or rotating

		or delta == 0.0

		or light_elapsed >= (
			1.0 / LIGHT_UPDATE_FREQUENCY
		)
	)

	var candidates: Array[Dictionary] = []

	for prop in props:

		var position4d: Vector4 = prop["position4d"]

		var relative: Vector4 = position4d - player4d

		var local_x: float = (
			relative.x * c + relative.w * s
		)

		var local_w: float = (
			-relative.x * s + relative.w * c
		)

		var projected: Vector3 = (

			player3d

			+ Vector3(
				local_x,
				relative.y,
				relative.z
			)
		)

		var definition: Dictionary = prop["definition"]

		var size: Vector3 = definition["size"]

		var node: Node3D = prop["node"]

		var inside_window: bool = (

			absf(local_x) <= radius

			and absf(relative.y) <= radius

			and absf(relative.z) <= radius
		)

		var inside_slice: bool = is_inside_slice(
			prop,
			local_w,
			c,
			s
		)

		var hidden_by_cut: bool = (

			cut_active

			and projected.y + size.y * 0.5
				<= cut_height
		)

		var should_be_visible: bool = (

			inside_window

			and inside_slice

			and not hidden_by_cut
		)

		var previous: float = node.get_meta("visibility_progress", 0.0)
		var coverage: float = Visibility.update(node, should_be_visible, delta)
		if previous != float(node.get_meta("visibility_progress", 0.0)):
			force_refresh = true
		if node.visible:
			node.position = projected
			update_orientation(prop, c, s)
			visible_count += 1
		if not definition.get("light_enabled", false):
			continue
		var source_range: float = definition["range"]
		var reach: float = radius + source_range
		var eligible: bool = absf(local_w) < source_range and absf(local_x) <= reach and absf(relative.y) <= reach and absf(relative.z) <= reach
		var light_coverage: float = coverage
		if light_mode == LightMode.STRICT:
			if not eligible or coverage <= 0.0:
				continue
		else:
			# Integral mode deliberately illuminates from outside the visible slice.
			var old_light: float = prop.get("light_progress", 0.0)
			var new_light: float = Visibility.advance(old_light, eligible and not hidden_by_cut, delta)
			prop["light_progress"] = new_light
			if old_light != new_light:
				force_refresh = true
			light_coverage = Visibility.eased(new_light)
			if light_coverage <= 0.0:
				continue

		candidates.append({
			"id": prop["id"],
			"position": projected,
			"position4d": position4d,
			"hidden": local_w,
			"color": definition["color"],
			"range": source_range,
			"power": float(definition["power"]) * light_coverage,
			"distance": relative.length_squared()
		})

	if refresh_lights or force_refresh:

		light_elapsed = 0.0

		force_refresh = false

		update_lights(
			candidates,
			renderer
		)


# ==========================================
# TRANSMISSION AU SHADER
# ==========================================

func update_lights(
	candidates: Array[Dictionary],
	renderer
) -> void:

	candidates.sort_custom(

		func(a: Dictionary, b: Dictionary) -> bool:

			return a["distance"] < b["distance"]
	)

	active_sources.clear()

	active_light_count = mini(
		candidates.size(),
		MAX_LIGHTS
	)

	for i in range(MAX_LIGHTS):

		light_positions[i] = Vector4.ZERO

		light_colors[i] = Vector4.ZERO

		if i >= active_light_count:

			continue

		var source_data: Dictionary = candidates[i]

		active_sources.append(source_data)

		var p: Vector3 = source_data["position"]

		var color: Color = source_data["color"]

		var power: float = source_data["power"]

		light_positions[i] = Vector4(
			p.x,
			p.y,
			p.z,
			source_data["hidden"]
		)

		light_colors[i] = Vector4(
			color.r * power,
			color.g * power,
			color.b * power,
			source_data["range"]
		)

	for material in renderer.materials:

		material.set_shader_parameter(
			"prop_light_count",
			active_light_count
		)

		material.set_shader_parameter(
			"prop_light_positions",
			light_positions
		)

		material.set_shader_parameter(
			"prop_light_colors",
			light_colors
		)


# ==========================================
# ECLAIRAGE D'UN POINT 4D
# ==========================================

func sample_light(position4d: Vector4) -> Color:

	var result := Color(0.0, 0.0, 0.0, 1.0)

	for source_data in active_sources:

		var source_position: Vector4 = \
			source_data["position4d"]

		var source_range: float = source_data["range"]

		var distance: float = position4d.distance_to(
			source_position
		)

		if distance >= source_range:

			continue

		var attenuation: float = pow(
			maxf(
				1.0 - distance / source_range,
				0.0
			),
			1.5
		)

		var color: Color = source_data["color"]

		var power: float = source_data["power"]

		result.r += color.r * attenuation * power

		result.g += color.g * attenuation * power

		result.b += color.b * attenuation * power

	return result


# ==========================================
# ECLAIRAGE DES PNJ
# ==========================================

func update_npc_lighting(
	npc_manager,
	player4d: Vector4
) -> void:

	if not is_instance_valid(npc_manager):

		return

	for npc in npc_manager.npcs:

		if not is_instance_valid(npc):

			continue

		if not npc.visible:

			continue

		if npc.has_method("update_combined_light"):

			npc.update_combined_light(
				player4d,
				sample_light(npc.world_position4d)
			)
			Visibility.apply(npc, Visibility.eased(float(npc.get_meta("visibility_progress", 0.0))))


# ==========================================
# STATISTIQUES
# ==========================================

func get_total_count() -> int:

	return props.size()


func get_visible_count() -> int:

	return visible_count


func get_light_count() -> int:

	return active_light_count


func get_rejected_count() -> int:

	return rejected_count


const OcclusionBeam = preload("res://core4d/occlusion_beam.gd")

func update_occlusion(enabled: bool, camera_position: Vector3, target: Vector3) -> void:
	for prop in props:
		var root: Node3D = prop["node"]
		if not root.visible:
			continue
		var step: int = OcclusionBeam.opacity_step(root.global_position, camera_position, target, enabled)
		var coverage: float = Visibility.eased(float(root.get_meta("visibility_progress", 0.0)))
		Visibility.apply(root, coverage * OcclusionBeam.opacity(step))
