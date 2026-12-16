extends "res://scripts/vehicle_contact.gd"
# Deform the original textured mesh and fittings in the same vehicle space.
# Shared geometry is immutable. Only the blend weights belong to each instance.
static var library={}
var form
var parts=[]
var fittings=[]
var door:Node3D
var door_bind:Transform3D
var door_fall:=0.0
var door_speed:=0.0
var skin:Dictionary
var fleet:=false
var wren:=false
var panel_motion
# _refresh owns the absolute weights. Incremental dents invalidate this cache.
var applied_depth:=PackedFloat32Array()
func _init(root:Node3D,original:Array):
	var kind=root.get_meta("crush_type")
	configure(root.get_meta("size"),TABLE.data[kind])
	wren=root.has_meta("wren")
	skin=spec.visual.duplicate() if wren else spec.visual
	fleet=root.has_meta("fleet42")
	if fleet:
		track_contact=not heavy
		parts=original
		panel_motion=preload("res://scripts/fleet_motion.gd").new(parts,root.position)
		return
	if wren:
		skin.hub_x=.836
		track_contact=true
	door=root.get_node_or_null(skin.door)
	if door: door_bind=door.transform
	for n in original:
		if not (n.mesh is ArrayMesh): continue
		if wren and n.mesh.get_blend_shape_count()==2*points.size():
			parts.append(n)
			continue
		var frame=root.global_transform.affine_inverse()*n.global_transform
		var key=str([n.mesh.get_instance_id(),hash(spec),half,frame])
		if not library.has(key):
			library[key]=_make(n.mesh.surface_get_arrays(0),frame)
		n.mesh=library[key]
		n.set_instance_shader_parameter("foldable",1.0)
		parts.append(n)
	# Decals, beacons and bus side panels must also fold instead of floating.
	for n in root.find_children("*","MultiMeshInstance3D",true,false):
		if door and door.is_ancestor_of(n): continue
		if n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
		var mm=n.multimesh
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var src=mm.mesh.surface_get_arrays(0)
		var frame=root.global_transform.affine_inverse()*n.global_transform
		# Lay the bus roof skin above the deck even at full compression.
		var roof_skin=heavy and mm.mesh is QuadMesh and mm.instance_count==1 and mm.get_instance_transform(0).origin.y>4
		for i in mm.instance_count:
			var xf=frame*mm.get_instance_transform(i)
			if roof_skin: xf.origin.y+=.06
			var norm=xf.basis.inverse().transposed()
			var color=mm.get_instance_color(i) if mm.use_colors else Color.WHITE
			var index=src[Mesh.ARRAY_INDEX]
			if index==null: index=range(src[0].size())
			for j in index:
				st.set_color(color)
				st.set_uv(src[Mesh.ARRAY_TEX_UV][j])
				st.set_normal((norm*src[Mesh.ARRAY_NORMAL][j]).normalized())
				st.add_vertex(xf*src[0][j])
		st.index()
		var piece=MeshInstance3D.new()
		var data=st.commit_to_arrays()
		var key=str([hash(spec),half,hash(data[0]),hash(data[Mesh.ARRAY_COLOR]),hash(data[Mesh.ARRAY_TEX_UV])])
		if not library.has(key): library[key]=_make(data,Transform3D.IDENTITY)
		piece.mesh=library[key]
		piece.material_override=n.material_override
		if heavy and mm.mesh is QuadMesh and n.material_override is StandardMaterial3D:
			var overlay=ShaderMaterial.new()
			overlay.shader=preload("res://systems/southwark/bus_skin.gdshader")
			overlay.set_shader_parameter("skin",n.material_override.albedo_texture)
			overlay.set_shader_parameter("grit",preload("res://assets/southwark/asphalt.png"))
			var off=n.material_override.uv1_offset
			overlay.set_shader_parameter("offset",Vector2(off.x,off.y))
			overlay.set_shader_parameter("window",1.0 if int(off.y*4) in [1,3] else 0.0)
			piece.material_override=overlay
		root.add_child(piece)
		parts.append(piece)
		n.hide()
	for n in root.get_children():
		if n is Label3D or n is Light3D or (n is MeshInstance3D and n.mesh is QuadMesh):
			fittings.append([n,n.position])

	if wren:panel_motion=preload("res://scripts/wren_pressure.gd").new(parts,root.position)

# The thin Wren roof and bonnet need shorter edges to carry a folded silhouette.
# Score shared edges by midpoint, independent of which triangle owns them.
func _edge_score(a:Vector3,b:Vector3)->float:
	var m=(a+b)*.5
	var sheet=wren and absf(m.x)<.81 and (m.y>1.35 or (m.y>.71 and m.z<-.90))
	var limit=.0225 if sheet else (.218 if wren else (.088 if heavy else .069))
	return a.distance_squared_to(b)/limit

# Split long triangles at shared edge midpoints, keeping original UV seams.
func _make(data:Array,frame:Transform3D)->ArrayMesh:
	var v:Array=Array(data[0])
	var normals:Array=Array(data[Mesh.ARRAY_NORMAL])
	var uv:Array=Array(data[Mesh.ARRAY_TEX_UV])
	var cols:Array=Array(data[Mesh.ARRAY_COLOR]) if data[Mesh.ARRAY_COLOR]!=null else []
	var tan:Array=Array(data[Mesh.ARRAY_TANGENT]) if data[Mesh.ARRAY_TANGENT]!=null else []
	var todo:Array=Array(data[Mesh.ARRAY_INDEX]) if data[Mesh.ARRAY_INDEX]!=null else range(v.size())
	var rims=[]
	for pt in v: rims.append(_is_tyre(frame*pt))
	var mids={}
	var idx=PackedInt32Array()
	while not todo.is_empty():
		var a=todo.pop_back()
		var b=todo.pop_back()
		var c=todo.pop_back()
		var ab=_edge_score(v[a],v[b])
		var bc=_edge_score(v[b],v[c])
		var ca=_edge_score(v[c],v[a])
		if maxf(ab,maxf(bc,ca))<1.:
			idx.append(c)
			idx.append(b)
			idx.append(a)
			continue
		if bc>ab and bc>=ca:
			var tmp=a
			a=b
			b=c
			c=tmp
		elif ca>ab:
			var tmp=c
			c=b
			b=a
			a=tmp
		var edge=Vector2i(mini(a,b),maxi(a,b))
		if not mids.has(edge):
			mids[edge]=v.size()
			v.append(v[a].lerp(v[b],.5))
			rims.append(rims[a] and rims[b])
			normals.append(normals[a].lerp(normals[b],.5).normalized())
			uv.append(uv[a].lerp(uv[b],.5))
			if cols.size(): cols.append(cols[a].lerp(cols[b],.5))
			if tan.size():
				for j in 4: tan.append(tan[a*4+j])
		var m=mids[edge]
		todo.append_array([c,b,m,c,m,a])
	var tags=preload("res://scripts/wren_tags.gd").tag(v,idx,normals,uv,cols,tan,rims) if wren else PackedByteArray()
	var base=[]
	base.resize(Mesh.ARRAY_MAX)
	base[0]=PackedVector3Array(v)
	base[Mesh.ARRAY_CUSTOM0]=base[0].to_byte_array().to_float32_array()
	base[Mesh.ARRAY_INDEX]=idx
	base[Mesh.ARRAY_NORMAL]=PackedVector3Array(normals)
	base[Mesh.ARRAY_TEX_UV]=PackedVector2Array(uv)
	if tan.size(): base[Mesh.ARRAY_TANGENT]=PackedFloat32Array(tan)
	if cols.size(): base[Mesh.ARRAY_COLOR]=PackedColorArray(cols)
	var mesh=ArrayMesh.new()
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	var shapes:Array[Array]=[]
	var zeros=PackedVector3Array()
	zeros.resize(v.size())
	var tz=PackedFloat32Array()
	tz.resize(tan.size())
	var upper=PackedVector3Array()
	var lower=PackedVector3Array()
	var rest=PackedVector2Array()
	var weights=[]
	var inverse=frame.basis.inverse()
	for k in v.size():
		var q=frame*v[k]
		var mid=_fold(q,rims[k],false)
		var end=_fold(q,rims[k],true)
		if heavy and q.y>4.24:
			mid.y+=.065
			end.y+=.08
		elif rows!=6:
			var cap=smoothstep(half.y*2-.030,half.y*2-.01,q.y)
			mid.y+=.047*cap
			end.y+=.064*cap
		if heavy:
			# Preserve the roof volume; two independent modes bend wall/end skins inward.
			var rail=smoothstep(.08,.62,q.y)*(1.-.56*smoothstep(1.7,4.2,q.y))
			var kink=.08*sin(9.*q.y+3.1*q.z)+.065*sin(6.4*q.y-2.*q.x)
			var sag=rail*(.12+.3*smoothstep(.7,3.8,q.y)+kink)
			mid=q+Vector3(-signf(q.x)*(.48+kink)*rail,-sag,.08*sin(q.y*5.)*rail)
			end=mid+Vector3(.13*sin(5.*q.y)*rail,-sag,-signf(q.z)*(.59+kink)*rail)
		upper.append(inverse*(mid-q))
		lower.append(inverse*(end-mid))
		rest.append(Vector2(q.y,1.0 if rims[k] else 0.0))
		if wren and rims[k]:
			# Keep the hub, tread and rim on a single axle. Do not interpolate
			# across the centreline or the next door's pressure sample.
			var wheel=PackedFloat32Array()
			wheel.resize(points.size())
			wheel[(0 if q.z<0. else points.size()-2)+int(q.x>0.)]=1.
			weights.append(wheel)
		else:weights.append(_weights(q))
	base[Mesh.ARRAY_TEX_UV2]=rest
	for stage in 2:
		var shifts=lower if stage else upper
		for j in points.size():
			mesh.add_blend_shape(("Rails_" if stage else "Roof_")+str(j))
			var delta=[]
			delta.resize(Mesh.ARRAY_MAX)
			var dv=PackedVector3Array()
			dv.resize(v.size())
			for k in v.size(): dv[k]=shifts[k]*weights[k][j]
			delta[0]=dv
			delta[Mesh.ARRAY_NORMAL]=zeros
			if tan.size(): delta[Mesh.ARRAY_TANGENT]=tz
			shapes.append(delta)
	var flags=Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if wren:
		# A zero relative normal delta cannot be stored as a unit normal.
		# Retain the rest frame once per vertex, independent of active weights.
		var packed_n=PackedByteArray()
		var packed_t=PackedByteArray()
		for k in v.size():
			for axis in 3:
				packed_n.append(clampi(roundi(normals[k][axis]*127.)+128,1,255))
				if tan.size():packed_t.append(clampi(roundi(tan[k*4+axis]*127.)+128,1,255))
			packed_n.append(tags[k])
			if tan.size():packed_t.append(255 if tan[k*4+3]>0. else 0)
		base[Mesh.ARRAY_CUSTOM1]=packed_n
		flags|=Mesh.ARRAY_CUSTOM_RGBA8_UNORM<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		if tan.size():
			base[Mesh.ARRAY_CUSTOM2]=packed_t
			flags|=Mesh.ARRAY_CUSTOM_RGBA8_UNORM<<Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,shapes,{},flags)
	return mesh

# First the canopy folds; then the sill, running gear and bulkheads yield.
# Values are tuned for the game silhouettes and are in vehicle-local metres.
func _fold(q:Vector3,tyre:bool,final:bool)->Vector3:
	var bus=heavy
	var h=half.y*2
	var y=q.y
	var z=q.z
	var side=signf(q.x)
	var ax=absf(q.x)/half.x
	var sill=skin.sill_y
	var upper=smoothstep(sill-.15,h,y)
	var seam=absf(sin(1.66*z+.55*q.x+sin(1.5*q.x+z*.65)*.43))
	var crease=1.0-smoothstep(0,.42,seam)
	var kink=sin(z*2.93+q.x*1.1)*.032+sin(q.x*3.1-z*1.62)*.034+crease*.053
	kink+=.054*sin(1.65*z+q.x*.52) if bus else 0.0
	var out=q
	if tyre:
		if wren:
			# Suspension collapse first, then the hub tips and the footprint widens.
			var hub_d=absf(q.x)-.836
			var radial=y-.343
			var along=z-signf(z)*1.42
			var at_floor=1.-smoothstep(.025,.22,y)
			var rubber=smoothstep(.231,.307,Vector2(radial,along).length())
			if final:
				out.x+=side*(.192+radial*.62+at_floor*rubber*.053)
				out.y=maxf(.012,.158+radial*.49-hub_d*.39)
				out.z+=.075*signf(z)+hub_d*.23+along*at_floor*rubber*.38
			else:
				out.y=maxf(.009,.285+radial*.89-hub_d*.065)
				out.x+=side*(.039+radial*.09+.027*rubber*at_floor)
				out.z+=along*at_floor*rubber*.17
			return out
		if not final: return q
		var radius=skin.tyre_radius
		var hub=skin.hub_x
		# Tilt the rim outward around the contact patch. Keep a solid hub.
		var dy=y-radius
		out.x+=side*(.164+dy*.46+signf(z)*.035)
		out.y=maxf(.018,radius*.71+dy*.61-(absf(q.x)-hub)*.36)
		out.z+=signf(z)*.078+(absf(q.x)-hub)*.37
		return out
	if wren:
		return _hatch_fold(q,final)
	var crumple=clampf((y-sill)/maxf(.1,h-sill),0,1)
	if not final:
		out.y=minf(y,sill)+maxf(0,y-sill)*(.24 if bus else .37)+kink*upper
		out.x+=side*smoothstep(.1,.75,ax)*(.16*sin(crumple*PI)+kink*.64*upper)
		out.z+=upper*(.083*sin(3.4*z+q.x)+.075)
		return out
	var lump=hardness(z)
	var deck=skin.deck_y
	var thick=skin.stack
	var lower=clampf(y/(1.19 if bus else .96),0,1)
	var top=clampf((y-(1.19 if bus else .96))/(h-(1.19 if bus else .96)),0,1.16)
	var beam=minf(y,.24)*.89
	out.y=beam+maxf(0.,lower-.2)*(deck-.19)+top*thick
	out.y+=lump*lower*(.15 if bus else .18)+kink*lower*(.37+.58*top)
	out.y+=maxf(y-h,0)*.26
	var hinge=sin(y*(5.6 if bus else 7.2)+sin(z*3.))*smoothstep(.23,.66,y)*(1.0-upper*.9)
	out.x+=side*smoothstep(.12,.8,ax)*(.15*lower+.083*hinge+.49*kink*lower)
	out.z+=lower*(.046*sin(q.x*3.3+z*2.85)+clampf(z,-1,1)*(.08+.04*hinge))
	return out

# Authored in the same coordinates for panels, pillars, glass and collision cells.
# Two successive modes close the greenhouse, then buckle the sill and deck.
func _hatch_fold(q:Vector3,final:bool)->Vector3:
	var z=q.z
	var x=q.x
	var y=q.y
	var edge=smoothstep(.35,.88,absf(x))
	var lower=smoothstep(.12,.8,y)
	var roof=smoothstep(.94,1.48,y)
	var pillar=smoothstep(.91,1.16,y)*(1.-smoothstep(1.16,1.48,y))
	# Localised creases terminate at the windscreen and rear pillars.
	var dent=Vector2((x+.23)*1.15,(z+.21)*1.51).length()
	var front=absf(z+1.34-.28*x)
	var rear=absf(z-1.12+.16*x)
	var ridge=-.064*(1.-smoothstep(.14,.96,dent))
	ridge+=.038*(1.-smoothstep(.02,.32,front))*smoothstep(-.92,.38,x)
	ridge+=.042*(1.-smoothstep(.03,.28,rear))*(1.-smoothstep(-.26,.86,x))
	var hinge=smoothstep(.22,.58,y)-1.65*smoothstep(.61,.95,y)
	var side=signf(x)
	var engine=hardness(z)
	var out=q
	var bridge=smoothstep(.46,1.48,y)
	if not final:
		out.y=y-.14*lower-maxf(0.,y-.89)*.63+ridge*bridge
		out.x+=side*edge*(.035*lower+.131*pillar-.06*roof+ridge*bridge)
		out.z+=roof*(.091+.046*x)+.024*lower*clampf(z,-1.,1.)
		return out
	var rail=clampf(y/.94,0.,1.)
	var cap=clampf((y-.94)/.61,0.,1.2)
	out.y=.75*minf(y,.21)+.32*maxf(0.,minf(y,.94)-.21)+.165*cap
	out.y+=rail*(.165*engine+ridge*.72)+roof*(ridge+.048*absf(x))
	out.x+=side*edge*(.16*rail+.095*hinge*lower+.12*pillar-.12*roof+ridge)
	out.z+=lower*(.094*clampf(z,-1.,1.)+.046*edge*hinge)+.115*roof
	return out

func _is_tyre(q:Vector3)->bool:
	var bus=heavy
	var r=skin.tyre_radius
	var axle=spec.axle_z
	var hub=skin.hub_x
	return absf(absf(q.x)-hub)<(.22 if bus else .17) and Vector2(absf(q.z)-axle,q.y-r).length()<r+.018

func _weights(p:Vector3)->PackedFloat32Array:
	var x=clampf(.5+p.x/(half.x*1.97),0,1)
	# Roof load is carried across the vehicle. Keep the outer sill firm.
	var bend=smoothstep(.88,half.y*2,p.y)
	x=lerpf(x,smoothstep(.18,.82,x),bend*.84)
	if wren:
		# Collapse the cabin as a connected shell while retaining the far door.
		x=lerpf(clampf(.5+p.x/(half.x*1.97),0,1),smoothstep(-.79,.79,p.x),bend*.42)
	var z=clampf((p.z/(half.z*(1.-1./rows))+1)*.5,0,1)*(rows-1)
	var w=PackedFloat32Array()
	for j in rows:
		var k=1-smoothstep(0,1,absf(z-j))
		w.append(k*(1-x))
		w.append(k*x)
	return w

func press(relative:Transform3D,extent:Vector3,step:float,dt:float)->float:
	var cost=integrate(relative,extent,step,dt)
	if changed and not panel_motion:_refresh()
	_tick_door(dt)
	if panel_motion:
		panel_motion.step(self,relative,extent,step,dt)
		if changed:_refresh()
		pending=pending or panel_motion.active
	return cost

func tread_sink(q:Vector3)->float:
	if not panel_motion or panel_motion.runs.is_empty():return 0.
	var row=clampf((q.z/half.z+1.)*rows*.5-.5,0.,rows-1.)
	var k=mini(int(row),rows-2)*2
	var mix_x=smoothstep(-.72,.72,q.x)
	var load=lerpf(lerpf(depth[k],depth[k+1],mix_x),lerpf(depth[k+2],depth[k+3],mix_x),row-float(k)*.5)
	if load<=.37:return 0.
	return .079*panel_motion.depression(q,true)*smoothstep(.37,.89,load)

func support(q:Vector3)->float:
	var h=super.support(q)
	if panel_motion and not panel_motion.runs.is_empty():
		h-=.109*panel_motion.depression(q)*smoothstep(.20,.85,peak)+tread_sink(q)
	return h

func _tick_door(dt:float):
	pending=false
	if not door: return
	var crush=depth[3]
	if crush<.24 and door_fall<=0: return
	if door_fall>=1: return
	door_speed+=dt*(4.2+6.0*door_fall)
	door_fall=minf(1.,door_fall+door_speed*dt)
	var f=door_fall
	door.position=door_bind.origin+Vector3(1.02*f,-.82*f*f+.04*sin(PI*f),.31*f)
	door.rotation=Vector3(.08*f,.826-.56*f,-1.52*f)
	pending=f<1.

func _refresh():
	if fleet:
		panel_motion.refresh(self)
		if form:form.refresh(self)
		return
	var cached:=applied_depth.size()==depth.size()
	for k in points.size():
		# Both sides drive each pair of roof/rail weights.
		if cached and depth[k]==applied_depth[k] and depth[k^1]==applied_depth[k^1]:continue
		var other=depth[k^1]
		var roof=maxf(smoothstep(0,.56,depth[k]),smoothstep(.15,.95,other)*(.68 if heavy else .48))
		var rails=smoothstep(.36,1,depth[k])
		if wren:
			roof=maxf(smoothstep(.025,.50,depth[k]),.73*smoothstep(.19,.84,other))
			rails=maxf(smoothstep(.34,.94,depth[k]),.095*smoothstep(.55,1.,other))
		for n in parts:
			n.set_blend_shape_value(k,roof)
			n.set_blend_shape_value(k+points.size(),rails)
	applied_depth=depth.duplicate()
	for item in fittings:
		var w=_weights(item[1])
		var d=0.0
		for j in w.size(): d+=depth[j]*w[j]
		item[0].position.y=item[1].y*lerpf(1.0,.36,d)
		item[0].visible=maxf(d,.34*peak)<.12

	if wren:
		var loss=0
		for i in broken_glass.size():
			if broken_glass[i]:loss|=1<<i
		for n in parts:
			if n.name=="Wren_Glass":n.set_instance_shader_parameter("lost_panes",loss)
	if form: form.refresh(self)

# A blocked coach never enters the roll-over pressure solver.
func dent(point:Vector3,direction:Vector3,amount:float):
	applied_depth.clear()
	var side=absf(direction.x)>.65
	var stage=0 if side else points.size()
	for j in points.size():
		var q=points[j]
		var dist=absf(q.z-point.z)
		if side and point.x*q.x<0.: continue
		if not side and q.z*point.z<0.: continue
		var k=(1.-smoothstep(.34,2.32,dist))
		if not side: k*=1.-.27*minf(1.,absf(q.x-point.x))
		if k<=0.: continue
		var value=clampf(depth[j]+amount*k,0.,1.)
		var delta=value-depth[j]
		depth[j]=value
		if fleet:
			if value>.17:broken_glass[j]=true
			for s in 3:probes[3*j+s]=value
		peak=maxf(peak,value)
		if fleet:continue
		for n in parts:
			n.set_blend_shape_value(stage+j,n.get_blend_shape_value(stage+j)+delta)
	if fleet:
		if side:panel_motion.push_side(signf(point.x),point.z,amount*.46,amount*5.)
		_refresh()
		return
	for item in fittings:
		var at=item[1]
		if (side and at.x*point.x>0.) or (not side and at.z*point.z>0. and absf(at.z)>half.z*.8):
			item[0].visible=false


	if form: form.refresh(self)

# Transfer permanent damage to the same probes used by the drive-over solver.
func scar(point:Vector3,severity:float,tall:bool):
	for k in points.size():
		var spread=1.-smoothstep(.28,half.z*1.68,points[k].distance_to(point))
		var amount=severity*(.245+.45*spread)*(.57 if tall else 1.)
		var total=0.
		for j in 3:
			var id=k*3+j
			probes[id]=maxf(amount,probes[id])
			total+=probes[id]
		depth[k]=total/3.
		peak=maxf(peak,depth[k])
		if depth[k]>=.19:broken_glass[k]=true
	_refresh()
