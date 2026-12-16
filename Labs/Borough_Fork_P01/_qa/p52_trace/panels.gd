extends RefCounted
# One collision cell per deformation channel, in vehicle-local space.
var body:StaticBody3D
var cols:Array[CollisionShape3D]=[]
var cells:Array[AABB]=[]
var revision=0
var dy:float
var hard:bool
# Fixed vehicle-local samples. Only the blend weights, side pressure and
# contact depth change during a crush. Keep original double precision for h.
var rest_h:=PackedFloat64Array()
var fold_mid:=PackedVector3Array()
var fold_end:=PackedVector3Array()

func setup(g,p):
	var profile=p.profile
	var half=profile.half
	hard=p.solid!=null
	if hard:
		body=p.solid
		dy=half.y
		# A fixed lower frame keeps a damaged heavy vehicle impassable.
		var sill=body.get_child(0)
		sill.shape.size.y=.36
		sill.position.y=.18-dy
	else:
		body=StaticBody3D.new()
		body.collision_layer=32
		body.collision_mask=0
		g.add_child(body)
		body.transform=p.node.transform
		dy=0.
	body.set_meta("panel_vehicle",p.node.get_instance_id())
	var span=half.z*2./profile.rows
	for i in profile.points.size():
		var z=-half.z+span*((i>>1)+.5)
		var h=half.y*2.
		if not profile.heavy:
			var u=z*profile.spec.front_sign/half.z
			h=lerpf(h,profile.spec.contact.nose,smoothstep(.32,.86,u))
			h=lerpf(h,profile.spec.contact.tail,smoothstep(.52,.92,-u))
		rest_h.append(h)
		if not profile.fleet and not profile.heavy:
			var side=-1. if i%2==0 else 1.
			var q=Vector3(half.x*side*.72,h,z)
			fold_mid.append(profile._fold(q,false,false))
			fold_end.append(profile._fold(q,false,true))
		var col=CollisionShape3D.new()
		col.shape=BoxShape3D.new()
		body.add_child(col)
		cols.append(col)
		cells.append(AABB())
	profile.form=self
	refresh(profile)

var time52:=0
var changes52:=0
var writes52:=0
func refresh(f):
	var before52=Time.get_ticks_usec()
	revision+=1
	var half=f.half
	var span=half.z*2./f.rows
	var floor_y=.35 if hard else 0.
	var n=f.points.size()
	for i in n:
		var side=-1. if i%2==0 else 1.
		var row=i>>1
		var depth=f.depth[i]
		var width=half.x
		var length=span
		var z=-half.z+span*(row+.5)
		var h:=rest_h[i]
		if f.fleet:
			var fold=smoothstep(.015,.96,depth)
			if hard:
				h*=1.-.16*fold
				width-=.34*fold
			else:
				h=maxf(.34,h*(1.-.55*smoothstep(0.,.6,depth)-.19*smoothstep(.32,1.,depth)))
			if row==0 or row==f.rows-1:
				var shift=fold*(.49 if hard else .22)
				length-=shift
				z-=signf(z)*shift*.5
		elif depth>0. or f.depth[i^1]>0.:
			var top=f.parts[0].get_blend_shape_value(i)
			var lower=f.parts[0].get_blend_shape_value(i+n)
			if f.heavy:
				width-=minf(.45,top*.41)
				var inset=lower*.49 if row==0 or row==f.rows-1 else 0.
				length-=inset
				z-=signf(z)*inset*.5
				h-=.4*top+.39*lower
			else:
				# Use the same roof/rail fold samples and blend weights as the model.
				var q=Vector3(half.x*side*.72,h,z)
				var mid:=fold_mid[i]
				var end:=fold_end[i]
				h=clampf(h+(mid.y-h)*top+(end.y-mid.y)*lower,.42,h)
				# Bent trim may flare visually, never grow the collider inside the pusher.
				width+=clampf((mid.x-q.x)*top*side+(end.x-mid.x)*lower*side,-.12,.12 if body.collision_layer==32 else 0.)
		if f.panel_motion:
			width=maxf(.36,width-f.panel_motion.side_inset(side,z))
			if depth>.0:h=maxf(.34,h-f.tread_sink(Vector3(half.x*side*.72,h,z)))
		var size:=Vector3(width,maxf(.06,h-floor_y),length)
		var center:=Vector3(side*width*.5,floor_y+size.y*.5,z)
		# Compare the final shape, including cross-panel deformation and
		# tread depth. An unchanged cell must not trigger a Jolt rebuild.
		var shape:=cols[i]
		var next_position:=center-Vector3.UP*dy
		var resized:=cells[i].size!=size
		var shifted:=shape.position!=next_position
		if not resized and not shifted:continue
		if cells[i]!=AABB(center-size*.5,size):changes52+=1
		cells[i]=AABB(center-size*.5,size)
		if resized:
			writes52+=1
			shape.shape.size=size
		if shifted:shape.position=next_position
		shape.force_update_transform()
	body.force_update_transform()

	time52+=Time.get_ticks_usec()-before52

func along(local:Vector3,dir:Vector3,limit:float)->float:
	var closest=INF
	for cell in cells:
		var at=Vector3(local.x,cell.position.y+.03,local.z)
		if cell.has_point(at): return 0.
		var p=cell.intersects_segment(at,at+dir*limit)
		if p!=null: closest=minf(closest,at.distance_to(p))
	return closest
