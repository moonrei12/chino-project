extends Node3D

# Map-only fixture registry. Scene lighting, flames, and temporary VFX are not fixtures.
const STEP=.2
const CELL=6.
var g
var sockets=[]
var grid={}
var mobile=[]
var fires=[]
var pending=[]
var elapsed=0.
var failures=0
var by_cause={}
var by_kind={}
var apex
var bulbs:MeshInstance3D
var displays=[]
var upper:MeshInstance3D
var lost=Vector2i.ZERO
var dim=0
var dark=0
var shared={}
var sparks_left=0

func add(kind:String,parent:Node3D,at:Vector3,radius:float,light=null,moving=false):
	var f={"kind":kind,"parent":parent,"local":at,"pos":parent.to_global(at),"radius":radius,
		"lamp":light,"dead":false,"heat":0.,"hp":1.,"id":sockets.size(),"moving":moving}
	sockets.append(f)
	by_kind[kind]=by_kind.get(kind,0)+1
	if moving:mobile.append(f)
	else:grid.get_or_add(cell(f.pos),[]).append(f)
	return f

func cell(p:Vector3):
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))

func setup(game):
	name="FixtureDamage"
	g=game
	apex=g.get_node("Apex")
	# A point light can be offset from its physical shade for shadow clearance.
	for i in apex.fixtures.size():
		var lamp=apex.fixtures[i]
		var f=add(lamp.get_meta("role"),apex,lamp.get_meta("bulb_position"),.196,lamp)
		f.bulb=i
		f.slot=lamp.get_meta("slot")
	bulbs=apex.find_child("Showcase_Light",true,false)
	upper=apex.find_child("Upper_Glass",true,false)
	for k in ["Showcase_Display","Showcase_Goods"]:
		var item=apex.find_child(k,true,false)
		if item:displays.append(item)
	map_bulbs()
	map_upper()
	for row in g.get_children():
		if row.get_script()!=preload("res://scripts/row_frontage.gd"):continue
		if row.flame:fires.append(row.flame)
		for lamp in row.room_lights:
			var f=add("room",row,lamp.position,.52,lamp)
			f.panel=lamp.get_meta("room_panel")
			f.bit=lamp.get_meta("room_bit")
		for panel in row.panels:
			if panel.name.ends_with("_Detail"):shop(row,panel)
		for lamp in row.lights:
			if lamp==row.hot and row.blaze:continue
			if not shared.has(lamp):
				var f=add("market" if row.hall else "shop",row,lamp.position,.31,lamp)
				f.bit=0
				shared[lamp]=[f]
	street()
	g.night_street.bind_glass(g.night)
	for light in g.lights:
		var body=light.get_parent()
		var lens=body.get_node("Lens")
		var f=add("headlamp",body,lens.position,.18,light,true)
		f.lens=lens
	for car in g.crowd.parked:
		vehicle_lenses(car)
		for part in car.node.find_children("*","MeshInstance3D",true,false):
			var mat=part.material_override
			if mat is StandardMaterial3D and mat.emission_enabled and part.is_visible_in_tree():
				# A blend shape AABB includes collapsed positions. Use the visible rest vertices.
				var rest=part.mesh.surface_get_arrays(0)[0]
				var box=AABB(rest[0],Vector3.ZERO)
				for vertex in rest:box=box.expand(vertex)
				var f=add("vehicle_sign",part,box.get_center(),.34,null,true)
				f.vehicle=car.node
				f.lens=part
	print("FIXTURES ",sockets.size()," ",by_kind," sources ",fires.size())

# These are painted, non-emissive lenses on the current proxy fleet.
# Future detachable parts can instead register their own local sockets.
func vehicle_lenses(car):
	for part in car.deform:
		if part.name not in ["GAME_bus","GAME_saloon","GAME_cab","Wren_Body","LampGlass"]:continue
		var bus=part.name=="GAME_bus"
		for i in 4:
			var at=Vector3(.88,.818,5.30) if bus else Vector3(.625,.74,2.27)
			if part.name=="Wren_Body":at=Vector3(.612,.615,2.228) if i<2 else Vector3(.674,.91,2.220)
			if part.name=="LampGlass":
				var half=car.profile.half
				at=Vector3(half.x*.72,minf(1.,half.y*.78),half.z-.09)
			if (i&1)==0:at.x=-at.x
			if i<2:at.z=-at.z
			var f=add("vehicle_lens",part,at,.22,null,true)
			f.vehicle=car.node
			f.bit=1<<i
			f.bus=bus

func map_bulbs():
	# Only this display mesh is copied. Material, UV, normals and draw count stay shared.
	var a=bulbs.mesh.surface_get_arrays(0)
	var colors=a[Mesh.ARRAY_COLOR]
	var used={}
	for i in a[0].size():
		var nearest=INF
		var number=0
		for j in apex.fixtures.size():
			var d=sockets[j].local.distance_squared_to(a[0][i])
			if d<nearest:
				nearest=d
				number=j
		colors[i].a=float(number)/255.
		used[number]=true
	a[Mesh.ARRAY_COLOR]=colors
	var replacement=ArrayMesh.new()
	replacement.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	bulbs.mesh=replacement
	print("BULB_BINDINGS ",used.size(),"/",apex.fixtures.size())

func map_upper():
	# Interior parallax uses virtual lamps rather than Light3D nodes.
	var a=upper.mesh.surface_get_arrays(0)
	var limits={}
	for p in a[0]:
		if p.y<4.35:continue
		var along=absf(p.x)*.5-p.z*.8660254
		var slot=0 if along<=.012 else (1 if p.x<0. else 9)+clampi(floori(along/2.7),0,7)
		limits[slot]=limits.get(slot,AABB(p,Vector3.ZERO)).expand(p)
	for slot in limits:
		var f=add("apex_room",apex,limits[slot].get_center(),.66)
		f.slot=slot

func shop(row,panel):
	var a=panel.mesh.surface_get_arrays(0)
	var bounds={}
	var count=row.modules*5
	for j in a[0].size():
		var p=panel.transform*a[0][j]
		var mode=floori(a[Mesh.ARRAY_TEX_UV][j].x)
		if mode<2 or mode>4 or p.y>5.4:continue
		var slot=1+clampi(floori((p.x/row.frontage_width+.5)*count),0,count-1)
		if mode==4:slot=-1
		bounds[slot]=bounds.get(slot,AABB(p,Vector3.ZERO)).expand(p)
	for slot in bounds:
		var at=bounds[slot].get_center()
		if slot==-1:
			var sign_lamp=add("fascia",row,at,.37)
			sign_lamp.panel=panel
			continue
		var bit=1<<slot
		if not (row.power&bit):continue
		var near=null
		for lamp in row.lights:
			if row.blaze and lamp==row.hot:continue
			if not near or lamp.position.distance_to(at)<near.position.distance_to(at):near=lamp
		var f=add("market" if row.hall else "shop",row,at,.28,near)
		f.panel=panel
		f.bit=bit
		if near:shared.get_or_add(near,[]).append(f)

func street():
	for batch in g.plaza.get_children():
		if not batch is MultiMeshInstance3D:continue
		var mat=batch.material_override
		if not (mat is StandardMaterial3D and mat.emission_enabled):continue
		var mm=batch.multimesh
		var post=mm.mesh==g.kit.tube
		for i in mm.instance_count:
			var at=mm.get_instance_transform(i).origin
			var lamp=null
			if post:
				for beam in g.night_street.street:
					if beam.global_position.distance_to(batch.to_global(at))<.5:
						lamp=beam
						break
			var f=add("street" if post else "signal",batch,at,.26 if post else .205,lamp)
			f.index=i

func locate(f):
	if f.moving:f.pos=f.parent.to_global(f.local)
	return f.pos

func available(f):
	if f.dead or not is_instance_valid(f.parent):return false
	if f.has("slot") and f.kind!="apex_room" and (apex.mask&(1<<f.slot))!=0:return false
	if f.kind in ["shop","market"] and (f.parent.mask&f.bit)!=0:return false
	return f.parent.is_visible_in_tree()

func clear_to(source:Vector3,f,foot=false):
	var pos=locate(f)
	var mask=g.HARD|g.WALL
	if foot and f.kind!="headlamp":mask|=g.TANK
	var ray=PhysicsRayQueryParameters3D.create(source,pos,mask)
	var hit=get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit or hit.position.distance_to(pos)<.12:return true
	var obj=hit.collider
	if f.has("vehicle") and obj.get_meta("panel_vehicle",0)==f.vehicle.get_instance_id():
		return hit.position.distance_to(pos)<.8
	if hit.position.distance_to(pos)>1.78:return false
	if obj.has_meta("upper_owner"):return obj.get_meta("upper_owner")==f.parent.get_instance_id()
	if obj.has_meta("outer_bay"):return g.facades.faces[obj.get_meta("outer_bay")].get("apex")==f.parent
	return false

func contact(f,from:Vector3):
	return {"fixture":f,"point":f.pos,"normal":f.pos.direction_to(from),"type":"lamp"}

# One lookup per input event, not per rendered frame. Existing walls still block selection.
var near_lamp={}
const GLANCING=.42
const SPLINTER=1.52
func under_cursor(start:Vector3,dir:Vector3,collect=false):
	var margin=GLANCING
	var nearest=INF
	var found={}
	for f in sockets:
		if f.dead:continue
		var diff=locate(f)-start
		var t=diff.dot(dir)
		if t<=0. or t>=nearest:continue
		var gap=(diff-dir*t).length_squared()
		if gap>f.radius*f.radius:
			if collect and f.kind!="headlamp" and gap<(f.radius+margin)*(f.radius+margin) and available(f) and clear_to(start,f):
				margin=sqrt(gap)-f.radius
				near_lamp=f
			continue
		if not available(f) or not clear_to(start,f):continue
		nearest=t
		found=contact(f,start)
	return found

func aux_target(origin:Vector3,dir:Vector3,limit:float):
	near_lamp={}
	if g.mouse_active:
		var pixel=g.pointer_uv*get_viewport().get_visible_rect().size
		var eye=g.camera.project_ray_origin(pixel)
		var view=g.camera.project_ray_normal(pixel)
		var selected=under_cursor(eye,view,true)
		if near_lamp:
			var flat=eye+view*((g.tip_node.to_global(g.tip_offset).y-eye.y)/view.y)
			var aim_dir=(flat-g.tank.global_position).slide(Vector3.UP).normalized()
			var distance=origin.distance_to(near_lamp.pos)
			if selected or aim_dir.dot(dir)<=.992 or distance>minf(g.coax.REACH,limit+SPLINTER) or not clear_to(origin,near_lamp):
				near_lamp={}
		if selected and selected.fixture.kind!="headlamp":
			var aim=eye+view*((g.tip_node.to_global(g.tip_offset).y-eye.y)/view.y)
			var facing=(aim-g.tank.global_position).slide(Vector3.UP).normalized()
			if facing.dot(dir)>.992 and selected.point.distance_to(origin)<=g.coax.REACH and clear_to(origin,selected.fixture):
				return contact(selected.fixture,origin)
	return along(origin,dir,limit)

# Only environmental fixtures see the extra event. Never shorten an actor trace.
func aux_splash(origin:Vector3,point:Vector3,impact:bool):
	var pick=near_lamp
	near_lamp={}
	if pick and available(pick):
		trip(pick,"fragment")
		return
	if not impact:return
	var best=SPLINTER*SPLINTER
	var source=point+point.direction_to(origin)*.12
	for f in nearby(point,SPLINTER):
		if f.dead or f.kind=="headlamp":continue
		var d=locate(f).distance_squared_to(point)
		if d>=best or not available(f) or not clear_to(source,f):continue
		pick=f
		best=d
	if pick and available(pick):trip(pick,"fragment")

func along(start:Vector3,dir:Vector3,limit:float):
	var found={}
	var candidates=nearby(start,limit+.75) if limit<5. else sockets
	for f in candidates:
		if f.dead or f.kind=="headlamp":continue
		var offset=locate(f)-start
		var t=offset.dot(dir)
		if t<0. or t>limit:continue
		if (offset-dir*t).length_squared()>f.radius*f.radius or not available(f):continue
		limit=t
		found=contact(f,start)
	return found

func strike(f,units):
	if not available(f):return
	f.hp-=float(units)
	if f.hp<=0.:trip(f,"contact")

func explosion(point:Vector3,dir:Vector3):
	# Same map radius as existing damage, with real vertical separation and cover.
	for f in nearby(point,g.blast.OUTER):
		var d=locate(f).distance_to(point)
		if f.dead or d>g.blast.OUTER or not available(f):continue
		if not clear_to(point-dir*.09,f):continue
		f.hp-=g.blast.damage(d)/100.
		if f.hp<=0.:trip(f,"blast")

func nearby(point:Vector3,radius:float):
	var lo=cell(point-Vector3(radius,0.,radius))
	var hi=cell(point+Vector3(radius,0.,radius))
	var list=mobile.duplicate()
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var group=grid.get(Vector2i(x,z))
			if group:list.append_array(group)
	return list

func heat(at:Vector3,radius:float,dt:float):
	for f in nearby(at,radius):
		if f.dead:continue
		var d=locate(f).distance_to(at)
		if d>=radius or not available(f) or not clear_to(at,f):continue
		f.heat+=dt*(1.-smoothstep(radius*.45,radius,d))
		if f.heat>=1.65:trip(f,"heat")

func _physics_process(dt):
	sparks_left=6
	for j in range(pending.size()-1,-1,-1):
		var q=pending[j]
		q.age+=dt
		var on=q.age>.047 and q.age<.103
		if on!=q.on:
			q.on=on
			power(q.f,on)
		if q.age>=.125:
			pending.remove_at(j)
	elapsed+=dt
	if elapsed<STEP:return
	elapsed-=STEP
	for flame in fires:
		if flame.is_visible_in_tree():heat(flame.global_position,4.65,STEP)
	for car in g.crowd.parked:
		if car.flare and car.flare.is_visible_in_tree():heat(car.flare.global_position,4.9,STEP)
	for p in g.matter.fires:
		if p.heat_time>0.:heat(p.node.global_position+Vector3.UP*.75,3.45,STEP)

func trip(f,cause):
	if f.dead:return
	f.dead=true
	failures+=1
	by_cause[cause]=by_cause.get(cause,0)+1
	f.was_lit=f.lamp!=null and f.lamp.visible
	if f.kind in ["street","signal"]:f.tint=f.parent.multimesh.get_instance_color(f.index)
	if f.kind=="vehicle_sign":
		f.lens.material_override=f.lens.material_override.duplicate()
		f.finish=f.lens.material_override
	power(f,false)
	if pending.size()<12 and (f.was_lit or not f.lamp) and f.kind!="vehicle_lens":
		pending.append({"f":f,"age":0.,"on":false})
	if sparks_left>0:
		sparks_left-=1
		var h={"point":locate(f),"normal":Vector3.UP,"type":"body"}
		g.surface_hits.spray(h,8)
		h.type="pane"
		g.surface_hits.spray(h,5)

func switch_light(lamp,on):
	if not lamp:return
	if on:lamp.remove_meta("lamp_failed")
	else:lamp.set_meta("lamp_failed",true)
	lamp.visible=on

func power(f,on:bool):
	var lamp=f.lamp
	var owner_node=f.parent
	if on and f.has("slot") and f.kind!="apex_room" and (apex.mask&(1<<f.slot))!=0:return
	match f.kind:
		"street","signal":
			owner_node.multimesh.set_instance_color(f.index,f.tint if on else Color(.001,.001,.001))
			switch_light(lamp,on and g.night)
		"headlamp":
			switch_light(lamp,on and g.night and not g.life.disabled)
			f.lens.material_override.albedo_color=Color("87867a") if on else Color("222021")
			f.lens.material_override.roughness=.19 if on else .79
		"vehicle_lens":
			var state=int(owner_node.get_meta("failed_lenses",0))
			state=(state&~f.bit) if on else (state|f.bit)
			owner_node.set_meta("failed_lenses",state)
			owner_node.set_instance_shader_parameter("failed_lenses",state|(16 if state and f.bus else 0))
		"vehicle_sign":
			f.finish.emission_enabled=on
			f.finish.albedo_color=Color.WHITE if on else Color("282727")
		"room":
			if on and (owner_node.upper_broken&int(lamp.get_meta("window_bits")))!=0:return
			var plan=int(f.panel.get_instance_shader_parameter("rooms"))
			f.panel.set_instance_shader_parameter("rooms",float((plan|f.bit) if on else (plan&~f.bit)))
			switch_light(lamp,on)
		"shop","market":
			if on and (owner_node.mask&f.bit)!=0:return
			owner_node.power=(owner_node.power|f.bit) if on else (owner_node.power&~f.bit)
			for panel in owner_node.panels:
				var p=panel.get_instance_shader_parameter("shop_power")
				p.x=owner_node.power
				panel.set_instance_shader_parameter("shop_power",p)
			if lamp:
				var keep=on
				for other in shared[lamp]:
					if not other.dead and (owner_node.mask&other.bit)==0:keep=true
				switch_light(lamp,keep)
		"fascia":
			var p=f.panel.get_instance_shader_parameter("shop_power")
			p.z=0. if on else 1.
			f.panel.set_instance_shader_parameter("shop_power",p)
		"apex_room":
			var flag=1<<f.slot
			dark=(dark&~flag) if on else (dark|flag)
			upper.set_instance_shader_parameter("dark_rooms",dark)
		_:
			var bank=int(f.bulb/24)
			var flag=1<<(f.bulb%24)
			lost[bank]=(lost[bank]&~flag) if on else (lost[bank]|flag)
			bulbs.set_instance_shader_parameter("failed_bulbs",lost)
			switch_light(lamp,on and f.was_lit)
			var lit=on and f.kind!="lantern"
			for other in apex.fixtures:
				if other.get_meta("slot")==f.slot and other.get_meta("role")!="lantern" and not other.has_meta("lamp_failed"):lit=true
			var slot_bit=1<<f.slot
			dim=(dim&~slot_bit) if lit else (dim|slot_bit)
			for part in displays:part.set_instance_shader_parameter("dim_displays",dim)
