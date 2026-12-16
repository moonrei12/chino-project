extends RefCounted
# Gameplay balance. All distance checks are in the map plane.
const VEHICLE_FIRE_SECONDS=10.0
const FIRE_FADE_SECONDS=1.2
const CORE=6.
const OUTER=8.
# Game feedback only. Use the same roll for damage and motion.
var push_scale:=1.
var pushed:=0
func strength(points:float)->float:
	return clampf(points/180.*push_scale,0.,1.5)

var dice=RandomNumberGenerator.new()

func damage(r:float)->float:
	if r<0. or r>OUTER: return 0.
	if r<=CORE: return lerpf(180.,100.,r/CORE)
	return lerpf(100.,10.,(r-CORE)/(OUTER-CORE))

func chance(r:float)->float:
	return 0. if r>OUTER else lerpf(1.,.1,clampf((r-CORE)/(OUTER-CORE),0.,1.))

func roll(r:float)->float:
	return damage(r) if r<=CORE or (r<=OUTER and dice.randf()<chance(r)) else 0.

func register(p):
	var kind=p.node.get_meta("crush_type")
	p.max_hp=preload("res://scripts/obstacles.gd").vehicle(kind).get("hp",100.)
	p.hp=p.max_hp
	p.destroyed=false
	p.heat=0.
	p.flare=null
	p.scatter=0.
	p.bursts=0

# A car's projected footprint participates even when the visible roof is low.
# The vehicle collider for driving is independent of this query.
func closest(g,a:Vector3,d:Vector3,length:float)->Dictionary:
	var nearest={}
	for p in g.crowd.parked:
		if p.destroyed and not p.rule.block: continue
		if p.profile and p.profile.all_flat: continue
		var local=(a-p.node.position).rotated(Vector3.UP,-p.yaw)
		local.y=0.
		var dir=d.rotated(Vector3.UP,-p.yaw)
		var half=Vector3(p.width,1.,p.length)
		var bounds=AABB(-half,half*2.)
		var hit=bounds.intersects_segment(local,local+dir*length)
		if hit==null: continue
		var dist=0. if bounds.has_point(local) else local.distance_to(hit)
		if p.profile and p.profile.form and p.profile.peak>0.:
			dist=p.profile.form.along(local,dir,length)
		if dist<=length+.001:
			nearest={"prop":p,"t":dist}
			length=dist
	return nearest

# Local cosmetic memory, independent of HP. Repeated marks at the same
# point build up. When full, retain the strongest four distinct marks.
func _soot(p,at:Vector3,amount:float):
	var sites:Array=p.node.get_meta("soot_marks",[])
	var ink=clampf(amount/177.,.07,1.)
	var weakest=0
	var matched=false
	for i in sites.size():
		var s:Vector4=sites[i]
		if s.w<sites[weakest].w:weakest=i
		if at.distance_squared_to(Vector3(s.x,s.y,s.z))<.22:
			s.w=minf(1.,s.w+.52*ink)
			sites[i]=s
			matched=true
			break
	if not matched:
		var mark=Vector4(at.x,at.y,at.z,ink)
		if sites.size()<4:sites.append(mark)
		elif ink>sites[weakest].w:sites[weakest]=mark
		else:return
	p.node.set_meta("soot_marks",sites)
	var packed=Vector4.ZERO
	for i in sites.size():
		var s:Vector4=sites[i]
		var x=clampi(roundi((s.x+3.2)*20.),0,127)
		var y=clampi(roundi(s.y*12.5),0,63)
		var z=clampi(roundi((s.z+8.)*8.),0,127)
		packed[i]=(z<<17)|(y<<11)|(x<<4)|clampi(roundi(s.w*15.),1,15)
	for part in p.deform:part.set_instance_shader_parameter(&"ash_sites",packed)
	if p.profile:
		for part in p.profile.parts:
			var mat=part.material_override
			if mat is ShaderMaterial and mat.shader==preload("res://systems/southwark/bus_skin.gdshader"):
				part.set_instance_shader_parameter(&"ash_sites",packed)
		if p.profile.wren and p.profile.panel_motion.bay:
			p.profile.panel_motion.bay.set_instance_shader_parameter(&"ash_sites",packed)

func apply(g,h:Dictionary)->int:
	var count=0
	pushed=0
	for p in g.crowd.parked:
		var root=p.node
		var local=root.to_local(h.point)
		var spot=Vector3(clampf(local.x,-p.width,p.width),0,clampf(local.z,-p.length,p.length))
		var offset=local-spot
		offset.y=0.
		var r=offset.length()
		if r>OUTER: continue
		if h.get("vehicle")!=p and r>.04:
			var occlusion=g.flights.ray(h.point-h.dir*.08,root.to_global(spot)+Vector3.UP)
			if occlusion and occlusion.collider!=p.solid: continue
		var amount=roll(r)
		if amount<=0.: continue
		var dir=-offset.normalized() if r>.01 else root.basis.inverse()*h.dir
		var actor=g.coaches[p.actor_id]
		var power:=strength(amount)
		if not p.hit and power>0.:
			actor.kick(root.basis*dir,power)
			pushed+=1
		var soot_at=spot+Vector3.UP*clampf(local.y,0.,root.get_meta("size").y)
		_soot(p,soot_at,amount)
		if p.destroyed:continue
		p.hp=maxf(0.,p.hp-amount)
		p.destroyed=p.hp<=0.
		var severity=1.-p.hp/p.max_hp
		if p.profile:
			if p.kind=="bus":
				p.profile.dent(spot,dir,amount/220.)
				if p.destroyed:
					p.profile.dent(-spot,-dir,.58)
			else:
				p.profile.scar(spot,severity,p.rule.block)
		var at=spot+Vector3.UP*clampf(root.get_meta("size").y*.64,.6,2.1)
		g._burst(root.to_global(at),6,Color("9bb9c7"),true)
		g._burst(root.to_global(at),4,Color("393a38"),false,-(root.basis*dir))
		if not p.destroyed: continue
		count+=1
		vehicle_burst(g,p,root.basis*dir,amount)
		if p.solid: p.solid.set_meta("dented",true)
		# Don't darken the shared materials on neighbouring intact vehicles.
		for part in root.find_children("*","GeometryInstance3D",true,false):
			if not part.visible or not part.material_override is StandardMaterial3D: continue
			var damaged=part.material_override.duplicate()
			damaged.emission_enabled=false
			var where=root.to_local(part.to_global(part.get_aabb().get_center()))
			var loss=1.-smoothstep(.15,1.86,where.distance_to(soot_at))
			damaged.albedo_color*=Color.WHITE.lerp(Color(.34,.31,.29,1.),loss)
			damaged.roughness=lerpf(damaged.roughness,.92,loss)
			part.material_override=damaged
		for light in root.find_children("*","Light3D",true,false):
			light.hide()
		for label in root.find_children("*","Label3D",true,false):
			label.hide()
		g.motors.fold(p.kind=="bus",8.)
		var fire_at=spot*(.91 if p.kind=="bus" else .67)+Vector3.UP*(3.38 if p.kind=="bus" else (.82 if p.rule.block else .42))
		g.pulse(root.to_global(fire_at+Vector3.UP*.55),.68)
		p.flare=OmniLight3D.new()
		p.flare.light_color=Color("ff7931")
		p.flare.omni_range=5.3
		p.flare.position=fire_at+Vector3.UP*.7
		root.add_child(p.flare)
		# Keep the flame cards and light together, separate from permanent damage.
		p.heat=0.
		g.street._plume(p.flare,Vector3.DOWN*.7)
	return count

# Destruction VFX are one-shot and do not recursively damage other actors.
func vehicle_burst(g,p,direction:Vector3,amount:float):
	if p.bursts>0: return
	p.bursts+=1
	var actor=g.coaches[p.actor_id]
	actor.damage=maxf(actor.damage,.55)
	var center=p.origin+Vector3.UP*minf(1.75,p.profile.half.y)
	for slot in g.plumes:
		if slot.age<1.16: continue
		slot.age=0.
		slot.cloud.position=center
		slot.cloud.material_override.set_shader_parameter("seed",float(p.actor_id+13))
		slot.cloud.material_override.set_shader_parameter("age",0.)
		slot.cloud.reset_physics_interpolation()
		slot.cloud.show()
		break
	var first=g.fragments.size()
	g._burst(center,12,Color("4c4946"),false,Vector3.UP)
	for i in range(first,g.fragments.size()):
		var f=g.fragments[i]
		var a=TAU*(i-first)/12.
		var radial=Vector3(cos(a),0,sin(a))
		var weight=lerpf(.65,1.45,float(i%4)/3.)
		var scale=sqrt(2200./p.mass_kg)
		f.node.scale=Vector3(.31,.035,.19)*weight
		f.v=(radial*3.6+Vector3.UP*3.1)*clampf(scale/sqrt(weight),.55,1.48)+direction*actor.blast_speed*.3
		f.initial=center
		f.car=p
		f.life=1.65

func step(parked,dt:float):
	for p in parked:
		if not p.destroyed: continue
		if p.profile and not p.hit and p.profile.door: p.profile._tick_door(dt)
		if not p.flare:continue
		p.heat+=dt
		# Round off sub-microsecond accumulation error at the fixed-step boundary.
		if p.heat>=VEHICLE_FIRE_SECONDS-.000001:
			p.heat=VEHICLE_FIRE_SECONDS
			p.flare.hide()
			p.flare.queue_free()
			p.flare=null
			continue
		var fade=1.-smoothstep(VEHICLE_FIRE_SECONDS-FIRE_FADE_SECONDS,VEHICLE_FIRE_SECONDS,p.heat)
		p.flare.light_energy=fade*(2.6+sin(p.heat*14.)*.6+sin(p.heat*21.)*.35)
		if fade<1.:
			for i in p.flare.get_child_count():
				p.flare.get_child(i).set_instance_shader_parameter(&"fire_opacity",fade)
