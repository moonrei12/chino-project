@tool
extends RefCounted
const Kit := preload("res://systems/southwark/kit.gd")
var loose:Dictionary={}
var fleet := preload("res://systems/southwark/street_kit.gd").new()
var k: Kit
var rng: RandomNumberGenerator
var cfg: Dictionary
var actors: Node3D
var pulses: Array[OmniLight3D] = []
var hazards: Array[OmniLight3D] = []
var crowns: Array[Node3D] = []
var leaves: ShaderMaterial
var smoke_material: ShaderMaterial

func build(parent: Node3D, kit: Kit, random: RandomNumberGenerator, config: Dictionary) -> void:
	k = kit
	rng = random
	cfg = config
	actors = parent
	for id in ["Sheet","ParcelWrap","Chip","Shard","Fruit","Can","Drain","Grate","Tactile"]:
		loose[id]=k.root(actors,id,Vector3.ZERO)
	smoke_material = ShaderMaterial.new()
	smoke_material.shader = preload("res://systems/southwark/plume.gdshader")
	for spec: Array in cfg.cars:
		_vehicle(Vector3(spec[0],0,spec[1]),spec[2],spec[3])
	for spec: Array in cfg.cordons:
		_cordon(Vector3(spec[0],0,spec[1]),deg_to_rad(spec[2]),int(spec[3]))
	_streets()
	_incident()
	_plant_trees()
	_crash_site()
	_abandoned()

func _prop(label: String, pos: Vector3, yaw: float, size: Vector3, kind: String, tint: String) -> Node3D:
	var b := k.root(actors,label,pos,yaw)
	b.add_to_group("street_props")
	b.set_meta("catalog",label)
	b.set_meta("kind",kind)
	b.set_meta("debris",tint)
	b.set_meta("size",size)
	return b

func _vehicle(p: Vector3, yaw: float, kind: String) -> void:
	var bus := kind=="bus"
	var van := kind=="van"
	var suv := kind=="suv"
	var truck := kind=="truck"
	var police := kind=="patrol"
	var taxi := kind=="taxi"
	var burnt := kind=="burnt"
	var l := 10.6 if bus else (5.54 if van else 4.57)
	var w := 2.53 if bus else (2.12 if van else 1.91)
	var h := 4.32 if bus else (2.53 if van else (1.81 if taxi else 1.54))
	if suv:
		w=2.03
		h=1.88
		l=4.90
	if truck:
		w=2.40
		h=3.13
		l=7.38
	var skin := str({"suv":"395a65","truck":"c6833a","bus":"b61c23","taxi":"171e20","estate":"647889","van":"c6c9c0","patrol":"e8ece4","burnt":"36312e"}[kind])
	var b := _prop("Vehicle_"+kind,p,yaw,Vector3(w,h,l),"bus" if bus else "car",skin)
	k.part(b,k.panel,Vector3.UP*.035,Vector3(w*1.53,l*1.22,1),"contact",Vector3(-PI*.5,0,0))
	var metal := "~"+skin
	var model := "bus" if bus else ("van" if van else ("cab" if taxi else "saloon"))
	if truck or suv: model=kind
	b.set_meta("crush_type",model)
	if (suv or van or truck or bus) and preload("res://scripts/fleet42.gd").install(b,model):return
	if suv:
		var wagon=fleet.place(b,"cab",skin)
		wagon.scale=Vector3(1.06,1.025,1.07)
		for side in [-1.,1.]:
			k.box(b,Vector3(side*.68,1.90,.41),Vector3(.064,.065,2.49),"272c2f")
			k.box(b,Vector3(side*1.01,.35,0),Vector3(.112,.115,2.5),"272c2f")
			for z in [-.63,1.45]:
				k.box(b,Vector3(side*.68,1.84,z),Vector3(.085,.14,.14),"45494b")
		for z in [-.38,1.16]: k.box(b,Vector3(0,1.94,z),Vector3(1.5,.043,.092),"~71777a")
		k.cyl(b,Vector3(0,1.04,2.44),.37,.19,"202223",Vector3(PI/2,0,0))
		k.cyl(b,Vector3(0,1.04,2.545),.235,.023,"~72797d",Vector3(PI/2,0,0))
	elif truck:
		var chassis=fleet.place(b,"van",skin)
		chassis.scale=Vector3(1.12,1.07,1.33)
		# A separate ribbed box body, rear shutters, running boards and lamps.
		k.box(b,Vector3(0,1.96,1.12),Vector3(2.4,2.34,5.13),"~d9d6c9")
		for side in [-1.,1.]:
			for y in [.81,3.12]:
				k.box(b,Vector3(side*1.21,y,1.12),Vector3(.065,.085,5.17),"~68717a")
			for j in 14:
				k.box(b,Vector3(side*1.207,1.96,-1.39+j*.385),Vector3(.026,2.23,.041),"~a3a7a5")
			k.box(b,Vector3(side*1.18,.43,-1.33),Vector3(.18,.135,1.2),"~555963")
			k.box(b,Vector3(side*.89,.71,3.74),Vector3(.39,.14,.08),"!b32817")
			k.box(b,Vector3(side*.49,1.92,3.74),Vector3(.055,2.23,.052),"~585c61")
		for j in 9:
			k.box(b,Vector3(0,3.145,-1.18+j*.55),Vector3(2.36,.036,.042),"~b2b7b4")
			k.box(b,Vector3(0,.97+j*.25,3.70),Vector3(2.31,.018,.04),"~989f99")
		k.box(b,Vector3(0,.42,3.76),Vector3(2.32,.18,.19),"~34383c")
	elif kind=="estate":
		preload("res://scripts/wren.gd").install(b)
	else:
		fleet.place(b,model,skin,PI if bus else 0.)
	if bus:
		for level: float in [1.63,3.30]:
			for side: int in [-1,1]:
				k.part(b,k.panel,Vector3(0,level,side*(l*.5+.012)),Vector3(w*.95,1.12,1),"bus3",Vector3(0,0.0 if side>0 else PI,0))
				k.part(b,k.panel,Vector3(side*(w*.5+.012),level,0),Vector3(l*.99,1.18,1),"bus1",Vector3(0,side*PI*.5,0))
		k.part(b,k.panel,Vector3(0,4.212,0),Vector3(l,w,1),"bus0",Vector3(-PI*.5,-PI*.5,0))
		for side: int in [-1,1]:
			k.part(b,k.panel,Vector3(side*(w*.5+.011),.739,0),Vector3(l*.99,.79,1),"bus2",Vector3(0,side*PI*.5,0))
			k.box(b,Vector3(side*1.288,2.46,0),Vector3(.044,.51,8.9),"f0e5c9")
			k.label(b,"LONDON    •    WATERLOO     /     63",Vector3(side*1.316,2.46,0),.34,"22292b",Vector3(0,side*PI*.5,0))
		k.box(b,Vector3(0,2.48,l*.5+.03),Vector3(2.3,.44,.034),"18181b")
		k.label(b,"63   KING’S CROSS",Vector3(0,2.48,l*.5+.06),.223,"ffd680")
	else:
		if police:
			var door := k.root(b,"Open_door",Vector3(w*.49,.96,-.91),.826)
			k.box(door,Vector3(0,-.264,.52),Vector3(.081,.47,1.06),metal)
			k.box(door,Vector3(0,.221,.52),Vector3(.041,.473,1.06),"glass")
			k.box(door,Vector3(0,.48,.52),Vector3(.087,.051,1.06),metal)
			for side: int in [-1,1]:
				k.box(door,Vector3(0,.217,.52+side*.514),Vector3(.078,.51,.053),metal)
		if police or van:
			for side: int in [-1,1]:
				for j: int in 8:
					k.box(b,Vector3(side*(w*.5+.02),.714,(j-3.5)*.48),Vector3(.042,.328,.479),"ccdc33" if j%2==0 else ("234b9a" if police else "167949"))
			k.box(b,Vector3(0,h+.093,-.16),Vector3(w*.76,.116,.266),"+132439")
			for side: int in [-1,1]:
				k.box(b,Vector3(side*w*.267,h+.124,-.16),Vector3(.419,.119,.242),"!206bff")
				var light := k.lamp(b,Vector3(side*w*.552,h+.21,-.14),"297fff",cfg.beacon_energy,6.8)
				light.set_meta("phase",side)
				pulses.append(light)
			if police:
				k.label(b,"POLICE",Vector3(0,1.004,-1.73),.288,"132964",Vector3(-PI*.5,0,0))
				k.label(b,"72",Vector3(0,h+.021,.62),.52,"20283e",Vector3(-PI*.5,0,0))
			else:
				k.box(b,Vector3(0,h+.031,.88),Vector3(1.,.035,.31),"b3232a")
				k.box(b,Vector3(0,h+.032,.88),Vector3(.31,.034,1.),"b3232a")
		elif taxi:
			k.box(b,Vector3(0,h+.101,-.51),Vector3(.68,.204,.24),"!ffaf32")
	if burnt:
		var pos := Vector3(.15,1.09,-1.55)
		hazards.append(k.lamp(b,pos+Vector3.UP*.76,"ff6c22",10.,7.6))
		_plume(b,pos)
		for i: int in 9:
			var q := pos+Vector3(rng.randf_range(-.7,.7),.02,rng.randf_range(-.54,.47))
			k.part(b,k.globe,q,Vector3(.24,rng.randf_range(.28,.67),.2),"!ff7f14")

func _plume(b: Node3D, at: Vector3) -> void:
	for i: int in 3:
		var p := MeshInstance3D.new()
		var mesh := QuadMesh.new()
		mesh.size = Vector2(2.9,5.4)
		p.mesh = mesh
		p.position = at+Vector3((i-1)*.37,1.94,(i-1)*.49)
		p.material_override = smoke_material
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(p)

func _cordon(at: Vector3, yaw: float, count: int) -> void:
	for i: int in count:
		var x: float = (i-(count-1)*.5)*2.94
		# Leave the centre route for the crowd and the lightweight F6 course.
		if count==4 and is_zero_approx(yaw):
			x=signf(x)*(3.78+(2.97 if i in [0,3] else 0.))-at.x
		var p := at+Basis(Vector3.UP,yaw)*Vector3(x,0,rng.randf_range(-.14,.14))
		var b := _prop("Temporary_barrier",p,yaw+rng.randf_range(-.065,.065),Vector3(2.73,1.04,.79),"barricade","93887c")
		fleet.place(b,"barrier")
		if i%2==0:
			k.cyl(b,Vector3(0,1.156,0),.107,.163,"!ff940f")
			k.lamp(b,Vector3(0,1.32,0),"ff8a21",1.75,2.8)
		if i==count-1:
			k.box(b,Vector3(0,1.68,0),Vector3(2.44,.83,.114),"1d2627")
			k.label(b,"QUARANTINE",Vector3(0,1.791,.062),.256,"f7b042")
			k.label(b,"DO NOT ENTER",Vector3(0,1.483,.062),.171,"f7ede1")

func _streets() -> void:
	for axis: int in 2:
		for route: int in [0]:
			var edge: float = (9. if axis==0 else 7.) if route==0 else 5.5
			for side: int in [-1,1]:
				for distance: int in [-32,-17,15,35]:
					var lateral := route+side*(edge+.78)
					var at := Vector3(lateral,0,distance+side*1.4) if axis==0 else Vector3(distance-side*1.73,0,lateral)
					if axis==1 and route!=0 and distance in [-37,35]:continue
					_post(at,-PI*.5*side if axis==0 else (PI if side>0 else 0.))
				for step: int in [-29,-12,13,26]:
					var lateral := route+side*(edge-.76)
					var point := Vector3(lateral,.012,step) if axis==0 else Vector3(step,.012,lateral)
					k.part(loose.Drain,k.panel,point,Vector3(.74,.74,1),"iron",Vector3(-PI*.5,0,0))
	for sx: int in [-1,1]:
		for sz: int in [-1,1]:
			var at := Vector3(sx*9.57,0,sz*7.53)
			var signpost := _prop("Signals",at,PI if sz>0 else 0.,Vector3(.38,3.88,.37),"lamp","424541")
			k.cyl(signpost,Vector3.UP*1.99,.079,3.98,"+353834")
			k.box(signpost,Vector3.UP*3.616,Vector3(.49,1.28,.42),"161e21")
			for j: int in 3:
				k.cyl(signpost,Vector3(0,4.007-j*.395,.214),.148,.054,"!ff1810" if j==0 else "2a3434",Vector3(PI*.5,0,0))
			k.lamp(signpost,Vector3(0,4.02,.49),"ff321b",1.45,3.7)
			for offset: float in [2.2,3.6,5.0]:
				var q := Vector3(sx*9.36,0,sz*(7.6+offset))
				var bollard := _prop("Bollard",q,0,Vector3(.24,1,.24),"lamp","3e4548")
				k.cyl(bollard,Vector3.UP*.50,.101,1.,"+313633")
				k.cyl(bollard,Vector3.UP*.842,.105,.12,"d7d2bf")
			for i: int in 4:
				k.box(loose.Tactile,Vector3(sx*(9.45+i*.59),.07,sz*9.16),Vector3(.55,.03,1.43),"b99562")
	for loc: Vector3 in [Vector3(-10.44,0,15.62),Vector3(9.85,0,-15.9),Vector3(18,0,8.52),Vector3(-28,0,-8.12)]:
		var booth := _prop("Phone_box",loc,0,Vector3(1.07,2.6,1.07),"glass","9d201c")
		fleet.place(booth,"cabin").position.y=.062
		k.label(booth,"TELEPHONE",Vector3(0,2.45,.552),.129,"201e1b")

func _post(p: Vector3, yaw: float) -> void:
	var b := _prop("Lantern",p,yaw,Vector3(.26,5.85,.26),"lamp","454849")
	k.cyl(b,Vector3.UP*2.93,.077,5.86,"+3f4746")
	k.cyl(b,Vector3.UP*.56,.144,1.08,"+373e3f")
	k.box(b,Vector3(0,5.82,.71),Vector3(.115,.115,1.52),"+424a4c")
	k.box(b,Vector3(0,5.79,1.47),Vector3(.43,.186,.903),"+4e5656")
	k.box(b,Vector3(0,5.681,1.469),Vector3(.348,.058,.78),"!ffce87")
	k.lamp(b,Vector3(0,5.33,1.47),"ffbb75",cfg.lamp_energy,10.8)

func _incident() -> void:
	var n := k.root(actors,"Evacuation",Vector3.ZERO)
	for i: int in 530:
		var p := Vector3(rng.randf_range(-42,42),.016,rng.randf_range(-42,42))
		if absf(p.x)>9. and absf(p.z)>7.:continue
		var size := rng.randf_range(.052,.27)
		k.box(loose.Sheet,p,Vector3(size,.009,size*1.4),["b3aa90","cbcabb","5c5146","90948d","504c4b"][i%5],Vector3(0,rng.randf_range(-PI,PI),0))
	for j: int in 24:
		var p := Vector3(-6.6+rng.randf_range(-1.87,2.52),.023,4.5+rng.randf_range(-3.52,3.49))
		k.box(loose.Sheet,p,Vector3(.201,.013,.282),"bdbbaa" if j%3 else "635b4e", Vector3(0,rng.randf_range(-PI,PI),0))
	for side: int in [-1,1]:
		for j: int in 6:
			if (side<0 and j in [2,3,4]) or (side>0 and j<3):continue
			var p := Vector3(side*(7.1-j*.37),0,-8.3+j*1.73)
			var b := _prop("Cone",p,.12*j,Vector3(.41,.7,.41),"cone","c55b22")
			k.box(b,Vector3.UP*.055,Vector3(.468,.094,.468),"282b2a")
			var cone := CylinderMesh.new()
			cone.top_radius=.046
			cone.bottom_radius=.181
			cone.height=.592
			cone.radial_segments=10
			k.part(b,cone,Vector3.UP*.392,Vector3.ONE,"d9581c")
			k.cyl(b,Vector3.UP*.421,.119,.106,"eeead5")
	for side: int in [-1,1]:
		for z: float in [-25.,24.]:
			var x := side*7.1
			k.label(n,"BUS\nSTOP",Vector3(x,.021,z),1.04,"dbbd69",Vector3(-PI*.5,0,PI if side>0 else 0.))
			for t: int in 6:
				k.box(n,Vector3(x-side*1.66,.012,z+(t-2.5)*1.74),Vector3(.091,.016,1.22),"d3a947")
	for x: float in [-5.43,5.43]:
		k.label(n,"LOOK RIGHT",Vector3(x,.02,9.71 if x<0 else -9.71),.31,"d2d3c9",Vector3(-PI*.5,0,PI*.5 if x<0 else -PI*.5))

func _plant_trees() -> void:
	leaves = ShaderMaterial.new()
	leaves.shader = preload("res://systems/southwark/foliage.gdshader")
	leaves.set_shader_parameter("leaves",preload("res://assets/southwark/plane_tree.png"))
	leaves.set_shader_parameter("wind",cfg.tree_wind)
	k.paints["leaves"]=leaves
	for p: Array in cfg.tree_positions_m:
		_plane_tree(Vector3(p[0],0,p[1]))

func _plane_tree(at: Vector3) -> void:
	var b := _prop("London_plane",at,0,Vector3(.42,3.65,.42),"tree","645039")
	var scale := rng.randf_range(.79,1.11)
	b.set_meta("fall_length",3.*scale)
	k.box(loose.Grate,at+Vector3.UP*.062,Vector3(1.36,.031,1.36),"+393630")
	k.cyl(b,Vector3.UP*.965,.217,1.93,"53483c")
	k.cyl(b,Vector3(.07,2.81,0),.17,2.04,"655845",Vector3(.033,0,-.079))
	var crown := k.root(b,"Canopy",Vector3(0,3.7,0))
	crowns.append(crown)
	for i: int in 7:
		var angle := i*2.4
		var up := Vector3(rng.randf_range(-1.,-.46),angle,0.)
		var size := scale*rng.randf_range(1.82,2.93)
		var tip := Basis.from_euler(up)*Vector3.UP*size
		k.cyl(crown,tip*.5-Vector3.UP*.49,.084,size+.3,"6b5b49",up)
		k.cyl(crown,tip-Vector3.UP*.09,.048,size*.61,"615842",Vector3(up.x*.67,angle+.51,0.))
	# Layer inclined cutouts around real branches. They sway and cast alpha-tested shadows.
	for i: int in int(cfg.tree_cards):
		var angle := i*2.39996+rng.randf_range(-.35,.35)
		var tilt := rng.randf_range(.25,1.93)
		var turn := Vector3(tilt,angle,rng.randf_range(-.55,.55))
		var radial := Basis.from_euler(turn)*Vector3.UP
		var origin := radial*scale*rng.randf_range(.83,2.46)+Vector3.UP*1.62
		var width := rng.randf_range(1.35,2.28)*scale
		k.part(crown,k.panel,origin,Vector3(width,width*.93,1), "leaves",turn)

func _crash_site() -> void:
	var shelter := _prop("Collapsed_shelter",Vector3(12.45,0,1.57),.08,Vector3(1.49,2.57,3.32),"glass","515d63")
	for j: int in [-1,1]:
		k.box(shelter,Vector3(.58,1.23,j*1.43),Vector3(.082,2.49,.085),"+354047",Vector3(.09,0,-.2))
	k.box(shelter,Vector3(.371,1.19,1.43),Vector3(1.24,2.34,.082),"~415566",Vector3(.09,0,-.2))
	k.box(shelter,Vector3(.141,2.29,.08),Vector3(1.95,.147,3.54),"+4e5457",Vector3(-.21,.12,-.135))
	k.box(shelter,Vector3(-.801,2.405,.17),Vector3(.083,.151,3.53),"a52a23",Vector3(-.21,.12,-.135))
	k.box(shelter,Vector3(.24,.49,.039),Vector3(.45,.094,2.51),"af3125")
	for i: int in 2:
		var fence := _prop("Crowd_barrier",Vector3(-8.43+i*.91,0,2.5+i*2.47),.74-i*.68,Vector3(.68 if i==0 else 1.31,1.1 if i==0 else .82,2.26),"fence","a4a8a4")
		var frame := k.root(fence,"Frame",Vector3.UP*(.59 if i==0 else .31))
		frame.rotation.z=.07 if i==0 else 1.18
		for z: float in [-1.1,1.1]:
			k.box(frame,Vector3(0,-.064,z),Vector3(.057,1.063,.052),"+8f9797")
			k.box(frame,Vector3(0,-.542,z),Vector3(.58,.055,.063),"+8f9797")
		for y: float in [-.36,.46]:
			k.box(frame,Vector3(0,y,0),Vector3(.047,.05,2.22),"+a9b0ab")
		for j: int in 14:
			k.cyl(frame,Vector3(0,.05,(j-6.5)*.153),.014,.809,"+a4acaa")
			k.box(frame,Vector3(0,.26,(j-6.5)*.153),Vector3(.061,.115,.155),"203e93" if j%2 else "efebe2")
	for i: int in 370:
		var glass := i<195
		var point := Vector3(9.26,.032,1.67) if glass else Vector3(-10.15,.076,-6.5)
		var angle := rng.randf_range(0.,TAU)
		var radial := pow(rng.randf(),1.57)*3.
		var pos := point+Vector3(cos(angle),0,sin(angle))*radial
		var scale := rng.randf_range(.037,.19) * (.65 if glass else 1.12)
		if pos.x>9. and absf(pos.z)>7.:pos.y=.095
		var tint: String = ["~7b999e","~afc4ca","~d7e0df"][i%3] if glass else ["704633","665e52","b8afa0","8c6454"][i%4]
		k.box(loose.Shard if glass else loose.Chip,pos,Vector3(scale,.014 if glass else scale*.59,scale*1.19),tint,Vector3(0,angle,.114 if glass else .54))

func _ground(x: float,z: float) -> Vector3:
	var dx := minf(absf(x),absf(absf(x)-48.))
	var dz := minf(absf(z),absf(absf(z)-48.))
	var pavement := dx>(9. if absf(x)<24. else 5.5) and dz>(7. if absf(z)<24. else 5.5)
	return Vector3(x,.063 if pavement else .004,z)

func _abandoned() -> void:
	var i := 0
	for xy: Array in cfg.cases:
		var p := _ground(xy[0],xy[1])
		var fallen := i%3==1
		var size := Vector3(.47,.32,.73) if fallen else Vector3(.46,.67,.34)
		var tint: String = ["a32b26","b77535","214662","556446","412f32"][i%5]
		var bag := _prop("Suitcase",p,xy[2],size,"case",tint)
		var art := fleet.place(bag,"bag",tint)
		if fallen:
			art.rotation.x=PI*.5
			art.position=Vector3(0,.16,-.36)
		k.part(bag,k.panel,Vector3.UP*.012,Vector3(.82,size.z*1.84,1),"contact",Vector3(-PI*.5,0,0))
		for j: int in 4:
			var offset := Vector3(rng.randf_range(-.72,.71),.035,rng.randf_range(-.66,.85))
			var hue: String = ["413e3b","dfdcd5","3d5157","e7dece"][j]
			k.box(loose.ParcelWrap,p+offset,Vector3(.138,.017,.23),hue,Vector3(0,rng.randf()*PI,0))
		i+=1
	for xy: Array in cfg.bins:
		var p := _ground(xy[0],xy[1])
		var tipped := i%3==1
		var bin_body := _prop("Refuse",p,rng.randf_range(-.63,.94),Vector3(.78,.89 if tipped else 1.1,1.08 if tipped else .86),"case","254939")
		var art := fleet.place(bin_body,"bin")
		if tipped:
			art.rotation.x=-PI*.5
			art.position=Vector3(0,.433,.55)
		i+=1
		for j: int in 4:
			var point := p+Vector3(rng.randf_range(-.86,.86),.148,rng.randf_range(.57,1.49))
			var radius := rng.randf_range(.33,.55)
			var sack:=_prop("Bags",Vector3(point.x,p.y,point.z),0.,Vector3(radius,.37,radius*.91),"case","292827")
			k.part(sack,k.globe,Vector3.UP*.18,Vector3(radius,.37,radius*.91),"+232823",Vector3(.48,j,.33))
			k.part(sack,k.globe,Vector3(.045,.35,0),Vector3(.123,.13,.112),"272723")
	for xy: Array in cfg.bicycles:
		_bicycle(_ground(xy[0],xy[1]),xy[2])
	for xy: Array in cfg.parcels:
		var origin := _ground(xy[0],xy[1])
		for j: int in 3:
			var size := Vector3(.48,.33,.373)*rng.randf_range(.7,1.37)
			var p := origin+Vector3((j-1)*.515,0,rng.randf_range(-.51,.4))
			var box := _prop("Parcel",p,rng.randf()*TAU,size,"case","b48b58")
			k.box(box,Vector3.UP*size.y*.5,size,"a17c4d" if j%2 else "b99970")
			k.box(box,Vector3.UP*(size.y+.005),Vector3(.06,.01,size.z),"c3a679")
			k.box(box,Vector3(size.x*.204,size.y+.011,.068),Vector3(.132,.006,.095),"ccc8af",Vector3(0,-.22,0))
			if j==2:
				k.box(box,Vector3(.05,size.y+.076,.021),Vector3(size.x*.6,.018,size.z),"957249",Vector3(0,0,.64))
		for j: int in 22:
			var a := rng.randf()*TAU
			var d := rng.randf_range(.47,2.36)
			var x := origin.x+cos(a)*d
			var z := origin.z+sin(a)*d
			var p := _ground(x,z)+Vector3.UP*.048
			if j%3==1:
				k.cyl(loose.Can,p,.043,.163,"902d21" if j%2 else "+426344",Vector3(PI*.5,a,0))
			elif j%3==0:
				k.part(loose.Fruit,k.globe,p,Vector3(.109,.105,.103),"c17d23" if j%2 else "7c311d")
			else:
				k.box(loose.ParcelWrap,p-Vector3.UP*.035,Vector3(.173,.012,.245),"c9c3ac" if j%2 else "525e60",Vector3(.02,a,.061))

func _bicycle(point: Vector3,yaw: float) -> void:
	var b := _prop("Fallen_bicycle",point,yaw,Vector3(1.84,.24,.84),"bicycle","414445")
	var rim := TorusMesh.new()
	rim.rings=24
	rim.ring_segments=6
	rim.outer_radius=.343
	rim.inner_radius=.292
	for side: int in [-1,1]:
		var hub := Vector3(.533*side,.072,0)
		k.part(b,rim,hub,Vector3.ONE,"16191b")
		k.cyl(b,hub,.055,.141,"+89847b")
		for j: int in 9:
			k.box(b,hub,Vector3(.63,.009,.008),"+96918a",Vector3(0,j*PI/9,0))
	for pair: Array in [[-.533,0.,-.235,.316],[-.533,0.,-.11,-.16],[-.11,-.16,.364,.264],[-.235,.316,.364,.264],[-.234,.36,-.11,-.16],[.31,.43,.533,0.]]:
		var a := Vector3(pair[0],.14,pair[1])
		var c := Vector3(pair[2],.14,pair[3])
		var rot := -atan2(c.z-a.z,c.x-a.x)
		k.box(b,(a+c)*.5,Vector3(a.distance_to(c),.046,.046),"+a43a23",Vector3(0,rot,0))
	k.box(b,Vector3(-.248,.156,.416),Vector3(.249,.094,.136),"242323")
	k.cyl(b,Vector3(-.11,.158,-.16),.106,.047,"+71716d")
	k.box(b,Vector3(.347,.161,.402),Vector3(.334,.029,.029),"+626763",Vector3(0,-.55,.92))
	k.part(b,k.panel,Vector3.UP*.01,Vector3(1.82,1.02,1),"contact",Vector3(-PI*.5,0,0))
