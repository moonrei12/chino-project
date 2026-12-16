extends RefCounted
# Sandbox damage state, separate from propulsion and contact queries.
var hp:float
var maximum:float
var disabled=false
var blink=0.
var reason=""
var hits=0
var street_items=[]
var wreck_fx:Node3D

func setup(g):
	maximum=g.common.hull_hp
	hp=maximum
	for p in g.props:
		if p.kind in ["car","bus"]: continue
		g.matter.register_prop(g,p)
		street_items.append(p)

func damage(g,value:float,why:String):
	if g.bench or disabled or value<=0.: return
	hp=maxf(0.,hp-value)
	hits+=1
	blink=.48
	reason=why
	if hp>.001: return
	hp=0.
	disabled=true
	g.speed=0.
	g.signed_travel=0.
	g.measured=0.
	g.inertia.arrest()
	g.pending_fire=false
	g.pending_mount=false
	g.stop_normal=Vector3.ZERO
	for beam in g.lights: beam.hide()
	wreck_fx=Node3D.new()
	g.tank.add_child(wreck_fx)
	g.street._plume(wreck_fx,Vector3(.48,1.85,1.66))

func step(g,dt:float):
	blink=maxf(0.,blink-dt)
	if disabled or g.bench: return
	for item in g.crowd.parked:
		if not item.destroyed or item.flare==null: continue
		var q=g.tank.to_local(item.flare.global_position)
		var gap=Vector2(maxf(0.,absf(q.x)-g.common.half_size().x),maxf(0.,absf(q.z)-g.common.half_size().y)).length()
		if gap<1.25:
			damage(g,g.common.fire_dps*(1.-gap/1.25)*dt,"FIRE")
			return

func impact(g,v:float,after:float):
	var loss=maxf(0.,v*v-after*after)
	if loss<9.: return
	damage(g,g.common.impact_damage*clampf((loss-9.)/91.,0.,1.),"IMPACT")

func prop(g,p,amount:float,dir:Vector3,rate:float,airborne:bool=false)->bool:
	if p.hit or not p.has("hp"): return false
	p.hp=maxf(0.,p.hp-amount)
	if p.hp>0.: return false
	if dir.length_squared()<.001: dir=Vector3.RIGHT
	dir=dir.normalized()
	for l in p.node.find_children("*","Light3D",true,false): l.hide()
	if p.has("heavy_id"):
		var block=g.concrete.blocks[p.heavy_id]
		g.concrete.hit(g,block.body,2,block.body.position,true)
		return true
	g.matter.break_prop(g,p,dir,rate,airborne)
	return true

func area(g,h:Dictionary):
	g.bits.area(g,h)
	var a=h.point-h.dir*.08
	var local=g.tank.to_local(h.point)
	var box=g.common.half_size()
	var distance=Vector2(maxf(0.,absf(local.x)-box.x),maxf(0.,absf(local.z)-box.y)).length()
	if distance<=g.blast.OUTER and g.flights.ray(a,g.tank.position+Vector3.UP).is_empty():
		damage(g,g.common.self_damage*g.blast.roll(distance),"BLAST")
	for p in street_items:
		if p.ash or p.has("heavy_id") or not p.node.visible:continue
		if p.hit and p.spec.burn<=0 and p.spec.mode not in ["fold","bend"]:continue
		var d=p.node.position-h.point
		d.y=0.
		var v=d.rotated(Vector3.UP,-p.yaw)
		var r=Vector2(maxf(absf(v.x)-p.width,0.),maxf(absf(v.z)-p.length,0.)).length()
		if r>g.blast.OUTER: continue
		if not g.matter.reachable(g,p,a,p.node.position+Vector3.UP*.8): continue
		var amount=g.blast.roll(r)
		if amount>0.:
			if r<=3.2: g.matter.ignite(g,p)
			if p.kind=="tree" and p.hit and amount>=p.max_hp:p.shattered=true
			var rate:float=g.blast.strength(amount)*9.9
			var away:Vector3=d.normalized() if d.length_squared()>.01 else h.dir.slide(Vector3.UP).normalized()
			if not prop(g,p,amount,away,rate,true) and rate>.01:
				g.matter.shift(g,p,away,rate)
