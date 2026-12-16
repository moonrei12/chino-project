extends Node3D
# World-space road grid. Each shared vertex has a single source of truth.
# Intact blocks use a cheap box and one batched draw. Only touched blocks
# acquire detailed geometry and a Jolt height field.
const TILE=4
const HALF=2.
const RES=32
const PITCH=0.125
const SIDE=RES+1
const NX=28
const NZ=56
const W=NX*RES+1
const H=NZ*RES+1
const X0=56.
const Z0=112.
const LIMIT=.54
var base_verts:=PackedVector3Array()
var base_normals:=PackedVector3Array()
var base_colors:=PackedColorArray()
var heights:=PackedFloat32Array()
var wear:=PackedFloat32Array()
var cells:Dictionary={}
var blocks:Dictionary={}
var groups:Dictionary={}
var small_box:=BoxShape3D.new()
# Additive visual layers. Keep layer 1 for the camera, lights and probes.
const ASPHALT_RECEIVER=1<<16
const PAVING_RECEIVER=1<<17
var flat:=MultiMesh.new()
# Physics keys stay stable when a rendered tile leaves the dense prefix.
var slot_for_key:=PackedInt32Array()
var key_for_slot:=PackedInt32Array()
var mat:ShaderMaterial
var indices:=PackedInt32Array()
# Shuffle pairs independently of gameplay RNG. Each pair contains both profiles.
enum Profile { BOWL, SPLIT }
var pattern_rng:=RandomNumberGenerator.new()
var last_profile:=-1
signal surface_changed(center:Vector3)
var events:=0
var last_blocks:=0
var last_ms:=0.
var active:=false
var area:=Rect2()

func setup(surface:ShaderMaterial):
	mat=surface
	pattern_rng.randomize()
	# Preallocate at map load. Unchanged vertices are copied in bulk.
	heights.resize(W*H)
	wear.resize(W*H)
	base_normals.resize(SIDE*SIDE)
	base_normals.fill(Vector3.UP)
	base_colors.resize(SIDE*SIDE)
	base_colors.fill(Color.WHITE)
	for z in SIDE:
		for x in SIDE:base_verts.append(Vector3(x*PITCH-HALF,0.,z*PITCH-HALF))
	var tiles:=MultiMeshInstance3D.new()
	# Static road tiles switch instantly. Never interpolate a retired tile
	# through the play space during an input event or scene reload.
	tiles.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var plane:=PlaneMesh.new()
	plane.size=Vector2(TILE,TILE)
	plane.material=mat
	flat.transform_format=MultiMesh.TRANSFORM_3D
	flat.mesh=plane
	flat.instance_count=NX*NZ+4
	if fork_layout:
		tiles.layers|=ASPHALT_RECEIVER
		slot_for_key.resize(flat.instance_count)
		for i in flat.instance_count:slot_for_key[i]=i
		key_for_slot=slot_for_key.duplicate()
		flat.visible_instance_count=flat.instance_count
	tiles.multimesh=flat
	add_child(tiles)
	var box:=BoxShape3D.new()
	box.size=Vector3(TILE*4,.30,TILE*4)
	small_box.size=Vector3(TILE,.30,TILE)
	for z in NZ:
		for x in NX:
			var center:=Vector3(x*TILE-X0+HALF,0,z*TILE-Z0+HALF)
			flat.set_instance_transform(z*NX+x,Transform3D(Basis.IDENTITY,center))
			if x%4 or z%4:continue
			var body:=StaticBody3D.new()
			body.collision_layer=32|4096
			body.collision_mask=0
			body.position=center+Vector3(6.,0,6.)
			var col:=CollisionShape3D.new()
			col.position.y=-.15
			col.shape=box
			body.add_child(col)
			add_child(body)
			groups[z*NX+x]=body
	for j in 2:
		var s:=2*j-1
		flat.set_instance_transform(NX*NZ+j,Transform3D(Basis.from_scale(Vector3(38./TILE,1.,294./TILE)),Vector3(75*s,0,0)))
		flat.set_instance_transform(NX*NZ+2+j,Transform3D(Basis.from_scale(Vector3(112./TILE,1.,35./TILE)),Vector3(0,0,129.5*s)))
	for z in RES:
		for x in RES:
			var i:=z*SIDE+x
			indices.append_array(PackedInt32Array([i,i+1,i+SIDE,i+1,i+SIDE+1,i+SIDE]))

# Only the convex top polygons actually built by fork.sidewalks are used.
# A tile crossing any edge stays in the batch so the bevel has a backing.
func exclude_under_paving(top:Array):
	var poly:=PackedVector2Array()
	for v:Vector3 in top:poly.append(Vector2(v.x,v.z))
	if poly.size()<3:return
	# Only tiles within the polygon's bounding rectangle can be covered.
	# Round outwards, then use the original edge and corner tests in key order.
	var bounds:=Rect2(poly[0],Vector2.ZERO)
	for v in poly:bounds=bounds.expand(v)
	var lo:=Vector2i(((bounds.position+Vector2(X0,Z0))/TILE).floor()).clamp(Vector2i.ZERO,Vector2i(NX,NZ))
	var hi:=Vector2i(((bounds.end+Vector2(X0,Z0))/TILE).ceil()).clamp(Vector2i.ZERO,Vector2i(NX,NZ))
	const PAD=HALF+.03
	const CORNERS=[Vector2(-PAD,-PAD),Vector2(-PAD,PAD),Vector2(PAD,PAD),Vector2(PAD,-PAD)]
	for z in range(lo.y,hi.y):
		for x in range(lo.x,hi.x):
			var key:int=z*NX+x
			if slot_for_key[key]<0:continue
			var p:=Vector2(x*TILE-X0+HALF,z*TILE-Z0+HALF)
			if edge(Vector3(p.x,0.,p.y))>=-3.:continue
			var covered:=true
			for corner in CORNERS:
				if not Geometry2D.is_point_in_polygon(p+corner,poly):
					covered=false
					break
			if covered:_retire_flat(key)

func _retire_flat(key:int):
	if not fork_layout:
		flat.set_instance_transform(key,Transform3D(Basis.IDENTITY,Vector3.DOWN*4.))
		return
	var slot:=slot_for_key[key]
	if slot<0:return
	var tail:=flat.visible_instance_count-1
	if slot!=tail:
		var moved:=key_for_slot[tail]
		flat.set_instance_transform(slot,flat.get_instance_transform(tail))
		key_for_slot[slot]=moved
		slot_for_key[moved]=slot
	slot_for_key[key]=-1
	key_for_slot[tail]=-1
	flat.visible_instance_count=tail

func height_at(p:Vector3)->float:
	if not active or not area.has_point(Vector2(p.x,p.z)):return 0.
	var x:float=(p.x+X0)/PITCH
	var z:float=(p.z+Z0)/PITCH
	if x<0. or z<0. or x>=W-1 or z>=H-1:return 0.
	var i:=int(z)*W+int(x)
	x-=int(x)
	z-=int(z)
	# Same diagonal as the surface and collision triangles.
	if x+z<=1.:return heights[i]*(1.-x-z)+heights[i+1]*x+heights[i+W]*z
	return heights[i+W+1]*(x+z-1.)+heights[i+W]*(1.-x)+heights[i+1]*(1.-z)

# Half widths of the approach, west and east arms in metres.
const FORK_HALF=Vector3(5.,4.,4.5)*1.5
var fork_layout=false
func edge(p:Vector3)->float:
	var a=p.dot(Vector3(.78260816,0.,-.62251464))
	var l=p.dot(Vector3(.46174861,0.,-.88701083))
	var r=p.dot(Vector3(.99904822,0.,-.04361939))
	var w=FORK_HALF
	var tip=maxf(w.y-l,w.z+r)
	var c=Vector2(p.x,p.z).rotated(deg_to_rad(32.5))-Vector2((w.y-w.z)/sqrt(3.),-w.y-w.z-8.6)
	if c.y>.57735027*absf(c.x):tip=c.length()-4.3
	return minf(minf(maxf(w.x+a,w.y+l),maxf(w.x-a,w.z-r)),tip)

func paving_height(p:Vector3)->float:
	# On the approach, both side distances exceed the kerb blend. The
	# third distance is at least (w.y+w.z+r-l)/2. For the round nose
	# c.y = r-l + w.y+w.z+8.6, so its distance also clears the blend.
	# Leave a 1 cm margin for the rounded basis coefficients.
	if absf(p.x*.78260816-p.z*.62251464)<FORK_HALF.x-.14 and p.x*.53729961+p.z*.84339144>.28-FORK_HALF.y-FORK_HALF.z:
		return 0.
	return .09*smoothstep(-.13,.28,-edge(p))

func road_mask(x:float,z:float)->float:
	if fork_layout:return smoothstep(.04,.46,edge(Vector3(x,0.,z)))
	var a:=absf(x)
	var b:=absf(z)
	var edge:=maxf(9.-a,7.-b)
	edge=maxf(edge,maxf(5.5-absf(a-48.),5.5-absf(b-48.)))
	return smoothstep(.04,.46,edge)

func dent(p:Vector3)->bool:
	if absf(p.x)>49.8 or absf(p.z)>99.8 or road_mask(p.x,p.z)<.01:return false
	var start:=Time.get_ticks_usec()
	active=true
	var patch:=Rect2(Vector2(p.x-3.2,p.z-3.2),Vector2(6.4,6.4))
	area=patch if events==0 else area.merge(patch)
	events+=1
	var cx:=roundi((p.x+X0)/PITCH)
	var cz:=roundi((p.z+Z0)/PITCH)
	last_profile=pattern_rng.randi_range(0,1) if events%2==1 else 1-last_profile
	var split:=last_profile==Profile.SPLIT
	var seed_angle:=pattern_rng.randf_range(0.,TAU)
	var radius:=pattern_rng.randf_range(1.69,1.87)
	var axis:=Vector2.from_angle(seed_angle)
	var touched:Dictionary={}
	# The entire sampled patch is inside the carriageway. Only boundary
	# edits need to evaluate the three curb equations per vertex.
	var inside:=fork_layout and edge(p)>4.8
	for z in range(cz-24,cz+25):
		var wz:float=z*PITCH-Z0
		for x in range(cx-24,cx+25):
			var wx:float=x*PITCH-X0
			var dx:=wx-p.x
			var dz:=wz-p.z
			var d2:=dx*dx+dz*dz
			if d2>8.8:continue
			var mask:=1. if inside else road_mask(wx,wz)
			if mask<=0.:continue
			var a:=atan2(dz,dx)+seed_angle
			var chip:=sin(wx*19.2+wz*31.2)*cos(wz*14.8-wx*8.81)
			var r:=sqrt(d2)/(radius*(1.+.075*sin(5.*a)+.053*cos(9.*a)+.04*sin(13.*a)+.043*chip))
			if split:
				# Two joined depressions form an oblong torn edge and a second lobe.
				var u:float=(dx*axis.x+dz*axis.y)/radius
				var v:float=(dz*axis.x-dx*axis.y)/radius
				var main:=Vector2((u+.12)*1.13,(v-.05)*1.48).length()
				var lobe:=Vector2((u-.53)*1.82,(v+.15)*2.25).length()
				r=minf(main,lobe)/(1.+.052*cos(7.*a)+.047*chip)
			if r>=1.35:continue
			var bowl:=1.-smoothstep(.18,.99,r)
			var ridge:=smoothstep(.72,.95,r)*(1.-smoothstep(.95,1.22,r))
			if split:
				bowl=1.-smoothstep(.26,.94,r)
				ridge*=.38+.84*smoothstep(-.35,.6,sin(3.*a+.6))
			var hit:=mask*(1.-smoothstep(.56,1.34,r)) if fork_layout else mask*(1.-smoothstep(.91,1.35,r))
			var delta:=(-.31*bowl+.105*ridge+chip*(.015*bowl+.065*ridge))*mask
			if fork_layout:
				# A stepped broken wearing course on top of the compacted base.
				var ledge:=1.-smoothstep(.63,.77,r+.045*chip+.035*sin(4.*a))
				var crest:=smoothstep(.68,.88,r)*(1.-smoothstep(.87,1.13,r))
				delta=mask*(-.201*bowl-.108*ledge+.087*crest*(.73+.41*sin(3.*a)+.36*chip)+chip*(.032*bowl+.04*crest))
			var i:=z*W+x
			heights[i]=clampf(heights[i]+delta,-LIMIT,.155)
			wear[i]=maxf(wear[i],hit)
			var key:=(z>>5)*NX+(x>>5)
			touched[key]=true
			if (x&31)==0:touched[key-1]=true
			if (z&31)==0:touched[key-NX]=true
			if (x&31)==0 and (z&31)==0:touched[key-NX-1]=true
	last_blocks=0
	# Shared edge vertices are written to both tiles. Skip empty corners.
	for key:int in touched:
		_rebuild(key%NX,int(key/NX))
		last_blocks+=1
	if last_blocks>0:surface_changed.emit(p)
	last_ms=(Time.get_ticks_usec()-start)*.001
	return last_blocks>0

func _rebuild(tx:int,tz:int):
	var key:=tz*NX+tx
	# Split the original 16 m collision box only on the first edit in this area.
	if not blocks.has(key):
		var origin:=(tz&~3)*NX+(tx&~3)
		var body:StaticBody3D=groups[origin]
		for row in 4:
			for column in 4:
				var part:CollisionShape3D=body.get_child(0) if row+column==0 else CollisionShape3D.new()
				part.position=Vector3(column*TILE-6.,-.15,row*TILE-6.)
				part.shape=small_box
				if row+column>0:body.add_child(part)
				blocks[origin+row*NX+column]=part
	var col:CollisionShape3D=blocks[key]
	if not cells.has(key):
		var visible_tile:=MeshInstance3D.new()
		if fork_layout:visible_tile.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC
		visible_tile.position=col.get_parent().position+Vector3(col.position.x,0.,col.position.z)
		visible_tile.material_override=mat
		if fork_layout:visible_tile.layers|=ASPHALT_RECEIVER
		add_child(visible_tile)
		cells[key]=visible_tile
		_retire_flat(key)
		var shape:=HeightMapShape3D.new()
		shape.map_width=SIDE
		shape.map_depth=SIDE
		col.position.y=0.
		col.scale=Vector3.ONE*PITCH
		col.shape=shape
	var data:=PackedFloat32Array()
	var verts:=base_verts.duplicate()
	var normals:=base_normals.duplicate()
	var colors:=base_colors.duplicate()
	data.resize(SIDE*SIDE)
	for z in SIDE:
		var offset:=(tz*RES+z)*W+tx*RES
		for x in SIDE:
			var i:=offset+x
			if wear[i]<=0.:continue
			var j:=z*SIDE+x
			var y:=heights[i]
			data[j]=y/PITCH
			verts[j]=Vector3(x*PITCH-HALF,y,z*PITCH-HALF)
			normals[j]=Vector3(heights[i-1]-heights[i+1],2.*PITCH,heights[i-W]-heights[i+W]).normalized()
			colors[j]=Color(1.-wear[i],1.,1.)
	col.shape.map_data=data
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	var faces:=indices.duplicate()
	if fork_layout:_chips(tx,tz,verts,normals,colors,faces)
	else:_legacy_chips(tx,tz,verts,normals,colors,faces)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=faces
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	cells[key].mesh=mesh

# Faceted asphalt pieces stay in the tile's surface buffer. They cost no
# separate draw or physics body and are re-seated after subsequent edits.
func _legacy_chips(tx:int,tz:int,verts:PackedVector3Array,normals:PackedVector3Array,colors:PackedColorArray,faces:PackedInt32Array):
	var rng:=RandomNumberGenerator.new()
	rng.seed=1184+tx+tz*NX
	var base:=Vector3(tx*TILE-X0+HALF,0.,tz*TILE-Z0+HALF)
	for k in 90:
		var p:=Vector3(rng.randf_range(-HALF+.01,HALF-.01),0,rng.randf_range(-HALF+.01,HALF-.01))
		var idx:=(tz*RES+roundi((p.z+HALF)/PITCH))*W+tx*RES+roundi((p.x+HALF)/PITCH)
		if wear[idx]<.12:continue
		var size:=.045+.145*absf(sin(float(idx)*.729))
		var a:float=idx*2.394
		p.y=height_at(p+base)-.012
		if p.y<-.08:size*=.58
		var u:=Vector3(cos(a),0,sin(a))*size
		var v:=Vector3(-u.z,0,u.x)*.72
		var top:=p+Vector3.UP*size*.62+u*.24
		var ring:=[p+u+v*.6,p-u*.5+v,p-u,p+u*.62-v]
		var shade:=Color(.86,.0,.36+sin(a)*.29)
		for j in 4:
			var start:=verts.size()
			var m:Vector3=ring[j]
			var n:Vector3=ring[(j+1)%4]
			var norm:=(n-top).cross(m-top).normalized()
			for q:Vector3 in [top,m,n]:
				verts.append(q)
				normals.append(norm)
				colors.append(shade)
			faces.append_array(PackedInt32Array([start,start+1,start+2]))

# Five-sided plates and mineral fragments embedded in the shared tile. A
# deterministic cell seed keeps undisturbed debris in place across later edits.
func _chips(tx:int,tz:int,verts:PackedVector3Array,normals:PackedVector3Array,colors:PackedColorArray,faces:PackedInt32Array):
	var rng:=RandomNumberGenerator.new()
	rng.seed=1184+tx+tz*NX
	var base:=Vector3(tx*TILE-X0+HALF,0.,tz*TILE-Z0+HALF)
	for k in 103:
		var p:=Vector3(rng.randf_range(-1.99,1.99),0,rng.randf_range(-1.99,1.99))
		var idx:=(tz*RES+roundi((p.z+HALF)/PITCH))*W+tx*RES+roundi((p.x+HALF)/PITCH)
		if wear[idx]<.105:continue
		var a:float=idx*2.394+k*.27
		var salt:=absf(sin(a*1.325))
		p.y=height_at(p+base)
		var plate:=p.y>-.112 and salt>.61
		var size:float=(.116+.141*salt*salt) if plate else .038+.094*salt
		var u:=Vector3(cos(a),0,sin(a))*size
		var v:=Vector3(-u.z,0,u.x)*(.53+.26*absf(cos(a*.56)))
		var thick:=.038+size*.26 if plate else size*.68
		var tone:=.44+.39*sin(a*1.37)
		var rim:=[u*.84-v*.44,u*(.24+.3*tone)+v,v*.65-u*.81,-u*(.57+.54*tone)-v*.5,v*(-.8-.32*tone)+u*.23]
		var tilt:=Vector3(sin(a*.37)*.24,0.,cos(a*.4)*.28)
		var top:=Vector3.UP+tilt
		top=top.normalized()
		var offset:=verts.size()
		for j in 5:
			var d:Vector3=rim[j]
			d.y=-d.dot(tilt)+thick*.62
			rim[j]=p+d
			verts.append(p+d)
			normals.append(top)
			colors.append(Color(0.,.0 if plate else .32,tone))
		faces.append_array(PackedInt32Array([offset,offset+1,offset+2,offset,offset+2,offset+3,offset,offset+3,offset+4]))
		for j in 5:
			var m:Vector3=rim[j]
			var n:Vector3=rim[(j+1)%5]
			var side:=Vector3.UP.cross(n-m).normalized()
			var d:=verts.size()
			for q:Vector3 in [m,n,p+(n-p)*.91-Vector3.UP*(thick+.038),p+(m-p)*.91-Vector3.UP*(thick+.038)]:
				verts.append(q)
				normals.append(side)
				colors.append(Color(0.,.33,tone))
			faces.append_array(PackedInt32Array([d,d+2,d+1,d,d+3,d+2]))
