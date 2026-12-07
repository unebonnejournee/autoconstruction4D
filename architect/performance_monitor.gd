extends RefCounted

var samples: Dictionary = {}
var label: Label
var panel: PanelContainer
var elapsed := 0.0
var enabled := false

func setup(parent: Control) -> void:
	panel = PanelContainer.new()
	parent.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -390
	panel.offset_right = -12
	panel.offset_top = 48
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label = Label.new()
	label.add_theme_font_size_override("font_size", 13)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	panel.hide()

func toggle() -> void:
	enabled = not enabled
	panel.visible = enabled
	elapsed = 1.0

func record(key: String, started: int) -> void:
	var ms := float(Time.get_ticks_usec() - started) / 1000.0
	var s: Dictionary = samples.get(key, {"n":0,"sum":0.0,"max":0.0,"last":0.0})
	s["n"] += 1
	s["sum"] += ms
	s["max"] = maxf(s["max"],ms)
	s["last"] = ms
	samples[key] = s

func report() -> String:
	var out := "Dernier / moyenne / max (ms) | n\n"
	for key in samples:
		var s: Dictionary = samples[key]
		out += "%s: %.2f / %.2f / %.2f | %d\n" % [key,s["last"],s["sum"]/s["n"],s["max"],s["n"]]
	return out

func tick(delta: float, total: int, visible: int, extra: String = "") -> void:
	if not enabled:
		return
	elapsed += delta
	if elapsed < 0.5:
		return
	elapsed = 0.0
	label.text = "ARCHITECT PERFORMANCE | F3\nFPS %d | cellules %d / %d\nDraw calls %d | primitives %d\n" % [Engine.get_frames_per_second(),visible,total,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))]
	label.text += extra + "\n" + report() + "F7 : benchmark console | F2 : reset mesures"
