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

var bevel=0.
var power=0
var blaze=0
var flame:MeshInstance3D
var hot:OmniLight3D

func arrange(idx:int,slope:float,fire:bool,market:bool=false):
	bevel=slope
	if market:
		power=62
		shattered=2
		return
	var seq=posmod(idx+roundi(global_position.z*.17),6)
	power=[0,6,0,48,62,0][seq]
	if seq in [0,2,3]:
		shattered=2 if seq==3 else 32
		cracked=4
	if fire:
		blaze=16
		power=0
		shattered=24
		cracked=32
	if power!=0 or blaze!=0:
		hot=OmniLight3D.new()
		hot.light_color=Color("ff7122") if fire else Color("ffc17c")
		hot.light_energy=3.52 if fire else 1.53
		hot.position=Vector3(2. if fire or power==48 else (-2. if power==6 else 0.),1.56 if fire else 2.19,-.33)
		hot.omni_range=3.9 if fire else 3.14
		hot.light_specular=.18
		hot.distance_fade_enabled=true
		hot.distance_fade_begin=32.
		hot.distance_fade_length=8.
		add_child(hot)
	if fire:
		flame=MeshInstance3D.new()
		var quad=QuadMesh.new()
		quad.size=Vector2(2.9,4.77)
		flame.mesh=quad
		flame.position=Vector3(2.,2.26,.54)
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://scripts/shop_blaze.gdshader")
		mat.set_shader_parameter("weather",preload("res://assets/borough/Variation.png"))
		flame.material_override=mat
		flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.visibility_range_end=46.
		add_child(flame)
	set_process(fire)

func _process(_delta):
	if not hot or not hot.visible:return
	var t=Time.get_ticks_msec()*.001
	hot.light_energy=3.6+.54*sin(t*13.43)+.41*sin(t*27.2)+.32*sin(t*7.45)

func mitre(body,lo:float,hi:float,y0:float,y1:float,z0:float,z1:float):
	if bevel==0.:return
	var edge=frontage_width*.5
	var points=PackedVector3Array()
	for z in [z0,-3.,z1]:
		var cut=maxf(0.,-z-3.)*absf(bevel)
		var left=maxf(lo,-edge+cut) if bevel<0. else lo
		var right=minf(hi,edge-cut) if bevel>0. else hi
		for y in [y0,y1]:
			if left<right:
				for x in [left,right]:points.append(body.to_local(to_global(Vector3(x,y,z))))
			if cut>0.:
				for x in [lo,hi]:
					var join=-3.-(edge-x*signf(bevel))/absf(bevel)
					if join>z0 and join<z1:points.append(body.to_local(to_global(Vector3(x,y,join))))
	var hull=ConvexPolygonShape3D.new()
	hull.points=points
	body.get_child(0).shape=hull

var room_lights=[]
func upstairs(detail:MeshInstance3D):
	# One deterministic pattern for real lights and the glass shader.
	var variant=int(String(detail.name).substr(3,1))
	var floors=3 if variant%3==2 else 2
	var plan=0
	for level in floors:
		var seed_id=absi(roundi(global_position.x*13.+global_position.z*7.+detail.position.x*4.)+level*19+variant*11)
		if seed_id%7==0:continue
		var k=posmod(seed_id+level*2,4)
		var local_x=(k-1.5)*2.57
		var x=detail.position.x+local_x*detail.scale.x
		var y=5.57+level*3.19
		plan|=1<<(level*4+k)
		var lamp=OmniLight3D.new()
		lamp.name="WindowLight"
		lamp.position=Vector3(x,y-.19,.173)
		lamp.light_energy=.51 if level==0 else .43
		lamp.light_color=Color("ffbf7c") if seed_id%2 else Color("ffcf99")
		lamp.light_specular=.0
		lamp.light_volumetric_fog_energy=.22
		lamp.omni_range=1.43
		lamp.omni_attenuation=.86
		lamp.distance_fade_enabled=true
		lamp.distance_fade_begin=31.
		lamp.distance_fade_length=12.
		var bits=0
		if level==0:
			var slot=1+clampi(floori((x/frontage_width+.5)*modules*5.),0,modules*5-1)
			bits=1<<slot
			if k==2:bits|=1<<(1+floori((detail.position.x/frontage_width+.5)*modules*5.))
		lamp.set_meta("room_panel",detail)
		lamp.set_meta("room_bit",1<<(level*4+k))
		lamp.set_meta("window_bits",bits)
		lamp.set_meta("room_tint",(level+k+variant)%4)
		room_lights.append(lamp)
		add_child(lamp)
	detail.set_instance_shader_parameter("rooms",float(plan))
	detail.set_instance_shader_parameter("room_tint",variant%4)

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
	var top=solid_at(Vector3(0.,(H+height)*.5,centre),Vector3(width,height-H,front-back),g.HARD)
	top.set_meta("upper_owner",get_instance_id())
	mitre(top,-width*.5,width*.5,H,height,back,front)
	face_id=g.facades.faces.size()
	for i in count:
		var x=span*(i+.5)-width*.5
		var side=hall and (i==0 or i==count-1)
		var z=1.01 if side else front
		if side:solid_at(Vector3(x,(H+6.)*.5,.0),Vector3(span,6.-H,2.12),g.HARD)
		var core=solid_at(Vector3(x,H*.5,(z-D+back)*.5),Vector3(span,H,z-D-back),g.HARD)
		mitre(core,x-span*.5,x+span*.5,0.,H,back,z-D)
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
			if not obj.name.ends_with("Glaze"):obj.set_instance_shader_parameter("bevel",bevel/obj.scale.x)
			obj.set_instance_shader_parameter("shop_power",Vector3(power,blaze,0.))
			obj.set_instance_shader_parameter("shop_layout",Vector4(obj.scale.x/width,obj.position.x/width+.5,count,0.))
		elif obj is Light3D:lights.append(obj)
	if not hall:
		for obj in panels:
			if obj.name.ends_with("_Detail"):upstairs(obj)
	sync_damage()

var lit_mask=-1
var lit_upper=-1

func sync_damage():
	var state=Vector4(mask,cracked,shattered,upper_broken)
	for panel in panels:
		var cuts_upper=(upper_broken|upper_cracks)!=0 and panel.name.ends_with("_Detail")
		if panel.has_meta("damage_finish") and (cuts_upper or (mask!=0 and panel.mesh.get_aabb().position.y<=H)):
			panel.material_override=panel.get_meta("damage_finish")
			panel.remove_meta("damage_finish")
		panel.set_instance_shader_parameter("shop_state",state)
		panel.set_instance_shader_parameter("split_panes",float(upper_cracks))
	if lit_upper!=upper_broken:
		lit_upper=upper_broken
		for lamp in room_lights:
			lamp.visible=not lamp.has_meta("lamp_failed") and (upper_broken&int(lamp.get_meta("window_bits")))==0
	if lit_mask==mask:return
	lit_mask=mask
	if flame:
		flame.visible=(mask&blaze)==0
		set_process(flame.visible)
	for lamp in lights:
		var idx=int((lamp.position.x/frontage_width+.5)*modules*5.)
		var bits=blaze if lamp==hot and blaze!=0 else (1<<(idx+1))
		lamp.visible=not lamp.has_meta("lamp_failed") and (mask&bits)==0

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
	var bit=1<<int(bay.slot)
	if (mask&bit)==0:
		mask|=bit
		sync_damage()
	if bay.art==null:
		var proto=g.get_node("Apex").ready_lining[1+index%2]
		bay.art=proto.duplicate(0)
		g.add_child(bay.art)
		bay.art.transform=Transform3D(Basis(f.n,Vector3.UP,f.t),bay.at)
		bay.art.show()
		g.cover.add(bay.art,AABB(Vector3(-.15,0,-1.35),Vector3(3.2,3.55,2.7)),true)
	bay.art.scale=Vector3(d/D,1.,f.span/2.7)
	g.facades.restart_dust(bay.art)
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
