extends RefCounted
const WindowScript = preload("res://core4d/render_window.gd")
const GeometryJob = preload("res://core4d/hybrid_geometry.gd")
var task: int = -1
var result: Dictionary = {}
var started: int = 0

func submit(map, pivot: Vector4, anchor: Vector3, destination: Vector3, angle: float, radius: int, hybrid: bool) -> void:
	started = Time.get_ticks_usec()
	task = WorkerThreadPool.add_task(_run.bind(map, pivot, anchor, destination, angle, radius, hybrid), true, "BABEL preparation rotation")

func _run(map, pivot: Vector4, anchor: Vector3, destination: Vector3, angle: float, radius: int, hybrid: bool) -> void:
	var window = WindowScript.new()
	window.set_window_radius(radius)
	var sections: Dictionary = window.get_sections(map, pivot, angle, destination)
	var geometry: Dictionary = GeometryJob.prepare(map, pivot, anchor, radius) if hybrid else {}
	result = {"sections": sections, "geometry": geometry}

func ready() -> bool:
	return task != -1 and WorkerThreadPool.is_task_completed(task)

func join() -> void:
	if task != -1:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1

func cancel() -> void:
	join()
	result.clear()
