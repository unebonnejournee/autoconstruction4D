
extends RefCounted


# ==========================================
# MODES
# ==========================================

enum PlacementMode {
	AUTO,
	GRID,
	FACE
}


# ==========================================
# PARAMETRES
# ==========================================

const EPSILON: float = 0.00001

const MAX_RAY_DISTANCE: float = 10000.0


# ==========================================
# RAYON DE SELECTION
# ==========================================

func get_ray(
	camera: Camera3D,
	mouse_position: Vector2
) -> Dictionary:

	return {
		"origin": camera.project_ray_origin(
			mouse_position
		),
		"direction": camera.project_ray_normal(
			mouse_position
		)
	}


# ==========================================
# INTERSECTION AVEC LA GRILLE
# ==========================================

func intersect_grid(
	ray_origin: Vector3,
	ray_direction: Vector3,
	construction_y: int,
	slice_w: int
) -> Dictionary:

	if absf(ray_direction.y) < EPSILON:

		return {"valid": false}

	var plane_y: float = (
		float(construction_y) - 0.5
	)

	var distance: float = (
		plane_y - ray_origin.y
	) / ray_direction.y

	if distance < 0.0:

		return {"valid": false}

	if distance > MAX_RAY_DISTANCE:

		return {"valid": false}

	var hit: Vector3 = (
		ray_origin + ray_direction * distance
	)

	var cell := Vector4i(
		floori(hit.x + 0.5),
		construction_y,
		floori(hit.z + 0.5),
		slice_w
	)

	return {
		"valid": true,
		"cell": cell,
		"position": hit,
		"distance": distance
	}


# ==========================================
# NORMALE D'UNE FACE
# ==========================================

func get_face_normal(
	point: Vector3,
	center: Vector3
) -> Vector3i:

	var local: Vector3 = point - center

	var absolute: Vector3 = local.abs()

	if (
		absolute.x >= absolute.y
		and absolute.x >= absolute.z
	):

		return Vector3i(
			1 if local.x >= 0.0 else -1,
			0,
			0
		)

	if absolute.y >= absolute.z:

		return Vector3i(
			0,
			1 if local.y >= 0.0 else -1,
			0
		)

	return Vector3i(
		0,
		0,
		1 if local.z >= 0.0 else -1
	)


# ==========================================
# INTERSECTION AVEC LES CUBES
# ==========================================

func intersect_tiles(
	ray_origin: Vector3,
	ray_direction: Vector3,
	visible_cells: Array
) -> Dictionary:

	var best_distance: float = MAX_RAY_DISTANCE

	var result: Dictionary = {
		"valid": false
	}

	for cell in visible_cells:

		var center := Vector3(
			cell.x,
			cell.y,
			cell.z
		)

		var bounds := AABB(
			center - Vector3.ONE * 0.5,
			Vector3.ONE
		)

		var intersection = bounds.intersects_ray(
			ray_origin,
			ray_direction
		)

		if intersection == null:

			continue

		var hit: Vector3 = intersection

		var distance: float = (
			hit - ray_origin
		).dot(ray_direction)

		if distance < 0.0:

			continue

		if distance >= best_distance:

			continue

		best_distance = distance

		var normal: Vector3i = get_face_normal(
			hit,
			center
		)

		var adjacent := Vector4i(
			cell.x + normal.x,
			cell.y + normal.y,
			cell.z + normal.z,
			cell.w
		)

		result = {
			"valid": true,
			"cell": cell,
			"adjacent": adjacent,
			"normal": normal,
			"position": hit,
			"distance": distance
		}

	return result


# ==========================================
# POSITION DE CONSTRUCTION
# ==========================================

func get_placement(
	camera: Camera3D,
	mouse_position: Vector2,
	construction_y: int,
	slice_w: int,
	mode: int,
	renderer,
	tilemap
) -> Dictionary:

	var ray: Dictionary = get_ray(
		camera,
		mouse_position
	)

	var ray_origin: Vector3 = ray["origin"]

	var ray_direction: Vector3 = ray["direction"]


	# --------------------------------------
	# PLACEMENT SUR FACE
	# --------------------------------------

	if mode != PlacementMode.GRID:

		var hit: Dictionary = intersect_spatial(ray_origin,ray_direction,renderer,tilemap)

		if hit["valid"]:

			var adjacent: Vector4i = hit["adjacent"]

			if not tilemap.has_tile(adjacent):

				return {
					"valid": true,
					"cell": adjacent,
					"method": "FACE",
					"normal": hit["normal"]
				}

			return {"valid": false}

		if mode == PlacementMode.FACE:

			return {"valid": false}


	# --------------------------------------
	# PLACEMENT SUR GRILLE
	# --------------------------------------

	var grid_hit: Dictionary = intersect_grid(
		ray_origin,
		ray_direction,
		construction_y,
		slice_w
	)

	if not grid_hit["valid"]:

		return {"valid": false}

	var grid_cell: Vector4i = grid_hit["cell"]

	if tilemap.has_tile(grid_cell):

		return {"valid": false}

	return {
		"valid": true,
		"cell": grid_cell,
		"method": "GRILLE"
	}


# ==========================================
# POSITION DE SUPPRESSION
# ==========================================

func get_removal(
	camera: Camera3D,
	mouse_position: Vector2,
	renderer,
	tilemap
) -> Dictionary:

	var ray: Dictionary = get_ray(
		camera,
		mouse_position
	)

	var hit: Dictionary = intersect_spatial(ray["origin"],ray["direction"],renderer,tilemap)

	if not hit["valid"]:

		return {"valid": false}

	return {
		"valid": true,
		"cell": hit["cell"],
		"method": "SUPPRESSION",
		"normal": hit["normal"]
	}


# Grid cells are centered on integers; chunk boundaries are at 8*k-0.5.
var cached_query: Array = []
var cached_hit: Dictionary = {}

func intersect_spatial(origin: Vector3, direction: Vector3, renderer, tilemap) -> Dictionary:
	var key := [origin,direction,renderer.get_instance_id(),renderer.selection_revision,tilemap.get_instance_id()]
	if key == cached_query:
		return cached_hit
	cached_query = key
	cached_hit = traverse(origin,direction,renderer,tilemap)
	return cached_hit

func traverse(origin: Vector3, direction: Vector3, renderer, tilemap) -> Dictionary:
	if direction.length_squared() < EPSILON or renderer.selection_chunks.is_empty():
		return {"valid":false}
	var d := direction.normalized()
	var t := 0.0
	# Advance to the next cell or chunk boundary, never scan a cell list.
	while t <= MAX_RAY_DISTANCE:
		var q := origin + d*t
		var cell := Vector3i(floori(q.x+0.5),floori(q.y+0.5),floori(q.z+0.5))
		for axis in range(3):
			if d[axis] < 0.0 and absf(q[axis]+0.5-roundf(q[axis]+0.5)) < 0.000002:
				cell[axis] = roundi(q[axis]+0.5)-1
		var p := Vector4i(cell.x,cell.y,cell.z,renderer.active_w)
		var chunk: Vector3i = renderer.chunk_of(p)
		var occupied: bool = renderer.selection_chunks.has(chunk)
		var next_t := INF
		for axis in range(3):
			if absf(d[axis]) < 0.000000001:
				continue
			var edge: float
			if occupied:
				edge = float(cell[axis]) + (0.5 if d[axis]>0.0 else -0.5)
			else:
				edge = float(chunk[axis]*8) - 0.5 + (8.0 if d[axis]>0.0 else 0.0)
			var crossing := (edge-origin[axis])/d[axis]
			next_t = minf(next_t,crossing)
		if occupied and renderer.previous.has(p):
			var hit := intersect_primitive(origin,d,p,tilemap)
			if hit.get("valid",false) and hit["distance"] >= t-0.0001 and hit["distance"] <= next_t+0.0001 and not renderer.cut_visibility.region(hit["position"]):
				return hit
		if next_t == INF:
			break
		# Small forward bias handles simultaneous boundary crossings.
		t = maxf(t+0.0001,next_t+0.0001)
	return {"valid":false}

func intersect_primitive(origin: Vector3, direction: Vector3, cell: Vector4i, tilemap) -> Dictionary:
	var center := Vector3(cell.x,cell.y,cell.z)
	var local := origin-center
	var enter := -INF
	var leave := INF
	var enter_normal := Vector3.ZERO
	var leave_normal := Vector3.ZERO
	for plane in tilemap.get_tile_planes(cell):
		var n4: Vector4 = plane["normal"]
		var n := Vector3(n4.x,n4.y,n4.z)
		var gap: float = float(plane["distance"])-n.dot(local)
		var speed := n.dot(direction)
		if absf(speed) < 0.000000001:
			if gap < -EPSILON:
				return {"valid":false}
			continue
		var crossing := gap/speed
		if speed < 0.0 and crossing > enter:
			enter = crossing
			enter_normal = n.normalized()
		elif speed > 0.0 and crossing < leave:
			leave = crossing
			leave_normal = n.normalized()
		if enter > leave+EPSILON:
			return {"valid":false}
	var distance := enter if enter >= 0.0 else leave
	var normal := enter_normal if enter >= 0.0 else leave_normal
	if distance < 0.0 or distance >= MAX_RAY_DISTANCE or normal == Vector3.ZERO:
		return {"valid":false}
	var axis_normal := get_face_normal(normal,Vector3.ZERO)
	return {"valid":true,"cell":cell,"adjacent":cell+Vector4i(axis_normal.x,axis_normal.y,axis_normal.z,0),"normal":axis_normal,"geometric_normal":normal,"position":origin+direction*distance,"distance":distance}
