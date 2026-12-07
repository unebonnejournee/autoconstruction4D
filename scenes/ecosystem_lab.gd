extends "res://scenes/main.gd"

# Independent experimental scene. All positions are in world XYZW.
var catalog = preload("res://ecosystem/catalog.gd").new()
var lab_visibility = preload("res://ecosystem/visibility.gd").new()
var lab_mode := 1
var configured_ecosystem := false
var requested_props: Array[Dictionary] = []
var requested_agents: Array[Dictionary] = []
var agents: Array[Dictionary] = []
var objects: Array[Dictionary] = []
var lab_root: Node3D
var lab_clock := 0.0
var lab_lights: Array[Dictionary] = []
var builder_shapes: Array[Vector4i] = []
var builder_dirty := false
const Evolution = preload("res://ecosystem/world_evolution.gd")
var evolution_key := ""
var evolution_enabled := false
var evolution_cells: Dictionary = {}
var evolution_agents: Dictionary = {}
var evolution_last_save: int = 0
var evolution_restored := 0
var evolution_status := "Pas encore sauvegarde"
var evolution_label: Label
var evolution_ready := false

func enable_evolution(data: Dictionary) -> void:
	evolution_key = Evolution.key_for(data)
	evolution_enabled = true

func restore_evolution_cells() -> void:
	if not evolution_enabled: return
	var saved: Dictionary = Evolution.read_state(evolution_key)
	evolution_cells = saved.get("cells",{})
	evolution_agents = saved.get("agents",{})
	evolution_restored = Evolution.apply_cells(tilemap,evolution_cells)
	print("BABEL evolution ",evolution_key," : ",evolution_restored," cellules restaurees")
	world_tile_count = tilemap.get_tile_count()

func restore_evolution_agents() -> void:
	for a in agents:
		if a.kind != 3: continue
		var id: String = str(a.get("builder_id",a.name))
		var saved: Dictionary = evolution_agents.get(id,{})
		if saved.is_empty(): continue
		for k in ["site","built","last_build","build_axis","build_run","module_kind","module_planes","specialisation","build_timer","pause","heading"]:
			if saved.has(k): a[k]=saved[k]
		if saved.has("p") and free_body(a,saved.p): a.p=saved.p
		a.target=a.p
		a.state="inspection chantier"

func save_evolution() -> bool:
	if not evolution_enabled: return true
	if not evolution_ready:
		push_warning("Evolution non initialisee")
		return false
	# Reconcile the journal with each builder site before writing.
	for a in agents:
		if a.kind != 3: continue
		for q in a.get("site", {}):
			if q is Vector4i and tilemap.has_tile(q):
				evolution_cells[q] = tilemap.cell_state(q)
	var records: Dictionary = {}
	for a in agents:
		if a.kind != 3: continue
		var record: Dictionary = {}
		for k in ["p","site","built","last_build","build_axis","build_run","module_kind","module_planes","specialisation","build_timer","pause","heading"]:
			if a.has(k): record[k]=a[k]
		records[str(a.get("builder_id",a.name))]=record
	if Evolution.write_state(evolution_key,evolution_cells,records):
		evolution_last_save=Time.get_ticks_msec()
		evolution_status = "Sauve " + Time.get_time_string_from_system()
		print("BABEL evolution : ",evolution_key," | ",evolution_cells.size()," cellules sauvegardees")
		return true
	else:
		evolution_last_save=Time.get_ticks_msec()
		evolution_status = "ERREUR ecriture"
		push_warning("Echec sauvegarde evolution BABEL")
		return false

func _exit_tree() -> void:
	if not embedded_playtest: save_evolution()
	super._exit_tree()

var build_reservations: Dictionary = {}
const BuildMesh = preload("res://core4d/mesh_builder4d.gd")
const BuildGeometry = preload("res://core4d/tile_geometry4d.gd")
const BuildShader = preload("res://ecosystem/build_fade.gdshader")
# Standalone world test override; Architect F9 respects explicit inspector settings.
var test_fixed_existing_npcs := false
var physics_angle := -999.0
var physics_hidden := INF
const LAB_W := 3
const DIRECTIONS := [Vector4(1,0,0,0), Vector4(-1,0,0,0), Vector4(0,0,1,0), Vector4(0,0,-1,0), Vector4(0,0,0,1), Vector4(0,0,0,-1)]

func configure_playtest(compiled_map, compiler) -> void:
	super.configure_playtest(compiled_map,compiler)
	configured_ecosystem=true
	requested_props=compiler.ecosystem_props.duplicate(true)
	requested_agents=compiler.ecosystem_zones.duplicate(true)

func create_world() -> void:
	if configured_ecosystem:
		super.create_world()
		restore_evolution_cells()
		return
	world_spawn = Vector4(0,1.35,0,0)
	world_zones = []
	world_placements = []
	tilemap.fill_box(Vector4i(-18,0,-85,-LAB_W),Vector4i(18,0,18,LAB_W),1)
	for w in range(-LAB_W,LAB_W+1):
		for x in [-18,18]:
			tilemap.fill_box(Vector4i(x,1,-85,w),Vector4i(x,5,18,w),1)
		for z in [-85,18]:
			tilemap.fill_box(Vector4i(-18,1,z,w),Vector4i(18,5,z,w),1)
		# Partition with a doorway at a different X on each slice.
		for x in range(-16,17):
			if abs(x-w*2)>2:
				tilemap.fill_box(Vector4i(x,1,-5,w),Vector4i(x,3,-5,w),1)
	tilemap.fill_box(Vector4i(-15,5,6,0),Vector4i(-9,5,10,0),1)
	# Extended north wing for the shared W=0 exhibition.
	world_tile_count = tilemap.get_tile_count()

func _ready() -> void:
	super._ready()
	lab_root = Node3D.new()
	lab_root.name = "EcosystemExperiment"
	add_child(lab_root)
	lab_mode=1 if dynamic_cut_allowed else 0
	if configured_ecosystem:
		populate_compiled()
		restore_evolution_agents()
		evolution_label = Label.new()
		time_debug_panel.add_child(evolution_label)
		if evolution_enabled:
			var save_button := Button.new()
			save_button.text="Sauver evolution"
			save_button.focus_mode=Control.FOCUS_NONE
			save_button.pressed.connect(save_evolution)
			time_debug_panel.add_child(save_button)
		evolution_last_save=Time.get_ticks_msec()
		evolution_ready = true
		return
	add_agent("Explorateur A",0,Vector4(-5,0.5,2,0),1.8,0.35,0.45,false)
	add_agent("Explorateur B",0,Vector4(5,0.5,2,1),1.8,0.35,0.45,false)
	add_agent("Sentinelle A",1,Vector4(-7,0.5,5,0),2.5,0.45,0.45,false)
	add_agent("Sentinelle B",1,Vector4(-7,0.5,9,0),2.5,0.45,INF,false)
	add_agent("Creature A",2,Vector4(7,0.5,7,1),4.0,0.85,0.45,false)
	add_agent("Creature B",2,Vector4(7,0.5,-11,0),6.0,1.15,1.5,false)
	add_agent("Creature C",2,Vector4(-9,0.5,-12,0),10.0,1.5,INF,false)
	add_agent("Bâtisseur",3,Vector4(0,0.5,8,0),1.8,0.324,0.45,true)
	var names := ["Table","Chaise","Banc","Lit","Etagere","Arbre","Arbre mort","Arbuste","Champignon","Tableau","Statue","Miroir","Terminal","Tuyau","Ventilateur","Distributeur","Monolithe","Autel","Sarcophage","Sphere"]
	for i in range(names.size()):
		var pos := Vector4(-14+(i%10)*3,0.5,13+floori(i/10.0)*3,0)
		if i==9 or i==11: pos.z=17.38
		add_object(names[i],pos,i)
	for a in agents:
		make_body(a,true,false,1.0)
	for i in range(objects.size()):
		var a: Dictionary = objects[i]
		make_body(a,false,i<5,[25.0,5.0,40.0,50.0,35.0][mini(i,4)])
	add_vegetation_offices()
	add_lab_lighting()
	print("ECOSYSTEM LAB: 8 agents, %d props experimentaux. F5 inchange." % objects.size())

func part(record: Dictionary, offset: Vector3, size: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	node.mesh = mesh
	node.material_override = lab_visibility.material(color,false)
	lab_root.add_child(node)
	record.parts.append({"node":node,"offset":offset,"size":size})

func add_agent(label: String, kind: int, p: Vector4, h: float, r: float, extent: float, mobile: bool) -> void:
	var a := {"name":label,"kind":kind,"p":p,"origin":p,"height":h,"radius":r,"extent":extent,"mobile":mobile,"parts":[],"visited":{},"target":p,"timer":0.0,"sign":1.0,"state":"idle"}
	var col: Color = [Color(0.35,0.7,0.55),Color(0.55,0.65,0.85),Color(0.65,0.28,0.22),Color(0.85,0.65,0.25)][kind]
	part(a,Vector3(0,h*0.62,0),Vector3(r*1.6,h*0.45,r*1.4),col)
	part(a,Vector3(0,h*0.9,0),Vector3(r,h*0.2,r),col.lightened(0.2))
	for side in [-1,1]:
		part(a,Vector3(side*r*0.5,h*0.2,0),Vector3(r*0.6,h*0.4,r*0.7),col.darkened(0.2))
		part(a,Vector3(side*r*0.95,h*0.55,0),Vector3(r*0.4,h*0.5,r*0.5),col)
	if kind==2:
		# Broad, low silhouette with long forelimbs.
		for b in a.parts: b.node.queue_free()
		a.parts.clear()
		part(a,Vector3(0,h*0.56,0),Vector3(r*1.7,h*0.42,r*1.5),col)
		part(a,Vector3(0,h*0.82,-r*0.55),Vector3(r*1.05,h*0.28,r),col.lightened(0.15))
		for side in [-1,1]:
			part(a,Vector3(side*r*0.75,h*0.25,-r*0.25),Vector3(r*0.48,h*0.5,r*0.6),col)
			part(a,Vector3(side*r*0.45,h*0.19,r*0.5),Vector3(r*0.55,h*0.38,r*0.65),col.darkened(0.2))
	part(a,Vector3(0,h*(0.84 if kind==2 else 0.91),-r*(1.06 if kind==2 else 0.51)),Vector3(r*0.7,h*0.055,0.04),Color(0.12,0.13,0.14))
	a["heading"]=Vector4(0,0,-1,0)
	if kind == 3:
		for b in a.parts: b.node.queue_free()
		a.parts.clear()
		part(a,Vector3(0,h*0.68,0),Vector3(h*0.48,h*0.30,h*0.65),col.darkened(0.15))
		part(a,Vector3(0,h*0.72,-h*0.36),Vector3(h*0.32,h*0.24,h*0.28),col)
		for side in [-1,1]:
			for leg in range(3):
				for segment in range(3):
					part(a,Vector3.ZERO,Vector3.ONE,col.darkened(0.1*segment))
		for side in [-1,1]:
			for segment in range(2):
				part(a,Vector3.ZERO,Vector3.ONE,col.lightened(0.1))
		a["gait"] = 0.0
		a["motion_speed"] = 0.0
		a["pause"] = randf_range(2.0,5.0)
		a["arm_amount"] = 0.0
		a.merge({"specialisation":"Plateformes","attente_min":5.0,"attente_max":15.0,"fondu":3.0,"vitesse":0.4,"limite":200},true)
		a["build_timer"] = randf_range(5.0,15.0)
		a["built"] = 0
		a["last_build"] = null
		a["site"] = {}
		a["build_axis"] = Vector4i.ZERO
		a["build_run"] = 0
		a["debug_label"] = Label3D.new()
		a.debug_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		a.debug_label.font_size = 32
		a.debug_label.no_depth_test = true
		lab_root.add_child(a.debug_label)
		a.debug_label.hide()
	agents.append(a)

func add_object(label: String,p: Vector4,i: int) -> void:
	var a := {"name":label,"p":p,"extent":0.48,"parts":[]}
	var wood := Color(0.48,0.35,0.24)
	var metal := Color(0.48,0.53,0.57)
	var green := Color(0.25,0.49,0.28)
	match i:
		0,1,2:
			var width := 1.8 if i!=1 else 0.65
			var h := 0.9 if i==0 else 0.5
			part(a,Vector3(0,h,0),Vector3(width,0.12,0.8),wood)
			for x in [-1,1]:
				for z in [-1,1]:
					part(a,Vector3(x*width*0.4,h/2,z*0.3),Vector3(0.12,h,0.12),wood)
			if i==1: part(a,Vector3(0,0.9,0.35),Vector3(width,0.7,0.12),wood)
		3,18:
			part(a,Vector3(0,0.35,0),Vector3(1.3,0.7,2),wood if i==3 else metal)
			part(a,Vector3(0,0.75,0),Vector3(1.2,0.15,1.9),Color(0.7,0.7,0.65))
		4:
			for y in [0.2,0.8,1.4,2.0]: part(a,Vector3(0,y,0),Vector3(1.5,0.12,0.5),wood)
			for x in [-0.7,0.7]: part(a,Vector3(x,1.1,0),Vector3(0.12,2.2,0.5),wood)
		5,6,7,8:
			var h := 3.5 if i<7 else 0.8
			part(a,Vector3(0,h/2,0),Vector3(0.25,h,0.25),wood)
			if i!=6: part(a,Vector3(0,h,0),Vector3(1.4,1.2,1.4),green if i!=8 else Color(0.8,0.3,0.2))
			else: part(a,Vector3(0.5,2.5,0),Vector3(1.2,0.2,0.2),wood)
		9,11:
			part(a,Vector3(0,1.4,0),Vector3(1.3,1.1,0.12),wood)
			part(a,Vector3(0,1.4,-0.08),Vector3(1.1,0.9,0.04),Color(0.3,0.55,0.7) if i==9 else Color(0.8,0.9,0.95))
		10:
			part(a,Vector3(0,0.2,0),Vector3(0.9,0.4,0.9),metal)
			part(a,Vector3(0,1.0,0),Vector3(0.5,1.2,0.4),metal)
			part(a,Vector3(0,1.8,0),Vector3(0.4,0.4,0.4),metal)
		12,15:
			part(a,Vector3(0,0.9,0),Vector3(0.8,1.8,0.6),metal)
			part(a,Vector3(0,1.4,-0.32),Vector3(0.6,0.45,0.04),green)
		13:
			part(a,Vector3(0,0.9,0),Vector3(0.4,1.8,0.4),metal)
			part(a,Vector3(0.5,1.7,0),Vector3(1.2,0.4,0.4),metal)
		14:
			part(a,Vector3(0,0.8,0),Vector3(1.2,1.2,0.25),metal)
			part(a,Vector3(0,0.8,-0.2),Vector3(0.15,1,0.1),Color(0.2,0.2,0.2))
			part(a,Vector3(0,0.8,-0.2),Vector3(1,0.15,0.1),Color(0.2,0.2,0.2))
		16,17:
			part(a,Vector3(0,1.3 if i==16 else 0.5,0),Vector3(0.8,2.6 if i==16 else 1.0,0.8),metal)
			if i==17: part(a,Vector3(0,1,0),Vector3(1.6,0.2,1.2),metal)
		19:
			part(a,Vector3(0,0.8,0),Vector3(1.4,1.4,1.4),metal)
	objects.append(a)

# Conservative voxel occupancy for the full body and its W extent.
func free_body(a: Dictionary,p: Vector4, proposed: Variant = null) -> bool:
	var r: float = a.radius
	var e: float = a.extent
	var lo := -LAB_W if is_inf(e) else floori(p.w-e+0.501)
	var hi := LAB_W if is_inf(e) else floori(p.w+e+0.499)
	if lo < -LAB_W or hi > LAB_W: return false
	var floor_y := roundi(p.y-0.5)
	for w in range(lo,hi+1):
		for x in range(floori(p.x-r+0.501),floori(p.x+r+0.499)+1):
			for z in range(floori(p.z-r+0.501),floori(p.z+r+0.499)+1):
				if not tilemap.has_tile(Vector4i(x,floor_y,z,w)): return false
				for y in range(floor_y+1,floor_y+ceili(a.height)+1):
					if tilemap.has_tile(Vector4i(x,y,z,w)) or proposed == Vector4i(x,y,z,w): return false
	return true

func overlaps_player(a: Dictionary,p: Vector4) -> bool:
	var d: Vector4=player.world_position4d-p
	var e: float=a.extent
	if not is_inf(e) and absf(d.w)>e+0.35: return false
	return Vector2(d.x,d.z).length()<float(a.radius)+0.32 and d.y> -0.8 and d.y<float(a.height)+0.8

func blocked_by_body(a: Dictionary, start: Vector4, destination: Vector4) -> bool:
	if not a.get("active",false): return false
	var body: PhysicsBody3D=a.body
	var motion: Vector3=project_point(destination)-project_point(start)
	if motion.length_squared()<0.000001: return false
	return body.test_move(body.global_transform,motion,null,0.001)

func step_agent(a: Dictionary,dt: float) -> void:
	if a.kind == 3:
		if a.has("build_cell") or float(a.pause)>0.0:
			a.pause=maxf(0.0,float(a.pause)-dt)
			a.motion_speed=0.0
			return
	var p: Vector4 = a.p
	var d: Vector4 = player.world_position4d-p
	d.y = 0
	if is_inf(a.extent): d.w = 0
	else: d.w = signf(d.w)*maxf(0,absf(d.w)-a.extent)
	var desired := Vector4.ZERO
	if a.kind == 3 and not a.site.is_empty():
		desired = site_movement(a,dt)
	elif a.kind==2 and d.length()<15.0:
		a.state="attraction"
		if d.length()>a.radius+1.0: desired=d.normalized()
	elif a.kind==1:
		a.state="patrouille"
		if absf(p.x-a.origin.x-a.sign*5.0)<0.25: a.sign=-a.sign
		var target: Vector4 = a.origin+Vector4(a.sign*5.0,0,0,0)
		if d.length()<2.5 and absf(d.z)<1.5 and d.x*a.sign>0:
			target.z += -2.0 if d.z>=0 else 2.0
			a.state="evitement"
		desired=(target-p).normalized()
	else:
		a.timer-=dt
		if a.timer<=0 or p.distance_to(a.target)<0.2:
			var best := INF
			for v in DIRECTIONS:
				if v.w!=0 and not a.mobile: continue
				var q: Vector4 = p+v*1.0
				if not free_body(a,q): continue
				var key := Vector4i(roundi(q.x),0,roundi(q.z),roundi(q.w))
				var score: float = float(a.visited.get(key,0))+randf()*0.5
				if score<best:
					best=score
					a.target=q
			a.timer=1.5
		var key := Vector4i(roundi(p.x),0,roundi(p.z),roundi(p.w))
		a.visited[key]=int(a.visited.get(key,0))+1
		a.state="exploration" if a.kind==0 else "errance"
		desired=(a.target-p).normalized()
	if not a.mobile: desired.w=0
	var speed: float = 1.6 if a.kind==1 else 1.1
	if a.kind==3:
		var limit: float = 0.8 if a.site.is_empty() else float(a.vitesse)
		var remaining: float = p.distance_to(a.target)
		if remaining<0.35: limit=minf(0.2,float(a.vitesse))
		a.motion_speed=move_toward(float(a.motion_speed),limit,dt*0.45)
		speed=minf(float(a.motion_speed),remaining/maxf(dt,0.0001))
	var movement := desired*speed*dt
	for axis in [0,2,3]:
		var q := p
		q[axis]+=movement[axis]
		if a.kind == 3 and not a.site.is_empty():
			var distance: float = site_distance(a,q)
			if distance > 3.0 and distance >= site_distance(a,p): continue
		if free_body(a,q) and not overlaps_player(a,q) and not blocked_by_body(a,p,q): p=q
	var moved: Vector4 = p-a.p
	if moved.length_squared()>0.000001: a.heading=moved.normalized()
	a.p=p
	if a.kind==3:
		a.gait=float(a.gait)+moved.length()*TAU/0.75
		if moved.length_squared()<0.00000001: a.motion_speed=0.0
		if p.distance_to(a.target)<0.12:
			a.pause=randf_range(2.0,4.0)
			a.timer=0.0

# Distance to the occupied cell envelopes, in world XYZW.
func site_distance(a: Dictionary, p: Vector4) -> float:
	var best: float = INF
	var body_center: Vector4 = p+Vector4(0,float(a.height)*0.5,0,0)
	for cell in a.site:
		var d: Vector4 = body_center-Vector4(cell)
		for axis in range(4):
			d[axis] = maxf(0.0,absf(d[axis])-0.5)
		best = minf(best,d.length())
	return best

# Prefer local working positions with a free neighbouring masonry cell.
func site_work_score(a: Dictionary, p: Vector4) -> float:
	var best: float = INF
	var last: Vector4i = a.last_build
	for cell in a.site:
		var anchor: Vector4i = cell
		for direction in DIRECTIONS:
			var q: Vector4i = anchor+Vector4i(direction)
			if tilemap.has_tile(q) or build_reservations.has(q): continue
			if q.w != roundi(p.w): continue
			var horizontal := Vector2(float(q.x)-p.x,float(q.z)-p.z).length()
			if horizontal < 1.15 or horizontal > 2.2: continue
			if q.y < roundi(p.y+0.5) or q.y > roundi(p.y+0.5)+2: continue
			if Vector4(q).distance_to(a.origin)>20.0: continue
			var cost: float = absf(horizontal-1.7)+Vector4(q-last).length()*0.35
			if q == last+a.build_axis: cost -= 1.0
			best = minf(best,cost)
	return best

func site_movement(a: Dictionary, dt: float) -> Vector4:
	var p: Vector4 = a.p
	if int(a.built)>=int(a.limite):
		a.state="chantier termine"
		return Vector4.ZERO
	a.timer = float(a.timer)-dt
	if a.timer<=0.0 or p.distance_to(a.target)<0.12:
		var best: float = INF
		var target: Vector4 = p
		for direction in DIRECTIONS:
			if direction.w!=0 and not a.mobile: continue
			var q: Vector4 = p+direction*0.75
			if not free_body(a,q) or overlaps_player(a,q) or blocked_by_body(a,p,q): continue
			var distance: float = site_distance(a,q)
			if distance>3.0 and distance>=site_distance(a,p): continue
			var work: float = site_work_score(a,q)
			var key := Vector4i(roundi(q.x),roundi(q.y),roundi(q.z),roundi(q.w))
			var visits: float = float(a.visited.get(key,0))
			var cost: float = (work if not is_inf(work) else 5.0)+distance*0.4+minf(visits,20.0)*0.12+randf()*0.15
			if direction.w!=0: cost+=0.7
			if cost<best:
				best=cost
				target=q
		a.target=target
		a.timer=5.0
		var key := Vector4i(roundi(p.x),roundi(p.y),roundi(p.z),roundi(p.w))
		a.visited[key]=int(a.visited.get(key,0))+1
	a.state="inspection chantier"
	return (Vector4(a.target)-p).normalized()

# Rigid 3D representations, with separate 4D visibility.
func make_body(a: Dictionary, agent: bool, mobile: bool, mass_value: float) -> void:
	var body: PhysicsBody3D
	if agent:
		body=AnimatableBody3D.new()
		body.sync_to_physics=false
	elif mobile:
		var rigid := RigidBody3D.new()
		rigid.mass=mass_value
		rigid.freeze=true
		rigid.continuous_cd=true
		body=rigid
	else:
		body=StaticBody3D.new()
	lab_root.add_child(body)
	body.collision_layer=0
	body.collision_mask=0
	for b in a.parts:
		var node: MeshInstance3D=b.node
		node.reparent(body,false)
		node.position=b.offset
		node.scale=b.size
		if not agent:
			var shape := BoxShape3D.new()
			shape.size=b.size
			var collider := CollisionShape3D.new()
			collider.shape=shape
			collider.position=b.offset
			body.add_child(collider)
	if agent:
		var shape := CapsuleShape3D.new()
		shape.radius=float(a.height)*0.28 if a.kind==3 else a.radius
		shape.height=a.height
		var collider := CollisionShape3D.new()
		collider.shape=shape
		collider.position.y=float(a.height)*0.5
		if a.kind==3: collider.position.y=float(a.height)*0.5
		body.add_child(collider)
	a["body"]=body
	a["mobile_prop"]=mobile
	a["active"]=false
	a["basis4d_slice"]=Basis.IDENTITY

func project_point(p: Vector4) -> Vector3:
	var q: Vector4=p-player.world_position4d
	var angle := deg_to_rad(visual_angle)
	return player.position+Vector3(q.x*cos(angle)+q.w*sin(angle),q.y,q.z)

func visible_record(a: Dictionary) -> bool:
	var q: Vector4=a.p-player.world_position4d
	var angle := deg_to_rad(visual_angle)
	var e: float=a.extent
	var radius: float=float(a.get("radius",0.6))
	var hidden := -q.x*sin(angle)+q.w*cos(angle)
	if is_inf(e): return absf(cos(angle))>0.0001 or absf(hidden)<=radius+0.001
	var reach := radius*absf(sin(angle))
	if not is_inf(e): reach+=e*absf(cos(angle))
	return absf(hidden)<=reach+0.001

func sync_record(a: Dictionary, agent: bool, changed: bool, delta: float) -> void:
	var body: PhysicsBody3D=a.body
	var active := visible_record(a) and not rotating
	var mobile: bool=a.mobile_prop
	if mobile and a.active and not changed and active:
		var q := Vector4(body.position.x,body.position.y,body.position.z,hidden_coordinate)
		# Preserve the object's hidden coordinate within its slice.
		var old_local: Vector4=transform4d.world_to_local_float(a.p)
		q.w=old_local.w
		a.p=transform4d.local_to_world_float(q)
		a.basis4d_slice=body.basis
	else:
		body.position=project_point(a.p)
		if mobile and (changed or not a.active):
			body.basis=a.basis4d_slice
			body.linear_velocity=Vector3.ZERO
			body.angular_velocity=Vector3.ZERO
	if agent:
		var h: Vector4=a.heading
		var angle := deg_to_rad(visual_angle)
		var d := Vector3(h.x*cos(angle)+h.w*sin(angle),0,h.z)
		if d.length_squared()>0.00001:
			if a.kind==3:
				body.rotation.y=rotate_toward(body.rotation.y,atan2(-d.x,-d.z),deg_to_rad(30.0)*delta)
			else:
				body.rotation.y=lerp_angle(body.rotation.y,atan2(-d.x,-d.z),minf(delta*8.0,1.0))
		if a.kind==3: animate_arachnid(a)
	body.visible=visible_record(a)
	body.collision_layer=1 if active else 0
	body.collision_mask=1 if active else 0
	if agent and a.kind==3 and active:
		player.collision_mask |= 1
	if mobile: body.freeze=not active
	a.active=active

func _physics_process(delta: float) -> void:
	if not is_instance_valid(lab_root): return
	var changed := absf(physics_angle-visual_angle)>0.001 or absf(physics_hidden-hidden_coordinate)>0.001
	physics_angle=visual_angle
	physics_hidden=hidden_coordinate
	if not rotating:
		for a in agents: step_agent(a,delta)
	for a in agents: sync_record(a,true,changed,delta)
	for a in objects: sync_record(a,false,changed,delta)
	if not rotating:
		for i in range(player.get_slide_collision_count()):
			var hit := player.get_slide_collision(i)
			var rigid := hit.get_collider() as RigidBody3D
			if rigid!=null and not rigid.freeze:
				var direction := -hit.get_normal()
				direction.y=0
				rigid.apply_central_force(direction*95.0)

func add_lamp(p: Vector4, color: Color, reach: float, power: float, size: Vector3, fire: bool=false) -> void:
	var a := {"p":p,"extent":0.48,"parts":[],"name":"Lampe"}
	part(a,Vector3.ZERO,size,color)
	if fire:
		for i in range(3):
			part(a,Vector3(0,-0.3,float(i-1)*0.25),Vector3(0.9,0.18,0.18),Color(0.28,0.15,0.08))
	var root := Node3D.new()
	lab_root.add_child(root)
	for b in a.parts:
		var node: MeshInstance3D=b.node
		node.reparent(root,false)
		node.position=b.offset
		node.scale=b.size
		if b==a.parts[0]:
			node.material_override=lab_visibility.material(color,false,true)
	var light := OmniLight3D.new()
	light.light_color=color
	light.omni_range=reach
	light.light_energy=power
	root.add_child(light)
	a["root"]=root
	a["light"]=light
	a["power"]=power
	a["reach"]=reach
	a["color"]=color
	a["fire"]=fire
	attach_fixture_collision(a)
	lab_lights.append(a)

func add_lab_lighting() -> void:
	# Ceiling slab over a small side bay, with a suspended fixture.
	add_lamp(Vector4(0,1.0,5,0),Color(1,0.38,0.12),8,1.8,Vector3(0.45,0.65,0.45),true)
	add_lamp(Vector4(-17.35,2.4,2,0),Color(1,0.82,0.55),4,0.8,Vector3(0.2,0.5,0.5))
	add_lamp(Vector4(17.35,3.0,4,0),Color(0.65,0.8,1),12,2.0,Vector3(0.25,1.1,1.1))
	add_lamp(Vector4(-4,0.8,8,0),Color(1,0.65,0.25),5,1.1,Vector3(0.35,0.6,0.35))
	add_lamp(Vector4(4,0.56,8,0),Color(0.65,0.85,1),8,1.4,Vector3(0.65,0.12,0.65))
	add_lamp(Vector4(-12,4.2,8,0),Color(1,0.88,0.7),10,1.7,Vector3(1.2,0.3,1.2))
	add_lamp(Vector4(12,4.0,-12,0),Color(0.85,0.9,1),25,2.5,Vector3(1.5,0.5,1.5))
	add_lamp(Vector4(-8,1.8,-4.35,0),Color(1,0.12,0.1),3,0.7,Vector3(0.3,0.3,0.2))

func update_npcs(delta: float, _rotation_in_progress: bool) -> void:
	lab_clock+=delta
	if is_instance_valid(evolution_label):
		evolution_label.text = ("Persistant | %s | %d cellules | %d restaurees | %s" % [evolution_key.left(8),evolution_cells.size(),evolution_restored,evolution_status]) if evolution_enabled else "Temporaire"
	if evolution_enabled and Time.get_ticks_msec()-evolution_last_save>=30000: save_evolution()
	if is_instance_valid(lab_root):
		for a in agents:
			if a.kind != 3: continue
			if not rotating and rotation_preparation.task == -1: tick_builder(a,delta)
			if a.has("build_cell"): update_build_preview(a)
	if builder_dirty and not rotating and rotation_preparation.task == -1:
		builder_dirty = false
		render_window.invalidate_stable_cache()
		refresh_window()
	if configured_ecosystem: super.update_npcs(delta,_rotation_in_progress)
	for a in agents:
		if a.kind != 3: continue
		var label: Label3D = a.debug_label
		label.visible = time_debug_panel.visible and bool(a.get("active",false))
		if label.visible:
			label.position = project_point(a.p)+Vector3.UP*(float(a.height)+0.4)
			label.text = "%s | %s | %d/%d" % [a.specialisation,a.state,a.built,a.limite]

func update_props(delta: float) -> void:
	super.update_props(delta)
	if not is_instance_valid(lab_root): return
	lab_visibility.update(lab_mode,camera.global_position,player.global_position,3.0)
	lab_visibility.update_window(Vector3(render_window.get_cell(player.position)),float(render_window.window_radius)+0.5,camera.global_position.distance_to(player.global_position))
	var positions := PackedVector4Array()
	var colors := PackedVector4Array()
	positions.resize(8)
	colors.resize(8)
	var count := 0
	# Keep legacy light slots when mixing libraries.
	if configured_ecosystem and is_instance_valid(prop_manager):
		count=mini(8,prop_manager.get_light_count())
		for i in range(count):
			positions[i]=prop_manager.light_positions[i]
			colors[i]=prop_manager.light_colors[i]
	var sorted_lights: Array=lab_lights.duplicate()
	sorted_lights.sort_custom(func(a: Dictionary,b: Dictionary): return project_point(a.p).distance_squared_to(player.position)<project_point(b.p).distance_squared_to(player.position))
	for a in sorted_lights:
		var root: Node3D=a.root
		root.position=project_point(a.p)
		root.visible=visible_record(a)
		var light: OmniLight3D=a.light
		var power: float=a.power
		if a.fire:
			power*=0.85+0.12*sin(lab_clock*11.0)+0.08*sin(lab_clock*19.0)
			var flame: MeshInstance3D=a.parts[0].node
			flame.scale.y=0.65+0.14*sin(lab_clock*13.0)
		light.light_energy=power
		light.visible=root.visible
		if a.has("fixture_body"):
			a.fixture_body.collision_layer=1 if root.visible and not rotating else 0
		if root.visible and count<8:
			var p: Vector3=light.global_position
			var col: Color=a.color
			positions[count]=Vector4(p.x,p.y,p.z,0.0)
			colors[count]=Vector4(col.r*power,col.g*power,col.b*power,a.reach)
			count+=1
	for material in renderer.materials:
		material.set_shader_parameter("beam_hidden",lab_mode==2)
		material.set_shader_parameter("prop_light_count",count)
		material.set_shader_parameter("prop_light_positions",positions)
		material.set_shader_parameter("prop_light_colors",colors)

# Additional props use the existing rigid-body and slice visibility pipeline.
func new_prop(label: String, p: Vector4) -> Dictionary:
	return {"name":label,"p":p,"extent":0.48,"parts":[]}

func finish_prop(a: Dictionary, movable: bool = false, mass_value: float = 10.0) -> void:
	objects.append(a)
	make_body(a,false,movable,mass_value)

func tree_at(p: Vector4, h: float, variant: int) -> void:
	var a := new_prop("Arbre %.1f m" % h,p)
	var bark := Color(0.31,0.24,0.18)
	var leaf := Color(0.24,0.43,0.27).lightened(float(variant%3)*0.08)
	part(a,Vector3(0,h*0.36,0),Vector3(h*0.075,h*0.72,h*0.075),bark)
	for j in range(5):
		var angle: float = float(j)*TAU/5.0+float(variant)
		var offset := Vector3(cos(angle)*h*0.12,h*(0.62+0.035*j),sin(angle)*h*0.12)
		part(a,offset,Vector3(h*0.24,h*0.045,h*0.08),bark)
		if variant!=6:
			part(a,offset+Vector3(0,h*0.09,0),Vector3(h*0.25,h*0.23,h*0.25),leaf)
	if variant!=6:
		part(a,Vector3(0,h*0.86,0),Vector3(h*0.29,h*0.28,h*0.29),leaf.lightened(0.1))
	finish_prop(a)

func pot_at(p: Vector4, h: float) -> void:
	var a := new_prop("Plante en pot",p)
	var width: float = maxf(0.22,h*0.32)
	part(a,Vector3(0,h*0.14,0),Vector3(width,h*0.28,width),Color(0.55,0.37,0.29))
	part(a,Vector3(0,h*0.53,0),Vector3(width*0.12,h*0.55,width*0.12),Color(0.3,0.4,0.19))
	for j in range(5):
		var angle: float = j*TAU/5.0
		part(a,Vector3(cos(angle)*width*0.5,h*(0.55+0.07*j),sin(angle)*width*0.5),Vector3(width*0.65,h*0.16,width*0.65),Color(0.22,0.48,0.29))
	finish_prop(a,h<1.2,maxf(2.0,h*12.0))

func wall_plant(p: Vector4, h: float) -> void:
	var a := new_prop("Lierre mural",p)
	for j in range(ceili(h*3.0)):
		var y: float = float(j)/3.0
		part(a,Vector3(sin(y*3.0)*0.45,y,0),Vector3(0.65,0.4,0.16),Color(0.19,0.38+0.04*sin(y),0.22))
	finish_prop(a)

func office_desk(p: Vector4) -> void:
	var a := new_prop("Poste de travail",p)
	var grey := Color(0.56,0.58,0.57)
	part(a,Vector3(0,0.76,0),Vector3(1.7,0.09,0.85),grey)
	for x in [-0.73,0.73]:
		for z in [-0.32,0.32]:
			part(a,Vector3(x,0.36,z),Vector3(0.07,0.72,0.07),grey)
	finish_prop(a,false)
	var screen := new_prop("Ecran",p+Vector4(0,0.81,-0.23,0))
	part(screen,Vector3(0,0.04,0),Vector3(0.32,0.08,0.22),grey)
	part(screen,Vector3(0,0.19,0),Vector3(0.07,0.28,0.07),grey)
	part(screen,Vector3(0,0.37,0),Vector3(0.62,0.38,0.08),Color(0.12,0.15,0.16))
	finish_prop(screen,true,4.0)
	var keyboard := new_prop("Clavier",p+Vector4(0,0.81,0.19,0))
	part(keyboard,Vector3(0,0.025,0),Vector3(0.45,0.05,0.16),Color(0.2,0.22,0.23))
	finish_prop(keyboard,true,0.8)
	var chair := new_prop("Chaise de bureau",p+Vector4(0,0,1.15,0))
	part(chair,Vector3(0,0.48,0),Vector3(0.52,0.12,0.52),Color(0.23,0.27,0.29))
	part(chair,Vector3(0,0.78,0.23),Vector3(0.52,0.52,0.12),Color(0.23,0.27,0.29))
	part(chair,Vector3(0,0.23,0),Vector3(0.1,0.46,0.1),grey)
	part(chair,Vector3(0,0.08,0),Vector3(0.65,0.12,0.12),grey)
	part(chair,Vector3(0,0.08,0),Vector3(0.12,0.12,0.65),grey)
	finish_prop(chair,true,8.0)

func add_vegetation_offices() -> void:
	# All exhibits share W=0; office and garden occupy separate north zones.
	for i in range(4):
		tree_at(Vector4(-12+i*8,0.5,-35,0),[1.5,3.0,6.0,12.0][i],i)
	tree_at(Vector4(-7,0.5,-49,0),25.0,4)
	tree_at(Vector4(0,0.5,-72,0),50.0,5)
	tree_at(Vector4(12,0.5,-43,0),5.0,6)
	for i in range(5):
		pot_at(Vector4(-12+i*6,0.5,-27,0),0.5+i*0.4)
		wall_plant(Vector4(-12+i*6,0.5,-84.35,0),4.5)
	for x in [-10,-5,5,10]:
		for z in [-14,-21]:
			office_desk(Vector4(x,0.5,z,0))
	for x in [-7.5,7.5]:
		var divider := new_prop("Cloison basse",Vector4(x,0.5,-17.5,0))
		part(divider,Vector3(0,0.75,0),Vector3(0.12,1.5,7.0),Color(0.46,0.49,0.48))
		finish_prop(divider)
	for i in range(3):
		var cabinet := new_prop("Armoire",Vector4(-12+i*3,0.5,-25,0))
		part(cabinet,Vector3(0,1.0,0),Vector3(1.4,2.0,0.65),Color(0.48,0.51,0.53))
		for y in [0.5,1.0,1.5]:
			part(cabinet,Vector3(0,y,-0.35),Vector3(0.3,0.05,0.06),Color(0.2,0.22,0.23))
		finish_prop(cabinet)
	var printer := new_prop("Imprimante",Vector4(12,0.5,-25,0))
	part(printer,Vector3(0,0.45,0),Vector3(0.8,0.9,0.65),Color(0.6,0.62,0.61))
	part(printer,Vector3(0,0.8,-0.34),Vector3(0.55,0.12,0.04),Color(0.18,0.2,0.2))
	finish_prop(printer)


func toggle_dynamic_cut() -> void:
	lab_mode=posmod(lab_mode+1,3)
	dynamic_cut_allowed=lab_mode!=0
	force_dynamic_cut_update()
	update_props(0.0)
	print("Visibilite : ",["Opaque","Dithering","Masque"][lab_mode])

func populate_compiled() -> void:
	for key in tilemap.custom_geometry:
		if tilemap.get_tile(key) == 100:
			builder_shapes.append(key)
			if builder_shapes.size() >= 128: break
	for request in requested_props:
		var kind: int=int(request["type"])
		var data: Dictionary=catalog.build(kind)
		var a := new_prop(data.name,request["position"])
		var n: Vector4=request["normal"]
		var b: Basis=catalog.orientation(Vector3(n.x,n.y,n.z),int(request["orientation"]))
		for descriptor in data.parts: part(a,descriptor.offset,descriptor.size,descriptor.color)
		var mass_value: float=float(data.get("mass",0.0))
		if data.has("light"):
			var spec: Dictionary=data["light"]
			var root := Node3D.new()
			lab_root.add_child(root)
			root.basis=b
			for descriptor in a.parts:
				var node: MeshInstance3D=descriptor.node
				node.reparent(root,false)
				node.position=descriptor.offset
				node.scale=descriptor.size
			a.parts[0].node.material_override=lab_visibility.material(spec.color,false,true)
			var light := OmniLight3D.new()
			light.light_color=spec.color
			light.light_energy=spec.power
			light.omni_range=spec.reach
			light.position=spec.offset
			root.add_child(light)
			a.merge({"root":root,"light":light,"power":spec.power,"reach":spec.reach,"color":spec.color,"fire":spec.fire},true)
			attach_fixture_collision(a)
			lab_lights.append(a)
		else:
			finish_prop(a,mass_value>0.0,maxf(0.1,mass_value))
			a.body.basis=b
			a.basis4d_slice=b
	for request in requested_agents:
		var kind: int=int(request["type"])
		var h: float=float(request["height"])
		var mode: int=int(request["existence"])
		if test_fixed_existing_npcs and kind != 3: mode = 0
		var extent: float=INF if mode==3 else (float(request["extent"]) if mode==2 else 0.45)
		var pos: Vector4=request["center"]-Vector4(0,0.85,0,0)
		add_agent(request["name"],kind,pos,h,h*(0.15 if kind==2 else 0.18),extent,mode == 1)
		if kind == 3:
			agents[-1]["builder_id"] = str(request.get("builder_id",request["name"]))
			for key in ["specialisation","attente_min","attente_max","fondu","vitesse","limite"]:
				if request.has(key): agents[-1][key]=request[key]
			if agents[-1].specialisation == "Aléatoire": agents[-1].specialisation = ["Escaliers","Ponts","Grottes","Piliers","Murs","Plateformes","Arches","Labyrinthes"].pick_random()
			agents[-1].build_timer=randf_range(float(agents[-1].attente_min),float(agents[-1].attente_max))
		var yaw: float = int(request.get("orientation",0)) * PI / 2.0
		var direction := Vector3.FORWARD.rotated(Vector3.UP,yaw)
		agents[-1].heading = Vector4(direction.x,0,direction.z,0)
		make_body(agents[-1],true,false,1.0)
		agents[-1].body.rotation.y = yaw
	print("ECOSYSTEM WORLD : %d props, %d lampes, %d PNJ" % [objects.size(),lab_lights.size(),agents.size()])


func attach_fixture_collision(a: Dictionary) -> void:
	var body := StaticBody3D.new()
	a.root.add_child(body)
	body.collision_layer=0
	body.collision_mask=0
	for i in range(a.parts.size()):
		if a.fire and i==0: continue
		var descriptor: Dictionary=a.parts[i]
		var shape := BoxShape3D.new()
		shape.size=descriptor.size
		var collider := CollisionShape3D.new()
		collider.position=descriptor.offset
		collider.shape=shape
		body.add_child(collider)
	a["fixture_body"]=body


# One cell per successful action; no edits while rotation workers read the map.
func tick_builder(a: Dictionary, delta: float) -> void:
	if a.has("build_cell"):
		a.build_elapsed = minf(float(a.fondu),float(a.build_elapsed)+delta)
		pose_builder(a,minf(1.0,float(a.build_elapsed)/0.8))
		if float(a.build_elapsed)<float(a.fondu): return

		finish_build(a)
		return
	if int(a.built)>=int(a.limite): return
	if float(a.pause)>0.0: return
	a.build_timer = float(a.build_timer)-delta
	if float(a.build_timer)>0.0: return
	a.build_timer = randf_range(float(a.attente_min),float(a.attente_max))
	var p: Vector4 = a.p
	var center := Vector4i(roundi(p.x),roundi(p.y+0.5),roundi(p.z),roundi(p.w))
	var best := center
	var best_kind: int = 0
	var best_planes: Array[Dictionary] = []
	var score := INF
	for dx in range(-2,3):
		for dz in range(-2,3):
			for dy in range(0,3):
				var q := center+Vector4i(dx,dy,dz,0)
				var d := Vector2(float(q.x)-p.x,float(q.z)-p.z)
				if d.length()<1.15 or d.length()>2.2: continue
				if build_reservations.has(q) or not builder_can_place(q,a.origin): continue
				var cost := d.length()+randf()*0.35
				if a.last_build != null:
					var last: Vector4i = a.last_build
					cost += Vector4(q-last).length()*0.7
					if a.build_axis != Vector4i.ZERO and q == last + a.build_axis: cost -= 2.0
				cost += specialization_cost(a,q)
				if cost >= score: continue
				var types: Array[int] = [1,2,3,4,7,9]
				if a.specialisation in ["Plateformes","Ponts","Piliers","Murs"]: types = [1,1,1,2]
				if a.specialisation == "Escaliers": types = [1,2,4,4]
				if not builder_shapes.is_empty(): types.append(100)
				# Prefer a repeated masonry module, with a cube fallback.
				var kind: int = int(a.get("module_kind",types[randi_range(0,types.size()-1)]))
				var planes: Array[Dictionary] = []
				if kind == 100:
					planes.assign(a.get("module_planes",tilemap.get_tile_planes(builder_shapes[randi_range(0,builder_shapes.size()-1)])))
				else: planes.assign(BuildGeometry.get_planes(kind))
				if not site_contact(a,q,planes):
					kind = 1
					planes.assign(BuildGeometry.get_planes(1))
					if not site_contact(a,q,planes): continue
				if not escape_route(a,q): continue
				score=cost
				best=q
				best_kind=kind
				best_planes=planes
	if is_inf(score):
		if not a.site.is_empty():
			a.build_timer=1.0
			a.timer=0.0
		return
	var kind: int = best_kind
	var planes: Array[Dictionary] = best_planes
	if kind == 100: tilemap.set_visual_tile(best,planes)
	else: tilemap.set_tile(best,kind)
	if not tilemap.has_tile(best): return
	if a.last_build != null:
		var last: Vector4i = a.last_build
		var step: Vector4i = best-last
		if absi(step.x)+absi(step.y)+absi(step.z)+absi(step.w)==1:
			a.build_axis=step
	a.build_run=int(a.build_run)+1
	if int(a.build_run)>=6:
		a.build_run=0
		a.build_axis=Vector4i.ZERO
		a.erase("module_kind")
		a.erase("module_planes")
	else:
		a.module_kind=kind
		a.module_planes=planes.duplicate(true)
	a.site[best]=true
	if evolution_enabled:
		evolution_cells[best]=tilemap.cell_state(best)
	a.last_build=best
	a.built=int(a.built)+1
	world_tile_count=tilemap.get_tile_count()
	renderer.materializing[best]=true
	builder_dirty=true
	build_reservations[best]=true
	a.build_cell=best
	a.build_kind=kind
	a.build_planes=planes
	a.build_elapsed=0.0
	a.heading=Vector4(float(best.x)-p.x,0,float(best.z)-p.z,0).normalized()
	a.state="construction"
	var ghost := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader=BuildShader
	material.set_shader_parameter("tint",Color(0.65,0.68,0.72))
	ghost.material_override=material
	ghost.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lab_root.add_child(ghost)
	a.build_ghost=ghost

# Conservative local escape test, using the same body occupancy as locomotion.
# A candidate is rejected unless a supported route reaches the outer search ring.
func escape_route(a: Dictionary, proposed: Vector4i) -> bool:
	var start: Vector4 = a.p
	if not free_body(a,start,proposed): return false
	var queue: Array[Vector4i] = [Vector4i.ZERO]
	var seen: Dictionary = {Vector4i.ZERO:true}
	var head: int = 0
	while head < queue.size() and head < 320:
		var offset: Vector4i = queue[head]
		head += 1
		if maxi(absi(offset.x),maxi(absi(offset.z),absi(offset.w))) >= 4: return true
		for direction in DIRECTIONS:
			if direction.w != 0 and not a.mobile: continue
			var next: Vector4i = offset + Vector4i(direction)
			if seen.has(next): continue
			seen[next] = true
			var dest: Vector4 = start + Vector4(next)
			if not free_body(a,dest,proposed): continue
			if not free_body(a,start + Vector4(offset) + direction*0.5,proposed): continue
			queue.append(next)
	return false

func specialization_cost(a: Dictionary, q: Vector4i) -> float:
	if a.last_build == null: return 0.0
	var last: Vector4i = a.last_build
	var d: Vector4i = q-last
	var first: Vector4i = a.site.keys()[0]
	match a.specialisation:
		"Plateformes": return absf(q.y-first.y)*8.0+absf(q.w-first.w)*2.0
		"Ponts": return absf(q.y-first.y)*8.0+absf(q.z-first.z)*4.0
		"Piliers": return -float(d.y)*5.0+absf(q.x-first.x)*4.0+absf(q.z-first.z)*4.0
		"Escaliers": return absf(q.y-first.y-absi(q.x-first.x)/2.0)*3.0
		"Murs": return absf(q.z-first.z)*6.0+absf(q.w-first.w)*3.0
		"Grottes": return absf(Vector2(q.x-first.x,q.z-first.z).length()-3.0)*1.5
		"Arches": return absf(q.y-first.y-(3.0-absf(q.x-first.x-3.0)))*2.0
		"Labyrinthes": return absf(q.y-first.y)*6.0+(1.0 if absi(q.x-first.x)%3==1 and absi(q.z-first.z)%3==1 else 0.0)*4.0
	return 0.0

func pose_builder(a: Dictionary, amount: float) -> void:
	a.arm_amount=amount

# Segment meshes are oriented between procedural joint positions.
func limb_segment(a: Dictionary,index: int, start: Vector3, end: Vector3, thickness: float) -> void:
	var node: MeshInstance3D = a.parts[index].node
	var direction := end-start
	if direction.length_squared()<0.000001: return
	var axis := direction.normalized()
	var reference := Vector3.RIGHT if absf(axis.dot(Vector3.UP))>0.95 else Vector3.UP
	var x := reference.cross(axis).normalized()
	var z := x.cross(axis).normalized()
	node.transform=Transform3D(Basis(x,axis,z).scaled_local(Vector3(thickness,direction.length(),thickness)),(start+end)*0.5)

func animate_arachnid(a: Dictionary) -> void:
	var h: float = a.height
	var moving: bool = float(a.motion_speed)>0.01 and not a.has("build_cell") and float(a.pause)<=0.0
	var index := 2
	for side in [-1,1]:
		for leg in range(3):
			var z: float = (leg-1)*h*0.24
			var phase: float = float(a.gait)+float(leg)*TAU/3.0+(PI if side>0 else 0.0)
			var stride: float = sin(phase)*h*0.12 if moving else 0.0
			var lift: float = maxf(0.0,cos(phase))*h*0.10 if moving else 0.0
			var hip := Vector3(side*h*0.20,h*0.68,z)
			var knee := Vector3(side*h*0.60,h*0.80,z*1.6)
			var ankle := Vector3(side*h*0.77,h*0.24+lift,z*2.0+stride)
			var foot := Vector3(side*h*0.83,lift,z*2.0+stride)
			limb_segment(a,index,hip,knee,h*0.075)
			limb_segment(a,index+1,knee,ankle,h*0.055)
			limb_segment(a,index+2,ankle,foot,h*0.04)
			index+=3
	for side in [-1,1]:
		var amount: float = a.arm_amount
		var shoulder := Vector3(side*h*0.14,h*0.72,-h*0.40)
		var elbow := Vector3(side*h*0.30,h*0.45,-h*0.52).lerp(Vector3(side*h*0.28,h*0.73,-h*0.58),amount)
		var tip := Vector3(side*h*0.20,h*0.25,-h*0.58).lerp(Vector3(side*h*0.12,h*0.62,-h*0.85),amount)
		limb_segment(a,index,shoulder,elbow,h*0.065)
		limb_segment(a,index+1,elbow,tip,h*0.045)
		index+=2

func update_build_preview(a: Dictionary) -> void:
	var ghost: MeshInstance3D = a.build_ghost
	var q: Vector4i = a.build_cell
	var pivot: Vector4 = player.world_position4d
	var angle := deg_to_rad(visual_angle)
	# Recompute only when the slicing plane changes, not for the fade itself.
	var hidden := -pivot.x*sin(angle)+pivot.w*cos(angle)
	var key := Vector2(angle,hidden)
	if a.get("preview_key",Vector2(INF,INF)) != key:
		var section: Dictionary = SectionScript.intersect(a.build_planes,q,pivot,angle)
		ghost.mesh=BuildMesh.build_mesh(section) if section.valid else null
		a.preview_key=key
		a.preview_anchor=player.position
		a.preview_pivot=pivot
	var old: Vector4 = a.preview_pivot
	ghost.position=project_point(old)
	ghost.visible=ghost.mesh!=null
	var material: ShaderMaterial = ghost.material_override
	lab_visibility.apply(material)
	material.set_shader_parameter("build_opacity",clampf(float(a.build_elapsed)/float(a.fondu),0.0,1.0))

func finish_build(a: Dictionary) -> void:
	build_reservations.erase(a.build_cell)
	renderer.materializing.erase(a.build_cell)
	builder_dirty=true
	a.build_ghost.hide()
	a.build_ghost.queue_free()
	pose_builder(a,0.0)
	for key in ["build_cell","build_kind","build_planes","build_elapsed","build_ghost","preview_key","preview_anchor","preview_pivot"]:
		a.erase(key)
	a.build_timer=randf_range(float(a.attente_min),float(a.attente_max))
	a.timer=0.0
	a.target=a.p
	a.state="inspection chantier"
	a.pause=randf_range(2.0,4.0)
	a.motion_speed=0.0

func builder_can_place(q: Vector4i, origin: Vector4) -> bool:
	if tilemap.has_tile(q): return false
	var v := Vector4(q.x,q.y,q.z,q.w)
	if v.distance_to(origin)>20.0: return false
	var supported := false
	for d in [Vector4i(1,0,0,0),Vector4i(-1,0,0,0),Vector4i(0,-1,0,0),Vector4i(0,0,1,0),Vector4i(0,0,-1,0),Vector4i(0,0,0,1),Vector4i(0,0,0,-1)]:
		if tilemap.has_tile(q+d): supported = true; break
	if not supported: return false
	var player_delta: Vector4 = player.world_position4d-v
	if absf(player_delta.x)<1.0 and absf(player_delta.z)<1.0 and absf(player_delta.w)<1.0 and absf(player_delta.y)<1.5: return false
	for entity in agents + objects + lab_lights:
		var d: Vector4 = v-entity.p
		var r: float = float(entity.get("radius",1.0))
		var h: float = float(entity.get("height",2.0))
		var e: float = float(entity.get("extent",0.48))
		if absf(d.w)<e+0.5 and absf(d.x)<r+0.5 and absf(d.z)<r+0.5 and d.y> -0.5 and d.y<h+0.5: return false
	return true

# A shared facet must have positive three-dimensional volume in 4D.
func site_contact(a: Dictionary, q: Vector4i, planes: Array[Dictionary]) -> bool:
	for axis in range(4):
		for side in [-1,1]:
			var neighbour: Vector4i = q
			neighbour[axis] += side
			if not tilemap.has_tile(neighbour): continue
			if not a.site.is_empty() and not a.site.has(neighbour): continue
			var combined: Array[Dictionary] = []
			for source in [0,1]:
				var source_planes: Array[Dictionary] = planes if source==0 else tilemap.get_tile_planes(neighbour)
				for plane in source_planes:
					var n: Vector4 = plane.normal
					var distance: float = float(plane.distance)-n[axis]*float(side)*(0.5 if source==0 else -0.5)
					var projected := Vector3.ZERO
					var j: int = 0
					for k in range(4):
						if k==axis: continue
						projected[j]=n[k]
						j+=1
					if projected.length_squared()<0.000000000001:
						if distance < -0.000001: combined.clear(); break
						continue
					combined.append({"normal":projected.normalized(),"distance":distance/projected.length()})
				if combined.is_empty(): break
			if not combined.is_empty() and SectionScript.has_volume(SectionScript.compute_vertices(combined)): return true
	return false

# Rotation workers build independent opaque meshes. Publish the completed visual
# before starting a rotation, rather than drawing the same cell twice.
func start_rotation(step: int) -> void:
	if not rotating and rotation_preparation.task == -1 and not build_reservations.is_empty():
		for a in agents:
			if a.has("build_cell"): finish_build(a)
		render_window.invalidate_stable_cache()
		refresh_window()
		builder_dirty=false
	super.start_rotation(step)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_evolution()
	super._notification(what)
