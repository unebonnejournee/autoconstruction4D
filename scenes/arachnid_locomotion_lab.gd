extends Node3D
# Independent 3D contact experiment. No persistent world writes.
var body := CharacterBody3D.new()
var camera := Camera3D.new()
var legs: Array[Dictionary] = []
var debug := true
var speed := 0.4
const MAX_STEP_HEIGHT := 0.65
const STEP_MARGIN := 0.015
const BODY_TURN_SPEED := 30.0 # degrees per second
var status := Label.new()
var camera_yaw := deg_to_rad(35.0)
var camera_pitch := deg_to_rad(30.0)
const CAMERA_FOLLOW_XZ := 20.0
const CAMERA_FOLLOW_Y := 7.0
var camera_target := Vector3.ZERO
var camera_zoom := 10.0
var camera_zoom_target := 10.0
var ochre := StandardMaterial3D.new()
var stone := StandardMaterial3D.new()
var green := StandardMaterial3D.new()
var yellow := StandardMaterial3D.new()
var red := StandardMaterial3D.new()
var modules: Array[Node3D] = []
var pitches: Array[float] = [0.0,0.0,0.0]
const MODULE_LENGTH := 0.55
const CONTACT_TOLERANCE := 0.035
const BODY_HEIGHT_RESPONSE := 8.0
const FOOT_REACH := 2.20
var visual_height := 0.0
var rear_recovery := false
var recovery_height := 0.0
var gait_group := 0
var support_mesh := MeshInstance3D.new()
var support_material := StandardMaterial3D.new()
var gait_mode := "Adaptatif"

func box_mesh(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	n.mesh = mesh
	n.material_override = mat
	parent.add_child(n)
	n.position = pos
	return n

func terrain(size: Vector3, pos: Vector3, tilt: float = 0.0) -> void:
	var n := StaticBody3D.new()
	add_child(n)
	n.position = pos
	n.rotation.z = tilt
	box_mesh(n,size,Vector3.ZERO,stone)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	n.add_child(c)

func _ready() -> void:
	ochre.albedo_color = Color("b28b60")
	stone.albedo_color = Color("858984")
	green.albedo_color = Color("69d5a1")
	green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	yellow.albedo_color = Color("e0b35b")
	yellow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color("d65c5c")
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	terrain(Vector3(38,1,18),Vector3(0,-0.5,0))
	for i in range(5):
		terrain(Vector3(1,0.12*(i+1),5),Vector3(-6+i,0.06*(i+1),0))
	terrain(Vector3(4,0.25,5),Vector3(0,0.45,0),0.18)
	for i in range(6):
		terrain(Vector3(0.7,0.15+0.07*(i%3),1.2),Vector3(4+i*0.8,0.075+0.035*(i%3),0.7*(-1 if i%2 else 1)))
	add_child(support_mesh)
	support_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	support_material.albedo_color = Color("69d5a1")
	support_mesh.material_override = support_material
	add_child(body)
	body.position = Vector3(-12,0.05,0)
	body.rotation.y = camera_yaw
	visual_height = body.position.y
	body.floor_snap_length = 0.0
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.4
	collider.shape = capsule
	collider.position.y = 0.7
	body.add_child(collider)
	for i in range(3):
		var module := Node3D.new()
		body.add_child(module)
		module.position = Vector3(0,1.2,(i-1)*MODULE_LENGTH)
		modules.append(module)
		box_mesh(module,Vector3(0.65,0.48,0.55),Vector3.ZERO,ochre)
	for side in [-1,1]:
		for i in range(3):
			var hip := Vector3(side*0.29,1.2,(i-1)*0.55)
			var rest := Vector3(side*1.48,0,(i-1)*0.84)
			var segments: Array[MeshInstance3D] = []
			for j in range(3):
				segments.append(box_mesh(self,Vector3.ONE,Vector3.ZERO,ochre))
			var marker := box_mesh(self,Vector3.ONE*0.09,Vector3.ZERO,green)
			legs.append({"module":i,"hip":hip,"rest":rest,"foot":body.to_global(rest),"from":Vector3.ZERO,"target":Vector3.ZERO,"phase":-1.0,"segments":segments,"marker":marker,"ready":false,"valid":false})
		box_mesh(modules[0],Vector3(0.12,0.14,0.75),Vector3(side*0.23,-0.2,-0.60),ochre)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-55,-35,0)
	sun.shadow_enabled = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("343b40")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.65
	add_child(env)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10
	camera.current = true
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(status)
	status.position = Vector2(18,18)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	camera_target = body.position + Vector3.UP*0.6
	update_camera()

func ground(p: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.0,p-Vector3.UP*2.0)
	query.exclude = [body.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func segment(n: MeshInstance3D, a: Vector3, b: Vector3, width: float) -> void:
	var d := b-a
	if d.length_squared()<0.000001: return
	var y := d.normalized()
	var ref := Vector3.RIGHT if absf(y.dot(Vector3.UP))>0.95 else Vector3.UP
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	n.global_transform = Transform3D(Basis(x,y,z).scaled_local(Vector3(width,d.length(),width)),(a+b)*0.5)

func hip_position(l: Dictionary) -> Vector3:
	return modules[int(l.module)].to_global(Vector3(float(l.hip.x),0,0))

func adapt_modules(delta: float) -> void:
	# Sample the terrain in the body frame, not the camera frame.
	for i in range(3):
		var z: float = (i-1)*MODULE_LENGTH
		var front := ground(body.to_global(Vector3(0,0,z-0.5)))
		var rear := ground(body.to_global(Vector3(0,0,z+0.5)))
		var target := 0.0
		if not front.is_empty() and not rear.is_empty():
			target = clampf(atan2(float(front.position.y-rear.position.y),1.0),deg_to_rad(-45),deg_to_rad(45))
		if i == 2 and rear_recovery:
			target = minf(target, deg_to_rad(-30.0))
		pitches[i] = move_toward(pitches[i],target,deg_to_rad(45)*delta)
	for i in range(1,3):
		pitches[i] = clampf(pitches[i],pitches[i-1]-deg_to_rad(60),pitches[i-1]+deg_to_rad(60))
	for i in range(3):
		modules[i].rotation.x = pitches[i]
	modules[1].position = Vector3(0,1.2 + visual_height - body.position.y,0)
	# Coincident end-face centers keep the rigid boxes joined.
	var half := Vector3(0,0,MODULE_LENGTH*0.5)
	modules[0].position = modules[1].position-modules[1].basis*half-modules[0].basis*half
	modules[2].position = modules[1].position+modules[1].basis*half+modules[2].basis*half

# Prefer distant exploratory contacts, then fall back to reachable nearby ones.
func find_contact(l: Dictionary, dir: Vector3) -> Dictionary:
	var hip := hip_position(l)
	var rest: Vector3 = l.rest
	var front := -body.global_basis.z
	var side := body.global_basis.x * signf(rest.x)
	var moving := dir.length_squared() > 0.001
	var lead := 0.85 if int(l.module) == 0 else 0.45
	var base := body.to_global(rest)
	var advance := dir * lead if moving else Vector3.ZERO
	var offsets: Array[Vector3] = [advance, advance*0.65, advance*0.3, Vector3.ZERO]
	if moving and int(l.module) == 0:
		offsets.push_front(advance + front*0.35)
	for offset in [front*0.45, -front*0.45, side*0.25, -side*0.35, -side*0.65]:
		offsets.append(advance + offset)
	for offset in offsets:
		var hit := ground(base + offset)
		if hit.is_empty(): continue
		var point: Vector3 = hit.position
		if hip.distance_to(point) > FOOT_REACH: continue
		if (point-hip).dot(side) < 0.25: continue
		if (hit.normal as Vector3).dot(Vector3.UP) < 0.65: continue
		return hit
	return {}

# Transfer a trailing foot to a reachable upper support, even when the
# ordinary rest position is still below the obstacle.
func rear_transfer_contact(l: Dictionary, dir: Vector3) -> Dictionary:
	if int(l.module) != 2 or dir.length_squared() < 0.001:
		return {}
	var upper: Array[Vector3] = []
	for other in legs:
		if int(other.module) < 2 and bool(other.valid) and float(other.phase) < 0.0:
			upper.append(other.foot)
	if upper.size() < 3:
		return {}
	var foot: Vector3 = l.foot
	var hip := hip_position(l)
	var side := body.global_basis.x * signf(l.rest.x)
	var best: Dictionary = {}
	var best_score := -INF
	for anchor in upper:
		if anchor.y < foot.y + 0.08: continue
		for advance in [-0.65,-0.35,0.0,0.35,0.65]:
			for lateral in [0.65,0.95,1.20]:
				var probe := anchor + dir * float(advance)
				probe += side * (float(lateral) - (probe-hip).dot(side))
				var hit := ground(probe)
				if hit.is_empty(): continue
				var point: Vector3 = hit.position
				if point.y < foot.y + 0.08 or hip.distance_to(point) > FOOT_REACH - 0.12: continue
				if (hit.normal as Vector3).dot(Vector3.UP) < 0.65: continue
				var occupied := false
				for other in legs:
					if other == l: continue
					var other_point: Vector3 = other.target if float(other.phase) >= 0.0 else other.foot
					if point.distance_to(other_point) < 0.25: occupied = true
				if occupied: continue
				var score := point.y - 0.35 * hip.distance_to(point) + 0.2 * (point-foot).dot(dir)
				if score > best_score:
					best_score = score
					best = hit
	return best

# Central scheduler: reserve targets and preserve a supporting polygon.
func support_hull(excluded: Array[int]) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(legs.size()):
		var l := legs[i]
		if i in excluded or not bool(l.valid) or float(l.phase) >= 0.0: continue
		var p: Vector3 = l.foot
		points.append(Vector2(p.x,p.z))
	if points.size() < 3: return PackedVector2Array()
	return Geometry2D.convex_hull(points)

func stable_without(excluded: Array[int]) -> bool:
	var hull := support_hull(excluded)
	return hull.size() >= 4 and Geometry2D.is_point_in_polygon(Vector2(body.position.x,body.position.z),hull)

func begin_step(i: int, hit: Dictionary) -> void:
	var l := legs[i]
	l["from"] = l.foot
	l.target = hit.position
	l.phase = 0.0
	l.valid = false

func target_clear(i: int, hit: Dictionary) -> bool:
	if hit.is_empty(): return false
	var p: Vector3 = hit.position
	for j in range(legs.size()):
		if j == i: continue
		var other := legs[j]
		if not bool(other.ready): continue
		var q: Vector3 = other.target if float(other.phase) >= 0.0 else other.foot
		if p.distance_to(q) < 0.22: return false
	return true

func coordinate_steps(dir: Vector3) -> void:
	var active := 0
	var valid_count := 0
	var low := INF
	var high := -INF
	var upper_count := 0
	var upper_sum := 0.0
	for l in legs:
		if float(l.phase) >= 0.0: active += 1
		if bool(l.valid):
			valid_count += 1
			low = minf(low,float(l.foot.y))
			high = maxf(high,float(l.foot.y))
			if int(l.module) < 2:
				upper_count += 1
				upper_sum += float(l.foot.y)
	rear_recovery = false
	if upper_count >= 3 and dir.length_squared() > 0.001:
		recovery_height = upper_sum / float(upper_count)
		for l in legs:
			if int(l.module) == 2 and float(l.foot.y) < recovery_height-0.10: rear_recovery = true
	var candidates: Dictionary = {}
	var scores: Dictionary = {}
	for i in range(legs.size()):
		var l := legs[i]
		if float(l.phase) >= 0.0 or not bool(l.ready): continue
		var hit := find_contact(l,dir)
		if rear_recovery and int(l.module) == 2:
			var upper := rear_transfer_contact(l,dir)
			if not upper.is_empty(): hit = upper
		if not target_clear(i,hit): continue
		var distance: float = (l.foot as Vector3).distance_to(hit.position)
		var extension := hip_position(l).distance_to(l.foot)
		if distance < 0.28 and bool(l.valid) and extension < 2.08: continue
		candidates[i] = hit
		scores[i] = distance + maxf(0.0,extension-1.7)*3.0 + (3.0 if not bool(l.valid) else 0.0)
	gait_mode = "Adaptatif"
	# Alternating tripods only when all six feet are planted on similar heights.
	if active == 0 and valid_count == 6 and high-low < 0.12 and not rear_recovery and dir.length_squared()>0.001:
		for attempt in range(2):
			var group: Array[int] = [0,2,4] if gait_group == 0 else [1,3,5]
			var complete := true
			for i in group:
				if not candidates.has(i): complete = false
			if complete and stable_without(group):
				for i in group: begin_step(i,candidates[i])
				gait_group = 1-gait_group
				gait_mode = "Tripode"
				return
			gait_group = 1-gait_group
	# Adaptive gait: one new step at a time, with invalid feet recovered first.
	if active >= 2: return
	var best := -1
	var best_score := -INF
	for key in candidates:
		var i: int = key
		var l := legs[i]
		var excluded: Array[int] = [i]
		if bool(l.valid) and (valid_count <= 3 or not stable_without(excluded)): continue
		# Front-to-rear priority among safe candidates; recovery overrides normal gait.
		var priority := (2 - int(l.module)) * 2.0
		var extension := hip_position(l).distance_to(l.foot)
		if not bool(l.valid) or extension >= 2.08:
			priority += 8.0
		if rear_recovery and int(l.module) == 2 and float(l.foot.y) < recovery_height - 0.10:
			priority += 5.0
		var ranked_score := float(scores[i]) + priority
		if ranked_score > best_score:
			best_score = ranked_score
			best = i
	if best >= 0: begin_step(best,candidates[best])

func draw_support() -> void:
	support_mesh.visible = debug
	if not debug: return
	var excluded: Array[int] = []
	var hull := support_hull(excluded)
	var mesh := ImmediateMesh.new()
	if hull.size() >= 4:
		mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for p in hull:
			var hit := ground(Vector3(p.x,body.position.y,p.y))
			var y := body.position.y if hit.is_empty() else float(hit.position.y)
			mesh.surface_add_vertex(Vector3(p.x,y+0.045,p.y))
		mesh.surface_end()
	support_mesh.mesh = mesh

func solve_leg(l: Dictionary) -> void:
	var hip: Vector3 = hip_position(l)
	var foot: Vector3 = l.foot
	var outward: Vector3 = body.global_basis.x * signf(l.rest.x)
	var joints: Array[Vector3] = [hip,hip+outward*0.65+Vector3.UP*0.25,foot+Vector3.UP*0.45,foot]
	var lengths: Array[float] = [0.72,1.04,0.48]
	# FABRIK, fixed segment lengths, outward initial bend.
	for iteration in range(12):
		joints[3] = foot
		for j in range(2,-1,-1):
			joints[j] = joints[j+1]+(joints[j]-joints[j+1]).normalized()*lengths[j]
		joints[0] = hip
		for j in range(3):
			joints[j+1] = joints[j]+(joints[j+1]-joints[j]).normalized()*lengths[j]
	for j in range(3):
		segment(l.segments[j],joints[j],joints[j+1],0.13-j*0.03)
	var error: float = joints[3].distance_to(foot)
	var surface := ground(foot)
	l.valid = bool(l.ready) and float(l.phase)<0.0 and error <= CONTACT_TOLERANCE and not surface.is_empty() and (surface.position as Vector3).distance_to(foot) <= 0.05
	l.marker.position = joints[3]
	l.marker.material_override = red if error > CONTACT_TOLERANCE or not bool(l.ready) else (green if bool(l.valid) else yellow)
	l.marker.visible = debug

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

# Kinematic support controller: planted, reachable feet determine elevation.
func support_motion(dir: Vector3, move_speed: float, delta: float) -> void:
	var sum_height := 0.0
	var count := 0
	var motion := dir * move_speed * delta
	var reach_scale := 1.0
	var upper_count := 0
	var upper_sum := 0.0
	for l in legs:
		if not bool(l.valid) or float(l.phase) >= 0.0:
			continue
		var foot: Vector3 = l.foot
		var hit := ground(foot)
		if hit.is_empty() or (hit.position as Vector3).distance_to(foot) > 0.05:
			l.valid = false
			continue
		sum_height += foot.y
		count += 1
		if int(l.module) < 2:
			upper_count += 1
			upper_sum += foot.y
		var hip := hip_position(l)
		if (hip + motion).distance_to(foot) > FOOT_REACH and not (rear_recovery and int(l.module) == 2):
			reach_scale = minf(reach_scale, clampf((FOOT_REACH - hip.distance_to(foot))/0.08,0.0,1.0))
	if count < 3:
		motion = Vector3.ZERO
	else:
		motion *= reach_scale
		var target_height := sum_height / float(count)
		if rear_recovery and upper_count >= 3:
			target_height = upper_sum / float(upper_count)
			motion *= 0.45
		var rise := clampf(target_height - body.position.y, -0.65 * delta, 0.65 * delta)
		# Collision sweeps, no teleport or floor snap. Feet provide the height target.
		body.move_and_collide(Vector3.UP * rise)
	body.move_and_collide(motion)
	body.velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	var dir := get_movement_direction()
	var move_speed := speed * (2.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	coordinate_steps(dir)
	var transferring := rear_recovery
	var active := 0
	for l in legs:
		if float(l.phase)>=0: active += 1
	support_motion(dir, move_speed, delta)
	# Camera yaw points backwards from the target; local -Z faces its view.
	body.rotation.y = rotate_toward(body.rotation.y, camera_yaw, deg_to_rad(BODY_TURN_SPEED)*delta)
	visual_height = lerpf(visual_height, body.position.y, 1.0-exp(-BODY_HEIGHT_RESPONSE*delta))
	adapt_modules(delta)
	for l in legs:
		var hit := find_contact(l, dir)
		if not bool(l.ready) and not hit.is_empty():
			l.foot = hit.position
			l.ready = true
		if float(l.phase)>=0:
			l.phase = minf(1.0,float(l.phase)+delta/(0.55 if int(l.module) == 0 else 0.65))
			var t: float = l.phase
			var start: Vector3 = l["from"]
			l.foot = start.lerp(l.target,t)+Vector3.UP*sin(t*PI)*clampf(0.30+absf((l.target as Vector3).y-start.y)*0.85,0.30,0.85)
			if t>=1.0:
				l.phase = -1.0
				active -= 1
		solve_leg(l)
	var contacts := 0
	for l in legs:
		if bool(l.valid): contacts += 1
	status.text = "BABEL — IK Lab | ZQSD | Maj sprint | Souris | C caméra | Esc libérer | R reset\nAppuis: %d/6 | %.1f m/s" % [contacts,move_speed]
	status.text += " | " + gait_mode
	if transferring: status.text += " | Transfert arrière"
	draw_support()

func _process(delta: float) -> void:
	var desired := body.position + Vector3.UP*0.6
	var horizontal_weight := 1.0-exp(-CAMERA_FOLLOW_XZ*delta)
	camera_target.x = lerpf(camera_target.x, desired.x, horizontal_weight)
	camera_target.z = lerpf(camera_target.z, desired.z, horizontal_weight)
	camera_target.y = lerpf(camera_target.y, desired.y, 1.0-exp(-CAMERA_FOLLOW_Y*delta))
	camera_zoom = lerpf(camera_zoom,camera_zoom_target,1.0-exp(-15.0*delta))
	update_camera()

func update_camera() -> void:
	var target := camera_target
	var offset := Vector3(sin(camera_yaw)*cos(camera_pitch),sin(camera_pitch),cos(camera_yaw)*cos(camera_pitch))*22.0
	camera.position = target+offset
	camera.look_at(target,Vector3.UP)
	camera.size = camera_zoom

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_yaw = fposmod(camera_yaw-event.relative.x*0.003,TAU)
		camera_pitch = clampf(camera_pitch+event.relative.y*0.003,deg_to_rad(-89.0),deg_to_rad(89.0))
		update_camera()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			MOUSE_BUTTON_WHEEL_UP: camera_zoom_target = clampf(camera_zoom_target-1.0,0.5,60.0)
			MOUSE_BUTTON_WHEEL_DOWN: camera_zoom_target = clampf(camera_zoom_target+1.0,0.5,60.0)
	elif event is InputEventMagnifyGesture:
		camera_zoom_target = clampf(camera_zoom_target/maxf(event.factor,0.01),0.5,60.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		KEY_C:
			camera_yaw = deg_to_rad(35.0)
			camera_pitch = deg_to_rad(30.0)
			camera_zoom_target = 10.0
		KEY_V: debug = not debug
		KEY_1: speed = 0.2
		KEY_2: speed = 0.4
		KEY_3: speed = 0.8
		KEY_R:
			body.position = Vector3(-12,0.05,0)
			visual_height = body.position.y
			rear_recovery = false
			gait_group = 0
			camera_target = body.position + Vector3.UP*0.6
			update_camera()
			body.velocity = Vector3.ZERO
			body.rotation.y = camera_yaw
			pitches = [0.0,0.0,0.0]
			for l in legs:
				l.valid = false
				l.ready = false
				l.phase = -1.0
