extends RefCounted
const DB=preload("res://scripts/prop_catalog.json")
const STEP=.2
var fires=[]
var buckets={}
var sprites=[]
var lights=[]
var elapsed=0.
var active_count=0
var scorched=0
var split_count=0
var charred:Material
var burn_seen={}
var damaged_wood=[]
var piles=[]

func key(p):
	return Vector2i(floori(p.x/2.),floori(p.z/2.))

func register_prop(g,p):
	var id=p.node.get_meta("catalog",p.kind)
	if not DB.data.items.has(id):
		id={"cone":"Cone","tree":"London_plane","case":"Suitcase","barrier":"Temporary_barrier","lamp":"Lantern","fence":"Crowd_barrier","barricade":"Temporary_barrier","bicycle":"Fallen_bicycle","glass":"Phone_box"}.get(p.kind,"crate")
	var m=DB.data.items[id].mat
	var spec=DB.data.materials[m]
	p.catalog=id
	p.mass_kg=float(DB.data.items[id].kg)
	if p.has("heavy_id"):p.mass_kg=g.concrete.blocks[p.heavy_id].body.mass
	p.mat=m
	p.spec=spec
	p.max_hp=float(spec.hp)
	match m:
		"Tree": p.max_hp=g.common.tree_hp
		"Rail": p.max_hp=g.common.fence_hp
		"Pole": p.max_hp=g.common.lamp_hp
	p.hp=p.max_hp
	p.heat_time=0.
	p.ash=false
	p.charred=false
	p.split=false
	if spec.burn>0.:
		buckets.get_or_add(key(p.origin),[]).append(p)

func setup(g):
	charred=g.art.mat("charcoal",Color("312b26"),1.)
	for i in g.common.prop_flames:
		var n=MeshInstance3D.new()
		n.mesh=QuadMesh.new()
		n.mesh.size=Vector2(1.69,2.7)
		n.material_override=g.street.smoke_material
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		n.hide()
		g.add_child(n)
		sprites.append(n)
	for i in mini(g.common.prop_lights,g.common.prop_flames):
		var l=g.kit.lamp(g,Vector3.ZERO,"ff882c",2.3,3.35,false)
		l.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		l.hide()
		lights.append(l)
	for p in g.life.street_items:
		if p.get("start_fire",false): ignite(g,p)

func ignite(g,p):
	if p.ash or p.spec.burn<=0 or p.heat_time>0 or fires.size()>=g.common.prop_fire_limit: return false
	p.heat_time=float(p.spec.burn)
	fires.append(p)
	return true

func reachable(g,p,src,dst):
	var hit=g.flights.ray(src,dst)
	return hit.is_empty() or hit.collider.get_meta("stock",0)==p.node.get_instance_id()

func spread(g,pos:Vector3,radius:float):
	if fires.size()>=g.common.prop_fire_limit: return
	var c=key(pos)
	var rings=ceili(radius*.5)
	for x in range(-rings,rings+1):
		for y in range(-rings,rings+1):
			var near=buckets.get(c+Vector2i(x,y))
			if near==null: continue
			for p in near:
				if p.ash or p.heat_time>0.: continue
				var dst=p.node.global_position+Vector3.UP*.26
				if pos.distance_squared_to(dst)>radius*radius: continue
				if reachable(g,p,pos,dst): ignite(g,p)

func blacken(p):
	p.charred=true
	for part in p.node.find_children("*","GeometryInstance3D",true,false):
		if p.kind=="tree" and part.get_parent()!=p.node: continue
		part.material_override=charred
	if p.has("pile") and is_instance_valid(p.pile):
		for part in p.pile.get_children(): part.material_override=charred

func split(g,p,dir):
	if p.split: return
	p.split=true
	split_count+=1
	p.node.hide()
	var pile=g.art.group(g,p.origin+Vector3.UP*.015)
	p.pile=pile
	piles.append(pile)
	if piles.size()>20: piles.pop_front().queue_free()
	var tint=g.art.mat("split wood",Color("926035"))
	var tree=p.kind=="tree"
	var scale=1.8 if tree else clampf(sqrt(p.mass_kg/18.),.78,1.8)
	for j in 7:
		var at=Vector3(sin(j*2.5)*.32,.024+j*.009,cos(j*4.4)*.28)*scale
		var part=g.art.box(pile,at,Vector3(.1+.017*(j%3),.044,.38+.078*(j%4))*scale,charred if p.charred else tint)
		part.rotation=Vector3(.06,p.yaw+j*1.26,.11)
	if tree:
		var along=dir.slide(Vector3.UP).normalized()
		for i in 6:
			var wood=g.art.box(pile,along*(.34+.59*i)+Vector3(.13*sin(i*3.7),.085,.11*cos(i*1.7)),Vector3(.21,.14,.48+.08*sin(i)),charred if p.charred else tint)
			wood.rotation=Vector3(.06,atan2(along.x,along.z)+.45*sin(i*2.),.12)
	g._burst(p.origin+Vector3.UP*.37,6,Color("b68c56"),false,dir*clampf(.12+p.energy*.16,.12,.77))

func crush_wood(g,p,dir):
	# Test the entire trunk against the swept bands, not just its two ends.
	var a=g.tank.to_local(p.origin)
	var b=g.tank.to_local(p.origin+dir*3.9)
	if a.length_squared()>81.:return false
	for sign_x in [-1.,1.]:
		var band=AABB(Vector3(1.38*sign_x-.705,-.41,-2.94),Vector3(1.41,1.38,5.88))
		if band.has_point(a) or band.intersects_segment(a,b)!=null:return true
	return false

func deform(g,p):
	var node:Node3D=p.node
	var t=clampf(p.age/p.duration,0.,1.)
	var u=1.-(1.-t)*(1.-t)
	node.position=p.origin+p.push*u
	if p.catalog=="Crowd_barrier":
		# The second frame already leans. Settle each frame relative to its own rest angle.
		var frame:Node3D=node.get_node("Frame")
		var k:=smoothstep(0.,1.,t)
		frame.rotation.z=lerpf(p.lean,p.target_lean,k)+.08*sin(t*PI*3.)*(1.-t)
		# The feet bend under the vehicle. Rest the lowest corner on the road.
		frame.scale.x=lerpf(1.,.38,k)
		var foot:=.57*absf(cos(frame.rotation.z))+.29*frame.scale.x*absf(sin(frame.rotation.z))
		frame.position.y=maxf(foot+.003,lerpf(p.frame_y,.08,k))
		node.rotation.y=p.yaw+p.sign*.23*u
		return
	if p.spec.mode in ["fold","bend"]:
		var thickness=lerpf(1.,float(p.spec.ratio),smoothstep(0.,minf(.32,p.duration),p.age))
		node.basis=Basis(Vector3.UP,p.yaw+p.sign*.28*u)*Basis.from_scale(Vector3(1.+.24*u,thickness,1.+.14*u))
		if p.air>0.:
			node.position.y+=maxf(0.,p.air*p.age-4.905*p.age*p.age)
		return
	if p.spec.mode=="tip" or p.kind=="glass":
		var angle=1.51*smoothstep(0.,1.,t)+.065*sin(t*PI*3.)*sin(t*PI)
		node.basis=Basis(p.axis,angle)*Basis(Vector3.UP,p.yaw)
		g.concrete.support(p)

func kick(g,p,dir,rate,airborne):
	var kg=maxf(1.,p.mass_kg)
	var gain=clampf(sqrt(15./kg),.13,1.85)
	var movable=p.spec.mode in ["bend","fold"]
	var velocity=minf(rate*gain*(.69 if airborne else .19),5.8)
	p.air=minf(3.4,velocity*.65) if airborne and movable else 0.
	p.duration=clampf(.17+.025*sqrt(kg),.2,.92) if movable else clampf(.42+.035*sqrt(kg)-.021*rate,.28,1.45)
	p.duration=maxf(p.duration,p.air*.21+.1)
	var distance=minf(4.,velocity*velocity/13.+velocity*p.air*.14) if movable else .55*gain
	if p.catalog=="Crowd_barrier":
		var frame:Node3D=p.node.get_node("Frame")
		p.lean=frame.rotation.z
		p.frame_y=frame.position.y
		p.target_lean=signf(p.lean)*1.54 if absf(p.lean)>.6 else -p.sign*1.54
		distance=minf(distance+.19*rate,2.7)
	var a=p.origin+Vector3.UP*.35
	var stop=g.flights.ray(a,a+dir*distance) if distance>.02 else {}
	if stop:distance=maxf(0.,a.distance_to(stop.position)-.15)
	p.push=dir*distance
	p.axis=Vector3.UP.cross(dir).normalized()
	p.energy=velocity
	if p.kind in ["glass","lamp"]:
		for child in p.node.find_children("*","GeometryInstance3D",true,false):
			var mat=child.material_override
			if mat is StandardMaterial3D and (mat.emission_enabled or (p.kind=="glass" and mat.metallic>.48)):child.hide()

func break_prop(g,p,dir,rate,airborne=false):
	g.crowd.dividers.remember(p)
	p.hit=true
	p.age=0.
	p.sign=1. if p.node.basis.x.dot(dir)>=0 else -1.
	kick(g,p,dir,rate,airborne)
	if p.kind!="tree": g.active_props[p.node.get_instance_id()]=p
	match p.spec.mode:
		"snap":
			g._tip(p,dir,rate*sqrt(880./p.mass_kg))
			p.run_over=false
			damaged_wood.append(p)
			g._burst(p.origin+Vector3.UP*.32,5,Color("9d784d"),false,.25*dir)
		"split": split(g,p,dir)
		"shatter":
			g._burst(p.origin+Vector3.UP*.47,8,Color("9dc4c7") if p.mat=="Glass" else Color("b2644a"),true)
			if p.kind!="glass": p.node.hide()
		"stock":
			p.node.hide()
			g._burst(p.origin+Vector3.UP*.61,5,Color("b59664"),true)
		"fold","bend":
			if p.mat=="Bin":g._burst(p.origin+Vector3.UP*.23,3,Color("48443a"),true,p.push*.2)
			if p.mat=="Board" or p.mat=="Paper":
				g._burst(p.origin+Vector3.UP*.26,3,Color("b79061"),true)
		_: g._burst(p.origin+Vector3.UP*.69,4,Color("a29077"))

# Loose survivors and already settled scraps can slide again without
# re-triggering their break animation. Move their spatial index with them.
var sliding:Dictionary={}
func shift(g,p,dir:Vector3,rate:float):
	if p.spec.mode not in ["fold","bend","split"] or p.split or (p.hit and p.age<p.duration):return
	var move:=minf(2.45,.36*rate*sqrt(9./maxf(1.,p.mass_kg)))
	var at:Vector3=p.node.position+Vector3.UP*.26
	var wall=g.flights.ray(at,at+dir*move)
	if wall:move=minf(move,maxf(0.,at.distance_to(wall.position)-.25))
	if move<.04:return
	sliding[p.node.get_instance_id()]={"p":p,"from":p.node.position,"d":dir*move,"t":0.,"hit":p.hit}

func settle(g,dt):
	for id in sliding.keys():
		var s=sliding[id]
		var p=s.p
		if p.hit!=s.hit or not p.node.visible:
			sliding.erase(id)
			continue
		var prior=g.prop_cell(p.origin)
		var bucket=key(p.origin)
		s.t=minf(1.,s.t+dt*2.4)
		if p.hit:p.push=Vector3.ZERO
		p.origin=s.from+s.d*(s.t*(2.-s.t))
		p.node.position=p.origin
		if prior!=g.prop_cell(p.origin):
			g.prop_index.get(prior,[]).erase(p)
			g.prop_index.get_or_add(g.prop_cell(p.origin),[]).append(p)
			g.previous_cell=Vector2i(999,999)
		if p.spec.burn>0 and bucket!=key(p.origin):
			buckets.get(bucket,[]).erase(p)
			buckets.get_or_add(key(p.origin),[]).append(p)
		if s.t>=1.:sliding.erase(id)

func step(g,dt):
	if sliding:settle(g,dt)
	for i in range(damaged_wood.size()-1,-1,-1):
		var p=damaged_wood[i]
		if maxf(g.measured,absf(g.inertia.yaw_rate)*2.8)>.05 and crush_wood(g,p,p.node.basis.y):
			p.run_over=true
		if not p.fall.landed and (not p.run_over or p.fall.theta<1.):continue
		if p.ash or p.run_over or p.get("shattered",false):
			split(g,p,p.node.basis.y)
			damaged_wood.remove_at(i)
	elapsed+=dt
	if elapsed<STEP: return
	elapsed-=STEP
	# Only newly active car fires and burning props issue local queries.
	for v in g.crowd.parked:
		if not v.destroyed or not v.flare: continue
		var id=v.node.get_instance_id()
		if not burn_seen.has(id):
			burn_seen[id]=true
			spread(g,Vector3(v.origin.x,.45,v.origin.z),3.3)
	if fires.is_empty() and active_count==0: return
	var focus=g.foot.position if g.on_foot else g.tank.position
	for i in range(fires.size()-1,-1,-1):
		var p=fires[i]
		p.heat_time=maxf(0.,p.heat_time-STEP)
		if not p.charred and p.heat_time<=p.spec.burn*.55: blacken(p)
		if p.heat_time<=.001:
			p.ash=true
			scorched+=1
			if not p.hit: g.life.prop(g,p,p.max_hp,Vector3.FORWARD,1.)
			fires.remove_at(i)
			continue
		if not p.hit:
			g.life.prop(g,p,p.max_hp*STEP/p.spec.burn*.84,Vector3.FORWARD,1.)
		if absf(p.spec.burn-p.heat_time-1.4)<.05 and g.common.prop_spread:
			spread(g,p.node.global_position+Vector3.UP*.36,1.52)
	var nearest=[]
	for p in fires:
		p.dist=focus.distance_squared_to(p.node.global_position)
		if p.dist<1024.0: nearest.append(p)
	nearest.sort_custom(func(a,b):return a.dist<b.dist)
	active_count=mini(sprites.size(),nearest.size())
	for i in sprites.size():
		var s=sprites[i]
		s.visible=i<active_count
		if i<lights.size(): lights[i].visible=s.visible
		if not s.visible: continue
		var p=nearest[i]
		var anchor=p.node.global_position
		if p.kind=="tree" and not p.split: anchor+=p.node.basis.y*.85
		elif p.mat=="Stock": anchor+=Vector3.UP*.47
		elif not p.hit: anchor+=Vector3.UP*.18
		s.position=anchor+Vector3.UP*.95
		if i<lights.size():
			var lamp=lights[i]
			lamp.position=anchor+Vector3.UP*.55
			lamp.light_energy=(1.9+.37*sin(14.*p.heat_time+i))*g.common.gain(g.night)
