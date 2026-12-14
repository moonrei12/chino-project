extends Node3D
# Same contact, pressure, glass and debris interface as the corner frontage.
# Only the street-facing ground storey yields. Every bay retains a permanent backstop.
const H=3.48
const D=3.
var g
var face_id:int
var mask=0
var cracked=0
var shattered=0
var upper_cracks=0
var upper_broken=0
var debris=preload("res://scripts/shop_debris.gd").new()
var hall=false
var modules=1
var panels=[]
var lights=[]
var frontage_width:float

func solid_at(mid:Vector3,size:Vector3,layer:int):
	var body=g._static(to_global(mid),size,layer)
	body.basis=global_basis
	return body

func register(game,width:float,height:float,market:bool=false):
	g=game
	hall=market
	frontage_width=width
	modules=2 if width>16. else 1
	var count=5*modules
	var span=width/count
	var back=-11.06 if hall else -10.01
	var front=-1.06 if hall else .19
	var centre=(back+front)*.5
	var n=-global_basis.z
	var t=global_basis.x
	var bays=[]
	var apex=g.get_node("Apex")
	debris.shapes=apex.debris.shapes
	debris.material=apex.debris.material
	solid_at(Vector3(0.,(H+height)*.5,centre),Vector3(width,height-H,front-back),g.HARD)
	face_id=g.facades.faces.size()
	for i in count:
		var x=span*(i+.5)-width*.5
		var side=hall and (i==0 or i==count-1)
		var z=1.01 if side else front
		if side:solid_at(Vector3(x,(H+6.)*.5,.0),Vector3(span,6.-H,2.12),g.HARD)
		var core=solid_at(Vector3(x,H*.5,(z-D+back)*.5),Vector3(span,H,z-D-back),g.HARD)
		core.set_meta("catalog","BuildingCore")
		var at=to_global(Vector3(x,0.,z))
		var body=solid_at(Vector3(x,H*.5,z-D*.5),Vector3(span,H,D),g.WALL)
		body.set_meta("outer_bay",face_id)
		body.set_meta("outer_index",i)
		var bay={"at":at,"body":body,"slot":i+1,"depth":0.,"art":null,"rect":g._rect(at+n*1.5,t.abs()*span+n.abs()*D)}
		bays.append(bay)
		g.facades.cells.append(bay)
	g.facades.faces.append({"at":to_global(Vector3(0,0,front)),"t":t,"n":n,"span":span,"bays":bays,"prototype":false,"parents":[],"apex":self,"stepped":hall})
	for obj in get_children():
		if obj is MeshInstance3D:
			panels.append(obj)
			obj.set_instance_shader_parameter("shop_layout",Vector3(obj.scale.x/width,obj.position.x/width+.5,count))
		elif obj is Light3D:lights.append(obj)

func sync_damage():
	var state=Vector4(mask,cracked,shattered,upper_broken)
	for panel in panels:
		panel.set_instance_shader_parameter("shop_state",state)
		panel.set_instance_shader_parameter("split_panes",float(upper_cracks))
	for lamp in lights:
		var idx=int((lamp.position.x/frontage_width+.5)*modules*5.)
		lamp.visible=(mask&(1<<(idx+1)))==0

func break_pane(bay:Dictionary,state:int):
	var bit=1<<int(bay.slot)
	if (shattered&bit)!=0 or (state==1 and (cracked&bit)!=0):return
	cracked|=bit
	if state==2:
		shattered|=bit
		g._burst(bay.at+Vector3.UP*1.47,14,Color("9baeb1"),true)
	sync_damage()

func shock_window(f:Dictionary,index:int,direct:bool):
	var bay=f.bays[index]
	var bit=1<<int(bay.slot)
	if (upper_broken&bit)!=0:return
	if direct:
		upper_broken|=bit
		upper_cracks&=~bit
		var center=bay.at+Vector3.UP*(7.1 if hall else 5.57)
		if hall:center=to_global(Vector3(to_local(bay.at).x,7.1,.41))
		g.get_node("Apex").shed_glass(f,center)
	else:upper_cracks|=bit
	sync_damage()

func damage(f:Dictionary,index:int,previous:float):
	var bay=f.bays[index]
	var d:float=bay.depth
	var body:StaticBody3D=bay.body
	var remain=D-d
	if remain<.005:body.collision_layer=0
	else:
		body.position=bay.at+f.n*(D+d)*.5+Vector3.UP*H*.5
		body.get_child(0).shape.size=Vector3(f.span,H,remain)
	body.force_update_transform()
	bay.rect=g._rect(bay.at+f.n*(D+d)*.5,f.n.abs()*remain+f.t.abs()*f.span)
	mask|=1<<int(bay.slot)
	sync_damage()
	if bay.art==null:
		var proto=g.get_node("Apex").ready_lining[1+index%2]
		bay.art=proto.duplicate(0)
		g.add_child(bay.art)
		bay.art.transform=Transform3D(Basis(f.n,Vector3.UP,f.t),bay.at)
		bay.art.show()
		g.cover.add(bay.art,AABB(Vector3(-.15,0,-1.35),Vector3(3.2,3.55,2.7)),true)
	bay.art.scale=Vector3(d/D,1.,f.span/2.7)
	bay.art.get_node("Dust").restart()
	for k in range(maxi(0,index-1),mini(index+2,f.bays.size())):
		var item=f.bays[k]
		if item.art==null:continue
		for sign_side in [-1,1]:
			var j=k+sign_side
			var exposed=j<0 or j>=f.bays.size()
			if not exposed:
				var next=f.bays[j]
				exposed=next.depth<item.depth-.01 or absf((next.at-item.at).dot(f.n))>.05
			item.art.get_node("Left" if sign_side<0 else "Right").visible=exposed
	debris.place(g,bay.slot,bay.at,f.n,d)
	debris.piles[bay.slot].scale.x=f.span/2.7
	g.concrete.pieces.masonry(g,bay.at+f.n*previous,f.n,f.span,d-previous)
	g.dirty_grid=true
