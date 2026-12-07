extends RefCounted
const Dither = preload("res://core4d/entity_dither.gdshader")
const DURATION: float = 0.15

static func advance(value: float, target: bool, delta: float) -> float:
	return move_toward(value, 1.0 if target else 0.0, maxf(delta, 0.0) / DURATION)

static func eased(value: float) -> float:
	return value * value * (3.0 - 2.0 * value)

static func update(root: Node3D, target: bool, delta: float) -> float:
	var progress: float = root.get_meta("visibility_progress", 0.0)
	progress = advance(progress, target, delta)
	root.set_meta("visibility_progress", progress)
	root.visible = progress > 0.0
	return eased(progress)

# Keep original materials alive: NPC lighting still writes their albedo.
static func apply(root: Node3D, coverage: float) -> void:
	if not root.visible:
		return
	if not root.has_meta("dither_parts"):
		var parts: Array = []
		for child in root.find_children("*", "MeshInstance3D", true, false):
			var part := child as MeshInstance3D
			var original := part.material_override as StandardMaterial3D
			if original == null:
				continue
			var material := ShaderMaterial.new()
			material.shader = Dither
			parts.append([part, original, material])
		root.set_meta("dither_parts", parts)
	for entry in root.get_meta("dither_parts"):
		var part: MeshInstance3D = entry[0]
		var original: StandardMaterial3D = entry[1]
		var material: ShaderMaterial = entry[2]
		if coverage >= 1.0:
			if part.material_override != original:
				part.material_override = original
			continue
		if material.get_shader_parameter("coverage") != coverage:
			material.set_shader_parameter("coverage", coverage)
		if material.get_shader_parameter("tint") != original.albedo_color:
			material.set_shader_parameter("tint", original.albedo_color)
		var glow := Color.BLACK
		if original.emission_enabled:
			glow = original.emission * original.emission_energy_multiplier
		if material.get_shader_parameter("glow") != glow:
			material.set_shader_parameter("glow", glow)
		if part.material_override != material:
			part.material_override = material
