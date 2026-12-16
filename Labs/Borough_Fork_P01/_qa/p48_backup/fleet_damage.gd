extends RefCounted
const Debris=preload("res://scripts/fleet_debris.gd")
var kind:String
var shed=0
var last_event=0
var last_blast=0.
var packed=false
var gates=[1.5,1.5,1.5,1.5,1.5,1.5]
var prev=[0.,0.,0.,0.,0.,0.]
var contacts=0
var emitted=0
var windows=Vector2i.ZERO
var seats=Vector4i.ZERO
var cargo=[]
var spill_budget=0
var spill_timer=0.
var jolt=0.
var dedicated={}
var seen=PackedFloat32Array()
var query:PhysicsShapeQueryParameters3D
var active=false
var settled=0.
var door_parts=[]
var glass_events=[]
var last_peak=0.

func _init(p):
	kind=p.node.get_meta("crush_type")
	seen.resize(p.profile.depth.size())
	if kind=="bus":
		p.node.get_node("Windows").set_meta("bus_damage",self)

func send(p,name:String,value,only=""):
	var names=["Shell","Windows","LampGlass"] if only=="" else [only]
	for label in names:
		if not dedicated.has(label):
			var part=p.node.get_node(label)
			preload("res://scripts/fleet42.gd").activate(part)
			var mat=part.material_override.duplicate(false)
			part.material_override=mat
			dedicated[label]=mat
		dedicated[label].set_shader_parameter(name,value)

func pane_id(pt:Vector3):
	if absf(pt.x)<1.06 and absf(pt.z)>4.75:return 16 if pt.z>0 else 17
	var borders=[-3.574,-2.281,-.986,.311,1.603,2.894] if pt.y>2.55 else [-3.881,-2.674,-1.41,-.568,.866,2.053,3.279]
	var id=8 if pt.x>0. else 0
	for edge in borders:
		if -pt.z>edge:id+=1
	return id

func broken(pt:Vector3):
	return (windows[int(pt.y>2.55)]&(1<<pane_id(pt)))!=0

func break_pane(p,pt:Vector3,power:float):
	var level=int(pt.y>2.55)
	if not broken(pt):
		windows[level]|=1<<pane_id(pt)
		send(p,"panes",windows,"Windows")
	var changed=false
	for bank in 2:
		var side=bank*2.-1.
		if absf(pt.x)>.45 and pt.x*side<0.:continue
		for row in 12:
			var z=3.846-row*.704
			if level==0 and ((side>0 and absf(z+.13)<.883) or (side<0 and z>1.344)):continue
			if level==1 and side<0 and z>1.57:continue
			for n in 2:
				var dist=Vector2(side*(.556+.42*n)-pt.x,z-pt.z).length()
				if dist>.15+1.68*power:continue
				var slot=2*level+bank
				seats[slot]|=1<<(2*row+n)
				changed=true
	if changed:send(p,"seats",seats,"Shell")

func cabin(p):
	for pt in glass_events:break_pane(p,pt,.43)
	glass_events.clear()
	for i in seen.size():
		var value=p.profile.depth[i]
		if value<.17 or value-seen[i]<.05:continue
		seen[i]=value
		var pt=p.profile.points[i]
		pt.x=signf(pt.x)*1.235
		pt.y=1.62
		break_pane(p,pt,value)
		if value>.53:
			pt.y=3.49
			break_pane(p,pt,value*.81)
		if value>.32 and absf(pt.z)>4.:
			pt.z=signf(pt.z)*5.23
			pt.x=0.
			pt.y=1.6
			break_pane(p,pt,value)
		# Progressive collapse reaches the next seat even if the pane was already gone.

func panels():
	if kind=="bus":
		for pair in [[4.5015,.398],[-4.5065,.398],[-.125,.636]]:
			for s in [-1.,1.]:
				var h=Vector3(1.25,1.22,pair[0]+s*pair[1])
				door_parts.append([h,h-Vector3.BACK*s*pair[1]*.5,Vector3(.083,1.91,pair[1]*.95),s])
		return
	var pivot=Vector3(.961,1.03,-1.018)
	var size=Vector3(.105,1.28,1.28)
	if kind=="van":
		pivot=Vector3(1.003,1.23,-1.32)
		size=Vector3(.115,1.76,.96)
	if kind=="truck":
		pivot=Vector3(1.13,1.69,-3.36)
		size=Vector3(.125,1.39,1.49)
	for s in [-1.,1.]:
		var h=Vector3(pivot.x*s,pivot.y,pivot.z)
		door_parts.append([h,h+Vector3.BACK*size.z*.52,size,s])
	if kind=="van":
		for s in [-1.,1.]:
			var h=Vector3(.773*s,1.4,2.646)
			door_parts.append([h,h-Vector3.RIGHT*.389*s,Vector3(.752,1.79,.12),s])
	if kind=="suv":
		door_parts.append([Vector3(0,1.755,1.815),Vector3(0,1.16,2.208),Vector3(1.39,1.11,.18),0.])

func pose(d,angle):
	var rot=Basis(Vector3.RIGHT,-angle) if d[3]==0. else Basis(Vector3.UP,d[3]*angle)
	return Transform3D(rot,d[0]+rot*(d[1]-d[0]))

func detach(g,c,i,angle,speed):
	var p=c.p
	var d=door_parts[i]
	var visual=Node3D.new()
	for label in ["Shell","Windows","LampGlass"]:
		if label=="Windows" and (speed>4. or p.profile.peak>.2):continue
		var leaf=Debris.leaf(p.node.get_node(label),i,d[1])
		if leaf:visual.add_child(leaf)
	if visual.get_child_count()==0:
		visual.free()
		return
	var frame=p.node.global_transform*pose(d,angle)
	var kick=p.node.basis*(Vector3.RIGHT*(1. if kind=="bus" else d[3]) if i<2 or kind=="bus" else Vector3.BACK)
	var dir=c.axis*c.velocity+kick*clampf(speed*.52,1.3,4.2)+Vector3.UP*.58
	Debris.for_scene(g).release(c.body,frame,d[2],19. if kind=="bus" else 28.,dir,Vector3(1.4,d[3]*3.1,-1.8),visual)
	shed|=1<<i
	send(p,"shed",shed)

func doors(g,c,dt,shock):
	var p=c.p
	var m=p.profile.panel_motion
	if not query:
		panels()
		query=PhysicsShapeQueryParameters3D.new()
		query.shape=BoxShape3D.new()
		query.collision_mask=1|2|4|8|32
		query.exclude=[c.body.get_rid()]
	var dirty=false
	var state=g.get_world_3d().direct_space_state
	for i in door_parts.size():
		if shed&(1<<i):continue
		var d=door_parts[i]
		if i<2 and kind!="bus" and d[3]!=m.latch:continue
		var target=m.angles.x if i<2 else (m.angles.y if i<4 else .67*maxf(m.angles.x,m.angles.y))
		var old=prev[i]
		if maxf(target,old)<.045:continue
		var limit=gates[i]
		var next=minf(target,limit)
		query.shape.size=d[2]
		var force=0.
		var hit=false
		# Sweep the hinge in short angular steps. The hinge never pushes the hull.
		var steps=maxi(1,ceili(absf(next-old)/.065))
		for j in steps:
			var angle=lerpf(old,next,(j+1.)/steps)
			query.transform=p.node.global_transform*pose(d,angle)
			var touches=state.intersect_shape(query,1)
			if touches.is_empty():continue
			hit=true
			contacts+=1
			force=maxf(shock,c.velocity+absf(m.rates.x)*.23)
			if touches[0].collider==g.tank:force=maxf(force,absf(g.speed))
			limit=maxf(.03,minf(old,angle)-dt*(1.6+.42*force))
			break
		if not hit and limit<1.5:limit=move_toward(limit,1.5,dt*1.1)
		if old>.19 and ((hit and force>2.25) or shock>5.35 or (m.jammed and i<2 and p.profile.peak>.57)):
			detach(g,c,i,old,maxf(force,shock))
		if limit!=gates[i]:
			gates[i]=limit
			dirty=true
		prev[i]=minf(target,limit)
	if dirty:
		send(p,"swing_limits",Vector4(gates[0],gates[1],gates[2],gates[3]))
		if kind=="bus":send(p,"centre_limits",Vector2(gates[4],gates[5]))

func freight(g,c,dt,shock):
	var p=c.p
	var m=p.profile.panel_motion
	var severity=maxf(p.profile.peak,m.flank.length())
	if shock>2.2:jolt=maxf(jolt,shock)
	var rear=maxf(p.profile.depth[-1],p.profile.depth[-2])
	# A torn shutter stays open. An intact one only releases boxes that fit.
	if not (shed&4) and (rear>.345 or (severity>.54 and jolt>3.2)):
		shed|=4
		send(p,"shed",shed)
	var open=1.45 if shed&4 else m.angles.y*1.13
	if not packed and open>.07:
		packed=true
		for i in 9:
			var size=Vector3(.475,.335,.45)
			var box=Debris.parcel(size)
			p.node.add_child(box)
			box.position=Vector3(((i%3)-1)*.515,1.213+.35*(i/3),3.27)
			cargo.append(box)
	if cargo.is_empty():return
	for box in cargo:box.visible=open>.055
	if open<.36:return
	if jolt>2.2:
		spill_budget=maxi(spill_budget,clampi(int(jolt*1.28),2,9))
		jolt=0.
	if shed&4:spill_budget=9
	spill_timer-=dt
	if spill_timer>0. or emitted>=spill_budget:return
	# Drain the bottom row first. Repack the next layer into the available gap.
	var item=cargo.pop_front()
	var x=item.position.x
	var size=item.scale
	p.node.remove_child(item)
	item.visible=true
	item.position=Vector3.ZERO
	var at=Vector3(x,1.215,3.87)
	var dir=Vector3(x*1.6,.35,1.8+.33*(emitted%4))
	var speed=c.axis*c.velocity*.56+p.node.basis*dir
	Debris.for_scene(g).release(c.body,p.node.global_transform*Transform3D(Basis.IDENTITY,at),size,5.+emitted%4,speed,Vector3(1.7,x*3.,.93),item)
	emitted+=1
	spill_timer=.092
	for box in cargo:
		if absf(box.position.x-x)<.11:box.position.y-=.35

func tick(g,c,dt):
	var p=c.p
	var m=p.profile.panel_motion
	var shock=c.impact_speed if c.events!=last_event else 0.
	last_event=c.events
	if c.blast_speed>last_blast+.01:shock=maxf(shock,c.blast_speed)
	last_blast=c.blast_speed
	var changed=absf(p.profile.peak-last_peak)>.001
	last_peak=p.profile.peak
	if kind=="bus" and (changed or not glass_events.is_empty() or c.pressure):cabin(p)
	if kind=="truck" and (m.tail or changed or shock>0. or m.moving or not cargo.is_empty()):freight(g,c,dt,shock)
	if shock>0. or m.active or c.velocity>.01 or changed:settled=0.
	settled+=dt
	if m.angles.length_squared()<.002 and not query:return
	if settled>.32 and p.origin.distance_squared_to(g.tank.position)>110.:return
	doors(g,c,dt,shock)
