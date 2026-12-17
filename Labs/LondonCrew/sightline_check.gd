extends "res://squad/verify.gd"
var s
var m
var g
var ok=true
func move_to(p):
	m.p=p
	g.foot.position=s.level.world(p)
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	g.cover.step(g,1.)
	m.draw(s.level,true,.016,false)

func run(game):
	g=game
	get_tree().set_meta("recorded_keys",{})
	s=g.infantry
	await wait_ticks(20)
	press(g,KEY_E)
	await wait_ticks(38)
	press(g,KEY_F3)
	await wait_ticks(24)
	g.set_physics_process(false)
	s.markers.set_process(false)
	for z in s.swarm.units:z.hp=0
	for a in s.squad:a.root.hide()
	m=s.active()
	m.root.show()
	m.aim=true
	s.aim=true
	m.gun().worn=false
	m.gun().condition="전설"
	s.note_time=0.
	m.spread=0.
	var spots=[]
	var remaining={}
	var sampled=0
	var stuck=0
	for p in s.level.nav:
		if "fast" in OS.get_cmdline_user_args() and Vector2(p)!=Vector2(-28.,-11.):continue
		var at=Vector2(p)
		if at.length()>34.:continue
		move_to(at)
		if not g.cover.active:continue
		var missed=0
		var samples=0
		for j in 12:
			var aim=at+Vector2.from_angle(j*TAU/12)*3.
			if not s.level.clear(aim,.2) or not s.level.sight_line(at,aim):continue
			var point=s.level.world(aim)
			var pixel=g.camera.unproject_position(point)
			var goal=s.markers.cursor_contact(pixel,m)
			sampled+=1
			if goal.y>2.2:
				if goal.y>4.5:stuck+=1
				missed+=1
				var cause=str(roundi(goal.y)," ",s.sight_surface(pixel).get("type","none"))
				remaining[cause]=remaining.get(cause,0)+1
			samples+=1
		spots.append([missed,samples,at])
	spots.sort_custom(func(a,b):return a[0]>b[0])
	print("COVER ",spots.size()," worst ",spots.slice(0,5))
	print("REMAIN ",remaining," high=",stuck," sampled=",sampled)
	ok=ok and sampled>0 and stuck==0
	if "cover_only" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	if spots.size()>0:
		move_to(Vector2(-28.,-11.))
		print("HERE ",m.p," cam ",g.camera.global_position)
		await wait_ticks(6)
		s.camera_step(.01)
		s.ui.refresh()
		for c in g.cover.groups:
			if c.mix>0.:print("CUT ",c.root.name," ",c.root.get_instance_id()," ",c.box)
		for j in 12:
			var point=s.level.world(m.p+Vector2.from_angle(j*TAU/12)*3.)
			var pixel=g.camera.unproject_position(point)
			var ray=PhysicsRayQueryParameters3D.create(g.camera.global_position,point,g.HARD|g.WALL|4096)
			ray.exclude=g.surface_hits.ignore_proxy
			var solid=g.get_world_3d().direct_space_state.intersect_ray(ray)
			var goal=s.markers.cursor_contact(pixel,m)
			var selected=s.sight_surface(pixel)
			var stop=s.markers.surface(g.camera.global_position,point)
			var pass_ray=goal.distance_to(point)<.2 and selected and selected.point.distance_to(point)<.2 and solid and stop.y>8.
			ok=ok and pass_ray
			print("PICK ",j," ",goal," physical stop ",stop.y," ",pass_ray)
			s.steer(m,Vector2.ZERO,pixel)
			s.markers.prepare(pixel)
			m.draw(s.level,true,.016,false)
		await wait_ticks(8)
		await shot("cover_probe")
	var seen=[]
	for car in g.crowd.parked:
		var n=car.node
		var skins=g.surface_hits.skins.get(n.get_instance_id(),[])
		var found={}
		for y in [.55,.8,1.,1.15,1.25,1.35]:
			for z in [-1.,-.5,0.,.5,1.]:
				var h=g.surface_hits.vehicle_hit(car,n.to_global(Vector3(4.,y,z)),n.to_global(Vector3(-4.,y,z)))
				var kind=h.get("type","miss")
				found[kind]=found.get(kind,0)+1
		print("CAR ",n.name," ",n.position," ",n.get_meta("crush_type")," ",skins.map(func(a):return a.name)," ",found)
		var kind=n.get_meta("crush_type")
		if ((kind=="saloon" and n.position.z< -28. and n.position.x>0.) or (kind=="suv" and n.position.z<0.)) and kind not in seen:
			seen.append(kind)
			await test_car(car,kind)
	print("SIGHTLINE RESULT ",ok)
	get_tree().quit(0 if ok else 1)

func test_car(car,kind):
	var n=car.node
	var at=n.global_position
	move_to(Vector2(at.x-3.6,at.z+1.7))
	g.camera.fov=22.
	await wait_ticks(7)
	s.camera_step(.01)
	s.ui.refresh()
	var center=g.camera.unproject_position(at+Vector3.UP*.88)
	var hit_count={}
	var targets={}
	for i in range(-205,206,6):
		for j in range(-106,107,6):
			var pos=center+Vector2(i,j)
			var h=s.sight_surface(pos)
			if not h.has("obj") or not n.is_ancestor_of(h.obj):continue
			var impact=s.surface_contact(m,-1,pos,0.)
			var key=h.type+" -> "+impact.get("type","miss")
			hit_count[key]=hit_count.get(key,0)+1
			if not impact.has("obj") or not n.is_ancestor_of(impact.obj):continue
			if not impact.obj.is_visible_in_tree():continue
			if impact.type!=h.type or impact.point.distance_to(h.point)>.08:continue
			if not targets.has(impact.type):targets[impact.type]=[]
			targets[impact.type].append(pos)
	ok=ok and targets.has("body") and targets.has("car_glass")
	print("CHECK ",kind," ",n.position," ",hit_count)
	await shot(kind+"_before")
	for part in targets:
		var arr=targets[part]
		for frac in [.22,.5,.8]:
			var pixel=arr[int(arr.size()*frac)]
			var impact=s.surface_contact(m,-1,pixel,0.)
			s.steer(m,Vector2.ZERO,pixel)
			s.markers.prepare(pixel)
			m.draw(s.level,true,.016,false)
			var count=m.gun().mags[0]
			m.cooldown=0.
			s.shoot(m,-1,pixel)
			var scars=g.surface_hits.surfaces.get(impact.obj.get_instance_id(),[])
			ok=ok and count==m.gun().mags[0]+1 and g.surface_hits.last==part and scars.any(func(a):return a.anchor.distance_to(impact.local)<.29)
			print("SHOT ",part," ",impact.get("type")," ",impact.get("local")," ",g.surface_hits.last)
	s.ui.refresh()
	await wait_ticks(40)
	await shot(kind+"_after")
