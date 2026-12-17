extends RefCounted

const GAP=1.5
const OFFSETS=[Vector2.ZERO,Vector2(2.25,1.45),Vector2(-2.25,1.45),Vector2(0,3.25)]
var heading=Vector2.UP

func update_heading(leader):
	if leader.v.length_squared()>.1:heading=leader.v.normalized()

# Only consider nearby pursuers, even if another member already owns the shot.
func pressure(g,m):
	var force=Vector2.ZERO
	var nearest=INF
	var away=Vector2.ZERO
	for z in g.swarm.units:
		if z.hp<=0 or z.target<0:continue
		var diff=m.p-z.p
		var dist=diff.length()
		if dist>=5. or not g.level.line(m.p,z.p):continue
		if dist<nearest:
			nearest=dist
			away=diff.normalized() if dist>.01 else -m.dir
		force+=diff.normalized()*(5.-dist)
	m.danger=nearest
	m.escape=force.normalized() if force.length()>.2 else away

func retreat(g,m,i):
	var best=-INF
	var result=Vector2.ZERO
	var side=1 if i%2 else -1
	for angle in [0,32,-32,62,-62,90,-90]:
		var ray=m.escape.rotated(deg_to_rad(angle*side))
		var p=m.p+ray*.92
		if g.touches_tank(p) or not g.level.clear(p,.35) or not g.level.line(m.p,p,.32):continue
		var score=ray.dot(m.escape)*2.-.35*p.distance_to(g.active().p)
		for a in g.squad:
			if a!=m and not a.departed:score-=maxf(0.,1.85-p.distance_to(a.p))*5.
		for z in g.swarm.units:
			if z.hp>0:score-=maxf(0.,2.-p.distance_to(z.p))*3.
		if score>best:
			best=score
			result=ray
	return result

func velocity(g,i,m,dt,threat):
	var leader=g.active()
	var guarding=m.post!=""
	var gap=m.p.distance_to(leader.p)
	m.stride-=dt
	var wish=Vector2.ZERO
	if m.danger<5. and gap<8.:
		if m.stride<=0. or m.retreat_dir.dot(m.escape)<-.1:
			m.retreat_dir=retreat(g,m,i)
			m.stride=.74+.065*i
		if m.danger<1.95 or m.stride>.22:
			wish=m.retreat_dir*(2.05 if m.danger<1.95 else 1.53)*m.walk_factor()
	else:
		m.stride=0.
		var offset=m.station if guarding else OFFSETS[posmod(i-g.lead,4)].rotated(heading.angle()+PI/2)
		var dst=leader.p+offset
		# Pull the post in along its own side in narrow spaces. Don't alternate
		# between a flank and the leader whenever a vehicle clips the slot.
		for factor in [1.,.75,.5,.25,0.]:
			dst=leader.p+offset*factor
			if not g.touches_tank(dst) and g.level.clear(dst,.4) and g.level.line(leader.p,dst,.35):break
		var d=dst.distance_to(m.p)
		var hold=gap<4.1 and g.level.line(leader.p,m.p,.3) and (threat or (not guarding and leader.v.length()<.18))
		if not hold and d>(.42 if guarding else .85):
			var rate=minf(d*1.85,1.65 if g.sneaking else 2.38)
			if not g.sneaking and d*1.85>2.38:rate=m.run_speed(d*1.85)
			else:rate*=m.walk_factor()
			wish=g.level.toward(m.p,dst)*rate*smoothstep(.42 if guarding else .85,1.55,d)
	for other in g.squad:
		if other==m or other.departed:continue
		var diff=m.p-other.p
		var d=diff.length()
		if d<1.85 and d>.001:
			var normal=diff/d
			var limit=(1.75-d)*4.
			wish+=normal*maxf(0.,limit-wish.dot(normal))
	var desired=wish.limit_length(m.run_speed())
	# Decouple a one-tick path/repulsion change from the running animation.
	# Brake more quickly at close range, especially when evading a lunge.
	var acceleration=35. if m.danger<1.95 else 19. if m.danger<5. else 11.
	return m.v.move_toward(desired,acceleration*dt)

# Keep the controlled member fixed. Slide only to reachable space, never through walls.
func separate(g):
	for pass_id in 9:
		var changed=false
		for i in g.squad.size():
			var a=g.squad[i]
			if a.hp<=0:continue
			for j in range(i):
				var b=g.squad[j]
				if b.hp<=0:continue
				var diff=a.p-b.p
				if diff.length_squared()>=GAP*GAP:continue
				var axis=diff.normalized() if diff.length_squared()>.00001 else Vector2.RIGHT.rotated(i*2.1)
				var shift=axis*(GAP+.025-diff.length())
				if i!=g.lead:displace(g,a,shift*(1. if j==g.lead else .5))
				if j!=g.lead:displace(g,b,-shift*(1. if i==g.lead else .5))
				changed=true
		if not changed:break

func displace(g,m,delta):
	if m.grabber>=0:return
	if delta.length()>.28:delta=delta.limit_length(.28)
	var p=g.level.slide(m.p,delta)
	if g.touches_tank(p):p=m.p
	# A wall can cancel almost all of the correction. Slide along it instead.
	if (p-m.p).length_squared()<delta.length_squared()*.33:
		var best=(p-m.p).dot(delta)
		for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN,Vector2.UP]:
			var d=direction*delta.length()
			var q=g.level.slide(m.p,d)
			if g.touches_tank(q) or (q-m.p).dot(delta)<=best:continue
			best=(q-m.p).dot(delta)
			p=q
	m.p=p
