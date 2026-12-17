extends Node3D
const WALK=preload("res://assets/people/walk.res")
var g
var level
var units=[]
var mesh=MultiMesh.new()
var batch=MultiMeshInstance3D.new()
var sight_tests=0
var alerts=0
var heard=0
var config
var runner_profile
const RUNNER_SPOTS=[Vector2(-.7,-37),Vector2(-1.6,-65),Vector2(5.8,-129),Vector2(2.8,-179)]
const CUE=.35
const FLIGHT=.32
const LEAP_SPEED=8.5
const CONTACT=.76
const HOLD_DAMAGE=2
var present=true
# Keep street and stairs clear. Each group is an initial placement, not a respawn quota.
const STAFF=[[-10,-16],[-7.4,-18.5],[.45,-23]]
const TICKET=[[-9.8,-3.4],[-6.1,-7.7],[-7.1,-4.],[6.8,-5.7],[10.2,-4.]]
const BLUE=[[-4.8,-32],[4.4,-33],[-.7,-37],[5,-39],[-3.7,-42]]
const PLATFORM=[[6,-62],[-6.8,-57],[-1.6,-65],[.2,-74],[-6.9,-80],[6.8,-87]]
const NORTH=[[1.2,-109],[-7,-124],[5.8,-129],[.8,-134],[-3.1,-141],[7.4,-145],[-1.6,-158],[2.8,-179],[-2.,-190]]
const SPAWNS=STAFF+TICKET+BLUE+PLATFORM+NORTH
const BASE_PERCENT=14
var buckets={}
var visible_units=[]
func cell(p):
	return Vector2i(floori(p.x/2.),floori(p.y/2.))
func update_visibility():
	for i in units.size():
		var z=units[i]
		var show_unit=g.mounted or g.active().grabber==i or g.visible_from(g.active(),z.p)
		if show_unit!=visible_units[i]:
			visible_units[i]=show_unit
			draw(i,z,0.)
func build(game):
	g=game
	level=g.level
	var profiles=g.read("combat_senses_trial").profiles
	config=profiles.walker
	runner_profile=profiles.runner
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_custom_data=true
	mesh.use_colors=true
	mesh.mesh=WALK
	batch.multimesh=mesh
	add_child(batch)
	repopulate(g.density,g.runner_percent)

# Reuse the original route as anchors. Keep the stairs and street clear,
# and stay away from the squad when applying a new trial mid-run.
func valid_spot(p,positions):
	if p.y> -1.6 or (p.y< -45.6 and p.y> -54.4) or absf(p.x)>11.4:return false
	if not g.mounted and g.near_party(p,4.):return false
	for other in positions:
		if p.distance_squared_to(other)<1.:return false
	return level.clear(p,.36)

func layout(multiplier):
	if g.london:return level.positions(SPAWNS.size()*multiplier)
	var points=[]
	for layer in multiplier:
		for pair in SPAWNS:
			var origin=Vector2(pair[0],pair[1])
			if valid_spot(origin,points):
				points.append(origin)
				continue
			var found=false
			for ring in range(1,7):
				for n in 12:
					var angle=TAU*n/12.+layer*2.4+ring*.41
					var p=origin+Vector2.from_angle(angle)*(1.22*ring)
					if valid_spot(p,points) and level.line(origin,p,.32):
						points.append(p)
						found=true
						break
				if found:break
			if not found:
				var nearest=INF
				var fallback=Vector2.INF
				for cell_pos in level.nav:
					var p=Vector2(cell_pos)
					var dist=p.distance_squared_to(origin)
					if dist<nearest and valid_spot(p,points):
						fallback=p
						nearest=dist
				if not fallback.is_finite():return []
				points.append(fallback)
	return points

func repopulate(multiplier,percent):
	if multiplier<1 or multiplier>5 or percent<0 or percent>100:return false
	var points=layout(multiplier)
	if points.is_empty():return false
	var total=points.size()
	var runner_count=roundi(total*percent/100.)
	var preferred=[]
	var extra=[]
	for i in total:
		var base=SPAWNS[i%SPAWNS.size()]
		if Vector2(base[0],base[1]) in RUNNER_SPOTS:preferred.append(i)
		else:extra.append(i)
	var order_rng=RandomNumberGenerator.new()
	order_rng.seed=659
	for group in [preferred,extra]:
		for i in range(group.size()-1,0,-1):
			var j=order_rng.randi_range(0,i)
			var tmp=group[i]
			group[i]=group[j]
			group[j]=tmp
	var chosen=(preferred+extra).slice(0,runner_count)
	for m in g.squad:
		m.grabber=-1
		m.focus=null
		m.check=0.
	g.last_shot=-1
	for m in g.squad:m.tag.offset=Vector2.ZERO
	g.ui.stealth_offer=[]
	units.clear()
	buckets.clear()
	mesh.instance_count=total
	visible_units.resize(total)
	visible_units.fill(true)
	var rng=RandomNumberGenerator.new()
	rng.seed=3331
	for p in points:
		var i=units.size()
		units.append({claimed_by=-1,claim_until=0.,alarm=0.,alarm_cd=0.,p=p,home=p,face=Vector2.from_angle(rng.randf()*TAU),goal=p,hp=100,state="idle",
			wait=0.,phase=rng.randf(),speed=rng.randf_range(.87,1.12),turn=rng.randf_range(3.1,6.),
			size=rng.randf_range(.92,1.05),next=(i%SPAWNS.size())*.015,target=-1,memory=0.,wind=-1.,cool=0.,stun=0.,
			pain=0.,drift=Vector2.ZERO,recent=0.,strength=0.,last=p,room=-1,count=0,death=0.,seen=-1,notice=0.,last_check=0.})
		var runner=i in chosen
		units[i].merge({runner=runner,attack="",timer=0.,hold_time=0.,jump_dir=Vector2.ZERO})
		mesh.set_instance_color(i,Color("ff694c") if runner else [Color("d0c3ba"),Color("9fc6eb"),Color("efa287"),Color("a5cdaf")][i%4])
		draw(i,units[i],0.)
	if not g.mounted:update_visibility()
	return true

func noise(p,radius,direct=true,room=-1):
	if not present:return
	for z in units:
		if z.hp<=0 or z.state=="chase":continue
		var profile=runner_profile if z.runner else config
		var r=minf(radius*profile.hearing_multiplier,profile.hearing_cap_m)
		var dist=z.p.distance_to(p)
		if r<=0 or dist>r:continue
		var reach=r if level.line(p,z.p) else r*.5
		if dist>reach:continue
		if z.runner:
			# Only turn to investigate. A runner commits after seeing a target.
			z.goal=p
			z.state="listen"
			z.wait=1.25
			z.next=minf(z.next,.08)
			heard+=1
			continue
		var score=(1.-dist/reach)*(1.25 if direct else 1.)
		if z.recent>0 and score<z.strength*.65 and room!=z.room:continue
		var repeat=z.recent>0 and z.room==room and direct
		z.count=z.count+1 if repeat else 1
		z.recent=4.
		z.room=room
		z.strength=score
		z.last=p
		z.goal=p
		heard+=1
		if room>=0 and z.count==1 and z.state=="idle":
			z.state="listen"
			z.wait=2.4
		else:
			z.state="search"
			z.memory=7.
		z.next=minf(z.next,.08)

func scan(z,dt):
	if z.attack!="":return
	var profile=runner_profile if z.runner else config
	var target=-1
	var best=INF
	var moving="still"
	var options=[g.tank_pos] if g.mounted else g.squad
	for j in options.size():
		if not g.mounted and options[j].hp<=0:continue
		var p=g.tank_pos if g.mounted else options[j].p
		var d=z.p.distance_squared_to(p)
		var known=z.target==j
		var torch=not g.mounted and options[j].flashlight
		var limit=16. if known or g.mounted else 8. if torch and g.sneaking else maxf(13.,profile.sight_m) if torch else 3. if g.sneaking else profile.sight_m
		if d>limit*limit or d>=best:continue
		if not known:
			# A close target must still be in view unless the bodies touch.
			var contact=.6 if not g.mounted else 1.5
			if d>contact*contact and z.face.dot(z.p.direction_to(p))<cos(deg_to_rad(profile.full_fov_deg*.5)):continue
		sight_tests+=1
		if not level.sight_line(z.p,p):continue
		target=j
		best=d
		if not g.mounted:
			var speed=options[j].v.length()
			moving="run" if speed>3. or torch else "walk" if speed>.2 else "still"
		if known:break
	if target>=0:
		if z.seen!=target:
			z.seen=target
			z.notice=0.
		z.notice+=minf(.24,dt)
		if best<2.25 or z.target==target or z.notice>=profile.recognition_s[moving]:
			if z.state!="chase":
				alerts+=1
				if not g.mounted and z.alarm_cd<=0.:
					z.alarm=1.45
					z.alarm_cd=3.5
					g.feedback.spotted(level.world(z.p,1.6))
			z.state="chase"
			z.target=target
			z.goal=g.tank_pos if g.mounted else options[target].p
			z.memory=3.5
	else:
		z.seen=-1
		z.notice=0.
		if z.state=="chase":
			z.target=-1
			z.state="search"
			z.wind=-1.

func release_runner(i,delay=.62):
	var z=units[i]
	if z.attack=="hold" and z.target>=0:
		var m=g.squad[z.target]
		if m.grabber==i:m.grabber=-1
	z.attack=""
	z.timer=0.
	z.hold_time=0.
	z.wind=-1.
	z.cool=1.65
	z.stun=maxf(z.stun,delay)
	z.next=0.

func start_pounce(z,m):
	z.attack="cue"
	z.timer=CUE
	z.jump_dir=z.p.direction_to(m.p)
	if z.jump_dir.is_zero_approx():z.jump_dir=z.face
	z.face=z.jump_dir
	z.drift=Vector2.ZERO

func advance_runner(i,z,dt):
	if g.mounted or z.target<0 or z.stun>0.:
		release_runner(i)
		return
	var m=g.squad[z.target]
	if m.hp<=0 or m.departed:
		release_runner(i)
		return
	if z.attack=="hold":
		if m.grabber!=i or m.p.distance_to(z.p)>1.1 or not level.line(z.p,m.p):
			release_runner(i)
			return
		z.hold_time+=dt
		if m!=g.active() and z.hold_time>=.45-.000001 and m.energy>=g.SHOVE_COST:
			g.break_hold(m)
			return
		z.timer+=dt
		while z.timer>=1.-.000001 and z.attack=="hold":
			z.timer-=1.
			m.hp=maxi(0,m.hp-HOLD_DAMAGE)
			m.blink=.32
			g.feedback.hurt(m,level.world(m.p,1.),m.hp<=0)
			if m.hp<=0:g.resolve_down(m,false)
		return
	if z.attack=="cue":
		z.timer-=dt
		if z.timer<=0.:
			z.attack="leap"
			z.timer=FLIGHT
		return
	# Fixed heading and short swept steps make dodging possible even at low FPS.
	var remaining=LEAP_SPEED*minf(dt,z.timer)
	z.timer-=dt
	while remaining>0.:
		var d=minf(remaining,.10)
		remaining-=d
		var dest=z.p+z.jump_dir*d
		if not level.clear(dest,.32) or g.touches_tank(dest):
			release_runner(i,.78)
			return
		z.p=dest
		if z.p.distance_squared_to(m.p)<=CONTACT*CONTACT and level.line(z.p,m.p):
			if m.grabber>=0:
				release_runner(i)
				return
			z.attack="hold"
			z.timer=0.
			z.hold_time=0.
			z.face=z.jump_dir
			g.grab(m,i)
			return
	if z.timer<=0.:release_runner(i)

func damage(i,value,push):
	var z=units[i]
	if z.hp<=0:return
	z.hp=maxi(0,z.hp-value)
	if z.attack!="" and (value==0 or z.hp<=0):release_runner(i)
	z.drift=push
	z.pain=.16
	if value==0:
		z.stun=.68
		z.wind=-1.
	if z.hp<=0:
		z.target=-1
		z.state="dead"
		g.kills+=1

func step(dt):
	if not present:return
	buckets.clear()
	for unit in units:
		if unit.hp<=0:continue
		var key=cell(unit.p)
		if not buckets.has(key):buckets[key]=[]
		buckets[key].append(unit)
	for i in units.size():
		var z=units[i]
		z.pain=maxf(0.,z.pain-dt)
		z.alarm=maxf(0.,z.alarm-dt)
		z.alarm_cd=maxf(0.,z.alarm_cd-dt)
		if z.hp<=0:
			if z.death<2.:
				z.death+=dt
				z.p=level.slide(z.p,z.drift*dt)
				z.drift=z.drift.move_toward(Vector2.ZERO,dt*9.)
				draw(i,z,dt)
			continue
		z.stun=maxf(0.,z.stun-dt)
		z.next-=dt
		z.last_check+=dt
		z.cool-=dt
		z.wait-=dt
		z.recent-=dt
		if z.attack!="":
			advance_runner(i,z,dt)
			draw(i,z,dt)
			continue
		if z.next<=0.:
			var near=g.tank_pos.distance_squared_to(z.p)<400 if g.mounted else g.near_party(z.p,18.)
			if near or z.state=="chase":scan(z,z.last_check)
			z.last_check=0.
			z.next=(.105 if z.state=="chase" else .21 if z.state!="idle" else .39 if near else .78)+.009*(i%6)
		if z.state=="search":
			z.memory-=dt
			if z.memory<=0:
				z.state="idle"
				z.wait=1.
				z.goal=z.p
		if z.state=="listen" and z.wait<=0:
			z.state="idle"
			z.goal=z.p
		if z.state=="idle" and z.wait<=0:
			z.wait=randf_range(2.5,5.)
			var dst=z.home+Vector2.from_angle(randf()*TAU)*randf_range(.6,2.)
			if level.clear(dst,.36) and level.line(z.p,dst,.31):z.goal=dst
		var old=z.p
		var distance=z.p.distance_to(z.goal)
		var wish=Vector2.ZERO
		if distance>.25 and z.state!="listen" and z.stun<=0:
			wish=level.toward(z.p,z.goal)
		if z.state=="listen":z.face=z.face.slerp(z.p.direction_to(z.goal),minf(1.,dt*4.))
		if z.state=="chase" and not g.mounted and z.target>=0 and z.stun<=0:
			var m=g.squad[z.target]
			if z.runner:
				var gap=z.p.distance_to(m.p)
				if gap<=2.85 and z.cool<=0. and m.hp>0 and m.grabber<0 and level.line(z.p,m.p,.12) and (gap<.8 or z.face.dot(z.p.direction_to(m.p))>.85):
					start_pounce(z,m)
					draw(i,z,dt)
					continue
				if gap<1.05:wish=Vector2.ZERO
			elif z.wind>=0.:
				z.wind-=dt
				wish=Vector2.ZERO
				if z.wind<0:
					if m.hp>0 and m.p.distance_to(z.p)<1.25 and z.face.dot(z.p.direction_to(m.p))>.25 and level.line(z.p,m.p):
						g.hurt(m)
					z.cool=.86
			elif distance<1.07:
				wish=Vector2.ZERO
				if z.cool<=0:
					z.face=z.p.direction_to(m.p)
					z.wind=.32+.04*(i%4)
		if wish.length_squared()>.01:
			var turn=deg_to_rad(runner_profile.sprint.turn_deg_per_s) if z.runner and z.state=="chase" else z.turn
			z.face=Vector2.from_angle(rotate_toward(z.face.angle(),wish.angle(),dt*turn))
		var repel=Vector2.ZERO
		var bin_id=cell(z.p)
		for dx in range(-1,2):
			for dy in range(-1,2):
				var key=bin_id+Vector2i(dx,dy)
				if not buckets.has(key):continue
				for other in buckets[key]:
					var d=z.p-other.p
					if d.length_squared()<.76:repel+=d.normalized()*(.88-d.length())*5.5
		var speed=(runner_profile.chase_speed_mps if z.runner else config.chase_speed_mps) if z.state=="chase" else 1.4 if z.state=="search" else .6
		var move=z.face*wish.length()*speed*z.speed*maxf(0.,z.face.dot(wish))
		z.p=level.slide(z.p,(move+repel+z.drift)*dt)
		z.drift=z.drift.move_toward(Vector2.ZERO,dt*11.)
		if g.touches_tank(z.p):
			if g.mounted and absf(g.tank_speed)>1.5:
				damage(i,100,Vector2.UP)
				g.crush()
			else:z.p=g.outside_tank(z.p)
		z.phase+=z.p.distance_to(old)*(.52 if z.runner and z.state=="chase" else .71)
		draw(i,z,dt)

func draw(i,z,_dt):
	if not visible_units[i]:
		mesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(0,-100,0)))
		return
	var b=Basis(Vector3.UP,atan2(z.face.x,z.face.y))
	var lift=0.
	if z.hp<=0:b=b*Basis(Vector3.RIGHT,minf(1.54,z.death*5.))
	elif z.stun>0:b=b*Basis(Vector3.RIGHT,-.43)
	elif z.attack=="cue":b=b*Basis(Vector3.RIGHT,-.33*(1.-z.timer/CUE))
	elif z.attack=="leap":
		lift=.34*sin(PI*z.timer/FLIGHT)
		b=b*Basis(Vector3.RIGHT,.64)
	elif z.attack=="hold":
		b=b*Basis(Vector3.RIGHT,.42+.065*sin(z.hold_time*10.))
	elif z.wind>=0.:b=b*Basis(Vector3.RIGHT,.35-z.wind*1.2)
	elif z.pain>0:b=b*Basis(Vector3.RIGHT,-.19)
	elif z.runner and z.state=="chase":b=b*Basis(Vector3.RIGHT,.16)
	var s=z.size if z.death<1.98 else .0001
	var at=level.world(z.p,.09 if z.hp<=0 else lift)
	mesh.set_instance_transform(i,Transform3D(b.scaled_local(Vector3.ONE*s),at))
	mesh.set_instance_custom_data(i,Color(z.phase,.34+.027*(i%8),0))
