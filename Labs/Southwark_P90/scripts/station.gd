extends Node3D
# Horizontal simulation coordinates are (world X, world Z). Stair runs descend 4 m each.
var walls=[]
# The lowest eye line for the current crew rig (standing minus crouch).
# Structural walls are cutaways. Only freestanding props use their model height.
const LOWEST_EYE_M=1.68-.31
var low_props={}
var nav={}
var paths={}
var materials={}
var stations=[]
var doors=[]
var shelters={}
# Unpowered stretches in XZ. The same bounds feed the visibility shader.
const END_Z=-205
const DARK_BANDS=[Vector2(-32.,-19.),Vector2(-86.,-65.),Vector2(-170.,-149.),Vector2(END_Z-1,-188.)]
const DARKNESS=.97
# Scale the cone radius at a fixed distance, keeping throw unchanged.
const LIGHT_WIDTH=.70
const SPILL_DEGREES=rad_to_deg(atan(tan(deg_to_rad(44.))*LIGHT_WIDTH))
const BEAM_RANGE=12.
const BEAM_COS=cos(atan(tan(deg_to_rad(26.))*LIGHT_WIDTH))

func unlit(p):
	return near_blackout(p,0.)

func near_blackout(p,margin):
	for band in DARK_BANDS:
		if p.y>=band.x-margin and p.y<=band.y+margin:return true
	return false

var party=[]
func illuminated(person,p):
	if not unlit(p) or lights_point(person,p):return true
	for other in party:
		if other!=person and lights_point(other,p):return true
	return false

func lights_point(person,p):
	if not person.flashlight or person.hp<=0:return false
	var delta=p-person.p
	return delta.length_squared()<=BEAM_RANGE*BEAM_RANGE and person.dir.dot(delta.normalized())>=BEAM_COS and sight_line(person.p,p)

var revision=0
var props=preload("res://scripts/props.gd").new()
var furniture=JSON.parse_string(FileAccess.get_file_as_string("res://data/loot.json")).furniture
var sun
var ambient
const START=Vector2(0,17)
const DIRS=[Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]
func height(p):
	return clampf((p.y-7.)*.5,-4.,0.)+clampf((p.y+46.)*.5,-4.,0.)

func floor_name(p):
	if p.y>=7:return "지상  /  진입로"
	if p.y> -1:return "계단  /  G − B1"
	if p.y>= -46:
		if p.y< -29:return "B1  /  중간 홀"
		if p.y< -12 and p.y> -20 and abs(p.x)>6:return "B1  /  정비실" if p.x<0 else "B1  /  의무실"
		if p.y< -21 and p.y> -26 and p.x>6:return "B1  /  직원 창고"
		return "B1  /  매표홀" if p.y> -10 else "B1  /  직원 통로"
	if p.y> -54:return "계단  /  B1 − B2"
	if p.y>=-99:return "B2  /  승강장"
	if p.y>=-121:return "B2  /  환승 통로"
	if p.y>=-149:return "B2  /  북측 대합실"
	if p.y>=-174:return "B2  /  전력 통로"
	return "B2  /  직원 창고" if p.y< -195 else "B2  /  정비 구역"

func stair(top):
	for i in 32:
		var z=top-(i+.5)*.25
		var y=height(Vector2(0,z))
		block(Vector3(0,y-.15,z),Vector3(6,.3,.25),"6e7980" if i%2==0 else "505f67")
		for x in [-2.8,2.8]:
			block(Vector3(x,y+.025,z),Vector3(.09,.05,.25),"edbf66",.65)
	for side in [-1,1]:
		walls.append(Rect2(side*3.2-.2,top-8,.4,8.))
		block(world(Vector2(side*3.2,top-4),.75),Vector3(.4,1.5,8.96),"465564").rotation.x=-atan(.5)
		for z in [top,top-8]:
			wall(side*13.5,z,21,.4,2.)
	light_at(0,top-4,"ffe7c9",2.4,6.)

func world(p,h=0.):
	return Vector3(p.x,height(p)+h,p.y)

func block(p,size,color,lit=0.0):
	var b=MeshInstance3D.new()
	var m=BoxMesh.new()
	m.size=size
	var key=str(color,lit)
	if not materials.has(key):
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color(color)
		mat.roughness=.81
		if lit>0:
			mat.emission_enabled=true
			mat.emission=Color(color)
			mat.emission_energy_multiplier=lit
		materials[key]=mat
	m.material=materials[key]
	b.mesh=m
	b.position=p
	add_child(b)
	return b

func wall(x,z,w,d,h=1.4,color="415463"):
	var p=Vector2(x,z)
	walls.append(Rect2(p-Vector2(w,d)*.5,Vector2(w,d)))
	block(world(p,h*.5),Vector3(w,h,d),color)
	block(world(p,h+.018),Vector3(w,.04,d),"7b9097")

func light_at(x,z,c="ffe1b3",energy=4.,reach=7.8):
	var p=Vector2(x,z)
	if unlit(p):
		block(world(p,.03),Vector3(1.2,.022,.07),"263038").cast_shadow=0
		return
	var l=OmniLight3D.new()
	add_child(l)
	l.position=world(p,3.3)
	l.light_color=Color(c)
	l.light_energy=energy
	l.omni_range=reach
	l.omni_attenuation=1.25
	if z<0 and abs(x)<1.:
		var fixture=Vector2(clampf(x,-11.,11.),z)
		block(world(fixture,.035),Vector3(1.2,.025,.07),c,1.25).cast_shadow=0

func sign_at(p,t,c="fff1ca",s=.011,h=.12):
	var label=Label3D.new()
	label.text=t
	label.font_size=46
	label.pixel_size=s
	label.modulate=Color(c)
	label.outline_size=7
	label.rotation.x=-PI*.5
	label.position=world(p,h)
	add_child(label)
	return label

func build():
	ambient=Environment.new()
	ambient.background_mode=Environment.BG_COLOR
	ambient.background_color=Color("0a111b")
	ambient.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	ambient.ambient_light_color=Color("a1b7d3")
	ambient.ambient_light_energy=.22
	ambient.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	ambient.glow_enabled=true
	ambient.glow_intensity=.35
	var env=WorldEnvironment.new()
	env.environment=ambient
	add_child(env)
	# Light street only. No overhead surface is needed for the cutaway.
	block(Vector3(0,-.2,23),Vector3(48,.4,32),"434d55")
	for x in [-1,1]:
		block(Vector3(x*16.5,.015,23),Vector3(15,.04,32),"788087")
		block(Vector3(x*8.85,.02,23),Vector3(.1,.03,32),"c4894a")
		for z in range(9,39,3):
			block(Vector3(x*4.6,.012,z),Vector3(.12,.02,1.45),"d3d3bc")
		wall(x*24,23,.4,32,2.8)
		wall(x*15,30,9,.6,1.5)
		light_at(x*17,34,"9ebee1",5.,12.)
		light_at(x*6,15,"bddaff",8.,14.)
		light_at(x*9,24,"ffe1ba",6.,12.)
		light_at(x*9,8,"96c6ec",4.,10.)
		wall(x*11,20,2,3.5,1.2)
	wall(0,39,48,.5)
	light_at(0,9,"ffcf82",5.,9.)
	sign_at(Vector2(0,8.4),"▲    SOUTHWARK   /   Jubilee line    ▲")
	stair(7.)
	stair(-46.)
	block(Vector3(0,-4.2,-23.5),Vector3(24.4,.4,45),"59717b")
	var length=-54-END_Z
	var center=(-54+END_Z)*.5
	block(Vector3(0,-8.2,center),Vector3(24.4,.4,length),"525e67")
	for side in [-1,1]:
		var cut=-4.4 if side==1 else -22.5
		split_wall(side*12,-46.,-1.,cut,2.35)
		wall(side*12,center,.4,length,2.35)
		wall(side*9,-12,6,.4,1.88)
		wall(side*9,-20,6,.4)
		wall(side*6,-17.5,.4,5)
		wall(side*6,-12.45,.4,.9)
		light_at(side*9,-16,"ffdbb5",4.8,6.6)
		light_at(side*9,-7,"b4d6f8",3.9,7.8)
		wall(side*8.3,-28.9,7.4,.42,1.1)
		for z in [-6,-14,-24]:
			wall(side*3.7,z,1.,1.,2.25)
		for z in [-11.,-20.,-28.]:
			block(world(Vector2(side*3.,z),.013),Vector3(5.85,.023,.11),"82949c")
	wall(0,END_Z,24,.5)
	light_at(0,-3,"d9ebff",3.7,8.)
	light_at(0,-14,"c4d7f9",3.,7.)
	light_at(-8,-24,"ffd6a0",3.,6.)
	light_at(0,-27,"9ec2e4",2.,7.)
	preload("res://scripts/concourse.gd").new().build(self)
	# Open stockroom south of the infirmary, with no door.
	wall(9,-26,6.,.35)
	wall(9,-21,6.,.35)
	wall(6,-25.2,.4,1.65)
	light_at(9,-23,"ffe6be",2.9,5.)
	add_door(-6,false)
	add_door(6,true)
	add_shelter("ticket",Vector2(12,-4.4),1,"STAFF  01")
	add_shelter("hall_radio",Vector2(-12,-22.5),-1,"STAFF  02")
	add_shelter("platform",Vector2(-5.5,-198.),-1,"STAFF  03")
	add_shelter("relief",Vector2(6,16.),1,"DEPOT")
	# Positions are the clear floor just in front of each piece of furniture.
	for row in [
		[-6,-66,"chest","workshop"],[7,-84,"drawer","general"],
		[-10,-26,"shelf","general"],[-9,-17,"shelf","workshop","parts"],
		[9,-17,"drawer","medical"],[3,-198,"chest","workshop","fuel"],
		[-8,-6,"chest","general"],[8,-24,"shelf","general"],
		[8,-6,"shelf","workshop"],[-9,-23,"chest","workshop"],
		[-10.4,-14,"drawer","general","key"],[10.4,-14,"shelf","medical"],
		[-11,-6,"drawer","general"],[10.8,-6,"drawer","general"],
		[-3,-198,"drawer","general"],[-7,-26,"shelf","general"],
		[4,-93,"drawer","general"],[-2,-114,"chest","workshop"],
		[-9,-134,"shelf","general"],[8.6,-141,"drawer","medical"],
		[2,-159,"chest","workshop"],[-7.6,-181,"shelf","workshop"],
		[8,-190,"drawer","general"],[-8,-190,"chest","medical"]]:
		var p=Vector2(row[0],row[1])
		var at=p-Vector2(0,.98)
		var kind=row[2]
		var width={"chest":1.48,"drawer":1.2,"shelf":1.96}[kind]
		var footprint=Rect2(at-Vector2(width*.5,.43),Vector2(width,.86))
		add_prop_obstacle(footprint,{"chest":.79,"drawer":1.305,"shelf":1.88}[kind])
		var moving=props.build(self,at,kind)
		var spec=furniture[kind]
		stations.append({p=p,at=at,kind=kind,theme=row[3],id=row[4] if row.size()>4 else "box_%d"%stations.size(),
			title=spec.title,capacity=int(spec.slots),moving=moving,contents=null,opened=0.,display=null,used=false})
	for x in range(-24,25):
		for z in range(END_Z,40):
			if clear(Vector2(x,z),.37):nav[Vector2i(x,z)]=true

func split_wall(x,lo,hi,z,h):
	for ends in [Vector2(lo,z-1.05),Vector2(z+1.05,hi)]:
		wall(x,(ends.x+ends.y)*.5,.4,ends.y-ends.x,h)

func add_shelter(key,p,side,title):
	var depth=3.6
	var inside=p+Vector2(side*depth*.5,0.)
	var outside=p-Vector2(side*1.26,0.)
	if key!="platform":
		block(world(inside,-.11),Vector3(depth,.22,4.85),"465763")
		for edge in [-1,1]:wall(inside.x,p.y+edge*2.4,depth,.3,2.15)
		wall(p.x+side*depth,p.y,.3,4.86,2.15)
		if key=="relief":split_wall(p.x,p.y-2.4,p.y+2.4,p.y,2.15)
	block(world(inside+Vector2(side*.8,-1.45),.44),Vector3(1.35,.88,.62),"44505a")
	block(world(inside+Vector2(side*.8,-1.45),.91),Vector3(1.42,.08,.68),"95785b")
	add_prop_obstacle(Rect2(inside+Vector2(side*.8,-1.45)-Vector2(.675,.31),Vector2(1.35,.62)),.95)
	sign_at(outside+Vector2(0,1.),title,"ffd798",.0056)
	var boundary=Rect2(p-Vector2(.065,1.05),Vector2(.13,2.1))
	walls.append(boundary)
	var door={p=p,id="shelter",title="문 너머 대화",key=key,locked=true,open=false,boundary=boundary,panel=props.door(self,p),inside=inside,outside=outside,side=side}
	shelters[key]=door
	block(world(p-Vector2(side*.16,.78),1.7),Vector3(.1,.27,.12),"e0a65b",.6)

func add_door(x,locked):
	var p=Vector2(x,-13.95)
	var boundary=Rect2(p-Vector2(.14,1.05),Vector2(.28,2.1))
	walls.append(boundary)
	doors.append({p=p,id="door",title="문 열기",locked=locked,open=false,boundary=boundary,panel=props.door(self,p)})

func set_door(door,opened):
	if door.open==opened or door.locked:return
	door.open=opened
	door.title="문 닫기" if opened else "문 열기"
	if opened:walls.erase(door.boundary)
	else:walls.append(door.boundary)
	# Only the doorway cells change passability.
	for z in range(floori(door.p.y)-2,ceili(door.p.y)+3):
		var key=Vector2i(int(door.p.x),z)
		if clear(Vector2(key),.37):nav[key]=true
		else:nav.erase(key)
	paths.clear()
	revision+=1
	if door.has("slide") and door.slide.is_valid():door.slide.kill()
	door.slide=create_tween()
	door.slide.tween_property(door.panel,"position:z",-2.07 if opened else 0.,.28).set_trans(Tween.TRANS_SINE)

func clear(p:Vector2,r:float):
	if p.y< -1. and abs(p.x)>11.8:
		if abs(p.x)>15.6 or absf(p.y-(-4.4 if p.x>0 else -22.5))>2.4:return false
	if p.y < END_Z or p.y>39 or abs(p.x)>24:return false
	if ((p.y<7 and p.y> -1) or (p.y< -46 and p.y> -54)) and abs(p.x)>3:return false
	for w in walls:
		if w.grow(r).has_point(p):return false
	return true

func slide(p:Vector2,d:Vector2,r=.32):
	var a=p+Vector2(d.x,0.)
	if clear(a,r):p=a
	a=p+Vector2(0,d.y)
	if clear(a,r):p=a
	return p

func add_prop_obstacle(footprint:Rect2,top_m:float):
	# Classify once at build time for AI, visibility and the fog/light buffers.
	walls.append(footprint)
	if top_m<LOWEST_EYE_M:low_props[footprint]=top_m

func sight_line(a:Vector2,b:Vector2):
	return line(a,b,0.,true)

func line(a:Vector2,b:Vector2,pad=0.,eye_level=false):
	for wall_rect in walls:
		var w:Rect2=wall_rect.grow(pad)
		if maxf(a.x,b.x)<w.position.x or minf(a.x,b.x)>w.end.x or maxf(a.y,b.y)<w.position.y or minf(a.y,b.y)>w.end.y:continue
		if eye_level and low_props.has(wall_rect):continue
		if w.has_point(a) or w.has_point(b) or Geometry2D.segment_intersects_segment(a,b,w.position,Vector2(w.end.x,w.position.y))!=null or Geometry2D.segment_intersects_segment(a,b,w.position,Vector2(w.position.x,w.end.y))!=null or Geometry2D.segment_intersects_segment(a,b,w.end,Vector2(w.end.x,w.position.y))!=null or Geometry2D.segment_intersects_segment(a,b,w.end,Vector2(w.position.x,w.end.y))!=null:return false
	return true

func near_cell(p):
	var key=Vector2i(p.round())
	if nav.has(key):return key
	var best=INF
	var at=key
	for x in range(-2,3):
		for z in range(-2,3):
			var k=key+Vector2i(x,z)
			if nav.has(k) and p.distance_squared_to(Vector2(k))<best and line(p,Vector2(k)):
				at=k
				best=p.distance_squared_to(Vector2(k))
	return at

func toward(p,goal):
	if line(p,goal,.32):return p.direction_to(goal)
	var end=near_cell(goal)
	if not paths.has(end):
		if paths.size()>28:paths.clear()
		var field={}
		field[end]=end
		var queue=[end]
		var i=0
		while i<queue.size():
			var cell=queue[i]
			i+=1
			for d in DIRS:
				var k=cell+d
				if nav.has(k) and not field.has(k):
					field[k]=cell
					queue.append(k)
		paths[end]=field
	var flow=paths[end]
	var a=near_cell(p)
	if not flow.has(a):return Vector2.ZERO
	var next=flow[a]
	for i in 5:
		if next==end or not line(p,Vector2(flow[next]),.30):break
		next=flow[next]
	return p.direction_to(Vector2(next) if line(p,Vector2(next),.28) else Vector2(a))
