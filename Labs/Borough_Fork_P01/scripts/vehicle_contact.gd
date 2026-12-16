extends RefCounted
# Physics state only. No render, mesh, scene tree or audio dependencies.
const TABLE=preload("res://scripts/vehicles.json")
var spec:Dictionary
var changed:=false
var heavy:bool
var track_contact:=false
var points:=PackedVector3Array()
var depth:=PackedFloat32Array()
var probes:=PackedFloat32Array()
var samples:=PackedVector3Array()
var rows:int
var half:Vector3
var broken_glass=[]
var peak:=0.0
var pending:=false
var all_flat:=false

var shattered=[]
var windscreen_broken=false
var entry_height=0.
var approach=""

# Query the end facing the approaching hull in the parked vehicle's local frame.
func entry(local:Vector3,heading:Vector3,reach:float,load:float)->bool:
	var c=spec.contact
	var longitudinal=absf(heading.z)>.55 and absf(local.z)-half.z>absf(local.x)-half.x
	var nose=local.z*spec.front_sign>0.
	var z=clampf(local.z,-half.z,half.z)
	approach=("FRONT" if nose else "REAR") if longitudinal else "SIDE"
	var h=c.nose if nose else c.tail
	if not longitudinal:
		var u=z*spec.front_sign/half.z
		h=lerpf(c.flank,c.nose,smoothstep(.60,.95,u))
		if u<-.65: h=lerpf(c.flank,c.tail,smoothstep(.65,.98,-u))
	var row=clampi(int((z/half.z+1.)*.5*rows),0,rows-1)
	var d=minf(depth[2*row],depth[2*row+1]) if longitudinal else depth[row*2+int(local.x>0.)]
	entry_height=lerpf(h,minf(h,c.debris_height),smoothstep(.12,.95,d))
	# A low corner can be approached obliquely. The intact door section still pushes.
	if not longitudinal and absf(z)<half.z*.60 and d<.78:return false
	# The high cab of the box truck must already have yielded at both front corners.
	if nose and d<c.get("front_crush_required",0.):return false
	return not heavy and load>=c.min_load and entry_height<=reach


var torn=[]
var spin:=0.0
var pushed:=0.0
var specific_work:=0.0
var just_broke:=false
var sound_timer:=0.0

func configure(size:Vector3,settings:Dictionary):
	spec=settings.duplicate(true)
	half=size*.5
	heavy=spec.double_deck
	rows=int(spec.rows)
	assert(rows>=2 and half.x>0 and half.z>0)
	broken_glass.resize(rows*2)
	broken_glass.fill(false)
	for j in rows:
		for side in [-1,1]:
			points.append(Vector3(side*half.x*.72,0,lerpf(-half.z*(1.-1./rows),half.z*(1.-1./rows),float(j)/(rows-1))))
	depth.resize(points.size())
	probes.resize(points.size()*3)
	# The local sampling grid is constant for the lifetime of a profile.
	var pitch:=half.z*2/rows
	samples.resize(probes.size())
	for i in points.size():
		for j in 3:samples[i*3+j]=points[i]+Vector3(0,0,(j-1)*pitch*.31)

func hardness(z:float)->float:
	# Stronger end bay and wheel arches than the passenger cell.
	var u=z/half.z
	var engine=smoothstep(.35,.75,u*spec.front_sign)
	var axle=1-smoothstep(.03,.27,absf(absf(u)-spec.axle_z/half.z))
	return maxf(engine,axle*.62)

func support(q:Vector3)->float:
	var bulk=hardness(q.z)
	var height=spec.support_y+spec.support_extra*bulk
	var z=clampf((q.z/(half.z*(1.-1./rows))+1)*.5,0.,1.)*(rows-1)
	var id=mini(int(z),rows-2)
	var flank=1 if q.x>0 else 0
	var d=lerpf(depth[id*2+flank],depth[id*2+2+flank],z-id)
	if track_contact:
		# Sample across the two banks instead of jumping at the centre seam.
		var across=smoothstep(-.72,.72,q.x)
		d=lerpf(lerpf(depth[id*2],depth[id*2+2],z-id),lerpf(depth[id*2+1],depth[id*2+3],z-id),across)
		var upper=smoothstep(.06,.47,d)
		var folded=smoothstep(.38,.94,d)
		var z_rel=q.z/half.z
		var cabin=smoothstep(-.85,-.32,z_rel)*(1.-smoothstep(.58,.96,z_rel))
		var hump=(.24+.14*maxf(0.,half.y-.77))*cabin*(1.-folded)
		return spec.support_y-.04+.14*bulk+hump+.085*(1.-upper)
	var ledge=height*lerpf(1.14,1.0,smoothstep(.08,.86,d))
	if not heavy:
		var u=q.z*spec.front_sign/half.z
		ledge=lerpf(ledge,minf(ledge,spec.contact.nose),smoothstep(.58,1.,u))
		# The windscreen folds back under load before the roof bottoms out.
		ledge+=.15*smoothstep(.09,.36,u)*(1.-smoothstep(.48,.72,u))*(1.-smoothstep(.05,.89,d))
	return ledge

# Integrate relative contact across each column. The probe stores maximum
# intrusion, so leaving and retracing a crushed lane cannot charge twice.
func integrate(relative:Transform3D,extent:Vector3,step:float,dt:float)->float:
	sound_timer=maxf(0,sound_timer-dt)
	just_broke=false
	var cost=0.0
	changed=false
	var bus=heavy
	if step<=.00001:return 0.
	var length:=half.z*2/rows
	var roof_stroke:float=spec.roof_stroke
	var torque=0.
	var weight=0.
	for i in points.size():
		if depth[i]>=1.0:continue
		var sum_depth=0.0
		for j in 3:
			var id:=i*3+j
			var q:=relative*samples[id]
			var lateral:float
			var overlap:float
			if track_contact:
				# Tread and belly have different contact heights. Use the local
				# footprint at all three samples so an edge pass spares the far side.
				var x=absf(q.x)
				var tread=1.-smoothstep(.34,.71,absf(x-1.38))
				var under=(.72+.28*smoothstep(.17,.68,x))*(1.-smoothstep(.77,1.23,x))
				var outside=1.-smoothstep(extent.x-.06,extent.x+.29,x)
				lateral=maxf(tread,maxf(under,outside*.66))
				var intrusion=extent.z-absf(q.z)
				var lead=smoothstep(.035,roof_stroke*.65,intrusion)
				var load=smoothstep(.46,roof_stroke+.39,intrusion)
				overlap=.39*lead+.61*load
			else:
				lateral=smoothstep(-.37,.37,extent.x-absf(q.x))
				overlap=smoothstep(-.21,roof_stroke,extent.z-absf(q.z))
			probes[id]=maxf(probes[id],lateral*overlap)
			sum_depth+=probes[id]
		var prev=depth[i]
		var d=sum_depth/3.0
		var increment=d-prev
		if increment<.000001: continue
		changed=true
		depth[i]=d
		peak=maxf(peak,d)
		# Different resistance from glazing, pillars and the lower frame.
		var hardness_here=hardness(points[i].z)
		var mid=(prev+d)*.5
		var pillar=smoothstep(.12,.36,mid)*(1.-smoothstep(.36,.57,mid))
		var rails=smoothstep(.43,.89,mid)
		var stiffness=spec.base_strength+.54*pillar+.7*rails+hardness_here*.65
		if track_contact:
			stiffness*=1.05+.54*pillar+.31*hardness_here
		var work=length*increment*stiffness*spec.yield_scale
		cost+=work
		weight+=increment
		torque+=(relative*points[i]).x*increment
		if prev<.19 and d>=.19:
			broken_glass[i]=true
			var zone=points[i].z*spec.front_sign/half.z
			if zone>.15 and zone<.67: windscreen_broken=true
			if zone<.67:
				shattered.append(points[i])
				if track_contact and not broken_glass[i^1]:
					var line=points[i]
					line.x*=.22
					line.z+=-.30 if zone>0. else .27
					shattered.append(line)
			if sound_timer<=0:
				just_broke=true
				sound_timer=.6 if bus else .43
		if prev<.63 and d>=.63 and (i<2 or i>=points.size()-2 or hardness_here>.45):
			torn.append(points[i])
	if changed:
		spin=torque/maxf(weight,.0001)
		specific_work+=cost
		all_flat=true
		for d in depth:
			if d<.98: all_flat=false
	return cost