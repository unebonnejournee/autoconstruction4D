extends Node3D

const TileMapScript = preload("res://core4d/tilemap4d.gd")
const CameraScript = preload("res://architect/editor_camera.gd")
const GridScript = preload("res://architect/editor_grid.gd")
const RendererScript = preload("res://architect/editor_renderer.gd")
const ToolsScript = preload("res://architect/construction_tools.gd")
const VolumeScript = preload("res://architect/volume_tools.gd")
const PreviewScript = preload("res://architect/volume_preview.gd")
const PropsScript = preload("res://architect/editor_props.gd")
const VERSION := "0.08.03.8.3.3.3 EXP"
var visibility_mode := 0
var visibility_button: Button
var builder_picker: OptionButton
var builder_settings := {"specialisation":"Plateformes","attente_min":5.0,"attente_max":15.0,"fondu":3.0,"vitesse":0.4,"limite":200}
var npc_existence := 0
var npc_turns := 0
var npc_height := 1.8
var npc_extent := 1.5
var npc_height_spin: SpinBox
var ui
var groups = preload("res://architect/group_manager.gd").new()
var group_id := ""
var group_pick := false
var group_list: ItemList
var group_name: LineEdit
var group_delta: Array[SpinBox] = []
var group_ui_key := ""
var perf = preload("res://architect/performance_monitor.gd").new()
var benchmark_running := false
var world_bridge = preload("res://architect/world_bridge.gd").new()
var observing := false
var document = preload("res://architect/world_document.gd").new()
var overlay = preload("res://architect/geometry_overlay.gd").new()
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []
var objects: Array = []
var actors: Array = []
var spawn := Vector4(0,2,0,0)
var primitive_id := 1
var param_bottom := Vector4i(-2,0,0,0)
var param_top := Vector4i(2,0,0,0)
var rotation_plane := 1
var npc_kind := 0
var param_panel: VBoxContainer
var npc_choice: OptionButton
var npc_existence_choice: OptionButton
const NPC_NAMES = ["Explorateur", "Sentinelle", "Creature", "Bâtisseur"]
const NPC_COLORS = [Color(0.45,0.65,0.85),Color(0.85,0.55,0.25),Color(0.55,0.8,0.35),Color(0.85,0.65,0.25)]
var primitive_turns: Array[int] = []
var primitive_preview := MeshInstance3D.new()
var markers := Node3D.new()
var preview_key := ""
var placement_preview = preload("res://architect/placement_preview4d.gd").new()
var pending_placement := ""
var parametric_brush := false
var visual_planes: Array[Dictionary] = []
var visual_points: Array[Vector3] = []
var visual_brush := false
var primitive_editor: Window
const RotationMath = preload("res://core4d/tile_rotation4d.gd")
const GeometryMath = preload("res://core4d/tile_geometry4d.gd")
const SectionMath = preload("res://core4d/section4d.gd")
const MeshMath = preload("res://core4d/mesh_builder4d.gd")
var playtest: Node3D
var playtest_layer: CanvasLayer
var playtest_closing := false
var file_dialog: FileDialog
var rotated_edit := false

var clipboard = preload("res://architect/dimensional_clipboard.gd").new()
var paste_clipboard = preload("res://architect/dimensional_clipboard.gd").new()
var selected_volume: Dictionary = {}
var paste_end: int = 0
var paste_mode: OptionButton
var copy_props: CheckBox
var clipboard_label: Label
var saved_target := Vector3.ZERO
var saved_size := 20.0
const PANEL_WIDTH := 250.0
const RIGHT_WIDTH := 270.0
const HEADER_HEIGHT := 36.0
const FOOTER_HEIGHT := 34.0
const CREATE_DEMO := false

enum Tool { CUBE, TWO_POINTS, DIMENSIONS, SURFACE, PROPS, SELECT }
var tilemap = TileMapScript.new()
var tools = ToolsScript.new()
var volumes = VolumeScript.new()
var editor_camera: CameraScript
var editor_grid: GridScript
var editor_renderer: RendererScript
var volume_preview: PreviewScript
var editor_props: PropsScript
var dragging := false
var drag_auto_axis := 1
var drag_reference_cell := Vector4i.ZERO
const DragMath = preload("res://architect/drag_plane.gd")
var drag_plane_mode := 0
var drag_axis := 1
var drag_depth := 0
var drag_grid_offset := Vector4i.ZERO
var drag_projection_valid := false
var drag_plane_choice: OptionButton
var drag_removing := false
var drag_start_mouse := Vector2.ZERO
var prop_choice: OptionButton
var active_w: int = 0
var construction_y: int = 0
var placement_mode: int = ToolsScript.PlacementMode.AUTO
var tool: int = Tool.CUBE
var remove_mode := false
var anchor_set := false
var anchor := Vector4i.ZERO
var dimensions := Vector4i(4,4,4,1)
var current_selection: Dictionary = {"valid":false}
var current_volume: Dictionary = {}
var status_message := "Pret"
var updating_interface := false
var interface_root: Control
var sidebar_content: BoxContainer
var y_spin: SpinBox
var w_spin: SpinBox
var dimension_spins: Array[SpinBox] = []
var tool_buttons: Dictionary = {}
var placement_buttons: Array[Button] = []
var add_button: Button
var remove_button: Button
var count_label: Label
var mode_label: Label
var volume_label: Label
var coordinates_label: Label
var status_label: Label

const Evolution = preload("res://ecosystem/world_evolution.gd")
const SESSION_CONFIG := "user://architect_session.cfg"
var persistent_playtest := false
var evolution_preview := Node3D.new()
var evolution_preview_material: ShaderMaterial
var evolution_preview_map = TileMapScript.new()
var evolution_preview_enabled := true
var evolution_preview_w := 1000001
const EvolutionSection = preload("res://core4d/section4d.gd")
const EvolutionMesh = preload("res://core4d/mesh_builder4d.gd")

func refresh_evolution_preview(key: String = "") -> void:
	if key.is_empty(): key = current_evolution_key()
	var saved: Dictionary = Evolution.read_state(key)
	evolution_preview_map.clear()
	Evolution.apply_cells(evolution_preview_map,saved.get("cells",{}))
	evolution_preview_w = 1000001
	rebuild_evolution_preview()
	print("BABEL Architect evolution : ",key," | ",evolution_preview_map.get_tile_count()," cellules")

func toggle_evolution_preview() -> void:
	evolution_preview_enabled = not evolution_preview_enabled
	evolution_preview.visible = evolution_preview_enabled
	status_message = "Constructions autonomes : " + ("visibles" if evolution_preview_enabled else "masquees")
	update_interface()

func rebuild_evolution_preview() -> void:
	if evolution_preview_w == active_w: return
	evolution_preview_w = active_w
	for child in evolution_preview.get_children():
		evolution_preview.remove_child(child)
		child.queue_free()
	if evolution_preview_material == null:
		evolution_preview_material = ShaderMaterial.new()
		evolution_preview_material.shader = preload("res://architect/cube_cut.gdshader")
		evolution_preview_material.set_shader_parameter("base_color", Color(0.88, 0.65, 0.38, 1.0))
	editor_renderer.cut_visibility.apply(evolution_preview_material)
	for q: Vector4i in evolution_preview_map.tiles:
		if q.w != active_w or tilemap.has_tile(q): continue
		var pivot := Vector4(q.x,q.y,q.z,q.w)
		var section: Dictionary = EvolutionSection.intersect(evolution_preview_map.get_tile_planes(q),q,pivot,0.0)
		if not section.get("valid",false): continue
		var instance := MeshInstance3D.new()
		instance.mesh = EvolutionMesh.build_mesh(section)
		instance.material_override = evolution_preview_material
		instance.position = Vector3(q.x,q.y,q.z)
		evolution_preview.add_child(instance)
	evolution_preview.visible = evolution_preview_enabled


func remember_document(path: String, kind: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SESSION_CONFIG)
	cfg.set_value("document","path",path)
	cfg.set_value("document","kind",kind)
	cfg.save(SESSION_CONFIG)

func reopen_document() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SESSION_CONFIG)!=OK: return
	persistent_playtest = false
	var path: String = str(cfg.get_value("document","path",""))
	if path.is_empty() or not FileAccess.file_exists(path): return
	if cfg.get_value("document","kind","")=="world": import_game_world(path)
	else: load_file(path)

func toggle_persistent_playtest() -> void:
	persistent_playtest = not persistent_playtest
	var cfg := ConfigFile.new()
	cfg.load(SESSION_CONFIG)
	cfg.set_value("playtest","persistent",persistent_playtest)
	cfg.save(SESSION_CONFIG)
	status_message = "Playtest persistant" if persistent_playtest else "Playtest temporaire"
	update_interface()

func current_evolution_key() -> String:
	return Evolution.key_for(world_bridge.export_document(tilemap,editor_props.records,actors,spawn))

func import_evolution() -> void:
	var key := current_evolution_key()
	var saved: Dictionary = Evolution.read_state(key)
	if saved.is_empty():
		status_message="Aucune evolution pour ce document"
		update_interface()
		return
	checkpoint()
	var count: int = Evolution.apply_cells(tilemap,saved.cells)
	var changes: Dictionary = tilemap.before_cells.duplicate()
	finish_transaction()
	rebuild_world(changes)
	status_message="Evolution importee : %d cellules" % count
	update_interface()

func reset_evolution() -> void:
	var key := current_evolution_key()
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text="Supprimer la sauvegarde evolutive de ce monde ? Le document initial reste intact."
	add_child(dialog)
	dialog.confirmed.connect(func(): Evolution.clear_state(key); dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func _ready() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.075,0.085,0.095)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env_node.environment = env
	add_child(env_node)
	editor_camera = CameraScript.new()
	editor_camera.name = "EditorCamera"
	add_child(editor_camera)
	editor_grid = GridScript.new()
	editor_grid.name = "EditorGrid"
	add_child(editor_grid)
	editor_renderer = RendererScript.new()
	editor_renderer.name = "EditorRenderer"
	add_child(editor_renderer)
	volume_preview = PreviewScript.new()
	volume_preview.name = "VolumePreview"
	add_child(volume_preview)
	editor_props = PropsScript.new()
	add_child(editor_props)
	add_child(overlay)
	add_child(evolution_preview)
	add_child(markers)
	add_child(primitive_preview)
	add_child(placement_preview)
	var ghost_mat := StandardMaterial3D.new()
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.albedo_color = Color(0.25,0.75,1,0.5)
	primitive_preview.material_override = ghost_mat
	primitive_preview.hide()
	create_interface()
	perf.setup(interface_root)
	ui.setup_stats(perf)
	ui.apply_scale()
	if CREATE_DEMO:
		tilemap.fill_box(Vector4i(-4,0,-4,0),Vector4i(4,0,4,0),1)
		for x in [-3,3]:
			for z in [-3,3]:
				tilemap.fill_box(Vector4i(x,1,z,0),Vector4i(x,5,z,0),1)
		tilemap.fill_box(Vector4i(-4,6,-4,0),Vector4i(4,6,4,0),1)
		tilemap.fill_box(Vector4i(-2,0,-2,1),Vector4i(2,0,2,1),1)
	rebuild_world()
	reset_camera()
	update_grid()
	update_interface()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("BABEL ARCHITECT ",VERSION," initialise")
	reopen_document.call_deferred()

func make_label(content: String, font_size: int = 13) -> Label:
	var item := Label.new()
	item.text = content
	item.add_theme_font_size_override("font_size",font_size)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item

func make_button(content: String, callback: Callable, toggle: bool = false) -> Button:
	var item := Button.new()
	item.text = content
	item.custom_minimum_size.y = 30
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.focus_mode = Control.FOCUS_NONE
	item.toggle_mode = toggle
	item.pressed.connect(callback)
	return item

func panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	return style

func section(content: String) -> void:
	var item := make_label(content,12)
	item.modulate = Color(0.65,0.70,0.75)
	sidebar_content.add_child(item)

func separator() -> void:
	sidebar_content.add_child(HSeparator.new())

func spacer(parent: Control) -> void:
	var item := Control.new()
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)

func margin_box(parent: Control, amount: int) -> MarginContainer:
	var margin := MarginContainer.new()
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,amount)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(margin)
	return margin

func create_interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = preload("res://architect/ui/architect_ui.tscn").instantiate()
	layer.add_child(ui)
	interface_root = ui
	ui.build(self)
	sidebar_content = ui.coordinates
	y_spin = coordinate_control("Y",construction_y,-1000000,1000000,on_y_changed)
	w_spin = coordinate_control("W",active_w,-1000000,1000000,on_w_changed)
	drag_plane_choice = OptionButton.new()
	drag_plane_choice.focus_mode = Control.FOCUS_NONE
	for plane_name in ["U / ↑ - Plan auto", "↓ - Plan XZ", "← - Plan XY", "→ - Plan YZ"]:
		drag_plane_choice.add_item(plane_name)
	drag_plane_choice.item_selected.connect(set_drag_plane_mode)
	sidebar_content.add_child(drag_plane_choice)
	var rotation := OptionButton.new()
	for name_text in ["Rotation XY (4)","Rotation XZ (5)","Rotation YZ (6)"]:
		rotation.add_item(name_text)
	rotation.select(rotation_plane)
	rotation.focus_mode = Control.FOCUS_NONE
	rotation.item_selected.connect(choose_rotation_plane)
	sidebar_content.add_child(rotation)
	ui.rotation_selector = rotation
	visibility_button=make_button("Opaque · V",cycle_visibility)
	sidebar_content.add_child(visibility_button)
	sidebar_content = ui.primitive_controls
	var primitives := OptionButton.new()
	for title in ["Cube","Demi-cube","Quart de cube","Rampe","Rampe basse","Rampe haute","Rampe inversee","Rampe suspendue","Double pente","Primitive personnalisee"]:
		primitives.add_item(title)
	primitives.focus_mode = Control.FOCUS_NONE
	primitives.item_selected.connect(func(index: int) -> void: primitive_id = mini(index+1,9); parametric_brush = index == 9; visual_brush = index == 9 and not visual_planes.is_empty(); update_interface())
	sidebar_content.add_child(primitives)
	param_panel = VBoxContainer.new()
	sidebar_content.add_child(param_panel)
	var left_content := sidebar_content
	sidebar_content = param_panel
	sidebar_content.add_child(make_button("Editer les sommets 3D", open_primitive_editor))
	sidebar_content.add_child(make_button("Appliquer a selection", apply_parametric))
	sidebar_content = left_content
	sidebar_content = ui.dimension_controls
	var axes: Array[String] = ["X","Y","Z","W"]
	for i in range(4):
		dimension_spins.append(coordinate_control(axes[i],dimensions[i],1,1000,on_dimension_changed.bind(i)))
	volume_label = make_label("",12)
	volume_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sidebar_content.add_child(volume_label)
	sidebar_content.add_child(make_button("Annuler le trace (Esc)",cancel_trace))
	sidebar_content = ui.prop_controls
	var category_choice := OptionButton.new()
	category_choice.focus_mode = Control.FOCUS_NONE
	var categories := ["Tous", "Végétaux", "Mobilier", "Éclairages", "Décoration", "Équipements", "Industriel"]
	for category in categories:
		category_choice.add_item(category)
	sidebar_content.add_child(category_choice)
	prop_choice = OptionButton.new()
	prop_choice.focus_mode = Control.FOCUS_NONE
	sidebar_content.add_child(prop_choice)
	category_choice.item_selected.connect(refresh_prop_category)
	prop_choice.item_selected.connect(func(index: int) -> void:
		editor_props.kind = prop_choice.get_item_id(index)
		set_tool(Tool.PROPS)
	)
	refresh_prop_category(0)
	sidebar_content = ui.npc_controls
	npc_choice = OptionButton.new()
	npc_choice.focus_mode = Control.FOCUS_NONE
	for title in NPC_NAMES:
		npc_choice.add_item(title)
	npc_choice.item_selected.connect(func(index: int):
		npc_kind=index
		npc_height=float([1.8,2.5,6.0,1.8][index])
		npc_existence = 0
		npc_existence_choice.select(npc_existence)
		npc_height_spin.set_value_no_signal(npc_height)
		add_actor())
	sidebar_content.add_child(npc_choice)
	var existence := OptionButton.new()
	npc_existence_choice = existence
	for title in ["Fixe sur W","Mobile W","Étendu W","Omnidimensionnel"]: existence.add_item(title)
	existence.item_selected.connect(func(i: int): npc_existence=i)
	sidebar_content.add_child(existence)
	npc_height_spin=coordinate_control("Hauteur (m)",18,10,200,set_npc_height,0.1)
	coordinate_control("Demi-étendue W",3,1,40,set_npc_extent,0.5)
	var special := OptionButton.new()
	var specs := ["Aléatoire","Escaliers","Ponts","Grottes","Piliers","Murs","Plateformes","Arches","Labyrinthes"]
	for name in specs: special.add_item(name)
	special.select(6)
	special.item_selected.connect(func(i: int): builder_settings.specialisation=specs[i])
	sidebar_content.add_child(make_label("Spécialisation Bâtisseur"))
	sidebar_content.add_child(special)
	coordinate_control("Attente min (s)",5,0,60,func(v: float): builder_settings.attente_min=v)
	coordinate_control("Attente max (s)",15,0,60,func(v: float): builder_settings.attente_max=v)
	coordinate_control("Fondu (s)",6,1,20,func(v: float): builder_settings.fondu=v,0.5)
	coordinate_control("Vitesse (m/s)",4,1,30,func(v: float): builder_settings.vitesse=v,0.1)
	coordinate_control("Limite tiles",200,1,1000,func(v: float): builder_settings.limite=int(v))
	sidebar_content.add_child(make_label("Modifier un Bâtisseur existant"))
	builder_picker = OptionButton.new()
	sidebar_content.add_child(builder_picker)
	sidebar_content.add_child(make_button("Appliquer les réglages au PNJ choisi",apply_builder_settings))
	sidebar_content = ui.selection_controls
	sidebar_content.add_child(make_button("Appliquer primitive",apply_primitive))
	sidebar_content.add_child(make_button("Appliquer primitive personnalisée",apply_parametric))
	sidebar_content.add_child(make_button("Déplacer sélection +W",move_selected))
	sidebar_content.add_child(make_button("Mémoriser objet",remember_object))
	sidebar_content.add_child(make_button("Restaurer dernier objet",restore_object))
	sidebar_content = ui.clipboard_controls
	clipboard_label = make_label("Presse-papiers vide",12)
	clipboard_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sidebar_content.add_child(clipboard_label)
	sidebar_content.add_child(make_button("Copier tranche",copy_slice))
	sidebar_content.add_child(make_button("Copier selection",copy_selection))
	copy_props = CheckBox.new()
	copy_props.text = "Inclure props"
	copy_props.button_pressed = true
	sidebar_content.add_child(copy_props)
	paste_mode = OptionButton.new()
	paste_mode.focus_mode = Control.FOCUS_NONE
	paste_mode.item_selected.connect(func(_index: int) -> void: release_keyboard_focus())
	for mode_name in ["Fusion","Sans ecrasement","Remplacement","Soustraction"]:
		paste_mode.add_item(mode_name)
	sidebar_content.add_child(paste_mode)
	sidebar_content.add_child(make_button("Coller ici",paste_here))
	sidebar_content.add_child(make_button("Soustraire ici",subtract_here))
	coordinate_control("Fin W",0,-1000000,1000000,set_paste_end)
	sidebar_content.add_child(make_button("Coller intervalle",paste_range))
	sidebar_content = ui.group_controls
	create_group_panel()
	group_list.reparent(ui.hierarchy)
	count_label = make_label("")
	mode_label = make_label("")
	ui.footer.add_child(count_label)
	count_label.hide()
	ui.footer.add_child(mode_label)
	mode_label.hide()
	coordinates_label = make_label("")
	status_label = make_label("Prêt")
	ui.footer.add_child(coordinates_label)
	spacer(ui.footer)
	ui.footer.add_child(status_label)
	add_button = tool_buttons[Tool.CUBE]
	remove_button = ui.delete_button
	ui.apply_scale()

func coordinate_control(axis: String, initial: int, minimum: int, maximum: int, callback: Callable, unit: float = 1.0) -> SpinBox:
	var row := HBoxContainer.new()
	sidebar_content.add_child(row)
	row.add_child(make_label(axis))
	var spin := SpinBox.new()
	spin.min_value = minimum * unit
	spin.max_value = maximum * unit
	spin.step = unit
	spin.rounded = unit == 1.0
	spin.value = initial * unit
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var minus := make_button("-",func() -> void: spin.value -= unit)
	minus.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(minus)
	row.add_child(spin)
	var plus := make_button("+",func() -> void: spin.value += unit)
	plus.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(plus)
	spin.value_changed.connect(callback)
	var line_edit: LineEdit = spin.get_line_edit()
	line_edit.text_submitted.connect(func(_text: String) -> void: line_edit.call_deferred("release_focus"))
	line_edit.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			line_edit.release_focus()
			line_edit.accept_event()
	)
	return spin

func release_keyboard_focus() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused):
		focused.release_focus()

func set_tool(value: int) -> void:
	if observing:
		return
	tool = value
	var keep := selected_volume.duplicate(true)
	cancel_trace()
	selected_volume = keep
	update_interface()

func set_remove_mode(value: bool) -> void:
	if observing:
		return
	remove_mode = value
	var keep := selected_volume.duplicate(true)
	cancel_trace()
	selected_volume = keep
	update_interface()

func set_placement_mode(value: int) -> void:
	if observing:
		return
	placement_mode = value
	update_interface()

func cancel_trace() -> void:
	group_pick = false
	pending_placement = ""
	placement_preview.hide()
	dragging = false
	selected_volume = {}
	editor_props.hide_ghost()
	anchor_set = false
	current_volume = {}
	volume_preview.hide()
	status_message = "Pret"
	update_interface()

func on_dimension_changed(value: float, axis: int) -> void:
	if observing:
		return
	if not updating_interface:
		dimensions[axis] = roundi(value)

func on_y_changed(value: float) -> void:
	if not updating_interface:
		set_construction_y(roundi(value))

func on_w_changed(value: float) -> void:
	if not updating_interface:
		set_active_w(roundi(value))

func set_construction_y(value: int) -> void:
	if observing:
		return
	construction_y = clampi(value,-1000000,1000000)
	update_grid()
	update_interface()

func set_active_w(value: int) -> void:
	if observing:
		return
	active_w = clampi(value,-1000000,1000000)
	rebuild_world()
	editor_props.set_slice(active_w)
	for r in editor_props.records:
		if groups.hidden.has(r["support"]): r["node"].hide()
	current_selection = {"valid":false}
	editor_renderer.hide_preview()
	volume_preview.hide()
	update_interface()

func update_grid() -> void:
	editor_grid.update_grid(editor_camera.target,editor_camera.size,construction_y)

func focus_slice() -> void:
	if observing:
		return
	if editor_renderer.get_visible_count() == 0:
		editor_camera.target = Vector3(0,construction_y,0)
		editor_camera.update_transform()
	else:
		editor_camera.focus_bounds(editor_renderer.get_bounds())
	update_grid()

func reset_camera() -> void:
	if observing:
		return
	editor_camera.reset_view()
	if active_w!=roundi(spawn.w): set_active_w(roundi(spawn.w))
	editor_camera.target = Vector3(spawn.x,spawn.y,spawn.z)
	editor_camera.update_transform()
	update_grid()

func is_in_workspace(mouse: Vector2) -> bool:
	return is_instance_valid(ui) and ui.workspace.get_global_rect().has_point(mouse) and not (perf.enabled and perf.panel.get_global_rect().has_point(mouse))

func get_selection(mouse: Vector2, removing: bool) -> Dictionary:
	if tool == Tool.SELECT:
		var selection_ray: Dictionary = tools.get_ray(editor_camera,mouse)
		if placement_mode != ToolsScript.PlacementMode.GRID:
			var selection_hit: Dictionary = tools.intersect_spatial(selection_ray["origin"],selection_ray["direction"],editor_renderer,tilemap)
			if selection_hit.get("valid",false):
				return {"valid":true,"cell":selection_hit["cell"]}
			if placement_mode == ToolsScript.PlacementMode.FACE:
				return {"valid":false}
		return tools.intersect_grid(selection_ray["origin"],selection_ray["direction"],construction_y,active_w)
	if tool == Tool.SURFACE:
		var surface_ray: Dictionary = tools.get_ray(editor_camera,mouse)
		return tools.intersect_grid(surface_ray["origin"],surface_ray["direction"],construction_y,active_w)
	if tool == Tool.CUBE:
		if removing:
			return tools.get_removal(editor_camera,mouse,editor_renderer,tilemap)
		return tools.get_placement(editor_camera,mouse,construction_y,active_w,placement_mode,editor_renderer,tilemap)
	# Volume endpoints may overlap existing cells. Grid mode also permits
	# selecting empty endpoints when carving a volume.
	var ray: Dictionary = tools.get_ray(editor_camera,mouse)
	if placement_mode != ToolsScript.PlacementMode.GRID:
		var hit: Dictionary = tools.intersect_spatial(ray["origin"],ray["direction"],editor_renderer,tilemap)
		if hit["valid"]:
			return {"valid":true,"cell":hit["cell"] if removing else hit["adjacent"]}
		if placement_mode == ToolsScript.PlacementMode.FACE:
			return {"valid":false}
	return tools.intersect_grid(ray["origin"],ray["direction"],construction_y,active_w)

func make_volume(cell: Vector4i) -> Dictionary:
	if tool == Tool.DIMENSIONS:
		return volumes.from_dimensions(cell,dimensions)
	return volumes.bounds(anchor if anchor_set else cell,constrained(cell))

func update_preview() -> void:
	var mouse := get_viewport().get_mouse_position()
	current_selection = {"valid":false}
	current_volume = {}
	editor_renderer.hide_preview()
	primitive_preview.hide()
	volume_preview.hide()
	placement_preview.hide()
	placement_preview.rotation.y = 0.0
	if is_instance_valid(editor_props.ghost):
		editor_props.ghost.hide()
	if group_pick:
		return
	if pending_placement.is_empty() and not selected_volume.is_empty() and tool == Tool.SELECT:
		volume_preview.show_volume(selected_volume,active_w,false)
		return
	if editor_camera.is_navigating() or not is_in_workspace(mouse):
		return
	if not pending_placement.is_empty():
		var target: Dictionary = placement_target(mouse)
		if target.get("valid",false):
			var p: Vector4i = target["cell"]
			if pending_placement.begins_with("paste"):
				placement_preview.show_clipboard(paste_clipboard,p,paste_mode.selected == 3,editor_props)
			else:
				if pending_placement == "actor":
					placement_preview.show_ecosystem_actor(p,npc_kind,npc_height,editor_props.catalog)
					placement_preview.rotation.y = npc_turns * PI / 2.0
				else:
					placement_preview.show_actor(p,0)
		return
	if tool == Tool.PROPS:
		var ray: Dictionary = tools.get_ray(editor_camera,mouse)
		var hit: Dictionary = tools.intersect_spatial(ray["origin"],ray["direction"],editor_renderer,tilemap)
		editor_props.preview(hit,tilemap,active_w,remove_mode)
		return
	if tool == Tool.SELECT and not selected_volume.is_empty():
		volume_preview.show_volume(selected_volume,active_w,false)
		return
	if dragging:
		current_selection = drag_endpoint(mouse)
		if current_selection.get("valid",false):
			current_volume = volumes.bounds(anchor,constrained(current_selection["cell"]))
			if not drag_removing and (primitive_id != 1 or parametric_brush) and current_volume["valid"]:
				placement_preview.show_brush(current_volume,active_w,brush_planes(),false)
			else:
				volume_preview.show_volume(current_volume,active_w,drag_removing)
		return
	current_selection = get_selection(mouse,remove_mode)
	if not current_selection["valid"]:
		return
	var cell: Vector4i = current_selection["cell"]
	if tool == Tool.CUBE:
		if remove_mode or (primitive_id == 1 and not parametric_brush):
			editor_renderer.show_preview(cell,remove_mode)
		else:
			placement_preview.show_brush(make_single_volume(cell),active_w,brush_planes(),false)
	else:
		current_volume = make_volume(cell)
		if not remove_mode and (primitive_id != 1 or parametric_brush) and current_volume.get("valid",false):
			placement_preview.show_brush(current_volume,active_w,brush_planes(),false)
		else:
			volume_preview.show_volume(current_volume,active_w,remove_mode)

func apply_construction(mouse: Vector2, removing: bool) -> void:
	if observing:
		return
	var selection: Dictionary = get_selection(mouse,removing)
	if not selection["valid"]:
		return
	var cell: Vector4i = selection["cell"]
	if tool == Tool.SELECT:
		if not anchor_set:
			selected_volume = {}
			anchor = cell
			anchor_set = true
			status_message = "A : %s | Changer W/Y puis choisir B" % str(anchor)
		else:
			selected_volume = volumes.bounds(anchor,constrained(cell))
			anchor_set = false
			status_message = "Selection W %d a %d : Cmd+C" % [selected_volume["lo"].w,selected_volume["hi"].w]
	elif tool == Tool.CUBE:
		checkpoint()
		if removing:
			tilemap.remove_tile(cell)
			editor_renderer.remove_tile(cell)
		else:
			if parametric_brush:
				place_custom_tile(cell)
			else:
				tilemap.set_tile(cell,primitive_id)
			if primitive_id != 1 or parametric_brush:
				for plane in primitive_turns:
					tilemap.rotate_tile(cell,plane,1)
			editor_renderer.add_tile(cell)
		status_message = "Cube supprime" if removing else "Cube ajoute"
		rebuild_world()
	elif tool == Tool.TWO_POINTS and not anchor_set:
		anchor = cell
		anchor_set = true
		status_message = "Point A fixe : choisir B"
	else:
		var volume: Dictionary = make_volume(cell)
		if not volume["valid"]:
			status_message = "Volume trop grand (max 100000)"
			update_interface()
			return
		checkpoint()
		var mutation_start := Time.get_ticks_usec()
		var changed: int = volumes.apply(tilemap,volume,removing,primitive_id,primitive_turns,parametric_brush,param_bottom,param_top,visual_planes if visual_brush else [])
		perf.record("TileMap volume",mutation_start)
		anchor_set = false
		rebuild_world()
		status_message = str(changed)+(" tiles supprimees" if removing else " tiles ajoutees")
	update_interface()

func update_interface() -> void:
	finish_transaction()
	refresh_group_panel()
	refresh_builder_picker()
	if not is_instance_valid(status_label):
		return
	updating_interface = true
	param_panel.visible = parametric_brush and tool in [Tool.CUBE,Tool.DIMENSIONS,Tool.SELECT]
	y_spin.set_value_no_signal(construction_y)
	w_spin.set_value_no_signal(active_w)
	for i in range(4):
		dimension_spins[i].set_value_no_signal(dimensions[i])
	for i in tool_buttons:
		tool_buttons[i].set_pressed_no_signal(i == tool)
	for i in range(placement_buttons.size()):
		placement_buttons[i].set_pressed_no_signal(i == placement_mode)
	add_button.set_pressed_no_signal(tool == Tool.CUBE and not remove_mode)
	remove_button.set_pressed_no_signal(remove_mode)
	count_label.text = "Tiles totales : %d\nTiles visibles : %d" % [tilemap.get_tile_count(),editor_renderer.get_visible_count()]
	mode_label.text = "Placement : "+["AUTO","GRILLE","FACE"][placement_mode]+"\nOutil : "+("SUPPRESSION" if remove_mode else "AJOUT")
	status_label.text = status_message
	ui.sync(self)
	updating_interface = false

func update_coordinates() -> void:
	if current_selection.get("valid",false):
		var cell: Vector4i = current_selection["cell"]
		coordinates_label.text = "X : %d    Y : %d    Z : %d    W : %d" % [cell.x,cell.y,cell.z,cell.w]
	else:
		coordinates_label.text = "X : -    Y : %d    Z : -    W : %d" % [construction_y,active_w]
	if tool == Tool.PROPS:
		volume_label.text = "Props : %d / %d visibles" % [editor_props.records.size(),editor_props.visible_count()]
		return
	if tool == Tool.CUBE and not dragging:
		volume_label.text = "Clic : primitive / glisser : volume"
		return
	var volume: Dictionary = selected_volume if tool == Tool.SELECT and not selected_volume.is_empty() else current_volume
	if volume.is_empty() and tool == Tool.DIMENSIONS:
		volume = volumes.from_dimensions(Vector4i.ZERO,dimensions)
	if volume.is_empty():
		volume_label.text = "Point A : "+str(anchor)+"\nChoisir B" if anchor_set else "Choisir le point A"
		return
	var extent: Vector4i = volume["size"]
	volume_label.text = "%d x %d x %d x %d\n%.0f tiles\nW : %d a %d" % [extent.x,extent.y,extent.z,extent.w,volume["count"],volume["lo"].w,volume["hi"].w]
	if not volume["valid"]:
		volume_label.text += "\nLIMITE DEPASSEE"

func _process(_delta: float) -> void:
	if benchmark_running or is_instance_valid(playtest):
		return
	update_grid()
	update_visibility()
	var preview_start := Time.get_ticks_usec()
	update_preview()
	perf.record("Preview",preview_start)
	update_coordinates()
	perf.tick(_delta,tilemap.get_tile_count(),editor_renderer.get_visible_count(),"Groupes : %d | PNJ locaux : %d | Props locaux : %d\nUndo : %d | Redo : %d" % [group_list.item_count,actors.size(),editor_props.records.size(),undo_stack.size(),redo_stack.size()])

func _input(event: InputEvent) -> void:
	if is_instance_valid(primitive_editor):
		return
	if benchmark_running:
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(playtest):
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_F9]:
			get_viewport().set_input_as_handled()
			request_playtest_stop()
		return
	if not is_instance_valid(editor_camera):
		return
	# Capture construction arrows before GUI navigation, but preserve sidebar editing.
	if event is InputEventKey and event.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT] and not event.ctrl_pressed and not event.meta_pressed and not event.alt_pressed:
		if dragging or is_in_workspace(get_viewport().get_mouse_position()):
			if event.pressed and not event.echo:
				release_keyboard_focus()
				handle_keyboard(event)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.pressed and is_in_workspace(event.position):
		release_keyboard_focus()
	if dragging and event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		return
	if dragging and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			finish_drag(event.position)
			get_viewport().set_input_as_handled()
			return
		if event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			cancel_trace()
			get_viewport().set_input_as_handled()
			return
		# Do not orbit or pan during an active construction gesture.
		get_viewport().set_input_as_handled()
		return
	if editor_camera.is_navigating() and editor_camera.handle_input(event):
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(primitive_editor):
		return
	if is_instance_valid(playtest):
		return
	if event is InputEventKey:
		handle_keyboard(event)
		return
	if not is_in_workspace(get_viewport().get_mouse_position()):
		return
	if editor_camera.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if group_pick:
				var ray: Dictionary = tools.get_ray(editor_camera,event.position)
				var hit: Dictionary = tools.intersect_spatial(ray["origin"],ray["direction"],editor_renderer,tilemap)
				group_id = groups.owners.get(hit.get("cell",null),"")
				group_pick = false
				ui.group_context = true
				update_interface()
			elif not pending_placement.is_empty():
				commit_placement(event.position)
			elif tool == Tool.CUBE:
				begin_drag(event.position)
			elif tool == Tool.PROPS:
				apply_prop(event.position,remove_mode)
			else:
				apply_construction(event.position,remove_mode)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if pending_placement == "actor":
				remove_actor_at(event.position)
			elif not pending_placement.is_empty():
				cancel_trace()
			elif tool == Tool.PROPS:
				apply_prop(event.position,true)
			elif tool == Tool.CUBE:
				apply_construction(event.position,true)
			else:
				cancel_trace()
		else:
			return
		get_viewport().set_input_as_handled()

func handle_keyboard(event: InputEventKey) -> void:
	if not event.pressed or event.echo:
		return
	if event.ctrl_pressed or event.meta_pressed:
		if dragging:
			cancel_trace()
		if event.keycode == KEY_Z:
			if event.shift_pressed:
				redo()
			else:
				undo()
		elif event.keycode == KEY_X:
			cut_selection()
		elif event.keycode == KEY_C:
			if tool == Tool.SELECT:
				copy_selection()
			else:
				copy_slice()
		elif event.keycode == KEY_V:
			if event.shift_pressed:
				paste_range()
			else:
				paste_here()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_U, KEY_UP: set_drag_plane_mode(0)
		KEY_DOWN: set_drag_plane_mode(1)
		KEY_LEFT: set_drag_plane_mode(2)
		KEY_RIGHT: set_drag_plane_mode(3)
		KEY_F3: perf.toggle()
		KEY_F2: perf.samples.clear()
		KEY_F7: run_benchmark.call_deferred()
		KEY_F9: start_playtest()
		KEY_M: ui.choose_tool(Tool.SELECT)
		KEY_B: ui.choose_tool(Tool.CUBE)
		KEY_T: ui.choose_tool(Tool.DIMENSIONS)
		KEY_P: ui.choose_tool(Tool.PROPS)
		KEY_N: ui.group_context = false; ui.clipboard_context = false; add_actor()
		KEY_S: ui.group_context = false; ui.clipboard_context = false; set_spawn()
		KEY_R: rotate_placement(event.shift_pressed)
		KEY_4: choose_rotation_plane(0)
		KEY_5: choose_rotation_plane(1)
		KEY_6: choose_rotation_plane(2)
		KEY_0: reset_placement_rotation()
		KEY_X: set_remove_mode(not remove_mode)
		KEY_A: set_active_w(active_w-1)
		KEY_E: set_active_w(active_w+1)
		KEY_PAGEUP: change_drag_depth(1)
		KEY_PAGEDOWN: change_drag_depth(-1)
		KEY_V: cycle_visibility()
		KEY_F: focus_slice()
		KEY_HOME: reset_camera()
		KEY_ESCAPE:
			release_keyboard_focus()
			cancel_trace()
			editor_camera.stop_navigation()
		_: return
	get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(playtest) and playtest.has_method("save_evolution"):
		playtest.save_evolution()
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_instance_valid(editor_camera):
		editor_camera.stop_navigation()
		if dragging:
			cancel_trace()

func apply_prop(mouse: Vector2, removing: bool) -> void:
	if observing:
		return
	checkpoint()
	var started := Time.get_ticks_usec()
	var ray: Dictionary = tools.get_ray(editor_camera,mouse)
	if removing:
		status_message = "Prop supprime" if editor_props.remove_at(ray["origin"],ray["direction"]) else "Aucun prop vise"
	else:
		var hit: Dictionary = tools.intersect_spatial(ray["origin"],ray["direction"],editor_renderer,tilemap)
		status_message = "Prop ajoute" if editor_props.place(hit,tilemap,active_w) else "Support invalide ou occupe"
	perf.record("Placement prop",started)
	update_interface()


func set_paste_end(value: float) -> void:
	paste_end = roundi(value)

func copy_slice() -> void:
	if observing:
		return
	clipboard.capture(tilemap,editor_props,active_w,{},copy_props.button_pressed)
	clipboard_label.text = clipboard.description()
	release_keyboard_focus()

func copy_selection() -> void:
	if observing:
		return
	if selected_volume.is_empty():
		status_message = "Selectionner deux points avec M"
		update_interface()
		return
	clipboard.capture(tilemap,editor_props,active_w,selected_volume,copy_props.button_pressed)
	clipboard_label.text = clipboard.description()
	release_keyboard_focus()

func subtract_here() -> void:
	paste_mode.select(3)
	begin_placement("paste")

func paste_here() -> void:
	begin_placement("paste")

func paste_range() -> void:
	begin_placement("paste_range")

func paste_to(first: int,last: int, target: Vector4i) -> void:
	if observing:
		return
	release_keyboard_focus()
	checkpoint()
	status_message = paste_clipboard.apply(tilemap,editor_props,first,last,paste_mode.selected,target-paste_clipboard.origin())
	rebuild_world()
	editor_props.set_slice(active_w)
	for r in editor_props.records:
		if groups.hidden.has(r["support"]): r["node"].hide()
	update_interface()


func rebuild_world(changes: Variant = null) -> void:
	var total_start := Time.get_ticks_usec()
	var started := Time.get_ticks_usec()
	editor_props.set_slice(active_w)
	for r in editor_props.records:
		if groups.hidden.has(r["support"]): r["node"].hide()
	perf.record("Props visibilite",started)
	started = Time.get_ticks_usec()
	editor_renderer.rebuild_slice(tilemap,active_w,tilemap.before_cells if tilemap.journaling else changes)
	perf.record("Rebuild cubes",started)
	started = Time.get_ticks_usec()
	overlay.rebuild(tilemap,editor_renderer,active_w)
	perf.record("Rebuild primitives",started)
	for r in editor_props.records:
		if groups.hidden.has(r["support"]): r["node"].hide()
	refresh_markers()
	rebuild_evolution_preview()
	perf.record("Rebuild total",total_start)

func state() -> Dictionary:
	var started := Time.get_ticks_usec()
	var result: Dictionary = document.snapshot(tilemap,editor_props,objects,actors,spawn)
	result["groups"] = groups.snapshot()
	perf.record("Snapshot document",started)
	return result

var pending_metadata: Dictionary = {}
const HISTORY_LIMIT := 100
const HISTORY_CELL_BUDGET := 500000

func checkpoint() -> void:
	finish_transaction()
	var started := Time.get_ticks_usec()
	pending_metadata = document.metadata(editor_props,objects,actors,spawn)
	pending_metadata["groups"] = groups.snapshot()
	tilemap.begin_journal()
	perf.record("Snapshot historique",started)

func finish_transaction() -> void:
	if not tilemap.journaling:
		return
	var started := Time.get_ticks_usec()
	var changes: Dictionary = tilemap.end_journal()
	groups.prune(changes,tilemap)
	var after: Dictionary = document.metadata(editor_props,objects,actors,spawn)
	after["groups"] = groups.snapshot()
	if not changes.is_empty() or pending_metadata != after:
		undo_stack.append({"cells":changes,"before":pending_metadata,"after":after})
		redo_stack.clear()
		var count := 0
		for entry in undo_stack:
			count += entry["cells"].size()
		while undo_stack.size()>1 and (undo_stack.size()>HISTORY_LIMIT or count>HISTORY_CELL_BUDGET):
			count -= undo_stack.pop_front()["cells"].size()
	pending_metadata = {}
	perf.record("Commit historique",started)

func apply_transaction(entry: Dictionary, forward: bool) -> void:
	var started := Time.get_ticks_usec()
	tilemap.edit_locks = {}
	tilemap.apply_journal(entry["cells"],forward)
	var data: Dictionary = entry["after" if forward else "before"]
	if document.metadata(editor_props,objects,actors,spawn)["props"] != data["props"]:
		document.restore_props(data,editor_props)
	objects = data["objects"].duplicate(true)
	actors = data["actors"].duplicate(true)
	spawn = document.vf(data["spawn"])
	var old_hidden: Dictionary = groups.hidden.duplicate()
	groups.restore(data.get("groups",[]),tilemap)
	sync_groups()
	var dirty: Dictionary = entry["cells"].duplicate()
	for p in old_hidden.keys()+groups.hidden.keys(): dirty[p] = true
	perf.record("Restore historique",started)
	cancel_trace()
	rebuild_world(dirty)
	update_interface()

func restore_state(data: Dictionary) -> void:
	tilemap.edit_locks = {}
	document.restore(data,tilemap,editor_props)
	groups.restore(data.get("groups",[]),tilemap)
	group_id = ""
	sync_groups()
	objects = data["objects"].duplicate(true)
	actors = data["actors"].duplicate(true)
	spawn = document.vf(data["spawn"])
	cancel_trace()
	rebuild_world()
	editor_props.set_slice(active_w)
	for r in editor_props.records:
		if groups.hidden.has(r["support"]): r["node"].hide()
	update_interface()

func undo() -> void:
	if observing or undo_stack.is_empty():
		return
	var entry: Dictionary = undo_stack.pop_back()
	redo_stack.append(entry)
	apply_transaction(entry,false)

func redo() -> void:
	if observing or redo_stack.is_empty():
		return
	var entry: Dictionary = redo_stack.pop_back()
	undo_stack.append(entry)
	apply_transaction(entry,true)

func selected_cells() -> Array[Vector4i]:
	var result: Array[Vector4i] = []
	if selected_volume.is_empty():
		return result
	for key in tilemap.get_all_tiles():
		if clipboard.inside(key,selected_volume) and not groups.hidden.has(key):
			result.append(key)
	return result

func cut_selection() -> void:
	if observing or selected_volume.is_empty():
		return
	copy_selection()
	checkpoint()
	for p in selected_cells():
		tilemap.remove_tile(p)
	prune_props()
	rebuild_world()
	update_interface()

func prune_props() -> void:
	for i in range(editor_props.records.size()-1,-1,-1):
		var r: Dictionary = editor_props.records[i]
		if not tilemap.has_tile(r["support"]):
			var node: Node3D = r["node"]
			editor_props.remove_child(node)
			node.queue_free()
			editor_props.records.remove_at(i)

func apply_primitive() -> void:
	if parametric_brush:
		apply_parametric()
		return
	if observing or selected_volume.is_empty():
		return
	checkpoint()
	for p in selected_cells():
		tilemap.set_tile(p,primitive_id)
	rebuild_world()
	update_interface()

func rotate_selected() -> void:
	transform_selected(true)

func move_selected() -> void:
	transform_selected(false)

func transform_selected(rotating: bool, turns: int = 1) -> void:
	if observing or selected_volume.is_empty():
		return
	var cells := selected_cells()
	if cells.is_empty():
		return
	for p in cells:
		if groups.owners.has(p):
			status_message = "Utiliser le panneau Groupes pour transformer ces cellules"
			update_interface()
			return
	# Refuse attached props rather than silently losing their 4D orientation.
	for r in editor_props.records:
		if cells.has(r["support"]):
			status_message = "Transformation refusee : props attaches"
			update_interface()
			return
	var rotation_math = preload("res://core4d/tile_rotation4d.gd")
	var pivot: Vector4i = selected_volume["lo"]
	var writes: Dictionary = {}
	for p in cells:
		var q := p+Vector4i(0,0,0,1)
		if rotating:
			var d := p-pivot
			var v: Vector4 = rotation_math.rotate_vector(Vector4(d.x,d.y,d.z,d.w),rotation_plane,turns)
			q = pivot+Vector4i(v)
		if tilemap.has_tile(q) and not cells.has(q):
			status_message = "Destination occupee"
			update_interface()
			return
		var planes: Array[Dictionary] = tilemap.get_tile_planes(p)
		if rotating:
			planes = rotation_math.rotate_planes(planes,rotation_plane,turns)
		writes[q] = {"id":tilemap.get_tile(p),"planes":planes}
	checkpoint()
	for p in cells:
		tilemap.remove_tile(p)
	for q in writes:
		tilemap.set_tile(q,writes[q]["id"])
		tilemap.custom_geometry[q] = writes[q]["planes"]
	selected_volume = {}
	rebuild_world()
	update_interface()

func remember_object() -> void:
	if observing or selected_volume.is_empty():
		return
	checkpoint()
	var subset: Array = []
	for p in selected_cells():
		var planes: Array = []
		for plane in tilemap.custom_geometry.get(p,[]):
			var n: Vector4 = plane["normal"]
			planes.append([n.x,n.y,n.z,n.w,plane["distance"]])
		subset.append({"p":[p.x,p.y,p.z,p.w],"id":tilemap.get_tile(p),"planes":planes})
	objects.append({"name":"Objet %d" % (objects.size()+1),"cells":subset})
	status_message = "Objet memorise"
	update_interface()

func restore_object() -> void:
	if observing or objects.is_empty():
		return
	checkpoint()
	for c in objects.back()["cells"]:
		var p: Vector4i = document.vi(c["p"])
		if tilemap.edit_locks.has(p): continue
		tilemap.set_tile(p,int(c["id"]))
		var planes: Array[Dictionary] = []
		for row in c["planes"]:
			planes.append({"normal":Vector4(row[0],row[1],row[2],row[3]),"distance":float(row[4])})
		if not planes.is_empty():
			tilemap.custom_geometry[p] = planes
	rebuild_world()
	update_interface()

func choose_file(saving: bool) -> void:
	if observing:
		return
	file_dialog = FileDialog.new()
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.add_filter("*.json","BABEL JSON")
	add_child(file_dialog)
	file_dialog.file_selected.connect(save_file if saving else load_file)
	file_dialog.close_requested.connect(file_dialog.queue_free)
	file_dialog.popup_centered_ratio(0.7)

func save_file(path: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file != null:
		var saved: Dictionary = state()
		saved["world_source"] = world_bridge.source
		file.store_string(JSON.stringify(saved,"\t",true,true))
		status_message = "Document sauvegarde"
		remember_document(path,"architect")
	else:
		status_message = "Echec sauvegarde"
	update_interface()
	if is_instance_valid(file_dialog): file_dialog.queue_free()

func load_file(path: String) -> void:
	var file := FileAccess.open(path,FileAccess.READ)
	if file != null:
		var data: Variant = JSON.parse_string(file.get_as_text())
		if document.valid(data):
			var source_data: Variant = data.get("world_source", {})
			if source_data is Dictionary and world_bridge.restore_source(source_data):
				undo_stack.clear()
				redo_stack.clear()
				restore_state(data)
				remember_document(path,"architect")
				refresh_evolution_preview()
				print("Architect restaure : ",editor_props.records.size()," props locaux, ",actors.size()," PNJ locaux")
			else:
				status_message = "Source World invalide"
		else:
			status_message = "Document invalide"
	update_interface()
	if is_instance_valid(file_dialog): file_dialog.queue_free()

func set_spawn() -> void:
	begin_placement("spawn")

func old_set_spawn() -> void:
	if observing:
		return
	checkpoint()
	spawn = Vector4(roundf(editor_camera.target.x),construction_y+1.35,roundf(editor_camera.target.z),active_w)
	refresh_markers()
	status_message = "Spawn : "+str(spawn)
	update_interface()

func add_actor() -> void:
	begin_placement("actor")

func old_add_actor() -> void:
	if observing:
		return
	checkpoint()
	actors.append({"p":[roundf(editor_camera.target.x),construction_y+1.35,roundf(editor_camera.target.z),active_w]})
	refresh_markers()
	status_message = "%d PNJ" % actors.size()
	update_interface()

func start_playtest(persistent: bool = false) -> void:
	if observing or dragging or is_instance_valid(playtest) or is_instance_valid(playtest_layer):
		return
	# Compile the same document as Export World, without writing any file.
	var data: Dictionary = world_bridge.export_document(tilemap, editor_props.records, actors, spawn)
	var compiler = preload("res://world/world_compiler.gd").new()
	var session_map = TileMapScript.new()
	if not compiler.compile_document(data, session_map):
		status_message = "Playtest : " + compiler.error_message
		update_interface()
		return
	if session_map.tiles != tilemap.tiles or session_map.custom_geometry != tilemap.custom_geometry:
		status_message = "Playtest : geometrie compilee non equivalente"
		update_interface()
		return
	var game: Variant
	if persistent or not compiler.ecosystem_props.is_empty() or not compiler.ecosystem_zones.is_empty():
		game=preload("res://scenes/ecosystem_lab.tscn").instantiate()
	else:
		game=preload("res://scenes/main.tscn").instantiate()
	game.configure_playtest(session_map, compiler)
	persistent_playtest = persistent
	if persistent:
		game.enable_evolution(compiler.document)
	game.playtest_exit_requested.connect(request_playtest_stop)
	playtest = game
	playtest_closing = false
	release_keyboard_focus()
	editor_camera.stop_navigation()
	interface_root.hide()
	# A separate World3D prevents editor meshes, lights and collision bodies
	# from affecting the real game. The editor state stays untouched below it.
	playtest_layer = CanvasLayer.new()
	playtest_layer.layer = 20
	add_child(playtest_layer)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_STOP
	playtest_layer.add_child(container)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = false
	container.add_child(viewport)
	viewport.add_child(game)
	print("BABEL Playtest : F9 / Echap pour revenir dans Architect")

func request_playtest_stop() -> void:
	if playtest_closing or not is_instance_valid(playtest):
		return
	playtest_closing = true
	# Do not remove a viewport while it is dispatching an input event.
	stop_playtest.call_deferred()

func stop_playtest() -> void:
	if not is_instance_valid(playtest_layer):
		return
	# Removing the tree invokes main._exit_tree(), which joins rotation workers.
	if persistent_playtest:
		if not is_instance_valid(playtest) or not playtest.has_method("save_evolution") or not playtest.save_evolution():
			playtest_closing = false
			push_error("Playtest persistant : sauvegarde impossible, session conservee. F10 pour diagnostic.")
			return
	if persistent_playtest:
		refresh_evolution_preview(str(playtest.evolution_key))
	remove_child(playtest_layer)
	playtest_layer.queue_free()
	playtest_layer = null
	playtest = null
	playtest_closing = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	editor_camera.current = true
	interface_root.show()
	update_interface()
	print("BABEL Playtest : retour Architect, document conserve")

func set_param(value: float, top: bool, axis: int) -> void:
	visual_brush = false
	if top:
		param_top[axis] = roundi(value * 4.0)
	else:
		param_bottom[axis] = roundi(value * 4.0)

func apply_parametric() -> void:
	if observing or selected_volume.is_empty():
		return
	checkpoint()
	for p in selected_cells():
		place_custom_tile(p)
	rebuild_world()
	update_interface()

func constrained(cell: Vector4i) -> Vector4i:
	return cell

func choose_rotation_plane(value: int) -> void:
	rotation_plane = value
	status_message = "Plan rotation : " + ["XY","XZ","YZ"][value]
	update_interface()

func reset_placement_rotation() -> void:
	if pending_placement == "actor":
		npc_turns = 0
		return
	if pending_placement.begins_with("paste"):
		paste_clipboard.copy_from(clipboard)
	elif tool == Tool.PROPS:
		editor_props.turns = 0
	else:
		reset_brush()

func rotate_placement(reverse: bool = false) -> void:
	if pending_placement == "actor":
		npc_turns = posmod(npc_turns + (-1 if reverse else 1),4)
		return
	if pending_placement.begins_with("paste"):
		if not paste_clipboard.props.is_empty() and rotation_plane != 1:
			status_message = "Props attaches : rotation XZ uniquement (5)"
			update_interface()
			return
		paste_clipboard.rotate_copy(rotation_plane, -1 if reverse else 1)
		return
	if not pending_placement.is_empty():
		return
	if tool == Tool.SELECT:
		transform_selected(true, -1 if reverse else 1)
	elif tool == Tool.PROPS:
		editor_props.turns = posmod(editor_props.turns + (-1 if reverse else 1),4)
	else:
		for i in range(3 if reverse else 1):
			rotate_brush()

func rotate_brush() -> void:
	if tool != Tool.DIMENSIONS:
		primitive_turns.append(rotation_plane)
		return
	var a: int = [0,0,1][rotation_plane]
	var b: int = [1,2,2][rotation_plane]
	var old: int = dimensions[a]
	dimensions[a] = dimensions[b]
	dimensions[b] = old
	primitive_turns.append(rotation_plane)
	update_interface()

func reset_brush() -> void:
	primitive_turns.clear()

func show_primitive(cell: Vector4i) -> void:
	var key := str(primitive_id)+str(primitive_turns)
	if key != preview_key:
		var planes: Array[Dictionary] = GeometryMath.get_planes(primitive_id)
		for plane in primitive_turns:
			planes = RotationMath.rotate_planes(planes,plane,1)
		var data: Dictionary = SectionMath.intersect(planes,Vector4i.ZERO,Vector4.ZERO,0.0)
		primitive_preview.mesh = MeshMath.build_mesh(data)
		preview_key = key
	primitive_preview.position = Vector3(cell.x,cell.y,cell.z)
	primitive_preview.show()

func refresh_markers() -> void:
	var started := Time.get_ticks_usec()
	for child in markers.get_children():
		markers.remove_child(child)
		child.queue_free()
	add_marker(spawn,"SPAWN",Color(0.25,1,0.45))
	perf.record("Marqueurs nettoyage/spawn",started)
	started = Time.get_ticks_usec()
	editor_props.show_imported(world_bridge.source.get("props", []),active_w)
	perf.record("Props importes",started)
	started = Time.get_ticks_usec()
	for zone in world_bridge.source.get("npc_zones", []):
		var kind := clampi(int(zone.get("type",0)),0,3)
		if kind==3:
			var actor: Dictionary=zone.duplicate(true)
			actor["p"]=zone["center"]
			actor["height"]=zone.get("height",1.8)
			actor["existence"]=zone.get("existence",1)
			add_ecosystem_marker(actor)
			continue
		add_marker(document.vf(zone["center"]), NPC_NAMES[kind] if zone.get("placement", "procedural") == "manual" else "ZONE PNJ", NPC_COLORS[kind],kind)
	for i in range(actors.size()):
		var a: Array = actors[i]["p"]
		var kind := clampi(int(actors[i].get("type",0)),0,3)
		if actors[i].has("existence"):
			add_ecosystem_marker(actors[i])
		else:
			add_marker(Vector4(a[0],a[1],a[2],a[3]),NPC_NAMES[kind]+" %d" % (i+1),NPC_COLORS[kind],kind)

	perf.record("Marqueurs PNJ",started)

func add_marker(p: Vector4, title: String, color: Color, kind: int = 0) -> void:
	if not is_equal_approx(p.w,float(active_w)):
		return
	var node := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = [0.3,0.38,0.45,0.54][kind]
	mesh.height = [1.6,1.8,1.1,3.0][kind]
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	node.material_override = mat if title=="SPAWN" else editor_props.visibility.material(color,true)
	markers.add_child(node)
	node.position = Vector3(p.x,p.y,p.z)
	var label := Label3D.new()
	label.text = title
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = color
	label.position.y = 1.1
	node.add_child(label)


func choose_world_file(saving: bool) -> void:
	if observing or is_instance_valid(playtest):
		return
	var dialog := FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
	dialog.add_filter("*.json", "BABEL World")
	add_child(dialog)
	dialog.file_selected.connect(func(path: String) -> void:
		if saving:
			export_game_world(path)
		else:
			import_game_world(path)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.7)

func import_game_world(path: String) -> void:
	if observing or is_instance_valid(playtest):
		return
	var staging = TileMapScript.new()
	if not world_bridge.import_world(path, staging):
		status_message = world_bridge.error_message
		update_interface()
		return
	# A new document: old undo history must not cross the source boundary.
	undo_stack.clear()
	redo_stack.clear()
	groups.restore([],tilemap)
	group_id = ""
	sync_groups()
	var imported: Dictionary = {"format":"BABEL-Architect","version":1,"cells":[],"props":[],"objects":[],"actors":[],"spawn":world_bridge.source["spawn"]}
	document.restore(imported,tilemap,editor_props)
	tilemap.tiles = staging.tiles
	tilemap.custom_geometry = staging.custom_geometry
	objects.clear()
	actors.clear()
	# Convert new manual entities into editable native records.
	for r in world_bridge.source["props"].duplicate():
		if int(r["type"])<editor_props.catalog.FIRST: continue
		var n: Array=r["normal"]
		var record := {"support":document.vi(r["support"]),"normal":Vector3(n[0],n[1],n[2]),"position":document.vf(r["position"]),"kind":int(r["type"]),"turns":int(r["orientation"])}
		var node: Node3D=editor_props.model(record,false)
		editor_props.add_child(node)
		record["node"]=node
		editor_props.records.append(record)
		world_bridge.source["props"].erase(r)
	for r in world_bridge.source["npc_zones"].duplicate():
		if not r.has("existence"): continue
		var imported_actor: Dictionary = r.duplicate(true)
		imported_actor["p"] = r["center"].duplicate()
		imported_actor.erase("center")
		actors.append(imported_actor)
		world_bridge.source["npc_zones"].erase(r)
	spawn = document.vf(imported["spawn"])
	construction_y = floori(spawn.y)
	y_spin.set_value_no_signal(construction_y)
	cancel_trace()
	selected_volume.clear()
	set_active_w(roundi(spawn.w))
	w_spin.set_value_no_signal(active_w)
	editor_camera.target = Vector3(spawn.x,spawn.y,spawn.z)
	editor_camera.update_transform()
	update_grid()
	remember_document(path,"world")
	refresh_evolution_preview()
	status_message = "World importe : %d cellules" % tilemap.get_tile_count()
	update_interface()

func export_game_world(path: String) -> void:
	if world_bridge.save_world(path,tilemap,editor_props.records,actors,spawn):
		status_message = "World exporte : geometrie verifiee"
	else:
		status_message = world_bridge.error_message
	update_interface()

func start_parametric() -> void:
	parametric_brush = true
	set_tool(Tool.CUBE)

var brush_cache_key: Array = []
var brush_cache_planes: Array[Dictionary] = []

func brush_planes() -> Array[Dictionary]:
	var key := [primitive_id,parametric_brush,param_bottom,param_top,primitive_turns.duplicate(),visual_brush,visual_planes]
	if key == brush_cache_key:
		return brush_cache_planes
	var planes: Array[Dictionary] = visual_planes.duplicate(true) if visual_brush and parametric_brush else (GeometryMath.create_parametric(param_bottom,param_top) if parametric_brush else GeometryMath.get_planes(primitive_id))
	for plane in primitive_turns:
		planes = RotationMath.rotate_planes(planes,plane,1)
	brush_cache_key = key
	brush_cache_planes = planes
	return planes

func make_single_volume(cell: Vector4i) -> Dictionary:
	return volumes.bounds(cell,cell)

func placement_target(mouse: Vector2) -> Dictionary:
	var ray: Dictionary = tools.get_ray(editor_camera,mouse)
	if placement_mode != ToolsScript.PlacementMode.GRID:
		var hit: Dictionary = tools.intersect_spatial(ray["origin"],ray["direction"],editor_renderer,tilemap)
		if hit.get("valid",false):
			return {"valid":true,"cell":hit["cell"] if pending_placement.begins_with("paste") and paste_mode.selected == 3 else hit["adjacent"]}
		if placement_mode == ToolsScript.PlacementMode.FACE:
			return {"valid":false}
	return tools.intersect_grid(ray["origin"],ray["direction"],construction_y,active_w)

func begin_placement(mode: String) -> void:
	if observing or is_instance_valid(playtest):
		return
	if mode.begins_with("paste") and not clipboard.ready:
		return
	cancel_trace()
	pending_placement = mode
	if mode.begins_with("paste"):
		paste_clipboard.copy_from(clipboard)
	status_message = "Placer au curseur : clic / Esc"
	release_keyboard_focus()
	update_interface()

func commit_placement(mouse: Vector2) -> void:
	var target: Dictionary = placement_target(mouse)
	if not target.get("valid",false):
		return
	var p: Vector4i = target["cell"]
	if pending_placement=="actor" and (tilemap.has_tile(p) or not tilemap.has_tile(p-Vector4i(0,1,0,0))):
		status_message="PNJ : choisir un sol libre"
		update_interface()
		return
	if pending_placement.begins_with("paste"):
		paste_to(p.w,paste_end if pending_placement == "paste_range" else p.w,p)
	else:
		checkpoint()
		var position4 := Vector4(p.x,p.y+(0.35 if pending_placement == "actor" else 0.85),p.z,p.w)
		if pending_placement == "spawn":
			spawn = position4
		else:
			actors.append({"p":[position4.x,position4.y,position4.z,position4.w],"type":npc_kind,"existence":npc_existence,"height":npc_height,"extent":npc_extent,"orientation":npc_turns})
			if npc_kind==3:
				actors[-1].merge(builder_settings.duplicate(true),true)
				actors[-1]["builder_id"] = Crypto.new().generate_random_bytes(16).hex_encode()
				actors[-1].attente_max=maxf(float(actors[-1].attente_min),float(actors[-1].attente_max))
		refresh_markers()
		status_message = "Entite placee"
		update_interface()
	if pending_placement != "actor":
		pending_placement = ""
		update_interface()
	placement_preview.hide()

func set_drag_plane_mode(value: int) -> void:
	var mode := clampi(value,0,3)
	if dragging:
		var next_axis: int = drag_auto_axis if mode == 0 else DragMath.choose_axis(mode,Vector3i.UP)
		if next_axis != drag_axis:
			var mouse := get_viewport().get_mouse_position()
			var endpoint: Dictionary = drag_endpoint(mouse)
			var reference: Vector4i = endpoint.get("cell",drag_reference_cell)
			var ray: Dictionary = tools.get_ray(editor_camera,mouse)
			var hit: Dictionary = DragMath.project(ray["origin"],ray["direction"],reference,next_axis)
			if not hit.get("valid",false):
				drag_plane_choice.select(drag_plane_mode)
				status_message = "Plan de profil : changement impossible"
				update_interface()
				return
			drag_axis = next_axis
			drag_depth = reference[drag_axis]-anchor[drag_axis]
			drag_reference_cell = reference
			drag_start_mouse = mouse
			drag_grid_offset = reference-hit["cell"]
			drag_projection_valid = true
		drag_plane_mode = mode
		drag_plane_choice.select(mode)
		status_message = "Glisser : " + ["YZ","XZ","XY"][drag_axis] + " | Page Up/Down : " + ["X","Y","Z"][drag_axis] + " | A/E : W"
		update_interface()
		return
	drag_plane_mode = mode
	drag_plane_choice.select(mode)
	status_message = "Plan construction : " + ["AUTO","XZ","XY","YZ"][mode]
	update_interface()

func change_drag_depth(step: int) -> void:
	if dragging:
		drag_depth = clampi(drag_depth+step,-1000000-anchor[drag_axis],1000000-anchor[drag_axis])
		if drag_axis == 1:
			set_construction_y(anchor.y+drag_depth)
	else:
		set_construction_y(construction_y+step)

# Anchor stays fixed; arrows rebase the projection without changing the volume.
func begin_drag(mouse: Vector2) -> void:
	var selection: Dictionary = get_selection(mouse,remove_mode)
	if not selection.get("valid",false):
		return
	anchor = selection["cell"]
	anchor_set = true
	dragging = true
	drag_removing = remove_mode
	drag_reference_cell = anchor
	drag_start_mouse = mouse
	drag_depth = 0
	drag_auto_axis = DragMath.choose_axis(0,selection.get("normal",Vector3i.UP))
	drag_axis = DragMath.choose_axis(drag_plane_mode,selection.get("normal",Vector3i.UP))
	drag_grid_offset = Vector4i.ZERO
	var ray: Dictionary = tools.get_ray(editor_camera,mouse)
	var hit: Dictionary = DragMath.project(ray["origin"],ray["direction"],anchor,drag_axis)
	drag_projection_valid = hit.get("valid",false)
	if drag_projection_valid:
		drag_grid_offset = anchor - hit["cell"]
	status_message = "Glisser : " + ["YZ","XZ","XY"][drag_axis] + " | Page Up/Down : " + ["X","Y","Z"][drag_axis] + " | A/E : W"
	if not drag_projection_valid:
		status_message += " (plan de profil : clic seul)"
	update_interface()

func drag_endpoint(mouse: Vector2) -> Dictionary:
	var depth: int = drag_depth
	var cell := drag_reference_cell
	if mouse.distance_to(drag_start_mouse) >= 3.0:
		if not drag_projection_valid:
			return {"valid":false}
		var ray: Dictionary = tools.get_ray(editor_camera,mouse)
		var hit: Dictionary = DragMath.project(ray["origin"],ray["direction"],drag_reference_cell,drag_axis)
		if not hit.get("valid",false):
			return {"valid":false}
		cell = hit["cell"] + drag_grid_offset
	cell[drag_axis] = clampi(anchor[drag_axis]+depth,-1000000,1000000)
	cell.w = active_w
	return {"valid":true,"cell":cell}

func finish_drag(mouse: Vector2) -> void:
	if not is_in_workspace(mouse):
		cancel_trace()
		return
	var endpoint: Dictionary = drag_endpoint(mouse)
	if not endpoint.get("valid",false):
		cancel_trace()
		return
	var volume: Dictionary = volumes.bounds(anchor,constrained(endpoint["cell"]))
	dragging = false
	anchor_set = false
	if not volume["valid"]:
		status_message = "Volume trop grand (max 100000)"
		update_interface()
		return
	# One undo checkpoint for the entire gesture, not each cell.
	checkpoint()
	var mutation_start := Time.get_ticks_usec()
	var changed: int = volumes.apply(tilemap,volume,drag_removing,primitive_id,primitive_turns,parametric_brush,param_bottom,param_top,visual_planes if visual_brush else [])
	perf.record("TileMap volume",mutation_start)
	rebuild_world()
	status_message = str(changed) + (" cellules supprimees" if drag_removing else " cellules ajoutees")
	update_interface()


# Synthetic fixtures use independent maps and renderer nodes, never the document.
func run_benchmark() -> void:
	if benchmark_running or dragging or is_instance_valid(playtest):
		return
	benchmark_running = true
	editor_camera.stop_navigation()
	var runner = preload("res://architect/performance_benchmark.gd").new()
	await runner.run(self)
	benchmark_running = false

func sync_groups() -> void:
	tilemap.edit_locks = groups.locked
	editor_renderer.hidden_cells = groups.hidden

func create_group_panel() -> void:
	section("GROUPES 4D")
	group_list = ItemList.new()
	group_list.custom_minimum_size.y = 110
	sidebar_content.add_child(group_list)
	group_list.item_selected.connect(func(i: int):
		ui.group_context = true
		ui.clipboard_context = false
		group_id = str(group_list.get_item_metadata(i))
		group_ui_key = ""
		refresh_group_panel()
		ui.sync(self))
	group_name = LineEdit.new()
	group_name.placeholder_text = "Nom du groupe"
	sidebar_content.add_child(group_name)
	sidebar_content.add_child(make_button("Grouper selection M",group_create))
	sidebar_content.add_child(make_button("Choisir groupe dans la vue",func():
		cancel_trace()
		group_pick = true
		status_message = "Cliquer une primitive du groupe"
		update_interface()))
	sidebar_content.add_child(make_button("Renommer",group_action.bind("rename")))
	sidebar_content.add_child(make_button("Masquer / afficher",group_action.bind("hidden")))
	sidebar_content.add_child(make_button("Verrouiller / deverrouiller",group_action.bind("locked")))
	sidebar_content.add_child(make_button("Dissocier",group_action.bind("dissolve")))
	for axis in ["X","Y","Z","W"]:
		group_delta.append(coordinate_control("Delta "+axis,0,-1000000,1000000,func(_v: float): pass))
	sidebar_content.add_child(make_button("Deplacer groupe",group_action.bind("move")))
	sidebar_content.add_child(make_button("Dupliquer groupe",group_action.bind("duplicate")))

func refresh_group_panel() -> void:
	if not is_instance_valid(group_list): return
	var key := group_id+str(groups.groups.keys())
	for id in groups.groups:
		var g: Dictionary = groups.groups[id]
		key += str([g["name"],g["cells"].size(),g["hidden"],g["locked"]])
	if key == group_ui_key: return
	group_ui_key = key
	group_list.clear()
	for id in groups.groups:
		var g: Dictionary = groups.groups[id]
		group_list.add_item(str(g["name"])+" (%d)" % g["cells"].size()+(" [H]" if g["hidden"] else "")+(" [L]" if g["locked"] else ""))
		var i := group_list.item_count-1
		group_list.set_item_metadata(i,id)
		if id == group_id:
			group_list.select(i)
			group_name.text = g["name"]
			group_name.tooltip_text = id

func group_create() -> void:
	if observing or dragging: return
	var cells := selected_cells()
	checkpoint()
	group_id = groups.create(cells,"Groupe %d" % (groups.groups.size()+1),tilemap)
	sync_groups()
	status_message = "Groupe cree" if not group_id.is_empty() else "Aucune cellule libre dans la selection"
	update_interface()

func group_action(action: String) -> void:
	if observing or dragging or not groups.groups.has(group_id): return
	var g: Dictionary = groups.groups[group_id]
	if g["locked"] and action not in ["locked","hidden","rename"]: return
	if action in ["move","duplicate"]:
		for r in editor_props.records:
			if groups.owners.get(r["support"],"") == group_id:
				status_message = "Transformation refusee : props attaches"
				update_interface()
				return
	checkpoint()
	var dirty: Dictionary = {}
	for p in g["cells"]: dirty[p] = true
	match action:
		"rename":
			if not group_name.text.strip_edges().is_empty(): g["name"] = group_name.text.strip_edges()
		"hidden": g["hidden"] = not g["hidden"]
		"locked": g["locked"] = not g["locked"]
		"dissolve":
			groups.groups.erase(group_id)
			group_id = ""
		"move", "duplicate":
			var delta := Vector4i(int(group_delta[0].value),int(group_delta[1].value),int(group_delta[2].value),int(group_delta[3].value))
			var target: String = groups.translate(group_id,delta,action=="duplicate",tilemap)
			if target.is_empty():
				status_message = "Destination occupee ou translation invalide"
				update_interface()
				return
			group_id = target
			for p in groups.groups[target]["cells"]: dirty[p] = true
	groups.reindex()
	sync_groups()
	finish_transaction()
	if action in ["hidden","move","duplicate","dissolve"]: rebuild_world(dirty)
	status_message = "Groupe : "+action
	update_interface()

func remove_actor_at(mouse: Vector2) -> void:
	var ray: Dictionary = tools.get_ray(editor_camera,mouse)
	var best := -1
	var distance := INF
	for i in range(actors.size()):
		var p: Vector4 = document.vf(actors[i]["p"])
		var a: Dictionary=actors[i]
		var e: int=int(a.get("existence",0))
		if e!=3 and absf(p.w-active_w)>(float(a.get("extent",1.5)) if e==2 else 0.49): continue
		var center := Vector3(p.x,p.y,p.z)
		var h: float=float(a.get("height",1.6))
		if a.has("existence"): center.y+=h*0.5-0.85
		var offset: Vector3 = center-ray["origin"]
		var t: float = offset.dot(ray["direction"])
		if t >= 0 and t < distance and (offset-ray["direction"]*t).length() < maxf(0.65,h*0.5) and not editor_props.visibility.region(ray["origin"]+ray["direction"]*t):
			best = i
			distance = t
	if best >= 0:
		checkpoint()
		actors.remove_at(best)
		refresh_markers()
		update_interface()


func cycle_visibility() -> void:
	visibility_mode=posmod(visibility_mode+1,3)
	visibility_button.text=["Opaque · V","Dithering · V","Masqué · V"][visibility_mode]
	update_visibility()

func update_visibility() -> void:
	var focus: Vector3=editor_camera.target
	var reach: float=clampf(editor_camera.size*0.25,2.0,12.0)
	if editor_renderer.cut_visibility.update(visibility_mode,editor_camera.global_position,focus,reach):
		editor_renderer.cut_visibility.apply(editor_renderer.cube_material)
		editor_renderer.cut_visibility.apply(overlay.work_material)
		if evolution_preview_material != null:
			editor_renderer.cut_visibility.apply(evolution_preview_material)
		editor_renderer.selection_revision+=1
	editor_props.visibility.update(visibility_mode,editor_camera.global_position,focus,reach)

func add_ecosystem_marker(a: Dictionary) -> void:
	var p: Vector4=document.vf(a["p"])
	var e: int=int(a["existence"])
	if e!=3 and absf(p.w-active_w)>(float(a.get("extent",1.5)) if e==2 else 0.49): return
	var kind: int=int(a["type"])
	var h: float=float(a["height"])
	var r: float=h*(0.15 if kind==2 else 0.18)
	var record: Dictionary=editor_props.catalog.add_agent(NPC_NAMES[kind],kind,p,h,r,0.48,false)
	var root := Node3D.new()
	markers.add_child(root)
	root.position=Vector3(p.x,p.y-0.85,p.z)
	root.rotation.y = int(a.get("orientation",0)) * PI / 2.0
	for b in record.parts:
		editor_props.part(root,b.size,b.offset,b.color,false)
		root.get_child(root.get_child_count()-1).basis=b.get("basis",Basis.IDENTITY)

func set_npc_height(value: float) -> void:
	npc_height=value

func set_npc_extent(value: float) -> void:
	npc_extent=value

func refresh_prop_category(category: int) -> void:
	var names: Array = ["Lampe murale", "Tube lumineux", "Balise"] + editor_props.catalog.NAMES
	var groups: Array = [range(names.size()), [8,9,10,11,23,24,25,26,27,28,29,30,31,32,33,34,35], [3,4,5,6,7,36,39,40,41], [0,1,2,43,44,45,46,47,48,49,50], [12,13,14,19,20,21,22], [15,18,37,38,42], [16,17]]
	var ids: Array = groups[category]
	prop_choice.clear()
	for id in ids:
		prop_choice.add_item(names[id], id)
	var selected := prop_choice.get_item_index(editor_props.kind)
	if selected < 0:
		selected = 0
	prop_choice.select(selected)
	editor_props.kind = prop_choice.get_item_id(selected)

func open_primitive_editor() -> void:
	if is_instance_valid(primitive_editor):
		return
	cancel_trace()
	editor_camera.stop_navigation()
	primitive_editor = preload("res://architect/primitive_editor.gd").new()
	primitive_editor.points = visual_points.duplicate()
	primitive_editor.accepted.connect(func(planes: Array[Dictionary], points: Array[Vector3]):
		visual_planes = planes
		visual_points = points
		visual_brush = true
		parametric_brush = true
		brush_cache_key = []
		status_message = "Primitive visuelle active"
		update_interface()
	)
	add_child(primitive_editor)
	primitive_editor.popup_centered()

func place_custom_tile(cell: Vector4i) -> void:
	if visual_brush:
		tilemap.set_visual_tile(cell,visual_planes)
	else:
		tilemap.set_parametric_tile(cell,param_bottom,param_top)


func refresh_builder_picker() -> void:
	if not is_instance_valid(builder_picker): return
	var previous: int = builder_picker.get_selected_id() if builder_picker.selected >= 0 else -1
	var previous_text: String = builder_picker.get_item_text(builder_picker.selected) if builder_picker.selected >= 0 else ""
	builder_picker.clear()
	builder_picker.add_item("Aucun (futurs placements)",0)
	for i in range(actors.size()):
		var a: Dictionary = actors[i]
		if int(a.get("type",0)) != 3: continue
		builder_picker.add_item("%d · %s · %s" % [i+1,a.get("specialisation","Plateformes"),str(a.p)],i+1)
	var index: int = builder_picker.get_item_index(previous)
	builder_picker.select(index if index >= 0 and builder_picker.get_item_text(index) == previous_text else 0)

func apply_builder_settings() -> void:
	var index: int = builder_picker.get_selected_id()-1
	if index<0 or index>=actors.size() or int(actors[index].get("type",0))!=3: return
	checkpoint()
	var a: Dictionary = actors[index].duplicate(true)
	a.merge(builder_settings.duplicate(true),true)
	a.attente_max = maxf(float(a.attente_min),float(a.attente_max))
	if not a.has("builder_id"): a.builder_id = Crypto.new().generate_random_bytes(16).hex_encode()
	actors[index] = a
	status_message = "Réglages appliqués au Bâtisseur %d uniquement" % (index+1)
	refresh_markers()
	update_interface()
