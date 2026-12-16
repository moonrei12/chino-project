extends RefCounted
# H-mode supply. Prefer free slots; never recycle an active skin or a visible walker.
const MIN_VIEW=50
const BUFFER=57
const TARGET=60
var enabled:=true
var supplied:=0
var checks:=0
var cursor:=0
var steady:=false
var rng:=RandomNumberGenerator.new()

func _init():
	rng.randomize()

func candidate(g,w,screen:Vector2,focus:Vector3,occupied:Array,n:int)->Vector3:
	var t:=rng.randf_range(.065,.935)
	var edge:=rng.randf_range(.045,.11 if n<42 else (.27 if n<180 else .44))
	var uv:Vector2=[Vector2(t,edge),Vector2(edge,t),Vector2(1.-edge,t),Vector2(t,1.-edge)][n%4]
	var camera:Camera3D=g.camera
	# A wide camera facing the end of the road may see mostly building roofs.
	# On repeated misses sample the road itself, still requiring a visible walker.
	if n>=180 and n%2==0:
		var along:=rng.randf_range(8.,32.)*(1. if n%4==0 else -1.)
		var lane:=Vector3(rng.randf_range(-8.,8.),.91,focus.z+along)
		if not camera.is_position_in_frustum(lane):return Vector3.INF
		uv=camera.unproject_position(lane)/screen
	var ro:=camera.project_ray_origin(uv*screen)
	var ray:=camera.project_ray_normal(uv*screen)
	if ray.y>-.12:return Vector3.INF
	var p:=ro+ray*((.91-ro.y)/ray.y)
	p.y=0.
	if absf(p.x)>48.4 or absf(p.z)>g.ROAD_Z-1.6 or p.distance_squared_to(focus)<49.:return Vector3.INF
	if absf(p.x)>8.45 and absf(p.z)>6.5:return Vector3.INF
	var k=g.crowd.index(g.crowd.cell(p))
	if g.crowd.blocked[k] or g.crowd.field[k]<0:return Vector3.INF
	if not g.crowd.keep_clear(p,g.tank,false).is_equal_approx(p):return Vector3.INF
	if not g.crowd.dividers.resolve(p).is_equal_approx(p):return Vector3.INF
	for q in occupied:
		if p.distance_squared_to(q)<.9:return Vector3.INF
	for i in g.crowd.COUNT:
		if g.crowd.alive[i] and p.distance_squared_to(g.crowd.pos[i])<.9:return Vector3.INF
	if not g.flights.ray(p+Vector3.UP,ro).is_empty():return Vector3.INF
	return p

func step(g,w,focus:Vector3):
	if not enabled or g.bench or not g.crowd.enabled or g.inspect_side or g.on_foot:return
	# After the opening, withdraw only slots which have already left the view.
	# This prevents a second wave returning from behind the camera.
	checks+=1
	var occupied=[]
	var spare=[]
	var distant=[]
	for i in w.capacity:
		if w.down[i]>0.:
			spare.append(i)
		elif g.camera.is_position_in_frustum(w.pos[i]+Vector3.UP):
			occupied.append(w.pos[i])
			if occupied.size()>TARGET:return
		elif g.road600 or w.pos[i].distance_squared_to(focus)>256.:
			distant.append(i)
	steady=true
	if g.road600:
		for i:int in distant:
			w.down[i]=3.
			w.remaining-=1
			w.people.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3.DOWN*30.))
			w.people.reset_instance_physics_interpolation(i)
			spare.append(i)
		distant.clear()
	if occupied.size()>MIN_VIEW+4:return
	var busy={}
	for z in g.flights.flying:
		if z.skin_id>=g.crowd.COUNT:busy[z.skin_id-g.crowd.COUNT]=true
	var budget:=BUFFER-occupied.size()
	var screen:Vector2=g.get_viewport().get_visible_rect().size
	var attempts:=mini(1200,128+budget*20)
	for n in attempts:
		if budget<=0:break
		while not spare.is_empty() and busy.has(spare.back()):spare.pop_back()
		if spare.is_empty() and distant.is_empty():break
		var p:=candidate(g,w,screen,focus,occupied,n+cursor)
		if not p.is_finite():continue
		var i:int=distant.pop_back() if spare.is_empty() else spare.pop_back()
		if w.down[i]>0.:w.remaining+=1
		w.down[i]=0.
		w.harm.hp[i]=100.
		w.harm.time[i]=0.
		w.harm.duration[i]=0.
		w.pos[i]=p
		w.facing[i]=atan2(focus.x-p.x,focus.z-p.z)
		w.phase[i]=rng.randf()
		w.velocity[i]=Vector3.ZERO
		w.speed[i]=Vector3.ZERO
		w.people.set_instance_transform(i,Transform3D(Basis(Vector3.UP,w.facing[i]),p))
		w.people.set_instance_custom_data(i,Color(w.phase[i],.31+.027*(i%8),0))
		w.people.reset_instance_physics_interpolation(i)
		occupied.append(p)
		budget-=1
		supplied+=1
	cursor=(cursor+1)%4