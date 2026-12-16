extends RefCounted
# Keep litter in its original GPU batches. Only disturbed slots need integration.
const DB=preload("res://scripts/prop_catalog.json")
const CELL=4.
const GUST_RANGE=5.8
var cells={}
var active={}
var items=[]
var organic=[]
var last_gust={}
var touches=0
var waves=0

func key(at:Vector3):
	return Vector2i(floori(at.x/CELL),floori(at.z/CELL))

func setup(groups):
	for id in groups:
		var kg=DB.data.items[id].kg
		for part in groups[id].get_children():
			var mm=part.multimesh
			for i in mm.instance_count:
				register(items,mm,i,id,kg,id in ["Drain","Grate","Tactile"])

func register(group,mm,i,id,kg,fixed,pose=null):
	if pose==null:pose=mm.get_instance_transform(i)
	var f={"slot":i,"mm":mm,"uid":items.size()+organic.size(),"id":id,"kg":kg,"pose":pose,"at":pose.origin,"fixed":fixed,"cell":key(pose.origin),"v":Vector3.ZERO,"spin":0.,"yaw":0.,"squash":1.,"floor":pose.origin.y,"hit":false,"pressed":false,"damage":0.,"wind":false}
	group.append(f)
	cells.get_or_add(f.cell,[]).append(f)

# Visual displacement only. Keep damage, collision and crowd state unchanged.
func gust(g,p:Vector3):
	last_gust={}
	for f in nearby(p,GUST_RANGE):
		if f.fixed or f.kg>.75:continue
		var d=f.at-p
		d.y=0.
		var r=d.length()
		if r>=GUST_RANGE:continue
		if not g.flights.ray(p,f.at+Vector3.UP*.1).is_empty():continue
		var jitter=sin(f.uid*2.79+p.x*.67+p.z*.79)
		var speed=(1.-smoothstep(1.2,GUST_RANGE,r))*(6.8+1.25*jitter)/(1.+4.6*sqrt(f.kg))
		if speed<.25:continue
		var dir=(d.normalized() if r>.01 else Vector3.RIGHT).rotated(Vector3.UP,.34*jitter)
		f.v=(f.v*.42+speed*(dir+Vector3.UP*(.54+.24*absf(jitter)))).limit_length(8.)
		f.spin=(4.+speed)*jitter
		f.wind=true
		active[f.uid]=f
		last_gust[f.id]=last_gust.get(f.id,0)+1

func nearby(at:Vector3,dist:float):
	var a=key(at-Vector3.ONE*dist)
	var b=key(at+Vector3.ONE*dist)
	var result=[]
	for x in range(a.x,b.x+1):
		for z in range(a.y,b.y+1):
			var bin=cells.get(Vector2i(x,z))
			if bin:result.append_array(bin)
	return result

func affect(f,dir:Vector3,rate:float,wave:bool):
	var weight=sqrt(f.kg)
	var level=clampf(rate/(3.2+weight),.05,1.)
	f.damage=minf(1.,f.damage+level)
	if wave:waves+=1
	else:
		touches+=1
		f.pressed=true
	if f.fixed:
		# Recessed iron and paving do not detach.
		f.at.y=f.floor-.003*f.damage
		if f.mm.use_colors:
			f.mm.set_instance_color(f.slot,f.mm.get_instance_color(f.slot).darkened(.21*level))
		f.mm.set_instance_transform(f.slot,Transform3D(f.pose.basis,f.at))
		f.hit=true
		return
	var angle=sin(f.uid*7.135+rate)
	var speed=minf(7.2,rate/(1.1+weight))*(.79+.19*angle)
	var up=(.27+.33*absf(angle))*speed if wave else .13*speed
	f.v=dir.rotated(Vector3.UP,.51*angle)*speed+Vector3.UP*up
	f.spin=angle*(3.+speed)
	f.squash=minf(f.squash,lerpf(1.,.16 if f.id in ["Fruit","Can"] else .54,f.damage))
	f.hit=true
	active[f.uid]=f

func sweep(g,pos:Vector3,travel:Vector3,angle:float):
	var dir=travel.normalized()
	var rate=maxf(g.measured,absf(angle)*135.)
	var mid=pos+travel*.5
	var inv=g.tank.basis.transposed()
	for f in nearby(mid,4.):
		if f.pressed or f.at.y>.45:continue
		var q=inv*(f.at-mid)
		if absf(q.x)>1.86 or absf(q.z)>3.+travel.length()*.5:continue
		var side=g.tank.basis.x*signf(q.x)
		affect(f,(side*.72+dir*.28).normalized(),maxf(2.,rate*.38),false)

func area(g,h):
	var a=h.point-h.dir*.08
	for f in nearby(h.point,g.blast.OUTER):
		var d=f.at-h.point
		d.y=0.
		var r=d.length()
		if r>=g.blast.OUTER:continue
		if not g.flights.ray(a,f.at+Vector3.UP*.14).is_empty():continue
		affect(f,d.normalized() if r>.01 else Vector3.RIGHT,9.*g.blast.strength(g.blast.damage(r)),true)

func step(dt,g=null):
	if not active:return
	for id in active.keys():
		var f=active[id]
		f.v.y-=9.81*dt
		var flutter=f.id in ["Leaf","Sheet","ParcelWrap"]
		if f.wind and flutter:
			f.v*=exp(-1.6*dt)
			f.v.y=maxf(f.v.y,-1.48)
			f.v.x+=dt*(.95+sin(f.yaw*2.)*2.8)
		if f.wind and g and not g.flights.ray(f.at+Vector3.UP*.08,f.at+f.v*dt+Vector3.UP*.08).is_empty():
			f.v.x=0.
			f.v.z=0.
			f.wind=false
		f.at+=f.v*dt
		f.yaw+=f.spin*dt
		var y=(.064 if absf(f.at.x)>9. and absf(f.at.z)>7. else .004)+.012
		if f.has("page") and g:
			y=(.09 if g.roadbed.edge(f.at)<-.12 else g.roadbed.height_at(f.at))+.011+.001*(f.slot%7)
		if f.at.y<=y:
			f.at.y=y
			f.wind=false
			f.v.y=-.18*f.v.y if f.v.y< -1.1 else 0.
			f.v=f.v.move_toward(Vector3.ZERO,dt*(4.4+f.kg))
			f.spin=move_toward(f.spin,0.,dt*22.)
		var cell=key(f.at)
		if cell!=f.cell:
			cells[f.cell].erase(f)
			cells.get_or_add(cell,[]).append(f)
			f.cell=cell
		var basis=Basis(Vector3.UP,f.yaw)*f.pose.basis.scaled(Vector3(1.,f.squash,1.))
		if f.wind:
			var bank=sin(f.yaw*1.4)*minf(1.,(f.at.y-y)*4.)
			basis=Basis(Vector3.RIGHT,bank)*basis
		f.mm.set_instance_transform(f.slot,Transform3D(basis,f.at))
		if f.v.is_zero_approx() and is_zero_approx(f.spin):active.erase(id)
