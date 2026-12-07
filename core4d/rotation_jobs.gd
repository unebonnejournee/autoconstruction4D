extends RefCounted

const RenderWindowScript = preload("res://core4d/render_window.gd")
const Cube = preload("res://core4d/cube_surface.gd")
const Builder = preload("res://core4d/mesh_builder4d.gd")
const CHUNK_SIZE: float = 8.0
var window = RenderWindowScript.new()
var task: int = -1
var group: int = -1
var prepared: Dictionary = {}
var outputs: Array = []
var output_mutex := Mutex.new()
var cells: Array = []
var angle: float = 0.0
var started: int = 0
var elapsed_usec: int = 0

func begin(map, anchor: Vector3, complex_only: bool = false, window_radius: int = 10) -> void:
	window.set_window_radius(window_radius)
	window.complex_only = complex_only
	window.begin_rotation_cache(map, anchor)

func submit(map, pivot: Vector4, radians: float, anchor: Vector3) -> void:
	angle = radians
	started = Time.get_ticks_usec()
	task = WorkerThreadPool.add_task(_prepare.bind(map, pivot, radians, anchor), true, "BABEL section 4D")

func _prepare(map, pivot: Vector4, radians: float, anchor: Vector3) -> void:
	var sections: Dictionary = window.get_sections(map, pivot, radians, anchor)
	var groups: Dictionary = {}
	for key in sections:
		var pos: Vector3 = sections[key]["position"]
		var cell := Vector3i(floori(pos.x / CHUNK_SIZE), floori(pos.y / CHUNK_SIZE), floori(pos.z / CHUNK_SIZE))
		if not groups.has(cell):
			groups[cell] = []
		groups[cell].append(key)
	var cube = Cube.new()
	prepared = {"sections": sections, "groups": groups, "index": cube.build_index(sections)}

func poll() -> bool:
	if task != -1:
		if not WorkerThreadPool.is_task_completed(task):
			return false
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
		cells = prepared["groups"].keys()
		outputs.resize(cells.size())
		if cells.is_empty():
			elapsed_usec = Time.get_ticks_usec() - started
			return true
		group = WorkerThreadPool.add_group_task(_build_chunk, cells.size(), -1, true, "BABEL chunks 4D")
	if group != -1:
		if not WorkerThreadPool.is_group_task_completed(group):
			return false
		WorkerThreadPool.wait_for_group_task_completion(group)
		group = -1
		elapsed_usec = Time.get_ticks_usec() - started
		return true
	return false

func busy() -> bool:
	return task != -1 or group != -1

func close() -> void:
	if task != -1:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
	if group != -1:
		WorkerThreadPool.wait_for_group_task_completion(group)
		group = -1
	window.end_rotation_cache()
	prepared = {}
	outputs.clear()
	cells.clear()

func _build_chunk(i: int) -> void:
	var cell: Vector3i = cells[i]
	var origin := Vector3(cell) * CHUNK_SIZE
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var custom := PackedFloat32Array()
	var indices := PackedInt32Array()
	var cube = Cube.new()
	for key in prepared["groups"][cell]:
		var data: Dictionary = prepared["sections"][key]
		var offset: Vector3 = data["position"] - origin
		var top: float = offset.y + float(data["size"].y) * 0.5
		var points := PackedVector3Array()
		var directions := PackedVector3Array()
		var local_indices := PackedInt32Array()
		if data["kind"] == 0:
			var arrays: Array = cube.build_arrays(data, prepared["index"])
			if arrays.is_empty():
				continue
			points = arrays[Mesh.ARRAY_VERTEX]
			directions = arrays[Mesh.ARRAY_NORMAL]
			local_indices = arrays[Mesh.ARRAY_INDEX]
		else:
			for face in Builder.build_faces(data["section"]):
				var polygon = face["vertices"]
				var normal: Vector3 = face["normal"]
				for j in range(1, polygon.size() - 1):
					var a: Vector3 = polygon[0]
					var b: Vector3 = polygon[j + 1]
					var c: Vector3 = polygon[j]
					if (b-a).cross(c-a).length() <= 0.00001:
						continue
					points.append_array(PackedVector3Array([a,b,c]))
					directions.append_array(PackedVector3Array([normal,normal,normal]))
		var base: int = vertices.size()
		if local_indices.is_empty():
			for j in range(points.size()):
				indices.append(base + j)
		else:
			for j in local_indices:
				indices.append(base + j)
		for j in range(points.size()):
			vertices.append(points[j] + offset)
			normals.append(directions[j])
			uv.append(Vector2(key.x, key.w))
			uv2.append(Vector2(key.y, key.z))
			custom.append_array(PackedFloat32Array([offset.x,offset.y,offset.z,top]))
	var output: Array = []
	if not vertices.is_empty():
		output.resize(Mesh.ARRAY_MAX)
		output[Mesh.ARRAY_VERTEX] = vertices
		output[Mesh.ARRAY_NORMAL] = normals
		output[Mesh.ARRAY_TEX_UV] = uv
		output[Mesh.ARRAY_TEX_UV2] = uv2
		output[Mesh.ARRAY_CUSTOM0] = custom
		output[Mesh.ARRAY_INDEX] = indices
	# Fixed-size array: workers write distinct slots, never resize it.
	output_mutex.lock()
	outputs[i] = output
	output_mutex.unlock()
