extends Node3D

const SHADER = preload("res://gpu_test/intersection.gdshader")
var cells: Array[Vector4i] = []
var mesh_node: MeshInstance3D
var material: ShaderMaterial
var label: Label
var gpu_mesh: ArrayMesh
var gpu_mode := true
var density := 25
var elapsed := 0.0
var frames: Array[float] = []
var cpu_times: Array[float] = []
var warmup := 1.0
var results: Dictionary = {}
var dither := true
var visible_count := 0
var sample_elapsed := 0.0
var report_elapsed := 0.0

func _ready() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(24, 19, 27)
	camera.look_at(Vector3.ZERO)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 29.0
	camera.current = true
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("light_position4d", Vector4(0, 3, 0, 0))
	material.set_shader_parameter("light_position", Vector3(0, 3, 0))
	material.set_shader_parameter("light_range", 30.0)
	material.set_shader_parameter("beam_target", Vector3.ZERO)
	material.set_shader_parameter("beam_axis", camera.position.normalized())
	material.set_shader_parameter("beam_length", camera.position.length())
	mesh_node = MeshInstance3D.new()
	mesh_node.material_override = material
	mesh_node.custom_aabb = AABB(Vector3(-12,-12,-12), Vector3(24,24,24))
	add_child(mesh_node)
	var layer := CanvasLayer.new()
	add_child(layer)
	label = Label.new()
	label.position = Vector2(16, 16)
	layer.add_child(label)
	var controls := HBoxContainer.new()
	controls.position = Vector2(16, 160)
	layer.add_child(controls)
	for action: String in ["CPU", "GPU", "- densite", "+ densite", "Dithering", "Reset"]:
		var button := Button.new()
		button.text = action
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(run_action.bind(action))
		controls.add_child(button)
	regenerate()

func regenerate() -> void:
	cells.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42023
	for x in range(-11,12):
		for w in range(-11,12):
			if x*x+w*w > 132:
				continue
			for y in range(-5,6):
				for z in range(-8,9):
					if rng.randi_range(0,99) < density:
						cells.append(Vector4i(x,y,z,w))
	gpu_mesh = build_mesh(true, Vector2.RIGHT)
	results.clear()
	reset_measurement()

func interval(cell: Vector4i, direction: Vector2) -> Vector2:
	var lo := -10.5
	var hi := 10.5
	var p := Vector2(cell.x, cell.w)
	for i in range(2):
		var d := direction[i]
		if absf(d) < 0.000001:
			if absf(p[i]) > 0.5:
				return Vector2.ZERO
		else:
			var a := (p[i]-0.5)/d
			var b := (p[i]+0.5)/d
			lo = maxf(lo,minf(a,b))
			hi = minf(hi,maxf(a,b))
	return Vector2(lo,hi) if hi-lo > 0.000001 else Vector2.ZERO

func build_mesh(preallocated: bool, direction: Vector2) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var custom := PackedFloat32Array()
	var indices := PackedInt32Array()
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	visible_count = 0
	for cell in cells:
		var span := Vector2(-0.5,0.5) if preallocated else interval(cell,direction)
		if span.y-span.x <= 0.000001:
			continue
		visible_count += 1
		var center := Vector3((span.x+span.y)*0.5,cell.y,cell.z)
		for axis in range(3):
			for side in [-1,1]:
				var n: Vector3 = axes[axis]*float(side)
				var u: Vector3 = axes[(axis+1)%3]
				var v: Vector3 = n.cross(u)
				var base := vertices.size()
				for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
					var p: Vector3 = (n+u*corner.x+v*corner.y)*0.5
					p.x *= span.y-span.x
					vertices.append(center+p)
					normals.append(n)
					uv.append(Vector2(cell.x,cell.w))
					uv2.append(Vector2(cell.y,cell.z))
					custom.append_array(PackedFloat32Array([center.x,center.y,center.z,center.y+0.5]))
				indices.append_array(PackedInt32Array([base,base+2,base+1,base,base+3,base+2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	if not vertices.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh

func reset_measurement() -> void:
	elapsed = 0.0
	warmup = 1.0
	sample_elapsed = 0.0
	report_elapsed = 0.0
	frames.clear()
	cpu_times.clear()
	material.set_shader_parameter("gpu_intersection",gpu_mode)
	material.set_shader_parameter("beam_enabled",dither)
	if gpu_mode:
		mesh_node.mesh = gpu_mesh

func _process(delta: float) -> void:
	elapsed += delta
	var phase := fposmod(elapsed,2.0)
	var t := phase if phase <= 1.0 else 2.0-phase
	var angle := smoothstep(0.0,1.0,t)*PI*0.5
	var direction := Vector2(cos(angle),sin(angle))
	var start := Time.get_ticks_usec()
	if gpu_mode:
		material.set_shader_parameter("direction_xw",direction)
	else:
		mesh_node.mesh = build_mesh(false,direction)
	var cost := float(Time.get_ticks_usec()-start)/1000.0
	if warmup > 0.0:
		warmup -= delta
	elif sample_elapsed < 10.0:
		sample_elapsed += delta
		frames.append(delta*1000.0)
		cpu_times.append(cost)
	report_elapsed += delta
	if frames.size() > 0 and report_elapsed >= 0.5:
		report_elapsed = 0.0
		var sorted := frames.duplicate()
		sorted.sort()
		var avg := mean(frames)
		var p99: float = sorted[mini(sorted.size()-1,ceili(sorted.size()*0.99)-1)]
		results["GPU" if gpu_mode else "CPU"] = "%.1f FPS | p99 %.2f ms | CPU %.2f ms | n=%d" % [1000.0/maxf(avg,0.001),p99,mean(cpu_times),frames.size()]
	label.text = "BABEL 0.06.23.1 — prototype XW\n1 CPU / 2 GPU | +/- densite | V dithering | R reset\nMode : %s | candidats : %d | densite : %d%%\nCPU : %s\nGPU : %s\nMesure : 10 s par mode, chauffe 1 s. CPU = soumission incluse, pas temps GPU." % ["GPU" if gpu_mode else "CPU",cells.size(),density,results.get("CPU","--"),results.get("GPU","--")]

func mean(values: Array[float]) -> float:
	var total := 0.0
	for value in values:
		total += value
	return total/maxi(1,values.size())

func run_action(action: String) -> void:
	match action:
		"CPU":
			gpu_mode = false
			reset_measurement()
		"GPU":
			gpu_mode = true
			reset_measurement()
		"+ densite":
			density = mini(80,density+10)
			regenerate()
		"- densite":
			density = maxi(5,density-10)
			regenerate()
		"Dithering":
			dither = not dither
			results.clear()
			reset_measurement()
		"Reset":
			results.clear()
			reset_measurement()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: InputEventKey = event
	if key.physical_keycode == KEY_1 or key.keycode in [KEY_1, KEY_KP_1] or key.unicode == 49:
		run_action("CPU")
	elif key.physical_keycode == KEY_2 or key.keycode in [KEY_2, KEY_KP_2] or key.unicode == 50:
		run_action("GPU")
	elif key.keycode in [KEY_EQUAL, KEY_KP_ADD] or key.unicode == 43:
		run_action("+ densite")
	elif key.keycode in [KEY_MINUS, KEY_KP_SUBTRACT] or key.unicode == 45:
		run_action("- densite")
	elif key.keycode == KEY_V:
		run_action("Dithering")
	elif key.keycode == KEY_R:
		run_action("Reset")
	else:
		return
	get_viewport().set_input_as_handled()
