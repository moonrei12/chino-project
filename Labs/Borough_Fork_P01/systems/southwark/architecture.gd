@tool
extends RefCounted
const Kit := preload("res://systems/southwark/kit.gd")
var k: Kit
var rng: RandomNumberGenerator
var buildings: Array[Node3D] = []
var config: Dictionary
var city: Node3D

func _shell(parent: Node3D, title: String, p: Vector3, w: float, d: float, h: float) -> Node3D:
	var art := k.root(parent,title,p)
	art.set_meta("footprint",Vector3(w*.5,h,d*.5))
	buildings.append(art)
	return art

func build(parent: Node3D, kit: Kit, random: RandomNumberGenerator) -> void:
	k=kit
	city=parent
	rng=random
	_station()
	_palestra()
	buildings.back().position=Vector3(21.5,0,-22)
	buildings.back().scale=Vector3(17./19.9,0.63,20./18.8)
	for ix in 2:
		for iz in 2:
			_house(city,Vector3(17.5+ix*11,0,17+iz*12),11,12,9.8+ix*1.4+iz,ix+iz*2,[iz==1,ix==1,iz==0,ix==0])

func _house(parent: Node3D,p: Vector3,w: float,d: float,h: float,kind: int,faces: Array) -> void:
	var n := _shell(parent,"Terrace",p,w,d,h)
	k.box(n,Vector3.UP*(h*.5),Vector3(w-.012,h,d-.012),"brick" if kind!=3 else "cement")
	k.box(n,Vector3.UP*(h+.065),Vector3(w,.15,d),"roof")
	for i: int in 4:
		var yaw := i*PI*.5
		var wall := Basis(Vector3.UP,yaw)
		var width := w if i%2==0 else d
		var dep := d if i%2==0 else w
		var edge := Vector3(0,0,dep*.5)
		var angle := Vector3(0,yaw,0)
		k.box(n,wall*(edge+Vector3(0,h+.21,0)),Vector3(width+.06,.48,.29),"cement",angle)
		k.box(n,wall*(edge+Vector3(0,h+.48,0)),Vector3(width+.08,.085,.41),"8d8880",angle)
		if not faces[i]:
			continue
		k.part(n,k.panel,wall*(edge+Vector3(0,h*.5,.012)),Vector3(width,h,1),"shop%d"%((kind+i)%4),angle)
		for y: float in [h*.437,h-.12]:
			k.box(n,wall*(edge+Vector3(0,y,.095)),Vector3(width,.135,.26),"b4a796",angle)
		for x: float in [-width*.482,width*.482]:
			k.cyl(n,wall*(edge+Vector3(x,h*.49,.082)),.067,h*.98,"+414142")
		for y: float in [h*.458,h*.754]:
			for bay: int in 4:
				var x: float = (bay-1.5)*width/4.
				k.box(n,wall*(edge+Vector3(x,y,.102)),Vector3(width*.149,.115,.22),"beb6a6",angle)
		if (kind+i)%4==2:
			k.box(n,wall*(edge+Vector3(0,h*.35,.587)),Vector3(width*.955,.084,1.23),"+76232a",Vector3(.24,yaw,0))
			k.box(n,wall*(edge+Vector3(0,h*.35-.2,1.16)),Vector3(width*.955,.19,.06),"632129",angle)
		if (kind+i)%4!=3:
			k.lamp(n,wall*(edge+Vector3(.3,2.55,.87)),"ffb464",1.72,4.5)
	# Roofscape: raised parapet, flues, weathered access boxes and vent louvers.
	var vent_x := rng.randf_range(-w*.26,w*.24)
	var z := rng.randf_range(-d*.25,d*.22)
	k.box(n,Vector3(vent_x,h+.48,z),Vector3(2.44,.67,1.63),"+666b6c")
	k.box(n,Vector3(vent_x,h+.84,z),Vector3(2.53,.065,1.76),"+989b98")
	for a: int in 2:
		var q := Vector3(vent_x-.55+a*1.1,h+.889,z)
		k.cyl(n,q,.455,.038,"21272b")
		for b: int in 7:
			k.box(n,q+Vector3((b-3)*.104,.026,0),Vector3(.034,.023,.68),"+797e7c")
	if kind!=3:
		var pp := Vector3(w*.33,h+.72,-d*.30)
		k.box(n,pp,Vector3(.86,1.24,1.78),"brick")
		k.box(n,pp+Vector3.UP*.66,Vector3(1.07,.13,1.93),"cement")
		for a: int in 3:
			var cap := pp+Vector3(0,.95,(a-1)*.55)
			k.cyl(n,cap,.185,.52,"965a40")
			k.cyl(n,cap+Vector3.UP*.265,.148,.012,"272424")

func _station() -> void:
	var n := _shell(city,"Southwark Underground",Vector3(-21.05,0,-19.56),17.15,18.1,5.35)
	k.box(n,Vector3(0,2.6,-3.4),Vector3(16.9,5.2,11.1),"cement")
	k.box(n,Vector3(0,5.25,-3.28),Vector3(17.4,.32,11.2),"roof")
	var c := Vector3(1.1,0,1.33)
	k.cyl(n,c+Vector3.UP*2.36,7.86,4.72,"~214358")
	for j: int in 40:
		var yaw := j*TAU/40.
		var wall := Basis(Vector3.UP,yaw)
		var r := Vector3(0,yaw,0)
		k.box(n,c+wall*Vector3(0,2.32,7.83),Vector3(1.265,4.52,.11),"glass" if j%4 else "~355464",r)
		k.box(n,c+wall*Vector3(.61,2.4,7.945),Vector3(.075,4.8,.18),"+95aaa8",r)
		k.box(n,c+wall*Vector3(0,3.92,7.93),Vector3(1.26,.105,.084),"!e2d7b7",r)
		k.box(n,c+wall*Vector3(0,4.46,7.98),Vector3(1.29,.89,.25),"b7b8b4",r)
		k.box(n,c+wall*Vector3(0,4.985,8.02),Vector3(1.31,.17,.37),"+545959",r)
		if j%5==0:
			k.box(n,c+wall*Vector3(0,1.5,8.02),Vector3(.24,3.,.41),"cement",r)
	k.cyl(n,c+Vector3.UP*4.94,7.97,.22,"roof")
	k.cyl(n,c+Vector3.UP*5.04,5.96,.16,"+98a3a8")
	k.cyl(n,c+Vector3.UP*5.17,5.6,.19,"glass")
	for j: int in 12:
		k.box(n,c+Vector3.UP*5.28,Vector3(11.3,.079,.089),"+8e989e",Vector3(0,j*PI/12.,0))
	k.cyl(n,c+Vector3.UP*5.34,1.28,.16,"+828987")
	var front := k.root(n,"Entrance",c+Basis(Vector3.UP,.77)*Vector3(0,0,7.92),.77)
	k.box(front,Vector3(0,3.37,.76),Vector3(6.65,.17,2.8),"+40494d")
	k.box(front,Vector3(0,3.13,2.08),Vector3(6.64,.42,.16),"142b57")
	k.label(front,"SOUTHWARK",Vector3(0,3.13,2.179),.31,"ffffff")
	k.lamp(front,Vector3(0,2.7,1.7),"ffce8a",6.,7.0)
	var sign_node := k.root(city,"Roundel",Vector3(-10.43,0,-8.72),.72)
	sign_node.add_to_group("street_props")
	sign_node.set_meta("kind","lamp")
	sign_node.set_meta("catalog","Roundel")
	sign_node.set_meta("size",Vector3(.32,5.54,.32))
	k.cyl(sign_node,Vector3.UP*2.36,.078,4.72,"+464c50")
	var ring := TorusMesh.new()
	ring.rings = 32
	ring.ring_segments = 8
	ring.inner_radius=.686
	ring.outer_radius=.985
	k.part(sign_node,ring,Vector3.UP*4.4,Vector3.ONE,"!bf1720",Vector3(PI*.5,0,0))
	k.box(sign_node,Vector3(0,4.4,.17),Vector3(2.37,.448,.157),"162362")
	k.label(sign_node,"UNDERGROUND",Vector3(0,4.4,.257),.243,"ffffff")

func _palestra() -> void:
	var n := _shell(city,"Palestra",Vector3(22.48,0,-20.),19.9,18.8,13.9)
	k.box(n,Vector3(0,6.95,0),Vector3(19.9,13.9,18.8),"~22394a")
	for f: int in 4:
		# The western face meets the two-storey destructible frontage.
		# Preserve the random sequence but omit lower glass and trims behind it.
		var yaw := f*PI*.5
		var wall := Basis(Vector3.UP,yaw)
		var width := 19.9 if f%2==0 else 18.8
		var dist := 9.4 if f%2==0 else 9.95
		for j: int in 5:
			if f!=3: k.box(n,wall*Vector3(0,2.78*j+.09,dist+.1),Vector3(width,.17,.28),"+64747b",Vector3(0,yaw,0))
			for i: int in 13:
				var x := (i-6)*width/13
				var color: String = ["glass","glass","glass","glass","~253e4c"][rng.randi_range(0,4)]
				if f==3 and j<4: continue
				if j==2 and (i+j)%5==0:color="+cb983d"
				k.box(n,wall*Vector3(x,2.78*j+1.44,dist+.05),Vector3(width/13-.073,2.6,.085),color,Vector3(0,yaw,0))
		if f==3: continue
		for i: int in 14:
			k.box(n,wall*Vector3((i-6.5)*width/13,6.98,dist+.142),Vector3(.05,13.9,.046),"+78959c",Vector3(0,yaw,0))
	k.box(n,Vector3.UP*13.97,Vector3(20.4,.38,19.2),"roof")
	k.box(n,Vector3.UP*14.32,Vector3(13.4,.82,8.5),"cement")
	for i: int in 6:
		k.box(n,Vector3(i*1.86-4.8,14.87,0),Vector3(1.68,.47,5.76),"+536671")

