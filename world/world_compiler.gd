extends RefCounted

const Builder = preload("res://world/world_builder.gd")
const TileMapScript = preload("res://core4d/tilemap4d.gd")
const Catalog = preload("res://ecosystem/catalog.gd")
const MAX_WORLD_BYTES: int = 128000000
const WORLD_PATH = "res://world/megastructure.json"
# Argument signatures: i integer, b boolean, 2/3/4 integer vector.
const SIGNATURES = {
	"box": ["iiiiiiiii", 6], "carve": ["iiiiiiii", 6],
	"platform": ["iiiiiiii", 5], "pillar": ["iiiiiii", 4],
	"ring_platform": ["iiiii", 3], "ramp": ["32iibbii", 3],
	"buttress": ["iiii2ii", 5], "dimensional_ramp": ["4ii", 3],
	"set_tile": ["4i", 2], "rotate_tile": ["4ii", 2],
	"set_parametric_tile": ["444", 3], "set_cell_planes": ["4ip", 3]
}
var error_message: String = ""
var document: Dictionary = {}
var placements: Array[Dictionary] = []
var zones: Array[Dictionary] = []
var ecosystem_props: Array[Dictionary] = []
var ecosystem_zones: Array[Dictionary] = []
var spawn := Vector4.ZERO
var respawn_height: float = -15.0

func fail(message: String) -> bool:
	error_message = message
	return false

func number(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and absf(float(v)) <= 1000000.0

func integer(v: Variant) -> bool:
	return number(v) and float(v) == floorf(float(v))

func vector_valid(v: Variant, size: int, integral: bool) -> bool:
	if not v is Array or v.size() != size:
		return false
	for item in v:
		if not number(item) or (integral and not integer(item)):
			return false
	return true

func vector4(v: Array) -> Vector4:
	return Vector4(v[0], v[1], v[2], v[3])

func decode(v: Variant, kind: String) -> Variant:
	match kind:
		"i": return int(v)
		"2": return Vector2i(v[0], v[1])
		"3": return Vector3i(v[0], v[1], v[2])
		"4": return Vector4i(v[0], v[1], v[2], v[3])
	return v

func load_world(path: String, target) -> bool:
	error_message = ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return fail("Fichier introuvable : " + path)
	if file.get_length() > MAX_WORLD_BYTES:
		return fail("Fichier trop volumineux : %d octets (limite %d)" % [file.get_length(), MAX_WORLD_BYTES])
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return fail("JSON ligne %d : %s" % [parser.get_error_line(), parser.get_error_message()])
	return compile_document(parser.data, target)

func compile_document(data: Variant, target) -> bool:
	error_message = ""
	if not data is Dictionary or data.get("format") != "BABEL-World" or data.get("version") != 1:
		return fail("Format ou version non pris en charge")
	if not vector_valid(data.get("spawn"), 4, false) or not number(data.get("respawn_height")):
		return fail("Spawn ou altitude de reapparition invalide")
	for key in ["operations", "props", "npc_zones"]:
		if not data.get(key) is Array:
			return fail("Liste manquante : " + key)
	if data["operations"].size() > 200000 or data["props"].size() > 10000 or data["npc_zones"].size() > 1000:
		return fail("Limite de taille depassee")
	var commands: Array[Dictionary] = []
	var work_budget: float = 0.0
	for entry in data["operations"]:
		if not entry is Dictionary or not entry.get("op") is String or not entry.get("args") is Array:
			return fail("Instruction invalide")
		var op: String = entry["op"]
		if not SIGNATURES.has(op):
			return fail("Operation inconnue : " + op)
		var signature: String = SIGNATURES[op][0]
		var minimum: int = SIGNATURES[op][1]
		var args: Array = entry["args"]
		if args.size() < minimum or args.size() > signature.length():
			return fail("Nombre d'arguments invalide : " + op)
		var decoded: Array = []
		for i in range(args.size()):
			var kind: String = signature.substr(i, 1)
			var v: Variant = args[i]
			var valid: bool = false
			match kind:
				"i": valid = integer(v)
				"b": valid = v is bool
				"p": valid = planes_valid(v)
				_: valid = vector_valid(v, int(kind), true)
			if not valid:
				return fail("Argument invalide : %s [%d]" % [op, i])
			decoded.append(decode(v, kind))
		if op == "set_cell_planes" and not (decoded[1] in [1,2,3,4,5,6,7,8,9,100]):
			return fail("Type de cellule personnalisee invalide")
		if op == "set_tile" and (decoded[1] < 0 or decoded[1] > 9):
			return fail("Type de cellule invalide")
		if op == "rotate_tile" and (decoded[1] < 0 or decoded[1] > 5):
			return fail("Plan de rotation invalide")
		var cost: float = estimate_work(op, decoded)
		work_budget += cost
		if cost < 0.0 or work_budget > 10000000.0:
			return fail("Operation hors limites : " + op)
		commands.append({"op": op, "args": decoded})
	var new_props: Array[Dictionary] = []
	var new_eco_props: Array[Dictionary] = []
	var catalog = Catalog.new()
	for entry in data["props"]:
		if not entry is Dictionary or not vector_valid(entry.get("position"), 4, false):
			return fail("Position de prop invalide")
		for key in ["type", "search_radius", "orientation"]:
			if not integer(entry.get(key)):
				return fail("Parametre de prop invalide : " + key)
		if entry["type"] < 0 or entry["type"] > Catalog.LAST or entry["search_radius"] < 0 or entry["search_radius"] > 32:
			return fail("Prop hors limites")
		var mode: String = str(entry.get("placement", "procedural"))
		if mode not in ["manual", "procedural"]:
			return fail("Mode prop invalide")
		if mode == "manual":
			if not vector_valid(entry.get("support"),4,true) or not vector_valid(entry.get("normal"),4,true):
				return fail("Support ou normale manuelle invalide")
			var n := vector4(entry["normal"])
			var mount: String = catalog.mount(int(entry["type"]))
			if n.length_squared() != 1.0 or n.w != 0.0 or (n.y != 1.0 if mount=="floor" else (n.y != -1.0 if mount=="ceiling" else n.y != 0.0)):
				return fail("Normale manuelle incompatible")
		new_props.append({"position": vector4(entry["position"]), "type": int(entry["type"]), "search_radius": int(entry["search_radius"]), "orientation": int(entry["orientation"])})
		if mode == "manual":
			new_props[-1]["placement"] = mode
			new_props[-1]["support"] = decode(entry["support"],"4")
			new_props[-1]["normal"] = vector4(entry["normal"])
		if int(entry["type"])>=Catalog.FIRST:
			if mode!="manual": return fail("Prop ecosysteme : placement manuel requis")
			new_eco_props.append(new_props.pop_back())
	var new_zones: Array[Dictionary] = []
	var new_eco_zones: Array[Dictionary] = []
	for entry in data["npc_zones"]:
		if not entry is Dictionary or not entry.get("name") is String or not vector_valid(entry.get("center"), 4, false):
			return fail("Zone PNJ invalide")
		if not integer(entry.get("count")) or not integer(entry.get("radius")) or entry["count"] < 0 or entry["count"] > 100 or entry["radius"] < 0 or entry["radius"] > 100:
			return fail("Parametres PNJ invalides")
		new_zones.append({"name": entry["name"], "center": vector4(entry["center"]), "count": int(entry["count"]), "radius": int(entry["radius"])})
		var kind = entry.get("type",0)
		if not integer(kind) or kind < 0 or kind > 3:
			return fail("Type PNJ invalide")
		new_zones[-1]["type"] = int(kind)
		var mode: String = str(entry.get("placement","procedural"))
		if mode not in ["manual","procedural"] or (mode == "manual" and entry["count"] != 1):
			return fail("Mode PNJ invalide")
		if mode == "manual":
			new_zones[-1]["placement"] = mode
		if entry.has("existence") or kind == 3:
			var existence: Variant = entry.get("existence",0)
			if mode!="manual" or not integer(existence) or existence<0 or existence>3: return fail("Existence PNJ invalide")
			var height: Variant = entry.get("height",1.8)
			if not number(height) or height<1.0 or height>20.0: return fail("Hauteur PNJ invalide")
			var extent: Variant = entry.get("extent",1.5)
			if not number(extent) or extent<0.5 or extent>20: return fail("Etendue PNJ invalide")
			new_zones[-1]["existence"]=int(existence)
			new_zones[-1]["height"]=float(height)
			new_zones[-1]["extent"]=float(extent)
			var orientation: Variant = entry.get("orientation",0)
			if not integer(orientation) or orientation < 0 or orientation > 3: return fail("Orientation PNJ invalide")
			new_zones[-1]["orientation"] = int(orientation)
			if kind == 3:
				var spec: String = str(entry.get("specialisation","Plateformes"))
				if spec not in ["Aléatoire","Escaliers","Ponts","Grottes","Piliers","Murs","Plateformes","Arches","Labyrinthes"]: return fail("Specialisation invalide")
				new_zones[-1]["specialisation"]=spec
				new_zones[-1]["builder_id"]=str(entry.get("builder_id",entry["name"]))
				for key in ["attente_min","attente_max","fondu","vitesse","limite"]:
					var defaults: Dictionary = {"attente_min":5.0,"attente_max":15.0,"fondu":3.0,"vitesse":0.4,"limite":200}
					var value: Variant = entry.get(key,defaults[key])
					if not number(value) or float(value)<0 or float(value)>1000: return fail("Parametre batisseur invalide")
					if key in ["fondu","vitesse","limite"] and float(value)<=0: return fail("Parametre batisseur nul")
					new_zones[-1][key]=value
				if new_zones[-1].attente_max < new_zones[-1].attente_min: return fail("Intervalle batisseur invalide")
			new_eco_zones.append(new_zones.pop_back())
	# Compile in a separate map; only publish after all operations complete.
	var staging = TileMapScript.new()
	var builder = Builder.new()
	builder.tilemap = staging
	for command in commands:
		var op: String = command["op"]
		if op == "set_cell_planes":
			var a: Array = command["args"]
			var planes: Array[Dictionary] = []
			for row in a[2]:
				planes.append({"normal": Vector4(row[0],row[1],row[2],row[3]), "distance": float(row[4])})
			staging.set_tile(a[0], a[1])
			staging.custom_geometry[a[0]] = planes
		elif op in ["set_tile", "rotate_tile", "set_parametric_tile"]:
			staging.callv(op, command["args"])
		else:
			builder.callv(op, command["args"])
	target.tiles = staging.tiles
	target.custom_geometry = staging.custom_geometry
	document = data.duplicate(true)
	placements = new_props
	ecosystem_props = new_eco_props
	ecosystem_zones = new_eco_zones
	zones = new_zones
	spawn = vector4(data["spawn"])
	respawn_height = float(data["respawn_height"])
	return true

# Conservative work bound for the trusted local construction format.
func estimate_work(op: String, a: Array) -> float:
	var w_start: int = -2
	var w_end: int = 2
	var wi: int = -1
	match op:
		"box", "carve": wi = 6
		"platform", "pillar", "buttress": wi = 5
		"ring_platform": wi = 3
		"ramp": wi = 6
	if wi >= 0:
		if a.size() > wi: w_start = a[wi]
		if a.size() > wi + 1: w_end = a[wi + 1]
	var w: float = absf(float(w_end) - w_start) + 1.0
	match op:
		"box", "carve":
			if a.size() == 9 and (a[8] < 0 or a[8] > 9): return -1.0
			return (absf(float(a[3])-a[0])+1.0)*(absf(float(a[4])-a[1])+1.0)*(absf(float(a[5])-a[2])+1.0)*w
		"platform":
			if a.size() == 8 and (a[7] < 0 or a[7] > 9): return -1.0
			return (absf(float(a[1])-a[0])+1.0)*(absf(float(a[3])-a[2])+1.0)*w
		"pillar":
			var size: int = a[4] if a.size() > 4 else 2
			if size <= 0: return -1.0
			return float(size)*size*(absf(float(a[3])-a[2])+1.0)*w
		"ring_platform":
			if a[0] <= 0 or a[1] < 0 or a[1] >= a[0]: return -1.0
			return pow(2.0*a[0]+1.0,2.0)*w
		"ramp":
			var direction: Vector2i = a[1]
			var width: int = a[3] if a.size() > 3 else 3
			if absi(direction.x)+absi(direction.y) != 1 or a[2] <= 0 or width <= 0: return -1.0
			return (2.0*a[2]+3.0)*width*(a[2]+8.0)*w
		"buttress":
			var direction: Vector2i = a[4]
			if absi(direction.x)+absi(direction.y) != 1 or a[3] <= 0: return -1.0
			return float(a[3])*(a[3]+3.0)*w
		"dimensional_ramp":
			if a[1] <= 0 or a[2] <= 0: return -1.0
			return 3.0*a[2]*(a[1]+3.0)*(a[1]+8.0)
	return 1.0

# Exact convex cell planes, including rotated parametric cells from Architect.
func planes_valid(value: Variant) -> bool:
	if not value is Array or value.size() < 8 or value.size() > 32:
		return false
	for row in value:
		if not vector_valid(row, 5, false):
			return false
		if Vector4(row[0],row[1],row[2],row[3]).length_squared() < 0.000001:
			return false
	return true
