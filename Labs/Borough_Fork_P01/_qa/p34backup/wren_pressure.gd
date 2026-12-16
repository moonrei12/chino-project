extends RefCounted
# Vehicle space. Up to three independent finite contact runs per wreck.
# Store extents in the original panel coordinates, never in screen space.
const KEYS=[&"print_a",&"print_b",&"print_c"]
const CENTRE=1.38
const SHOULDER=.43
var runs:Array[Vector4]=[]
var starts:=Vector3.ZERO
var ends:=Vector3.ZERO
var drag:=Vector3.ZERO
var touched:=Vector2i(-1,-1)
var angles:=Vector2.ZERO
var rates:=Vector2.ZERO
var maximum:=Vector2.ZERO
var latch:=0.
var tail:=false
var jammed:=false
var folded:=false
var active:=false
var seeded:=false
var seed_value:=0.
var parts:Array
func _init(nodes:Array,at:Vector3):
	parts=nodes
	seed_value=fposmod(sin(at.x*31.17+at.z*11.8)*4375.1,1.)

func _send(key:StringName,value):
	for part in parts:part.set_instance_shader_parameter(key,value)

func step(profile,rel:Transform3D,ext:Vector3,travel:float,dt:float):
	touched=Vector2i(-1,-1)
	if profile.peak<=.001:return
	if not seeded:
		seeded=true
		_send(&"panel_state",Vector4(0.,0.,seed_value,0.))
	if travel>.00001:_stamp(rel,ext,profile.half)
	var d=profile.depth
	var front=maxf(d[0],d[1])
	var rear=maxf(d[6],d[7])
	var cabin=maxf(d[2],d[3])
	var twist=d[2]-d[3]+.58*(d[4]-d[5])
	# The unloaded side springs outward as the aperture racks. A later pass
	# over that open side folds it back down, without releasing the latch twice.
	if latch==0. and absf(twist)>.31+.19*seed_value:
		latch=signf(twist)
		rates.x=4.6+seed_value*2.4
	if latch!=0. and d[3 if latch>0. else 2]>.52:jammed=true
	# A nose-first pass loads the boot latch before the rear crossmember.
	if not tail and (seed_value>.19 or minf(d[0],d[1])>.24) and front>.32 and rear<.07 and cabin<.58:
		tail=true
		rates.y=4.8+1.3*seed_value
	if tail and (rear>.17 or maxf(d[4],d[5])>.66):folded=true
	var before=angles
	var target=Vector2.ZERO
	if latch!=0.:target.x=.09 if jammed else .72+.32*seed_value
	if tail:target.y=.035 if folded else .88+.17*seed_value
	var k=Vector2(195. if jammed else 99.,335. if folded else 121.)
	var damp=Vector2(21. if jammed else 11.,31. if folded else 13.)
	rates+=((target-angles)*k-rates*damp)*dt
	angles=(angles+rates*dt).clamp(Vector2.ZERO,Vector2(1.21,1.24))
	maximum=maximum.max(angles)
	active=(target-angles).length_squared()>.000001 or rates.length_squared()>.0001
	if not active:
		angles=target
		rates=Vector2.ZERO
	if before!=angles:
		_send(&"panel_state",Vector4(angles.x*latch,angles.y,seed_value,1. if folded else 0.))

func _stamp(rel:Transform3D,ext:Vector3,half:Vector3):
	var across=Vector2(rel.basis.x.x,rel.basis.z.x).normalized()
	var reach=ext.z-.37
	var changed=false
	for side in [-1.,1.]:
		var offset=side*CENTRE-rel.origin.x
		if absf(offset)>absf(across.x)*half.x+absf(across.y)*half.z+SHOULDER:continue
		var center=across*offset+Vector2(across.y,-across.x)*rel.origin.z
		var axis=Vector2(-across.y,across.x)
		# Clip the tread to the car bounds, including diagonal approaches.
		var a=-reach
		var b=reach
		for j in 2:
			var h=(half.x if j==0 else half.z)+absf(across[j])*.39
			if absf(axis[j])<.0001:
				if absf(center[j])>h:b=a
				continue
			var v0=(-h-center[j])/axis[j]
			var v1=(h-center[j])/axis[j]
			a=maxf(a,minf(v0,v1))
			b=minf(b,maxf(v0,v1))
		if b-a<.035:continue
		var id=-1
		for i in runs.size():
			var r=runs[i]
			var dx=Vector2(r.x,r.y)
			if absf(dx.dot(across))>.963 and absf(dx.dot(center+axis*((a+b)*.5))-r.z)<.235:
				id=i
				break
		if id<0:
			if runs.size()>=3:continue
			id=runs.size()
			runs.append(Vector4(across.x,across.y,offset,.84+.16*seed_value))
			_send(KEYS[id],runs[id])
			starts[id]=100.
			ends[id]=-100.
		touched[0 if side>0. else 1]=id
		var run_axis=Vector2(-runs[id].y,runs[id].x)
		var l=run_axis.dot(center+axis*a)
		var u=run_axis.dot(center+axis*b)
		if minf(l,u)<starts[id] or maxf(l,u)>ends[id]:
			starts[id]=minf(starts[id],minf(l,u))
			ends[id]=maxf(ends[id],maxf(l,u))
			changed=true
	if changed:
		_send(&"print_from",starts)
		_send(&"print_to",ends)

# Track excess travel and the car sliding beneath it accumulate only on
# the active strips. Saturate to avoid brightening an already scuffed wreck.
func rub(excess:Vector2,slide:float):
	var dirty=false
	for bank in 2:
		var id=touched[bank]
		if id<0 or drag[id]>=1.:continue
		var distance=absf(excess[bank])+slide
		if distance<=.000001:continue
		drag[id]=minf(1.,drag[id]+distance*1.72)
		dirty=true
	if dirty:
		for part in parts:
			if part.name=="Wren_Body":part.set_instance_shader_parameter(&"print_drag",drag)

func depression(q:Vector3)->float:
	var value=0.
	for i in runs.size():
		var r=runs[i]
		var x=q.x*r.x+q.z*r.y-r.z
		var z=q.z*r.x-q.x*r.y
		var edge=maxf(starts[i]-z,z-ends[i])
		value=maxf(value,r.w*(1.-smoothstep(.19,.50,absf(x)))*(1.-smoothstep(-.19,.07,edge)))
	return value
