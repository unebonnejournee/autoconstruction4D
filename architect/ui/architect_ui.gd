extends Control

var host
var coordinates: HBoxContainer
var footer: HBoxContainer
var workspace: Control
var hierarchy: VBoxContainer
var primitive_controls: VBoxContainer
var dimension_controls: VBoxContainer
var prop_controls: VBoxContainer
var npc_controls: VBoxContainer
var selection_controls: VBoxContainer
var clipboard_controls: VBoxContainer
var group_controls: VBoxContainer
var rotation_selector: OptionButton
var delete_button: Button
var npc_button: Button
var spawn_button: Button
var inspector_title: Label
var right_panel: VSplitContainer
var toolbar: VBoxContainer
var stats_panel: PanelContainer
var stats_scroll: ScrollContainer
var stats_label: Label
var entity_summary: Label
var scale_factor := 1.0
var base_sizes: Dictionary = {}
var group_context := false
var status_summary: Label
var clipboard_context := false
const SETTINGS := "user://architect_ui.cfg"

func panel(parent: Control) -> VBoxContainer:
	var frame := PanelContainer.new()
	parent.add_child(frame)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("292c31")
	frame.add_theme_stylebox_override("panel",style)
	var margin := MarginContainer.new()
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,8)
	frame.add_child(margin)
	var content := VBoxContainer.new()
	margin.add_child(content)
	return content

func heading(parent: Control, title: String) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size",17)
	parent.add_child(label)
	return label

func menu(parent: Control, title: String, entries: Array) -> void:
	var button := MenuButton.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	var popup := button.get_popup()
	for i in range(entries.size()):
		popup.add_item(entries[i][0],i)
	popup.id_pressed.connect(func(id: int): entries[id][1].call())

func action(parent: Control, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func icon_button(name_text: String, key: String, title: String, callback: Callable) -> Button:
	var button := action(toolbar,"",callback)
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(52,52)
	button.icon = load("res://architect/ui/icons/"+name_text+".svg")
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width",26)
	button.tooltip_text = title+" ("+key+")"
	var shortcut := Label.new()
	shortcut.text = key
	shortcut.modulate = Color("aeb7c2")
	shortcut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shortcut.add_theme_font_size_override("font_size",11)
	button.add_child(shortcut)
	shortcut.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	shortcut.offset_left = -17
	shortcut.offset_top = -18
	shortcut.offset_right = -3
	shortcut.offset_bottom = -2
	return button

func controls(parent: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	parent.add_child(box)
	return box

func choose_tool(value: int) -> void:
	group_context = false
	clipboard_context = false
	host.set_remove_mode(false)
	host.set_tool(value)

func build(editor) -> void:
	host = editor
	var config := ConfigFile.new()
	if config.load(SETTINGS) == OK:
		scale_factor = clampf(float(config.get_value("ui","scale",1.0)),1.0,2.0)
	else:
		scale_factor = clampf(DisplayServer.screen_get_scale() / (2.0 if DisplayServer.screen_get_scale() >= 2.0 else 1.0),1.0,2.0)
	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation",1)
	var header := panel(root)
	var menus := HBoxContainer.new()
	header.add_child(menus)
	heading(menus,"BABEL ARCHITECT")
	menu(menus,"Fichier",[["Ouvrir JSON",host.choose_file.bind(false)],["Sauver JSON",host.choose_file.bind(true)]])
	menu(menus,"Édition",[["Annuler",host.undo],["Rétablir",host.redo],["Couper sélection",host.cut_selection],["Presse-papiers 4D",func(): clipboard_context = true; group_context = false; sync(host)]])
	var scales: Array = [["Échelle automatique",func(): set_ui_scale(1.0 if DisplayServer.screen_get_scale() >= 2.0 else clampf(DisplayServer.screen_get_scale(),1.0,2.0))],["Cadrer (F)",host.focus_slice],["Recentrer spawn (Home)",host.reset_camera]]
	for factor in [1.0,1.25,1.5,1.75,2.0]:
		scales.append(["Échelle %d %%" % int(factor*100),set_ui_scale.bind(factor)])
	scales.append(["Constructions des Batisseurs : afficher / masquer",host.toggle_evolution_preview])
	menu(menus,"Affichage",scales)
	menu(menus,"Monde",[["Importer Ecosystem Megastructure",host.import_game_world.bind("res://world/ecosystem_megastructure.json")],["Importer monde du jeu",host.import_game_world.bind("res://world/megastructure.json")],["Importer World JSON",host.choose_world_file.bind(false)],["Exporter World JSON",host.choose_world_file.bind(true)]])
	var stretch := Control.new()
	stretch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menus.add_child(stretch)
	action(menus,"Statistiques · F3",func(): host.perf.toggle())
	action(menus,"▶ Playtest · F9",host.start_playtest.bind(false))
	action(menus,"▶ Playtest persistant",host.start_playtest.bind(true))
	coordinates = HBoxContainer.new()
	header.add_child(coordinates)
	action(coordinates,"↻ R",func(): host.rotate_placement())
	action(coordinates,"Reset 0",host.reset_placement_rotation)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(body)
	toolbar = panel(body)
	host.tool_buttons[5] = icon_button("select","M","Sélection",choose_tool.bind(5))
	host.tool_buttons[0] = icon_button("add","B","Primitive",choose_tool.bind(0))
	delete_button = icon_button("delete","X","Suppression",func(): choose_tool(0); host.set_remove_mode(true))
	host.tool_buttons[2] = icon_button("volume","T","Volume",choose_tool.bind(2))
	host.tool_buttons[4] = icon_button("props","P","Props",choose_tool.bind(4))
	npc_button = icon_button("npc","N","PNJ",func(): group_context = false; clipboard_context = false; host.add_actor())
	spawn_button = icon_button("spawn","S","Spawn",func(): group_context = false; clipboard_context = false; host.set_spawn())
	var split := HSplitContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(split)
	workspace = Control.new()
	workspace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workspace.custom_minimum_size.x = 100
	split.add_child(workspace)
	right_panel = VSplitContainer.new()
	right_panel.custom_minimum_size.x = 320
	split.add_child(right_panel)
	var upper := panel(right_panel)
	upper.get_parent().get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	heading(upper,"HIÉRARCHIE")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	upper.add_child(scroll)
	hierarchy = VBoxContainer.new()
	hierarchy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(hierarchy)
	heading(hierarchy,"Groupes 4D")
	action(hierarchy,"+ Créer / gérer les groupes",func(): group_context = true; clipboard_context = false; sync(host))
	entity_summary = Label.new()
	hierarchy.add_child(entity_summary)
	var lower := panel(right_panel)
	lower.get_parent().get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector_title = heading(lower,"PROPRIÉTÉS")
	var inspector_scroll := ScrollContainer.new()
	inspector_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lower.add_child(inspector_scroll)
	var inspector := VBoxContainer.new()
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector_scroll.add_child(inspector)
	primitive_controls = controls(inspector)
	dimension_controls = controls(inspector)
	prop_controls = controls(inspector)
	npc_controls = controls(inspector)
	selection_controls = controls(inspector)
	clipboard_controls = controls(inspector)
	group_controls = controls(inspector)
	footer = HBoxContainer.new()
	panel(root).add_child(footer)
	status_summary = heading(footer, "")

func sync(editor) -> void:
	var actor: bool = editor.pending_placement == "actor"
	var spawn: bool = editor.pending_placement == "spawn"
	var normal: bool = not actor and not spawn and not group_context and not clipboard_context
	primitive_controls.visible = normal and editor.tool in [0,2,5] and not editor.remove_mode
	dimension_controls.visible = normal and editor.tool in [2,5]
	prop_controls.visible = normal and editor.tool == 4
	npc_controls.visible = actor
	selection_controls.visible = normal and editor.tool == 5
	clipboard_controls.visible = clipboard_context
	group_controls.visible = group_context
	inspector_title.text = "GROUPES" if group_context else ("PRESSE-PAPIERS" if clipboard_context else ("PNJ" if actor else ("SPAWN" if spawn else "PROPRIÉTÉS")))
	rotation_selector.select(editor.rotation_plane)
	npc_button.set_pressed_no_signal(actor)
	spawn_button.set_pressed_no_signal(spawn)
	for key in editor.tool_buttons:
		editor.tool_buttons[key].set_pressed_no_signal(normal and editor.tool == key and not editor.remove_mode)
	delete_button.set_pressed_no_signal(normal and editor.remove_mode)
	status_summary.text = "%d cellules" % editor.tilemap.get_tile_count()
	entity_summary.text = "Props : %d\nPNJ : %d\nSpawn : %s" % [editor.editor_props.records.size(),editor.actors.size(),str(editor.spawn)]

func setup_stats(perf) -> void:
	stats_panel = perf.panel
	stats_label = perf.label
	stats_panel.remove_child(stats_label)
	var box := VBoxContainer.new()
	stats_panel.add_child(box)
	stats_scroll = ScrollContainer.new()
	stats_scroll.custom_minimum_size = Vector2(340,280)
	box.add_child(stats_scroll)
	stats_scroll.add_child(stats_label)
	action(box,"Réinitialiser · F2",func(): perf.samples.clear())
	action(box,"Benchmark · F7",func(): host.run_benchmark.call_deferred())
	stats_panel.mouse_filter = Control.MOUSE_FILTER_STOP

func set_ui_scale(value: float) -> void:
	scale_factor = value
	var config := ConfigFile.new()
	config.set_value("ui","scale",value)
	config.save(SETTINGS)
	apply_scale()

func apply_scale() -> void:
	var factor := scale_factor
	var t := Theme.new()
	t.default_font_size = roundi(15*factor)
	var selected := StyleBoxFlat.new()
	selected.bg_color = Color("42678c")
	selected.set_corner_radius_all(4)
	t.set_stylebox("pressed","Button",selected)
	theme = t
	for node in find_children("*","Control",true,false):
		if not base_sizes.has(node):
			base_sizes[node] = [node.custom_minimum_size, node.get_theme_font_size("font_size") if node.has_theme_font_size_override("font_size") else 0]
		var base: Array = base_sizes[node]
		node.custom_minimum_size = base[0]*factor
		if node is Label and node.get_parent() is Button:
			node.offset_left = -17*factor
			node.offset_top = -18*factor
			node.offset_right = -3*factor
			node.offset_bottom = -2*factor
		if base[1] > 0:
			node.add_theme_font_size_override("font_size",roundi(maxi(15,base[1])*factor) if not node.get_parent() is Button else roundi(11*factor))
		if node is Button and node.icon != null:
			node.add_theme_constant_override("icon_max_width",roundi(26*factor))
		if node is Button or node is SpinBox or node is LineEdit:
			node.custom_minimum_size.y = maxf(node.custom_minimum_size.y,32*factor)
	if is_instance_valid(stats_panel):
		stats_panel.offset_left = -430*factor
		stats_panel.offset_top = 110*factor
