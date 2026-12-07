extends RefCounted

const NAMES = ["Table", "Chaise", "Banc", "Lit", "Étagère", "Arbre 3,5 m", "Arbre mort", "Arbuste", "Champignon", "Tableau", "Statue", "Miroir", "Terminal", "Tuyau", "Ventilateur", "Distributeur", "Monolithe", "Autel", "Sarcophage", "Sphère", "Arbre 1,5 m", "Arbre 3 m", "Arbre 6 m", "Arbre 12 m", "Arbre 25 m", "Arbre 50 m", "Arbre mort 5 m", "Pot 0,5 m", "Pot 0,9 m", "Pot 1,3 m", "Pot 1,7 m", "Pot 2,1 m", "Lierre mural", "Bureau", "Écran", "Clavier", "Chaise de bureau", "Cloison basse", "Armoire", "Imprimante", "Feu de bois", "Applique petite", "Applique grande", "Borne lumineuse", "Spot de sol", "Plafonnier", "Projecteur", "Veilleuse rouge"]
const FIRST := 3
const LAST := 50

func part(a: Dictionary, offset: Vector3, size: Vector3, color: Color) -> void:
	a.parts.append({"offset":offset,"size":size,"color":color})

func new_prop(label: String,p: Vector4) -> Dictionary:
	return {"name":label,"p":p,"extent":0.48,"parts":[],"mass":0.0}

func add_object(label: String,p: Vector4,i: int) -> Dictionary:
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
	return a

func add_agent(label: String, kind: int, p: Vector4, h: float, r: float, extent: float, mobile: bool) -> Dictionary:
	var a := {"name":label,"kind":kind,"p":p,"origin":p,"height":h,"radius":r,"extent":extent,"mobile":mobile,"parts":[],"visited":{},"target":p,"timer":0.0,"sign":1.0,"state":"idle"}
	var col: Color = [Color(0.35,0.7,0.55),Color(0.55,0.65,0.85),Color(0.65,0.28,0.22),Color(0.85,0.65,0.25)][kind]
	part(a,Vector3(0,h*0.62,0),Vector3(r*1.6,h*0.45,r*1.4),col)
	part(a,Vector3(0,h*0.9,0),Vector3(r,h*0.2,r),col.lightened(0.2))
	for side in [-1,1]:
		part(a,Vector3(side*r*0.5,h*0.2,0),Vector3(r*0.6,h*0.4,r*0.7),col.darkened(0.2))
		part(a,Vector3(side*r*0.95,h*0.55,0),Vector3(r*0.4,h*0.5,r*0.5),col)
	if kind==2:
		# Broad, low silhouette with long forelimbs.
		a.parts.clear()
		part(a,Vector3(0,h*0.56,0),Vector3(r*1.7,h*0.42,r*1.5),col)
		part(a,Vector3(0,h*0.82,-r*0.55),Vector3(r*1.05,h*0.28,r),col.lightened(0.15))
		for side in [-1,1]:
			part(a,Vector3(side*r*0.75,h*0.25,-r*0.25),Vector3(r*0.48,h*0.5,r*0.6),col)
			part(a,Vector3(side*r*0.45,h*0.19,r*0.5),Vector3(r*0.55,h*0.38,r*0.65),col.darkened(0.2))
	part(a,Vector3(0,h*(0.84 if kind==2 else 0.91),-r*(1.06 if kind==2 else 0.51)),Vector3(r*0.7,h*0.055,0.04),Color(0.12,0.13,0.14))
	if kind==3:
		a.parts.clear()
		part(a,Vector3(0,h*0.68,0),Vector3(h*0.48,h*0.30,h*0.65),col.darkened(0.15))
		part(a,Vector3(0,h*0.72,-h*0.36),Vector3(h*0.32,h*0.24,h*0.28),col)
		for side in [-1,1]:
			for leg in range(3):
				var z: float = (leg-1)*h*0.24
				var hip := Vector3(side*h*0.20,h*0.68,z)
				var knee := Vector3(side*h*0.60,h*0.80,z*1.6)
				var ankle := Vector3(side*h*0.77,h*0.24,z*2.0)
				var foot := Vector3(side*h*0.83,0,z*2.0)
				segment(a,hip,knee,h*0.075,col)
				segment(a,knee,ankle,h*0.055,col.darkened(0.1))
				segment(a,ankle,foot,h*0.04,col.darkened(0.2))
		for side in [-1,1]:
			var shoulder := Vector3(side*h*0.14,h*0.72,-h*0.40)
			var elbow := Vector3(side*h*0.30,h*0.45,-h*0.52)
			var tip := Vector3(side*h*0.20,h*0.25,-h*0.58)
			segment(a,shoulder,elbow,h*0.065,col.lightened(0.1))
			segment(a,elbow,tip,h*0.045,col.lightened(0.1))
	a["heading"]=Vector4(0,0,-1,0)
	return a

func tree_at(p: Vector4, h: float, variant: int) -> Dictionary:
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
	return a

func pot_at(p: Vector4, h: float) -> Dictionary:
	var a := new_prop("Plante en pot",p)
	var width: float = maxf(0.22,h*0.32)
	part(a,Vector3(0,h*0.14,0),Vector3(width,h*0.28,width),Color(0.55,0.37,0.29))
	part(a,Vector3(0,h*0.53,0),Vector3(width*0.12,h*0.55,width*0.12),Color(0.3,0.4,0.19))
	for j in range(5):
		var angle: float = j*TAU/5.0
		part(a,Vector3(cos(angle)*width*0.5,h*(0.55+0.07*j),sin(angle)*width*0.5),Vector3(width*0.65,h*0.16,width*0.65),Color(0.22,0.48,0.29))
	a["mass"]=maxf(2.0,h*12.0) if h<1.2 else 0.0
	return a

func wall_plant(p: Vector4, h: float) -> Dictionary:
	var a := new_prop("Lierre mural",p)
	for j in range(ceili(h*3.0)):
		var y: float = float(j)/3.0
		part(a,Vector3(sin(y*3.0)*0.45,y,0),Vector3(0.65,0.4,0.16),Color(0.19,0.38+0.04*sin(y),0.22))
	return a

func office_desk(p: Vector4) -> Array:
	var a := new_prop("Poste de travail",p)
	var grey := Color(0.56,0.58,0.57)
	part(a,Vector3(0,0.76,0),Vector3(1.7,0.09,0.85),grey)
	for x in [-0.73,0.73]:
		for z in [-0.32,0.32]:
			part(a,Vector3(x,0.36,z),Vector3(0.07,0.72,0.07),grey)
	
	var screen := new_prop("Ecran",p+Vector4(0,0.81,-0.23,0))
	part(screen,Vector3(0,0.04,0),Vector3(0.32,0.08,0.22),grey)
	part(screen,Vector3(0,0.19,0),Vector3(0.07,0.28,0.07),grey)
	part(screen,Vector3(0,0.37,0),Vector3(0.62,0.38,0.08),Color(0.12,0.15,0.16))
	screen["mass"]=4.0
	var keyboard := new_prop("Clavier",p+Vector4(0,0.81,0.19,0))
	part(keyboard,Vector3(0,0.025,0),Vector3(0.45,0.05,0.16),Color(0.2,0.22,0.23))
	keyboard["mass"]=0.8
	var chair := new_prop("Chaise de bureau",p+Vector4(0,0,1.15,0))
	part(chair,Vector3(0,0.48,0),Vector3(0.52,0.12,0.52),Color(0.23,0.27,0.29))
	part(chair,Vector3(0,0.78,0.23),Vector3(0.52,0.52,0.12),Color(0.23,0.27,0.29))
	part(chair,Vector3(0,0.23,0),Vector3(0.1,0.46,0.1),grey)
	part(chair,Vector3(0,0.08,0),Vector3(0.65,0.12,0.12),grey)
	part(chair,Vector3(0,0.08,0),Vector3(0.12,0.12,0.65),grey)
	chair["mass"]=8.0
	return [a,screen,keyboard,chair]


func mount(kind: int) -> String:
	if kind in [0,1,12,14,35,44,45,50]: return "wall"
	if kind == 48: return "ceiling"
	return "floor"

func build(kind: int) -> Dictionary:
	var i := kind-FIRST
	var a := new_prop("Prop",Vector4.ZERO)
	if i<0 or i>=NAMES.size(): return a
	if i<20:
		a=add_object(NAMES[i],Vector4.ZERO,i)
		a["mass"]=[25.0,5.0,40.0,50.0,35.0][i] if i<5 else 0.0
		# Wall models use their anchor rather than floor height.
		if i in [9,11]:
			for b in a.parts:
				b.offset.y-=1.4
				b.offset.z-=0.08
	elif i<27:
		a=tree_at(Vector4.ZERO,[1.5,3.0,6.0,12.0,25.0,50.0,5.0][i-20],i-20)
	elif i<32:
		a=pot_at(Vector4.ZERO,0.5+float(i-27)*0.4)
	elif i==32:
		a=wall_plant(Vector4.ZERO,4.5)
		for b in a.parts: b.offset.z-=0.1
	elif i<37:
		a=office_desk(Vector4.ZERO)[i-33]
		a.p=Vector4.ZERO
	elif i==37:
		part(a,Vector3(0,0.75,0),Vector3(0.12,1.5,7.0),Color(0.46,0.49,0.48))
	elif i==38:
		part(a,Vector3(0,1,0),Vector3(1.4,2,0.65),Color(0.48,0.51,0.53))
		for y in [0.5,1.0,1.5]: part(a,Vector3(0,y,-0.35),Vector3(0.3,0.05,0.06),Color(0.2,0.22,0.23))
	elif i==39:
		part(a,Vector3(0,0.45,0),Vector3(0.8,0.9,0.65),Color(0.6,0.62,0.61))
		part(a,Vector3(0,0.8,-0.34),Vector3(0.55,0.12,0.04),Color(0.18,0.2,0.2))
	else:
		var j := i-40
		var col: Color = [Color(1,0.38,0.12),Color(1,0.82,0.55),Color(0.65,0.8,1),Color(1,0.65,0.25),Color(0.65,0.85,1),Color(1,0.88,0.7),Color(0.85,0.9,1),Color(1,0.12,0.1)][j]
		var size: Vector3 = [Vector3(0.45,0.65,0.45),Vector3(0.5,0.5,0.2),Vector3(1.1,1.1,0.25),Vector3(0.35,0.6,0.35),Vector3(0.65,0.12,0.65),Vector3(1.2,0.3,1.2),Vector3(1.5,0.5,1.5),Vector3(0.3,0.3,0.2)][j]
		var offset := Vector3(0, size.y/2.0,0)
		if mount(kind)=="wall": offset=Vector3(0,0,-size.z/2.0)
		if mount(kind)=="ceiling": offset.y=-size.y/2.0
		if j==0: offset.y=0.55
		part(a,offset,size,col)
		if j==0:
			for k in range(3): part(a,Vector3(0,0.1,float(k-1)*0.25),Vector3(0.9,0.18,0.18),Color(0.28,0.15,0.08))
		a["light"]={"color":col,"reach":[8,4,12,5,8,10,25,3][j],"power":[1.8,0.8,2.0,1.1,1.4,1.7,2.5,0.7][j],"fire":j==0,"offset":offset}
	a["name"]=NAMES[i]
	return a

func orientation(normal: Vector3, turns: int) -> Basis:
	var b := Basis.IDENTITY
	if absf(normal.y)<0.5:
		var forward := -normal
		b=Basis(Vector3.UP.cross(forward).normalized(),Vector3.UP,forward)
	return b.rotated(normal,float(turns)*PI/2.0)

func segment(a: Dictionary, start: Vector3, end: Vector3, thickness: float, color: Color) -> void:
	var axis := (end-start).normalized()
	var reference := Vector3.RIGHT if absf(axis.dot(Vector3.UP))>0.95 else Vector3.UP
	var x := reference.cross(axis).normalized()
	var z := x.cross(axis).normalized()
	part(a,(start+end)*0.5,Vector3(thickness,start.distance_to(end),thickness),color)
	a.parts[-1]["basis"]=Basis(x,axis,z)
