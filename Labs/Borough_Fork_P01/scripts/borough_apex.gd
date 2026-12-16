extends Node3D
# One continuous shell, one permanent core, 16 independent bays and one curved frontage.
const MODEL=preload("res://assets/borough/Borough_Apex.glb")
const FINISH=preload("res://scripts/borough_apex.gdshader")
const R=2.12
const HALF=1.836
const BACK=-17.64615
const H=3.48
const DEPTH=3.
const TILE=["Portland","Stock","Slate"]
var materials={}
var finish_shaders={}
var clean_shaders={}
var clean_materials={}
var intact_nodes={}
var mask=0
var glass_state=0
var glass=[[],[],[]]
signal bay_removed(slot:int)
var facade_ids=[]
var core_body:StaticBody3D
var hull=[]
var g
var debris=preload("res://scripts/shop_debris.gd").new()

func build(game):
	g=game
	debris.setup()
	prepare_glass_rain()
	var model=MODEL.instantiate()
	add_child(model)
	for obj in model.find_children("*","MeshInstance3D",true,false):
		var type=String(obj.name).get_slice("_",1)
		var section=String(obj.name).get_slice("_",0)
		var state=["Intact","Cracked","Shattered"].find(section)
		if state>=0:glass[state].append(obj)
		if type in ["Drape","Paper"]:
			start_wind(obj,type)
			continue
		var dynamic=finish(type)
		if type=="Clear":
			obj.material_override=dynamic
			obj.set_meta("apex_clip",true)
		else:
			obj.material_override=clean_materials[type]
			# Shader damage tests use local VERTEX.y. Keep roof and trim
			# outside both cut bands on the fast path after a breach.
			var box=obj.mesh.get_aabb()
			if box.position.y<=H or (type=="Glass" and box.position.y<=7.48 and box.end.y>=4.69):
				intact_nodes.get_or_add(type,[]).append(obj)
		if section in ["Roof","Stacks","Dormer"]:
			obj.set_instance_shader_parameter("weather_zone",{"Roof":1,"Stacks":2,"Dormer":3}[section])
		if type=="Clear":obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_glass(0)
	setup_sockets()
	for i in 31:
		var a=deg_to_rad(-60.+4.*i)
		hull.append(Vector3(sin(a),0,cos(a))*R)
	var back_x=HALF+10.8
	hull.append(Vector3(back_x,0,BACK))
	hull.append(Vector3(-back_x,0,BACK))
	set_meta("screen_wall",AABB(Vector3(-13.,0,BACK),Vector3(26.,13.5,20.1)))
	var upper=solid(hull,H,8.24)
	upper.set_meta("upper_owner",get_instance_id())
	upper.set_meta("catalog","UpperStorey")
	var core_half=(-BACK-1.76)/sqrt(3.)
	var core=[Vector3(0,0,-1.76),Vector3(core_half,0,BACK),Vector3(-core_half,0,BACK)]
	core_body=solid(core,0,H)
	core_body.set_meta("catalog","BuildingCore")
	# The nose has its own depth stop. Connecting it to the back vertices
	# directly would intrude into the 3 m recess along each sloping wall.
	var nose=CollisionShape3D.new()
	nose.shape=prism([Vector3(-.55,0,-.88),Vector3(.55,0,-.88),Vector3(.55,0,-2.74),Vector3(-.55,0,-2.74)],0,H)
	core_body.add_child(nose)
	# The arc sits in front of the two straight rows.
	register(0)
	register(-1)
	register(1)

func finish(kind:String):
	if materials.has(kind):return materials[kind]
	var m=ShaderMaterial.new()
	var id:int={"Portland":1,"Stock":2,"Slate":3,"Glass":4,"Clear":5,"Brass":6,"Display":7}.get(kind,0)
	if not finish_shaders.has(id):
		var shader=Shader.new()
		var flags="#define APEX_SURFACE %d\n" % id
		if kind=="Clear":flags+="#define APEX_TRANSPARENT\n"
		shader.code=flags+FINISH.code
		finish_shaders[id]=shader
	m.shader=finish_shaders[id]
	m.set_shader_parameter("sky_access",preload("res://assets/borough/SkyAccess.res"))
	if kind!="Clear":
		m.render_priority={"Slate":-12,"Stock":-10,"Portland":-8}.get(kind,-6)
	m.set_shader_parameter("roof_age",preload("res://assets/borough/RoofAge.png"))
	m.set_shader_parameter("weather",preload("res://assets/borough/Variation.png"))
	if kind=="Display":
		m.set_shader_parameter("stone",preload("res://assets/borough/Stockroom.png"))
	elif kind in TILE:
		var base="res://assets/borough/"+kind
		m.set_shader_parameter("stone",load(base+".png"))
		m.set_shader_parameter("surface_data",load(base+"_surface.res"))
		m.set_shader_parameter("relief",1.28 if kind=="Stock" else 1.12)
	elif kind in ["Glass","Clear","Iron"]:
		m.set_shader_parameter("rough",.37 if kind=="Iron" else .19)
		m.set_shader_parameter("metal",.49 if kind=="Iron" else .22)
	elif kind in ["Light","Goods","Wood"]:
		m.set_shader_parameter("glow",{"Light":3.6,"Goods":.63,"Wood":.0}[kind])
	# Keep discard out of the undamaged opaque passes. Cover uses the full
	# variant from the first fade frame and warms it with the original mesh.
	var base_finish=m
	m=g.cover.variant(base_finish)
	if kind!="Clear":
		if not clean_shaders.has(id):
			var shader=Shader.new()
			shader.code="#define APEX_INTACT\n"+base_finish.shader.code
			clean_shaders[id]=shader
		base_finish.shader=clean_shaders[id]
		clean_materials[kind]=base_finish
	m.set_meta("apex_clip",true)
	m.set_shader_parameter("breached",mask)
	materials[kind]=m
	return m

# Promote a finish only once. The permanent flag takes precedence over
# cover's cached original, even when the facade breaks halfway through a fade.
func promote_finish(kind:String):
	for obj in intact_nodes.get(kind,[]):
		obj.material_override=materials[kind]
		obj.set_meta("apex_clip",true)
	intact_nodes.erase(kind)

func set_glass(state:int):
	glass_state=clampi(state,0,2)
	for i in 3:
		for part in glass[i]:part.visible=i==glass_state

var cracked:=0
var shattered:=0
func break_pane(bay:Dictionary,state:int):
	var slot:int=bay.slot
	var bit:=1<<slot
	if (shattered & bit)!=0 or (state==1 and (cracked & bit)!=0):return
	cracked|=bit
	promote_finish("Glass")
	if state==2:
		shattered|=bit
		var p:Vector3=bay.at+Vector3.UP*1.47
		g._burst(p,14,Color("9baeb1"),true)
	if slot==0:set_glass(maxi(glass_state,state))
	for k in ["Clear","Glass"]:
		if not materials.has(k):continue
		materials[k].set_shader_parameter("cracked",cracked)
		materials[k].set_shader_parameter("missing_glass",shattered)

func prism(loop:Array,bottom:float,top:float):
	var pts=PackedVector3Array()
	for p in loop:
		pts.append(p+Vector3.UP*bottom)
		pts.append(p+Vector3.UP*top)
	var shape=ConvexPolygonShape3D.new()
	shape.points=pts
	shape.margin=.003
	return shape

func solid(loop:Array,bottom:float,top:float):
	var b=g._static(global_position,Vector3.ONE,g.HARD)
	b.basis=global_basis
	b.get_child(0).shape=prism(loop,bottom,top)
	return b

func arc(depth:float):
	var front=R-depth
	var loop=[Vector3(-HALF,0,R-DEPTH)]
	for j in 31:
		var p:Vector3=hull[j]
		loop.append(Vector3(p.x,0,minf(front,p.z)))
	loop.append(Vector3(HALF,0,R-DEPTH))
	return prism(loop,0,H)

func register(side:int):
	var id=g.facades.faces.size()
	facade_ids.append(id)
	var n=global_basis*(-Vector3(sin(side*PI/3.),0,cos(side*PI/3.)))
	var t=n.cross(Vector3.UP)
	var span=HALF*2 if side==0 else 2.7
	var bays=[]
	var count=1 if side==0 else 8
	var at=global_position-n*R+t*side*10.8
	for j in count:
		var order=7-j if side<0 else j
		var mid=at+t*((j+.5)-count*.5)*span
		var body=g._static(mid+n*1.5+Vector3.UP*H*.5,Vector3(span,H,DEPTH),g.WALL)
		body.basis=Basis(t,Vector3.UP,-n)
		if side==0:
			body.global_transform=global_transform
			body.get_child(0).shape=arc(0.)
		body.set_meta("outer_bay",id)
		body.set_meta("outer_index",j)
		var slot=0 if side==0 else (1 if side<0 else 9)+order
		var bay={"body":body,"at":mid,"depth":0.,"art":null,"slot":slot,"rect":g._rect(mid+n*1.5,t.abs()*span+n.abs()*3.)}
		bays.append(bay)
		g.facades.cells.append(bay)
	g.facades.faces.append({"at":at,"n":n,"t":t,"span":span,"bays":bays,"parents":[],"prototype":false,"apex":self})

# Prepare the three distinct lining layouts once. Keep visibility, dust and
# cutout state per bay, sharing only static MultiMesh buffers and materials.
var ready_lining={}
func prepare_lining():
	var layouts={}
	for id in facade_ids:
		var f=g.facades.faces[id]
		for bay in f.bays:
			var slot:int=bay.slot
			var key=2 if slot==0 else slot%2
			var part:Node3D
			if layouts.has(key):
				part=layouts[key].duplicate(0)
				g.add_child(part)
			else:
				part=g.facades.lining(bay.at,f.n,f.span,slot,false)
				part.hide()
				layouts[key]=part
			part.transform=Transform3D(Basis(f.n,Vector3.UP,f.n.cross(Vector3.UP)),bay.at)
			ready_lining[slot]=part
	if DisplayServer.get_name()!="headless":
		prime_damage()

# A hidden instance prepares the surface, but Forward+ still needs an actual
# draw to prepare the vertex layout, depth and shadow variants. Submit the
# shared meshes for a single loading frame, outside the view and light volume.
# Only the proxy bounds reach the starting view. Never change live materials.
const WARMUP_OFFSET=Vector3.UP*2000.
const WARMUP_BOUNDS=AABB(WARMUP_OFFSET-Vector3(3.,1.,3.),Vector3(6.,4.,6.))
func prime_damage():
	var batch=Node3D.new()
	batch.name="ApexWarmup"
	g.add_child(batch)
	batch.position=g.tank.position-WARMUP_OFFSET
	var known={}
	for kind in intact_nodes:
		for obj in intact_nodes[kind]:
			submit_variant(batch,known,obj.mesh,materials[kind])
	for slot in [0,1]:
		for obj in ready_lining[slot].find_children("*","MeshInstance3D",true,false):
			submit_variant(batch,known,obj.mesh,obj.material_override)
	submit_variant(batch,known,debris.shapes[0],debris.material)
	var rubble=g.concrete.pieces
	if not rubble.pool.is_empty():
		var chip:Mesh=rubble.pool[0].get_child(0).mesh
		submit_variant(batch,known,chip,rubble.brick)
		submit_variant(batch,known,chip,rubble.finish)
	# CPU dust uses a coloured multimesh. Submit one inert quad, no simulation.
	var dust:CPUParticles3D=ready_lining[0].get_node("Dust")
	var sample=MultiMeshInstance3D.new()
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.use_custom_data=true
	mm.mesh=dust.mesh
	mm.instance_count=1
	mm.set_instance_transform(0,Transform3D.IDENTITY)
	mm.custom_aabb=WARMUP_BOUNDS
	sample.multimesh=mm
	sample.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.add_child(sample)
	RenderingServer.frame_post_draw.connect(batch.queue_free,CONNECT_ONE_SHOT)

func submit_variant(batch:Node3D,known:Dictionary,mesh:Mesh,mat:Material):
	if not mesh is ArrayMesh or not mat or mesh.get_surface_count()!=1:return
	var key=[mat.shader if mat is ShaderMaterial else mat,mesh.surface_get_format(0),mesh.surface_get_primitive_type(0)]
	if known.has(key):return
	known[key]=true
	var proxy=MeshInstance3D.new()
	proxy.mesh=mesh
	proxy.material_override=mat
	proxy.custom_aabb=WARMUP_BOUNDS
	batch.add_child(proxy)

func damage(face:Dictionary,index:int,previous:float):
	var bay=face.bays[index]
	var slot=bay.slot
	var d:float=bay.depth
	var n:Vector3=face.n
	var body:StaticBody3D=bay.body
	var left=DEPTH-d
	if left<.005:body.collision_layer=0
	elif slot==0:body.get_child(0).shape=arc(d)
	else:
		body.position=bay.at+n*(DEPTH+d)*.5+Vector3.UP*H*.5
		body.get_child(0).shape.size=Vector3(face.span,H,left)
	body.force_update_transform()
	bay.rect=g._rect(bay.at+n*(DEPTH+d)*.5,n.abs()*left+face.t.abs()*face.span)
	if (mask&(1<<slot))==0:
		for kind in intact_nodes.keys():promote_finish(kind)
		mask|=1<<slot
		bay_removed.emit(slot)
		for lamp in fixtures:
			if lamp.get_meta("slot")==slot:lamp.hide()
		for m in materials.values():m.set_shader_parameter("breached",mask)
		for m in clean_materials.values():m.set_shader_parameter("breached",mask)
	if bay.art==null:
		bay.art=ready_lining[slot]
		bay.art.show()
		g.cover.add(bay.art,AABB(Vector3(-.15,0,-face.span*.5),Vector3(3.2,3.55,face.span)),true)
	if slot==0:
		var curved=bay.art.get_node("LintelAndCore")
		curved.extra_cull_margin=2.1
		curved.set_instance_shader_parameter("curve_depth",d)
	else:
		bay.art.scale.x=d/DEPTH
	g.facades.restart_dust(bay.art)
	for k in range(maxi(0,index-1),mini(index+2,face.bays.size())):
		var item=face.bays[k]
		if item.art:
			item.art.get_node("Left").visible=k==0 or face.bays[k-1].depth<item.depth-.01
			item.art.get_node("Right").visible=k+1==face.bays.size() or face.bays[k+1].depth<item.depth-.01
	if slot==0:
		set_glass(2)
		# At the round nose the first returns overlap the curved bay.
		for s in [1,2]:
			g.facades.open(facade_ids[s],7 if s==1 else 0,d)
	if mask&1:
		var central=g.facades.faces[facade_ids[0]].bays[0]
		central.art.get_node("Left").hide()
		central.art.get_node("Right").hide()
		for side in [1,2]:
			var adjacent=g.facades.faces[facade_ids[side]].bays[7 if side==1 else 0]
			if adjacent.art:adjacent.art.get_node("Right" if side==1 else "Left").hide()
	debris.place(g,slot,bay.at,n,d)
	g.concrete.pieces.masonry(g,bay.at+n*previous,n,face.span,d-previous)
	g.dirty_grid=true

func shell_entry(start:Vector3,end:Vector3):
	var lo=0.
	var hi=1.
	for plane in [Vector4(.8660254,0,.5,2.26),Vector4(-.8660254,0,.5,2.26),Vector4(0,0,1,2.32),Vector4(0,0,-1,-BACK),Vector4(0,1,0,11.22),Vector4(0,-1,0,0)]:
		var normal=Vector3(plane.x,plane.y,plane.z)
		var a=start.dot(normal)-plane.w
		var b=end.dot(normal)-plane.w
		if a>0 and b>0:return null
		if a>0.:lo=maxf(lo,a/(a-b))
		if b>0.:hi=minf(hi,a/(a-b))
		if hi<lo:return null
	return start.lerp(end,lo)

# Visual damage only. Each bit corresponds to one ground-floor shop bay.
var upper_broken:=0
var upper_cracks:=0
var glass_rain:Array[GPUParticles3D]=[]

func prepare_glass_rain():
	var mesh=PrismMesh.new()
	mesh.size=Vector3(.082,.155,.007)
	var finish_glass=StandardMaterial3D.new()
	finish_glass.albedo_color=Color("b7cbd0")
	finish_glass.roughness=.16
	finish_glass.metallic=.32
	mesh.material=finish_glass
	var motion=ParticleProcessMaterial.new()
	motion.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents=Vector3(.36,.49,.02)
	motion.direction=Vector3(0,.14,1)
	motion.spread=41.
	motion.initial_velocity_min=.73
	motion.initial_velocity_max=2.45
	motion.gravity=Vector3(0,-10.5,0)
	motion.angle_min=-172.
	motion.angle_max=172.
	motion.angular_velocity_min=-590.
	motion.angular_velocity_max=590.
	motion.scale_min=.31
	motion.scale_max=1.18
	for i in 2:
		var p=GPUParticles3D.new()
		p.emitting=false
		p.one_shot=true
		p.explosiveness=.96
		p.amount=16
		p.lifetime=.87
		p.local_coords=true
		p.visibility_aabb=AABB(Vector3(-3,-7,-1),Vector3(6,10,5))
		p.process_material=motion
		p.draw_pass_1=mesh
		p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		glass_rain.append(p)

func shock_window(f:Dictionary,index:int,direct:bool):
	var bay:Dictionary=f.bays[index]
	var bit:=1<<int(bay.slot)
	if (upper_broken&bit)!=0:return
	if not direct:
		if (upper_cracks&bit)!=0:return
		upper_cracks|=bit
	else:
		upper_broken|=bit
		upper_cracks&=~bit
		shed_glass(f,bay.at-f.n*.17+Vector3.UP*5.76)
	promote_finish("Glass")
	var m:ShaderMaterial=materials["Glass"]
	m.set_shader_parameter("upper_broken",upper_broken)
	m.set_shader_parameter("upper_cracks",upper_cracks)

func shed_glass(f:Dictionary,pos:Vector3):
	for p in glass_rain:
		if p.emitting:continue
		p.global_transform=Transform3D(Basis(f.t,Vector3.UP,-f.n),pos)
		p.reset_physics_interpolation()
		p.restart()
		break

var fixtures=[]
var breeze_materials=[]
var sheets
var breeze_enabled=true
var wind_clock=0.

func setup_sockets():
	for item in preload("res://assets/borough/ShopLights.json").data:
		var role:String=item[0]
		var slot=int(item[1])
		var lamp:Light3D
		var direction=Vector3(sin(item[5]),0,cos(item[5]))
		var socket=Vector3(item[2],item[3],item[4])
		if role=="pendant":
			var spot=SpotLight3D.new()
			spot.spot_range=4.85
			spot.spot_angle=39.
			spot.spot_angle_attenuation=.72
			spot.spot_attenuation=.93
			spot.light_energy=2.12
			spot.basis=Basis.looking_at((direction*.81-Vector3.UP).normalized(),Vector3.UP)
			lamp=spot
		else:
			var omni=OmniLight3D.new()
			omni.omni_range=3.71 if role=="lantern" else 1.45
			omni.omni_attenuation=1.31
			omni.light_energy=1.05 if role=="lantern" else .42
			lamp=omni
			if role=="lantern":socket+=direction*.177-Vector3.UP*.065
		lamp.position=socket
		lamp.light_color=Color("ffba76") if role=="lantern" else Color("ffca89")
		lamp.light_specular=.018 if role=="lantern" else .22
		lamp.light_size=.19
		lamp.shadow_enabled=false
		lamp.distance_fade_enabled=true
		lamp.distance_fade_begin=44.
		lamp.distance_fade_length=14.
		lamp.set_meta("bulb_position",Vector3(item[2],item[3],item[4]))
		lamp.set_meta("slot",slot)
		lamp.set_meta("role",role)
		add_child(lamp)
		fixtures.append(lamp)

func shop_lights(exterior:bool,interior:bool):
	for light in fixtures:
		var enabled=exterior if light.get_meta("role")=="lantern" else interior
		light.visible=enabled and not light.has_meta("lamp_failed") and not (mask & (1<<int(light.get_meta("slot"))))

var drape_mat:ShaderMaterial
var hem_local:Vector3
var cloth_pulses:Array[Vector3]=[]
var cloth_force=Vector4.ZERO

func window_gust(point:Vector3,radius:float,impact:bool):
	if not drape_mat or not breeze_enabled:return
	# Use the same ground footprint as litter / the existing impact feedback.
	var delta=hem_local-to_local(point)
	delta.y=0.
	var d=delta.length()
	if d>=radius:return
	var strength=(1.-smoothstep(.16,1.,d/radius))*(1. if impact else .76)
	if cloth_pulses.size()>=4:cloth_pulses.pop_front()
	cloth_pulses.append(Vector3(0.,strength,delta.x/maxf(d,.45)))

func update_hem(dt:float):
	if cloth_pulses.is_empty():return
	var force=Vector4.ZERO
	for i in range(cloth_pulses.size()-1,-1,-1):
		var p=cloth_pulses[i]
		p.x+=dt
		if p.x>=1.7:
			cloth_pulses.remove_at(i)
			continue
		cloth_pulses[i]=p
		var t=p.x
		var envelope=p.y*smoothstep(0.,.053,t)*exp(-2.63*t)*(1.-smoothstep(1.22,1.7,t))
		force.x+=envelope*(.53-.73*cos(t*17.))
		force.y+=p.z*envelope*(.46+.54*sin(14.*t))
		if envelope>force.w:
			force.w=envelope
			force.z=t*22.
	force.x=clampf(force.x,-.18,.81)
	force.y=clampf(force.y,-1.,1.)
	cloth_force=force
	drape_mat.set_shader_parameter("cloth_force",force)

func start_wind(obj:MeshInstance3D,kind:String):
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://scripts/window_wind.gdshader")
	mat.set_shader_parameter("sill",kind=="Paper")
	mat=g.cover.variant(mat)
	mat.set_meta("apex_clip",true)
	breeze_materials.append(mat)
	obj.material_override=mat
	obj.set_meta("apex_clip",true)
	obj.extra_cull_margin=1.24
	if kind=="Drape":
		drape_mat=mat
		hem_local=to_local(obj.to_global(obj.get_aabb().get_center()))

func set_wind(state:bool):
	breeze_enabled=state
	if not state and drape_mat:
		cloth_pulses.clear()
		cloth_force=Vector4.ZERO
		drape_mat.set_shader_parameter("cloth_force",cloth_force)
	for mat in breeze_materials:mat.set_shader_parameter("wind",state)

func _physics_process(dt):
	if not breeze_enabled:return
	update_hem(dt)
	var eye=get_viewport().get_camera_3d()
	if not eye or eye.global_position.distance_squared_to(global_position)>62.*62.:return
	wind_clock=fmod(wind_clock+dt,1200.)
	for mat in breeze_materials:mat.set_shader_parameter("moment",wind_clock)
	if sheets:sheets.advance(dt,self,g)
