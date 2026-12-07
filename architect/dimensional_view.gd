extends Node3D

const Intersection = preload("res://core4d/intersection4d.gd")
const DURATION := 0.65
const Section = preload("res://core4d/section4d.gd")
const Builder = preload("res://core4d/mesh_builder4d.gd")
var world
var pivot := Vector4.ZERO
var angle := 0.0
var start_angle := 0.0
var end_angle := 0.0
var elapsed := 0.0
var turning := false
var bodies: Dictionary = {}
var candidates: Array[Vector4i] = []
var cube := BoxMesh.new()
var material := StandardMaterial3D.new()
var marker: MeshInstance3D

func _ready() -> void:
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode unshaded; varying vec3 n; void vertex(){n=normalize(MODEL_NORMAL_MATRIX*NORMAL);} void fragment(){ALBEDO=vec3(0.65,0.68,0.71)*(0.4+0.6*max(dot(normalize(n),normalize(vec3(0.4,1.0,0.6))),0.0));}"
	var mat := ShaderMaterial.new()
	mat.shader = shader
	cube.material = mat
	marker = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.18
	sphere.height = 0.36
	marker.mesh = sphere
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color(1.0,0.65,0.2)
	marker.material_override = gold
	add_child(marker)
	hide()

func begin(tilemap, point: Vector4) -> void:
	world = tilemap
	pivot = point
	angle = 0.0
	turning = false
	reload_candidates(tilemap)
	marker.position = Vector3(pivot.x,pivot.y,pivot.z)
	show()
	refresh()

func reload_candidates(tilemap) -> void:
	candidates.clear()
	for key in tilemap.get_all_tiles():
		var cell: Vector4i = key
		# Match the local 21-cell observation window around the pivot.
		if absf(cell.y-pivot.y) <= 10.5 and absf(cell.z-pivot.z) <= 10.5 and Vector2(cell.x-pivot.x,cell.w-pivot.w).length() <= 11.3:
			candidates.append(cell)
	refresh()

func rotate_step(direction: int) -> void:
	if turning:
		return
	start_angle = angle
	end_angle = angle + direction * PI * 0.5
	elapsed = 0.0
	turning = true

func advance(delta: float) -> void:
	if not turning:
		return
	elapsed += delta
	var t := clampf(elapsed / DURATION,0.0,1.0)
	angle = lerpf(start_angle,end_angle,smoothstep(0.0,1.0,t))
	if t >= 1.0:
		angle = fposmod(end_angle,TAU)
		turning = false
	refresh()

func refresh() -> void:
	var seen: Dictionary = {}
	for cell in candidates:
		var interval: Vector2 = Intersection.intersect(cell,pivot,angle,-10.5,10.5)
		var width := interval.y-interval.x
		if width <= 0.000001:
			continue
		seen[cell] = true
		var instance: MeshInstance3D
		if bodies.has(cell):
			instance = bodies[cell]
		else:
			instance = MeshInstance3D.new()
			instance.mesh = cube
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(instance)
			bodies[cell] = instance
		instance.position = Vector3(pivot.x+(interval.x+interval.y)*0.5,cell.y,cell.z)
		instance.scale = Vector3(width,1,1)
		instance.mesh = cube
		if world.get_tile(cell)!=1 or world.custom_geometry.has(cell):
			var section_data: Dictionary = Section.intersect(world.get_tile_planes(cell),cell,pivot,angle)
			if not section_data.get("valid",false):
				instance.hide()
				continue
			instance.mesh = Builder.build_mesh(section_data)
			instance.material_override = cube.material
			instance.position = Vector3(pivot.x,pivot.y,pivot.z)
			instance.scale = Vector3.ONE
		instance.show()
	for key in bodies.keys():
		if not seen.has(key):
			var instance: MeshInstance3D = bodies[key]
			remove_child(instance)
			instance.queue_free()
			bodies.erase(key)

func finish() -> void:
	turning = false
	for instance in bodies.values():
		remove_child(instance)
		instance.queue_free()
	bodies.clear()
	candidates.clear()
	hide()
