extends RefCounted
# The outside of a block is divided into bays. The core always stays solid.
const DEPTH:=3.
const OPEN_HEIGHT:=3.48
var faces=[]
var cells=[]
var deepest:=0.
var last_speed:=0.
var last_depth:=0.
var last_normal:=Vector3.ZERO
var last_face:=-1
var row_start:=0
var cut_count:=0
var fall=preload("res://scripts/facade_fall.gd").new()
var g

func setup(game):
	g=game
	g.add_child(fall)

func add_face(at:Vector3,n:Vector3,width:float,parents:Array,prototype:bool=false):
	var tangent:=n.cross(Vector3.UP)
	var count:=roundi(width/2.)
	var span:=width/count
	var id:=faces.size()
	var bays=[]
	for i in count:
		var mid:=at+tangent*((i+.5)*span-width*.5)
		var size:=n.abs()*DEPTH+tangent.abs()*span+Vector3.UP*OPEN_HEIGHT
		var center:=mid+n*DEPTH*.5+Vector3.UP*OPEN_HEIGHT*.5
		var body:StaticBody3D=g.walls[i].body if prototype else g._static(center,size,g.WALL)
		body.set_meta("outer_bay",id)
		body.set_meta("outer_index",i)
		var bay={"body":body,"at":mid,"depth":0.,"rect":g._rect(center,size),"art":null}
		bays.append(bay)
		if not prototype:cells.append(bay)
	if prototype:row_start=id
	faces.append({"at":at,"n":n,"t":tangent,"span":span,"bays":bays,"parents":parents,"prototype":prototype})

func block(mid:Vector3,w:float,h:float,d:float,roots:Array):
	var x:=w*.5
	var z:=d*.5
	var core:StaticBody3D=g._hard(mid+Vector3.UP*h*.5,Vector3(w-6.,h,d-6.))
	core.set_meta("catalog","BuildingCore")
	# The upper storey is continuous, even above a breached ground floor.
	g._static(mid+Vector3.UP*(h+OPEN_HEIGHT)*.5,Vector3(w,h-OPEN_HEIGHT,d),g.HARD)
	for sign_side in [-1.,1.]:
		var n:Vector3=Vector3.RIGHT*sign_side
		add_face(mid-n*x,n,d,roots)
		n=Vector3.BACK*sign_side
		add_face(mid-n*z,n,w-6.,roots)

# Accumulate sustained drive only on a physical, outward-facing shop contact.
# The forward sweep also rejects a stale stop normal after turning away.
var pressing:StaticBody3D
var pressure_s:=0.
var contact_test:=KinematicCollision3D.new()
var entry_speed:=0.
func stop_pressure():
	pressing=null
	pressure_s=0.

# Jolt may return the far corner first when the front edge is flush with
# several bays. Test the actual touching strip against the pane between posts.
func _glass(f:Dictionary,bay:Dictionary,stage:int):
	if bay.slot==0:
		f.apex.break_pane(bay,stage)
		return
	var basis:Basis=g.tank.basis
	var half:Vector2=g.common.half_size()
	var nose:Vector3=g.tank.position+basis.z*signf(f.n.dot(basis.z))*half.y
	var found=false
	for panel in f.bays:
		if panel.depth>0.:continue
		var tangent:float=(nose-panel.at).dot(f.t)
		var slope:float=basis.x.dot(f.t)
		if absf(slope)<.1:continue
		var reach:float=f.span*.5-.23
		var end1:float=(-reach-tangent)/slope
		var end2:float=(reach-tangent)/slope
		var lo:=maxf(-half.x,minf(end1,end2))
		var hi:=minf(half.x,maxf(end1,end2))
		if hi-lo<.035:continue
		var contact_x:=hi if f.n.dot(basis.x)>0. else lo
		if (nose+basis.x*contact_x-panel.at).dot(f.n)<-.047:continue
		f.apex.break_pane(panel,stage)
		found=true
	if not found:f.apex.break_pane(bay,stage)

func press(axis:Vector3,dt:float)->bool:
	if not is_instance_valid(pressing):return false
	var id:int=pressing.get_meta("outer_bay")
	var f:Dictionary=faces[id]
	var slot:int=pressing.get_meta("outer_index")
	var bay:Dictionary=f.bays[slot]
	var n:Vector3=f.n
	var alignment:=axis.dot(n)
	if axis.is_zero_approx():
		pressure_s=0.
		return false
	if alignment<.56 or bay.depth>.001 or not g.tank.test_move(g.tank.transform,axis*.015,contact_test):
		stop_pressure()
		return false
	var live=contact_test.get_collider()
	if not live or live.get_meta("outer_bay",-1)!=id or contact_test.get_normal().dot(n)>-.72:
		stop_pressure()
		return false
	pressure_s+=dt*alignment
	if pressure_s>=.09 and pressure_s-dt*alignment<.09:_glass(f,bay,1)
	if pressure_s>=.34 and pressure_s-dt*alignment<.34:_glass(f,bay,2)
	if pressure_s<.81:return false
	stop_pressure()
	var depth:=clampf(.77+.18*entry_speed,.77,1.10)
	return _cut(id,slot,n,depth,entry_speed)

func impact(body:StaticBody3D,velocity:Vector3,normal:Vector3,driving:=false)->bool:
	var id:int=body.get_meta("outer_bay")
	var f:Dictionary=faces[id]
	var n:Vector3=f.n
	var vn:=velocity.dot(n)
	var slot:int=body.get_meta("outer_index")
	stop_pressure()
	if normal.dot(n)>-.72 or vn<=0.:return false
	if f.has("apex") and vn<1.8 and f.bays[slot].depth<=.001:
		if velocity.normalized().dot(n)<.56:return false
		pressing=body
		entry_speed=vn
		if vn>.25:_glass(f,f.bays[slot],2 if vn>=.84 and not driving else 1)
		return false
	if vn<1.15 or normal.dot(n)>-.75 or last_face==id:return false
	var depth:=DEPTH*minf(1.,vn/g.common.facade_full_speed)
	return _cut(id,slot,velocity,depth,vn)

func _cut(id:int,slot:int,velocity:Vector3,depth:float,measured:float)->bool:
	var f:Dictionary=faces[id]
	var n:Vector3=f.n
	var vn:=velocity.dot(n)
	if f.bays[slot].depth+.015>=depth:return false
	var tangent:Vector3=f.t
	var basis:Basis=g.tank.basis
	var half:Vector2=g.common.half_size()
	var reach:=half.x*absf(tangent.dot(basis.x))+half.y*absf(tangent.dot(basis.z))
	var lead:=depth*velocity.dot(tangent)/vn
	var affected=[]
	for j in f.bays.size():
		var bay:Dictionary=f.bays[j]
		var side:float=(bay.at-g.tank.position).dot(tangent)
		if j!=slot and absf(side-.5*lead)>reach+.5*(f.span+absf(lead))+.025:continue
		if bay.depth>=depth:continue
		affected.append(j)
	if affected.is_empty():return false
	last_speed=measured
	last_depth=depth
	last_face=id
	last_normal=n
	for j in affected:
		if f.prototype:g._damage_wall(j,2,f.bays[j].at+Vector3.UP*1.4,depth)
		else:open(id,j,depth)
	return true

func release():
	if last_face<0:return
	var f:Dictionary=faces[last_face]
	var half:Vector2=g.common.half_size()
	var b:Basis=g.tank.basis
	var extent:=half.x*absf(last_normal.dot(b.x))+half.y*absf(last_normal.dot(b.z))
	if (g.tank.position-f.at).dot(last_normal)+extent<-.12 or absf((g.tank.position-f.at).dot(f.t))>f.span*f.bays.size()*.5+4.:
		last_face=-1

func open(id:int,index:int,depth:float):
	var f:Dictionary=faces[id]
	var bay:Dictionary=f.bays[index]
	var n:Vector3=f.n
	var t:Vector3=f.t
	var at:Vector3=bay.at
	var old:float=bay.depth
	depth=clampf(depth,0.,DEPTH)
	if depth<=old:return
	if old==0.:cut_count+=1
	bay.depth=depth
	deepest=maxf(deepest,depth)
	if f.has("apex"):
		f.apex.damage(f,index,old)
		return
	var left:=DEPTH-depth
	var body:StaticBody3D=bay.body
	var size:Vector3=n.abs()*maxf(.002,left)+t.abs()*f.span+Vector3.UP*OPEN_HEIGHT
	var center:=at+n*(DEPTH+depth)*.5+Vector3.UP*OPEN_HEIGHT*.5
	if left<.002:
		body.collision_layer=0
	else:
		body.position=center
		body.get_child(0).shape.size=size
		body.force_update_transform()
	bay.rect=g._rect(center,size)
	if f.prototype:
		var w:Dictionary=g.walls[index]
		w.rect=bay.rect
		w.depth=depth
		w.rubble.position.x=at.x+.30*depth
		w.rubble.scale.x=depth/DEPTH
	else:
		# Clip just this ground-floor bay. Keep upper floors, shop textures and shadows.
		var cut:Rect2=g._rect(at+n*(depth-1.45)*.5,n.abs()*(depth+1.45)+t.abs()*(f.span+.008))
		for root in f.parents:
			var dims:Vector3=root.get_meta("footprint")
			if g._rect(root.position,dims*2.).grow(1.5).intersects(cut):
				g.cover.breach(root,id*100+index,cut)
		if bay.art==null:bay.art=lining(at,n,f.span,index)
		bay.art.scale.x=depth/DEPTH
		restart_dust(bay.art)
		for k in range(maxi(0,index-1),mini(index+2,f.bays.size())):
			var near:Dictionary=f.bays[k]
			if near.art==null:continue
			near.art.get_node("Left").visible=k==0 or f.bays[k-1].depth<near.depth-.01
			near.art.get_node("Right").visible=k==f.bays.size()-1 or f.bays[k+1].depth<near.depth-.01
	g.concrete.pieces.masonry(g,at+n*old,n,f.span,depth-old)
	g.dirty_grid=true

func restart_dust(art:Node3D):
	# Duplicated bays do not inherit signal connections. Arm each on first use.
	var dust:CPUParticles3D=art.get_node("Dust")
	if not dust.finished.is_connected(dust.hide):dust.finished.connect(dust.hide)
	dust.show()
	dust.restart()

func lining(at:Vector3,n:Vector3,width:float,index:int,register_view:bool=true)->Node3D:
	var kit=g.kit
	var node:Node3D=kit.root(g,"BrokenShop",at)
	node.basis=Basis(n,Vector3.UP,n.cross(Vector3.UP))
	var dust=g.breach._dust(node)
	dust.name="Dust"
	dust.position=Vector3(.14,1.2,0.)
	if not register_view and g.fork_mode:
		preload("res://scripts/broken_masonry.gd").new().assemble(g,node,width,index)
		return node
	kit.box(node,Vector3(1.5,.04,0.),Vector3(3.,.08,width),"cement")
	kit.box(node,Vector3(2.97,1.74,0),Vector3(.08,3.48,width),"brick" if index%2 else "cement")
	kit.box(node,Vector3(1.5,3.48,0),Vector3(3.,.11,width),"cement")
	kit.box(node,Vector3(2.9,.34,0),Vector3(.15,.5,width),"594939")
	for side in [-1.,1.]:
		var end=kit.root(node,"Left" if side<0. else "Right",Vector3(0.,0.,side*width*.5))
		kit.box(end,Vector3(1.5,1.7,0.),Vector3(3.,3.4,.08),"brick")
		for j in 18:
			var w=.11+.16*absf(sin(j*14.17+side))
			kit.box(end,Vector3(.05,.1+j*.193,-side*w*.45),Vector3(.36,.18,w),"915a47" if j%3 else "cement",Vector3(.05,side*.14,0.))
	for j in 8:
		var z=width*((j+.5)/8.-.5)
		kit.box(node,Vector3(.23,3.41,z),Vector3(.58,.16+.16*absf(sin(j)),width*.124),"cement",Vector3(0.,.08,j*.03))
		if j%2:kit.box(node,Vector3(.13,3.22,z),Vector3(.026,.52,.026),"+674330",Vector3(.3,.1,.13*j))
	kit.flush()
	if register_view:g.cover.add(node,AABB(Vector3(-.15,0,-width*.5),Vector3(3.2,3.55,width)),true)
	return node

# Evaluate visibility against the intact street first. Commit the openings
# only after all recipients of this event have been selected.
func burst(h:Dictionary)->int:
	var source:Vector3=h.point-h.dir*.12
	if source.y>OPEN_HEIGHT+.15:return 0
	var direct=h.get("wall",{}).get("collider")
	var edits=[]
	for id in faces.size():
		var f:Dictionary=faces[id]
		var offset:Vector3=source-f.at
		var normal:float=offset.dot(f.n)
		var along:float=offset.dot(f.t)
		if normal< (-5.65 if f.get("stepped",false) else -3.5) or normal>DEPTH+.2 or absf(along)>f.span*f.bays.size()*.5+3.5:continue
		for i in f.bays.size():
			var bay:Dictionary=f.bays[i]
			if bay.depth>=DEPTH:continue
			var gap:float=bay.depth-((source-bay.at).dot(f.n) if f.get("stepped",false) else normal)
			# A convex return can be behind its tangent plane. A direct
			# contact is authoritative, while indirect neighbours still need LOS.
			if gap<-.02 and direct!=bay.body:continue
			var side:float=absf((bay.at-source).dot(f.t))
			var radius:=Vector2(gap,side*.88).length()
			var primary:bool=direct==bay.body
			if not primary and radius>3.25:continue
			var point:Vector3=bay.at+f.n*(bay.depth+.04)+Vector3.UP*clampf(source.y,.48,2.85)
			if not primary:
				var wall=g.flights.ray(source,point)
				if wall and wall.collider!=bay.body:continue
			var strength:=1. if primary else 1.-smoothstep(.12,3.35,radius)
			if strength<.11:continue
			edits.append([id,i,strength,point,primary])
	for edit in edits:
		var f:Dictionary=faces[edit[0]]
		var slot:int=edit[1]
		var bay:Dictionary=f.bays[slot]
		var next:=minf(DEPTH,bay.depth+edit[2]*1.92)
		if edit[4]:fall.start(f,bay,h.point)
		if f.prototype:
			g._damage_wall(slot,2 if edit[4] else 1,edit[3],DEPTH if edit[4] else next)
		else:
			open(edit[0],slot,next)
			if f.has("apex"):
				f.apex.shock_window(f,slot,edit[4])
	return edits.size()
