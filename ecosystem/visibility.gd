extends RefCounted

var mode := 0
var target := Vector3.ZERO
var axis := Vector3.BACK
var radius := 4.0
var materials: Dictionary = {}
var window_enabled := false
var window_center := Vector3.ZERO
var window_half_size := 15.5
var beam_length := 0.0

func update_window(center: Vector3, half_size: float, length_to_camera: float) -> void:
	if window_enabled and window_center==center and window_half_size==half_size and is_equal_approx(beam_length,length_to_camera): return
	window_enabled=true
	window_center=center
	window_half_size=half_size
	beam_length=length_to_camera
	for m in materials.values(): apply(m)


func region(p: Vector3) -> bool:
	var d := p-target
	var t := d.dot(axis)
	return mode!=0 and t>0.75 and (d-axis*t).length()<radius and p.y>target.y-0.8

func apply(material: ShaderMaterial) -> void:
	material.set_shader_parameter("cut_mode",mode)
	material.set_shader_parameter("cut_target",target)
	material.set_shader_parameter("cut_axis",axis)
	material.set_shader_parameter("cut_radius",radius)
	material.set_shader_parameter("window_enabled",window_enabled)
	material.set_shader_parameter("window_center",window_center)
	material.set_shader_parameter("window_half_size",window_half_size)
	material.set_shader_parameter("beam_length",beam_length)

func update(next_mode: int, camera_position: Vector3, focus: Vector3, reach: float) -> bool:
	var next_axis := (camera_position-focus).normalized()
	if mode==next_mode and target.is_equal_approx(focus) and axis.is_equal_approx(next_axis) and is_equal_approx(radius,reach): return false
	mode=next_mode
	target=focus
	axis=next_axis
	radius=reach
	for material in materials.values(): apply(material)
	return true

func material(color: Color, editor: bool, glow: bool=false) -> ShaderMaterial:
	var key := str([color,editor,glow])
	if not materials.has(key):
		var m := ShaderMaterial.new()
		m.shader=preload("res://ecosystem/entity_cut.gdshader")
		m.set_shader_parameter("tint",color)
		m.set_shader_parameter("editor_mode",editor)
		m.set_shader_parameter("glowing",glow)
		apply(m)
		materials[key]=m
	return materials[key]
