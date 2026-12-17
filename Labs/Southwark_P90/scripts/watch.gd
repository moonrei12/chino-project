extends RefCounted
# Signed roles: left, rear, right. Roles are stable between short perception ticks.
var mode=""
var refresh=0.
var rear=null
var lead=-1
var forward=Vector2.UP
var anchor=Vector2.UP
var role={}

func update(g,dt):
	var leader=g.active()
	var next="수색" if g.busy>0 or not g.opened.is_empty() else "이동" if g.aim else ""
	var changed=next!=mode or lead!=g.lead
	if changed:
		lead=g.lead
		mode=next
		rear=null
		refresh=0.
		# The cursor is not a formation command. Lock search cover on entry.
		anchor=leader.dir if mode=="수색" else g.formation.heading
		forward=anchor
	refresh-=dt
	if refresh>0 and rear!=null and rear.hp>0:return
	refresh=.38 if mode=="" else .19
	if mode=="수색":forward=anchor
	else:forward=leader.v.normalized() if leader.v.length_squared()>.1 else g.formation.heading
	var right=forward.orthogonal()*-1.
	var people=[]
	var candidate=null
	var best=INF
	for m in g.squad:
		m.post=""
		if m==leader or m.hp<=0:continue
		people.append(m)
		var depth=(m.p-leader.p).dot(forward)
		if m==rear:depth-=.35
		if depth<best:
			candidate=m
			best=depth
	rear=candidate
	var previous=role
	role={}
	if not rear:return
	people.erase(rear)
	role[rear]=0
	# Don't exchange the flank assignments for a few centimetres of drift.
	people.sort_custom(func(a,b):return a.p.dot(right)+previous.get(a,0)*.22<b.p.dot(right)+previous.get(b,0)*.22)
	for j in people.size():
		var p=people[j]
		role[p]=(-1 if j==0 else 1) if people.size()==2 else (1 if (p.p-leader.p).dot(right)>0 else -1)
	for m in role:
		var side=role[m]
		if not previous.has(m) or previous[m]!=side:
			m.settle=.08+.04*((m.num+side+3)%6)
			m.glance_wait=.35+float((m.num*13+side*3)%11+3)*.09
			m.glance_offset=0.
		if side==0:
			m.post="후방" if mode!="" else ""
			m.watch_dir=-forward
			m.station=-forward*(2.4 if mode=="수색" else 3.1)
		else:
			m.post=("" if mode=="" else ("좌측" if side<0 else "우측"))
			var base=forward.rotated(side*deg_to_rad(86. if mode=="이동" else 60.))
			m.station=base*2.1 if mode=="수색" else right*side*2.1-forward*1.35
			m.watch_dir=opening(g.level,m.p,base,side,mode!="이동")

# Idle glances use local timing, never the global combat or loot random stream.
const GLANCES=[0.,.21,-.10,0.,-.23,.13,0.,-.16,.25]
func orient(m,dt):
	var walking=m.v.length()
	# Let each member finish a step before turning out to cover.
	if walking>.5:m.settle=.08+.045*(m.num%6)
	else:m.settle=maxf(0.,m.settle-dt)
	var guarded=m.post!=""
	var bearing=m.watch_dir if role.has(m) else m.dir
	m.glance_wait-=dt
	if m.glance_wait<=0.:
		m.glance_index+=1
		var index=m.num*5+m.glance_index
		m.glance_wait=1.05+float((index*7)%17)*.094
		m.glance_offset=GLANCES[index%GLANCES.size()]
	var target=bearing.rotated(m.glance_offset)
	if m.danger<5. and not m.escape.is_zero_approx():
		target=-m.escape
	elif not guarded and m.settle>0. and walking<=.5:
		target=m.dir
	elif not guarded and walking>.18:
		# Look into the route while catching up, then ease back into the sector.
		var travel=m.v.normalized()
		var offset=angle_difference(travel.angle(),bearing.angle())
		# Near 180 degrees, a tiny path correction must not switch shoulders.
		if m==rear and absf(offset)>2.4:
			offset=absf(offset)*(1. if m.num%2 else -1.)
		var look=clampf(offset,-.76,.76)
		var weight=1.-smoothstep(1.5,4.,walking)
		target=travel.rotated(lerpf(offset+m.glance_offset,(look+.6*m.glance_offset)*weight,smoothstep(.18,1.15,walking)))
	var delta=angle_difference(m.dir.angle(),target.angle())
	var pace=3.15+.23*(m.num%5)
	if guarded:pace+=1.65
	if m.danger<5.:pace=8.5
	var wanted=clampf(delta*6.,-pace,pace)
	m.turn_rate=move_toward(m.turn_rate,wanted,dt*(pace*5.))
	var step=m.turn_rate*dt
	if absf(step)>absf(delta) and step*delta>=0.:
		step=delta
		m.turn_rate=0.
	m.dir=m.dir.rotated(step).normalized() if not m.dir.is_zero_approx() else target

# Compare open sight lines with adjacent blocked rays, favouring openings near corners.
func opening(level,p,base,side,search):
	var best=-INF
	var pick=base
	for angle in [-46,-30,-15,0,15,30,46]:
		if search and abs(angle)>15:continue
		var ray=base.rotated(deg_to_rad(angle*side))
		var score=-absf(angle)*.026
		for distance in [1.5,3.,5.,8.]:
			if not level.sight_line(p,p+ray*distance):break
			score+=1.
			if distance==5.:
				for sign_dir in [-1,1]:
					if not level.sight_line(p,p+ray.rotated(sign_dir*.36)*distance):score+=.8
		if score>best:
			pick=ray
			best=score
	return pick
