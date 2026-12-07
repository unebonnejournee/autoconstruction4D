extends "res://scenes/ecosystem_lab.gd"

func _ready() -> void:
	var compiler = preload("res://world/world_compiler.gd").new()
	var map = preload("res://core4d/tilemap4d.gd").new()
	if not compiler.load_world("res://world/ecosystem_megastructure.json",map):
		push_error(compiler.error_message)
		return
	configure_playtest(map,compiler)
	enable_evolution(compiler.document)
	test_fixed_existing_npcs = true
	super._ready()
	embedded_playtest=false
