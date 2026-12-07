extends RefCounted

const MapScript = preload("res://core4d/tilemap4d.gd")
const Renderer = preload("res://architect/editor_renderer.gd")
const Overlay = preload("res://architect/geometry_overlay.gd")
const Props = preload("res://architect/editor_props.gd")
const Document = preload("res://architect/world_document.gd")
const Tools = preload("res://architect/construction_tools.gd")
const Volume = preload("res://architect/volume_tools.gd")
const Monitor = preload("res://architect/performance_monitor.gd")

func run(host: Node3D) -> void:
	print("=== BABEL ARCHITECT BENCHMARK 0.08.02.4 ===")
	print("Fixtures deterministes, W=0, 10% rampes, 3 repetitions; CPU synchrone uniquement")
	var report := "BABEL Architect 0.08.02.4\n"
	for side in [10,20,30]:
		var map = MapScript.new()
		for x in range(side):
			for y in range(side):
				for z in range(side):
					map.set_tile(Vector4i(x,y,z,0),4 if (x+y+z)%10 == 0 else 1)
		var root := Node3D.new()
		root.hide()
		host.add_child(root)
		var renderer = Renderer.new()
		var overlay = Overlay.new()
		var props = Props.new()
		root.add_child(renderer)
		root.add_child(overlay)
		root.add_child(props)
		var doc = Document.new()
		var tools = Tools.new()
		var volume = Volume.new()
		var stats = Monitor.new()
		renderer.rebuild_slice(map,0)
		overlay.rebuild(map,renderer,0)
		await host.get_tree().process_frame
		for i in range(3):
			var started := Time.get_ticks_usec()
			var metadata: Dictionary = doc.metadata(props,[],[],Vector4.ZERO)
			map.begin_journal()
			stats.record("Snapshot historique",started)
			var p := Vector4i(side,0,i,0)
			var bounds: Dictionary = volume.bounds(p,p)
			started = Time.get_ticks_usec()
			volume.apply(map,bounds,false,4)
			stats.record("TileMap ajout rampe",started)
			started = Time.get_ticks_usec()
			var changes: Dictionary = map.end_journal()
			stats.record("Commit historique",started)
			started = Time.get_ticks_usec()
			renderer.rebuild_slice(map,0,changes)
			stats.record("Rebuild cubes",started)
			started = Time.get_ticks_usec()
			overlay.rebuild(map,renderer,0)
			stats.record("Rebuild primitives",started)
			started = Time.get_ticks_usec()
			tools.cached_query.clear()
			tools.intersect_spatial(Vector3(-2,0,0),Vector3.RIGHT,renderer,map)
			stats.record("Raycast selection",started)
			started = Time.get_ticks_usec()
			map.apply_journal(changes,false)
			assert(metadata == doc.metadata(props,[],[],Vector4.ZERO))
			stats.record("Restore historique",started)
			renderer.rebuild_slice(map,0,changes)
			overlay.rebuild(map,renderer,0)
			await host.get_tree().process_frame
		var block := "\n=== %d cellules (%d^3) ===\n" % [side*side*side,side]
		block += stats.report()
		print(block)
		report += block
		host.remove_child(root)
		root.queue_free()
		await host.get_tree().process_frame
	var file := FileAccess.open("user://architect_benchmark.txt",FileAccess.WRITE)
	if file != null:
		file.store_string(report)
		file.close()
		print("Rapport : ",ProjectSettings.globalize_path("user://architect_benchmark.txt"))
	print("=== FIN BENCHMARK ===")
