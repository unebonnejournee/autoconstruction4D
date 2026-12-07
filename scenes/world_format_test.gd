extends Node
const TileMapScript = preload("res://core4d/tilemap4d.gd")
const Builder = preload("res://world/world_builder.gd")
const Compiler = preload("res://world/world_compiler.gd")
const Props = preload("res://props/prop_placements.gd")
const NPCs = preload("res://npc/npc_manager.gd")

func _ready() -> void:
	var legacy = TileMapScript.new()
	var migrated = TileMapScript.new()
	Builder.new().build(legacy)
	var compiler = Compiler.new()
	if not compiler.load_world(Compiler.WORLD_PATH, migrated):
		push_error(compiler.error_message)
		return
	var checks := {
		"Cellules": legacy.tiles == migrated.tiles,
		"Plans 4D": legacy.custom_geometry == migrated.custom_geometry,
		"Props": Props.get_placements() == compiler.placements,
		"Zones PNJ": NPCs.SPAWN_ZONES == compiler.zones,
		"Spawn": compiler.spawn == Vector4(-24, 1.35, -8, 0),
		"Respawn": compiler.respawn_height == -15.0
	}
	var passed: int = 0
	for key in checks:
		print("[OK] " if checks[key] else "[ECHEC] ", key)
		if checks[key]: passed += 1
	print("BABEL World Format : %d / %d" % [passed, checks.size()])
	print("Cellules historiques : ", legacy.get_tile_count(), " / JSON : ", migrated.get_tile_count())
	if passed != checks.size():
		push_error("Migration non equivalente")
