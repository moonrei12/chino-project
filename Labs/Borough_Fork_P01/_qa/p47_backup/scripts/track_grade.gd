extends RefCounted
# Convex, solid road sections. The upper plane and the collider share the same
# dimensions. The player sweeps in XZ and follows a pair of rocker profiles.
var surfaces=[]
var nearby=[]
var plane:=Vector3.ZERO
var grade:=0.
var blocked:=false
var slipping:=false
var grip:=.60
# Gameplay clearance. Keep mesh-space wheel centres and normal ride height intact.
const CLIMB_SCALE:=1.30
func climb_limit(forward:bool,allowance:float=0.)->float:
	return ((front if forward else rear)+allowance)*CLIMB_SCALE

var front:=.74
var rear:=.58
var front_z:=3.02
var rear_z:=2.96
var half_gauge:=1.407
var width:=.708
var label:=""
var peak:=0.
var last_force:=0.
var contacts=PackedVector3Array()
var recording:=false
var normal:=0.
var near_ground:=false
var continuous_slope:=false
var heights:=Vector2.ZERO
var middle:=0.
var underside:=.41
# Lower silhouette from tests/track_scan.gd, in model space (+ = forward).
var stations=PackedFloat32Array([-2.96,-2.9,-2.7,-2.5,-2.1,-1.8,0.,1.85,2.,2.2,2.5,2.8,2.95,3.02])
var clearance=PackedFloat32Array([.58,.38,.16,.08,.03,0.,0.,0.,.025,.11,.20,.30,.45,.74])

func setup(g,code:int):
	var belt=g.track_rigs[0].belt.get_aabb()
	front_z=-belt.position.z
	rear_z=belt.end.z
	width=belt.size.x
	half_gauge=absf(belt.get_center().x)
	front=g.tank_mesh.find_child("Sprocket_L",true,false).position.y
	rear=g.tank_mesh.find_child("Idler_L",true,false).position.y
	stations[0]=-rear_z
	stations[-1]=front_z
	clearance[0]=climb_limit(false)
	clearance[-1]=climb_limit(true)
	# Spread the extra reach over the end rollers. A single raised sample
	# otherwise makes a step snap the support plane in just one frame.
	for i in range(1,stations.size()-1):
		var u=stations[i]
		var lead=clearance[-1]-(front_z-u)*1.12
		var trail=clearance[0]-(rear_z+u)*1.12
		clearance[i]=maxf(clearance[i],maxf(lead,trail))
	underside=g.common.underbody
	if code>=21 or g.fork_mode: return
	if code==14:
		label="FALLEN DIVIDER"
	elif code in [1,11,2,12]:
		var step=code in [1,11]
		var angle=20. if code==2 else 37.
		var run=0. if step else 6.5
		var h=(.46 if code==1 else .90) if step else tan(deg_to_rad(angle))*run
		label=("STEP %.2f m"%h if step else "RAMP %.0f deg"%angle)
		add_deck(g,Vector3(0,0,33),6.0,run,5.,h)
	else:
		# Low roadworks plate in the north-west lane, outside the F6 corridor.
		add_deck(g,Vector3(-5.1,0,-30),4.7,1.65,4.2,.39)
	g.kit.flush()

func add_deck(g,origin:Vector3,w:float,run:float,flat:float,h:float,yaw:float=0.,wet:bool=false,apron:float=0.):
	var k=g.kit
	var node=k.root(g,"GradeDeck",origin,yaw)
	var surface="cement"
	if wet:
		surface="wet_concrete"
		var finish=k.paint("cement").duplicate()
		finish.set_shader_parameter("reflectivity",.24)
		finish.set_shader_parameter("tint",Color(.48,.55,.63))
		k.paints[surface]=finish
	var end=2.*run+flat
	var s={"origin":origin,"half":w*.5,"run":run,"end":end,"height":h,"axis":node.basis}
	s.apron=apron
	surfaces.append(s)
	# Keep foot, pedestrian navigation, wheels and loose objects out of the solid.
	var box=node.transform*AABB(Vector3(-w*.5-apron,0,-end),Vector3(w+apron,h,end))
	g.blocks.append(Rect2(box.position.x,box.position.z,box.size.x,box.size.z))
	var body=StaticBody3D.new()
	body.collision_layer=32
	body.collision_mask=g.Shared.FOOT
	node.add_child(body)
	var shape=ConvexPolygonShape3D.new()
	var verts=PackedVector3Array()
	for x in [-w*.5,w*.5]:
		verts.append_array(PackedVector3Array([Vector3(x,0,0),Vector3(x,0,-end),Vector3(x,h,-run),Vector3(x,h,run-end)]))
	if apron>0.:
		# A clipped hip joins the cross slope to street level. All three
		# triangles/trapezoids share their vertices with the collision hull.
		var x=-w*.5
		var a=Vector3(x,0,0)
		var b=Vector3(x,h,-run)
		var c=Vector3(x,h,run-end)
		var d=Vector3(x,0,-end)
		var e=Vector3(x-apron,0,0)
		var f=Vector3(x-apron,0,-end)
		verts.append(e)
		verts.append(f)
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for tri in [[a,b,e],[b,c,f],[f,e,b],[c,d,f]]:
			var normal=(tri[2]-tri[0]).cross(tri[1]-tri[0]).normalized()
			if normal.y<0.:
				tri.reverse()
				normal=-normal
			for v in tri:
				st.set_normal(normal)
				st.set_uv(Vector2(v.x,v.z)*.4)
				st.add_vertex(v)
		var apron_mesh=MeshInstance3D.new()
		apron_mesh.mesh=st.commit()
		apron_mesh.material_override=k.paint(surface)
		node.add_child(apron_mesh)
	shape.points=verts
	shape.margin=.002
	var col=CollisionShape3D.new()
	col.shape=shape
	body.add_child(col)
	# Textured cheek walls, expansion joints and narrow reflective edges.
	k.box(node,Vector3(0,h*.5,-end*.5),Vector3(w,h,flat),surface)
	for side in [-1.,1.]:
		var x=side*(.5*w-.135)
		k.box(node,Vector3(x,h+.005,-end*.5),Vector3(.095,.01,flat),"dfae50")
		for j in 6:
			k.box(node,Vector3(x,h+.012,-run-(j+.5)*flat/6.),Vector3(.10,.008,.33),"292f32")
	for i in range(1,5):
		k.box(node,Vector3(0,h+.003,-run-flat*i/5.),Vector3(w-.42,.005,.022),"484542")
	for side in [1.,-1.]:
		var z=0. if side>0 else -end
		if run==0.:
			for j in 16:
				k.box(node,Vector3(w*((j+.5)/16.-.5),h*.65,z+side*.008),Vector3(.16,h*.36,.014),"e7c14b" if j%2 else "353437",Vector3(0,0,-.42))
			continue
		var a=side*atan2(h,run)
		var length=Vector2(run,h).length()
		var mid=Vector3(0,h*.5,z-side*run*.5)
		var rot=Vector3(a,0,0)
		var up=Vector3.UP.rotated(Vector3.RIGHT,a)
		k.box(node,mid-up*.044,Vector3(w,.088,length),surface,rot)
		for x in [-1.,1.]:
			k.box(node,mid+Vector3.RIGHT*x*(w*.5-.135)+up*.005,Vector3(.095,.01,length),"dfae50",rot)
		var n=ceili(length/.44)
		for j in range(1,n):
			k.box(node,mid+Vector3.BACK.rotated(Vector3.RIGHT,a)*length*(float(j)/n-.5)+up*.003,Vector3(w-.42,.006,.035),"655f55",rot)
		# Continuous triangular end faces, no open gaps below the incline.
		var mesh=SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		for x in [-w*.5,w*.5]:
			var p=Vector3(x,0,z)
			var q=Vector3(x,0,z-side*run)
			var t=q+Vector3.UP*h
			for v in [p,q,t,t,q,p]:
				mesh.set_normal(Vector3.RIGHT*signf(x))
				mesh.add_vertex(v)
		var face=MeshInstance3D.new()
		face.mesh=mesh.commit()
		face.material_override=k.paint("cement")
		node.add_child(face)

# Settled dividers have two very different approaches. Convert only the low
# face into a support while it is loaded. A moving, upright, end-on or inverted
# body stays in the ordinary two-way Jolt push/contact solver.
var riding={}
func dividers(g):
	var t=g.tank.transform
	for b in g.concrete.blocks:
		if b.fixed: continue
		var rb=b.body
		var delta=t.origin-rb.position
		if riding.has(rb):
			var deck=riding[rb]
			var d=deck.axis.transposed()*(t.origin-deck.origin)
			if b.broken or absf(d.x)>deck.half+3.95 or d.z>4. or d.z<-deck.end-4. or not rb.sleeping:
				g.concrete.proxy.remove_collision_exception_with(rb)
				riding.erase(rb)
			else:
				nearby.append(deck)
			continue
		if b.broken or not rb.sleeping or delta.length_squared()>34.: continue
		if absf(rb.basis.z.y)<.91 or absf(rb.basis.x.y)>.045: continue
		var toward=rb.basis.y.slide(Vector3.UP).normalized()
		var axis=Basis.looking_at(-toward,Vector3.UP)
		var offset=axis.transposed()*delta
		if offset.z<3.35 or offset.z>4.5 or absf(t.basis.z.dot(toward))<.78: continue
		var k=0 if rb.basis.z.y<0. else 1
		var low=rb.transform*rb.feet[4-k]
		var bend=rb.transform*rb.feet[5-3*k]
		var high=rb.transform*rb.feet[k]
		var toe=climb_limit(t.basis.z.dot(toward)>0.)
		if low.y>toe or low.y<.05 or high.y<=low.y: continue
		# Require actual tread overlap at the leading edge.
		var p=rb.position+toward*(low-rb.position).dot(toward)
		p.y=0.
		var local=axis.transposed()*(t.origin-p)
		var f=axis.transposed()*t.basis.z
		var dx=local.x-f.x*local.z/f.z
		if absf(absf(dx)-half_gauge/absf(f.z))>b.size.x*.5+width*.44: continue
		var deck={"origin":p,"axis":axis,"half":b.size.x*.5+width*.44,
			"height":high.y,"run":0.,"end":(low-high).dot(toward),
			"low":low.y,"knee":(low-bend).dot(toward),"mid":bend.y}
		if deck.knee<.01 or deck.end-deck.knee<.01: continue
		g.concrete.proxy.add_collision_exception_with(rb)
		riding[rb]=deck
		nearby.append(deck)

func refresh(g):
	nearby.clear()
	dividers(g)
	var p=g.tank.position
	for s in surfaces:
		var d=s.axis.transposed()*(p-s.origin)
		if d.x<s.half+4.3 and d.x>-s.half-4.3-s.get("apron",0.) and d.z<4.3 and d.z>-s.end-4.3: nearby.append(s)
	grip=g.common.track_grip
	near_ground=not nearby.is_empty()
	continuous_slope=near_ground and nearby.size()==1 and nearby[0].run>0.

func altitude(s,p:Vector3)->float:
	var q=s.axis.transposed()*(p-s.origin)
	var apron=s.get("apron",0.)
	if q.x>s.half+.0001 or q.x< -s.half-apron-.0001 or q.z>.0001 or q.z<-s.end-.0001: return 0.
	if s.has("low"):
		if -q.z<s.knee: return lerpf(s.low,s.mid,-q.z/s.knee)
		return lerpf(s.mid,s.height,(-q.z-s.knee)/(s.end-s.knee))
	if s.run==0.: return s.height
	var along=minf(-q.z,q.z+s.end)/s.run
	if apron>0.: along=minf(along,(q.x+s.half+apron)/apron)
	return s.height*clampf(along,0.,1.)

func floor_at(p:Vector3)->float:
	var y=0.
	for s in nearby: y=maxf(y,altitude(s,p))
	return y

# Clip the longitudinal line to each slab, adding exact edge contacts between
# samples. A track cannot step through the high vertical side of an incline.
func rail(p:Vector3,f:Vector3,side:float)->Vector2:
	var points=PackedVector2Array([Vector2(-1.8,0),Vector2(1.85,0)])
	for s in nearby:
		var o=s.axis.transposed()*(p-s.origin)
		var d=s.axis.transposed()*f
		var lo=-rear_z
		var hi=front_z
		var apron=s.get("apron",0.)
		if absf(d.x)<.00001:
			if o.x>s.half or o.x< -s.half-apron: continue
		else:
			var a=(-s.half-apron-o.x)/d.x
			var b=(s.half-o.x)/d.x
			lo=maxf(lo,minf(a,b))
			hi=minf(hi,maxf(a,b))
		if absf(d.z)<.00001:
			if o.z>0. or o.z<-s.end: continue
		else:
			var a=-o.z/d.z
			var b=(-s.end-o.z)/d.z
			lo=maxf(lo,minf(a,b))
			hi=minf(hi,maxf(a,b))
		if lo>hi: continue
		var cuts=PackedFloat32Array([lo,hi])
		if s.has("low") and absf(d.z)>.00001:
			cuts.append(clampf((-s.knee-o.z)/d.z,lo,hi))
		if s.run>0. and absf(d.z)>.00001:
			cuts.append(clampf((-s.run-o.z)/d.z,lo,hi))
			cuts.append(clampf((s.run-s.end-o.z)/d.z,lo,hi))
		if apron>0.:
			# Intersections of the line with the hip and both side facets.
			var height=(o.x+s.half+apron)/apron
			var rate=d.x/apron
			for line in [Vector2(1.,0.),Vector2(-o.z/s.run,-d.z/s.run),Vector2((s.end+o.z)/s.run,d.z/s.run)]:
				if absf(rate-line.y)>.00001: cuts.append(clampf((line.x-height)/(rate-line.y),lo,hi))
		for i in stations.size():
			if stations[i]>lo and stations[i]<hi: cuts.append(stations[i])
		for t in cuts:
			var i=clampi(stations.bsearch(t),1,stations.size()-1)
			var gap=lerpf(clearance[i-1],clearance[i],inverse_lerp(stations[i-1],stations[i],t))
			points.append(Vector2(t,altitude(s,p+f*t)-gap))
	if recording:
		for pt in points: contacts.append(Vector3(side,pt.y,pt.x))
	if points.size()==2: return Vector2.ZERO
	# Minimum supporting line over convex contacts. Search the slope at
	# which the largest forward and rearward support errors agree.
	var low=-.92
	var high=.92
	for i in 12:
		var m=(low+high)*.5
		var ahead=-INF
		var behind=-INF
		for v in points:
			var y=v.y-m*v.x
			if v.x>=0.: ahead=maxf(ahead,y)
			if v.x<=0.: behind=maxf(behind,y)
		if ahead>behind: low=m
		elif ahead<behind: high=m
		elif m>0.: high=m
		else: low=m
	var slope=clampf(0.,low,high)
	var lift=0.
	for v in points: lift=maxf(lift,v.y-slope*v.x)
	return Vector2(lift,slope)

func support(t:Transform3D)->Vector3:
	var x=t.basis.x*half_gauge
	var f=-t.basis.z
	var l=rail(t.origin-x,f,-half_gauge)
	var r=rail(t.origin+x,f,half_gauge)
	var bank=clampf((r.x-l.x)/(2.*half_gauge),-.35,.35)
	var y=maxf(l.x+half_gauge*bank,r.x-half_gauge*bank)
	var pitch=(l.y+r.y)*.5
	var skid=0.
	for s in nearby:
		if s.half>=half_gauge-.1 or s.has("low"): continue
		for z in [-1.7,-.9,0.,.9,1.7]:
			skid=maxf(skid,altitude(s,t.origin+f*z)-underside-z*pitch)
	heights=Vector2(l.x,r.x)
	middle=skid
	y=maxf(y,skid)
	return Vector3(atan(pitch),y,atan(bank))

func sample(g):
	refresh(g)
	blocked=false
	slipping=false
	grade=0.
	plane=Vector3.ZERO
	if not near_ground: return
	var t=g.tank.transform
	if continuous_slope: current(t)
	else: plane=support(t)
	var rails=heights
	var ridge=middle
	# Gravity works against the rise of the centre, including during breakover.
	# Average over a contact patch to avoid a singular load at a sharp corner.
	var step=t.basis.z*.28
	var up=t.translated(-step)
	var down=t.translated(step)
	var dy=(support(up).y if allowed(t,up) else plane.y)-(support(down).y if allowed(t,down) else plane.y)
	grade=atan(dy/.56)
	heights=rails
	middle=ridge
	peak=maxf(peak,plane.y)

func allowed(t:Transform3D,trial:Transform3D)->bool:
	if not near_ground: return true
	for s in nearby:
		for side in [-1.,1.]:
			for u in [-rear_z,-1.8,0.,1.85,front_z]:
				var r=Vector3(side*half_gauge,0,-u)
				var a=altitude(s,t*r)
				var b=altitude(s,trial*r)
				if a>0. or b<=.14: continue
				if s.run>0.:
					var local=s.axis.transposed()*(t*r-s.origin)
					if local.x<=s.half and local.x>=-s.half-s.get("apron",0.): continue
				var toe=climb_limit(u==front_z,.012) if u==front_z or u==-rear_z else .132
				var y=plane.y+tan(plane.x)*u+tan(plane.z)*r.x
				if b>y+toe: return false
	return true

func sweep(t:Transform3D,motion:Vector3)->Vector3:
	if not near_ground or motion.is_zero_approx(): return motion
	if allowed(t,t.translated(motion)): return motion
	blocked=true
	var lo=0.
	var hi=1.
	for i in 10:
		var m=(lo+hi)*.5
		if allowed(t,t.translated(motion*m)): lo=m
		else: hi=m
	return motion*lo

func current(t:Transform3D):
	contacts.clear()
	recording=true
	plane=support(t)
	recording=false

func constrain(motor,prev:Vector3,dt:float):
	# Do not snap the chassis to a different tangent as it passes the crest.
	# The spring rotates about the highest remaining contact while balancing.
	var rate_limit=1.24
	motor.spring.x=move_toward(prev.x,motor.spring.x,dt*rate_limit)
	motor.spring.z=move_toward(prev.z,motor.spring.z,dt*rate_limit)
	motor.rate.x=clampf(motor.rate.x,-rate_limit,rate_limit)
	motor.rate.z=clampf(motor.rate.z,-rate_limit,rate_limit)
	var slope=tan(motor.spring.x)
	var bank=tan(motor.spring.z)
	var floor_y=0.
	for p in contacts:
		floor_y=maxf(floor_y,p.y-slope*p.z-bank*p.x)
	if motor.spring.y<floor_y-.052:
		motor.spring.y=floor_y-.052
		motor.rate.y=maxf(motor.rate.y,0.)

# Low gear adds torque only under grade load. Keep the existing flat-road
# acceleration curve and inertia for steering. Coulomb friction limits both
# drive and braking, even when starting from rest on a steep road.
func advance(g,gas:float,turn:float,brake:bool,dt:float)->float:
	sample(g)
	g.balance.evaluate(g,dt,brake)
	if g.balance.rigid: return 0.
	var v=g.speed
	var motor=g.inertia
	if brake:
		# One solver on both grades and level ground; no dry-road pre-clamp.
		motor.apply_brake(v,dt,g.common)
		return g.balance.resolve(g,v,v,0.,true,dt)
	var previous=motor.drive_force
	var flat=motor.advance(v,g.SPEED,gas,turn,dt,g.balance.base_grip,g.common.lift_off_force)
	if not near_ground or absf(grade)<.0008:
		return g.balance.resolve(g,v,flat,gas,brake,dt)
	var weight=motor.mass_kg*9.81
	normal=weight*cos(grade)
	var gravity=weight*sin(grade)
	var traction=grip*normal
	var drag=.0265*normal+62.*v*v
	var coast=gas==0.
	var request=0.
	if not coast:
		var low_gear=smoothstep(.012,.16,grade*gas)*(1.-smoothstep(1.8,6.2,absf(v)))
		var base=(102000. if gas>0. else 80500.)-23500.*pow(v/(g.SPEED if gas>0 else 4.2),2)
		request=gas*lerpf(maxf(0.,base),g.common.climb_force*(1. if gas>0. else .81),low_gear)
		if v*gas<-.03 and v*grade>0.: request=gas*196000.
	motor.drive_force=move_toward(previous,request,dt*(1100000. if coast or absf(previous)>absf(request) else 620000.))
	if coast: motor.drive_force=0.
	var force=clampf(motor.drive_force,-traction,traction)
	# Hold at rest only if the available static friction can balance gravity.
	if coast:
		var capacity=minf(traction,motor.lift_off(v,g.common.lift_off_force))
		force=clampf(gravity-v*motor.mass_kg/dt,-capacity,capacity)
	slipping=absf(motor.drive_force)>traction or (coast and absf(gravity)>traction)
	var free=v+(force-gravity)*dt/motor.mass_kg
	# Rolling resistance cannot supply friction above the adhesion budget.
	if force*free<0.: drag=minf(drag,maxf(0.,traction-absf(force)))
	var next=move_toward(free,0.,drag*dt/motor.mass_kg)
	next=clampf(next,-4.2,g.SPEED)
	last_force=force
	motor.accel=(next-v)/dt
	motor.load_factor=maxf(motor.load_factor,absf(force)/maxf(1.,g.common.climb_force))
	return g.balance.resolve(g,v,next,gas,brake,dt)
