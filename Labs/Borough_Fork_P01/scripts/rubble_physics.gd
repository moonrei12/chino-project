extends RefCounted
# Pool shared by heavy blocks and small street dividers. No layer in DRIVE.
const LAYER=128
const ROAD=32
var pool=[]
var resting
var cursor=0
var generation=0
var rng=RandomNumberGenerator.new()
var finish:StandardMaterial3D
var brick:StandardMaterial3D

class Piece extends RigidBody3D:
	var roadbed
	var rest_source:Array
	var points:PackedVector3Array
	var born:Vector3
	var launch_speed=0.
	var batch=0
	var corrected=0
	var marked=false
	func bottom(t:Transform3D)->float:
		var y=INF
		for v in points: y=minf(y,(t*v).y)
		return y
	func _integrate_forces(state:PhysicsDirectBodyState3D):
		# Jolt resolves impacts. Limit residual contact tolerance on the planar lab road.
		var t=state.transform
		var y=bottom(t)-roadbed.height_at(t.origin)
		if y<-.0005:
			t.origin.y-=y
			state.transform=t
			corrected+=1
		if not marked:
			marked=true
			launch_speed=state.linear_velocity.length()

func triangle(st,a,b,c,tint):
	var normal=(c-a).cross(b-a).normalized()
	if normal.dot(a)<0.:
		var swap=c
		c=b
		b=swap
		normal=-normal
	st.set_color(tint)
	st.set_normal(normal)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func create(g,i):
	var piece=Piece.new()
	piece.roadbed=g.roadbed
	var r=[.073,.107,.151,.195][i%4]
	var ring=PackedVector3Array()
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint=Color("87847c").lightened(rng.randf_range(.02,.21))
	for sign_y in [-1.,1.]:
		for j in 6:
			var a=TAU*(j+rng.randf_range(-.14,.14))/6.
			var d=r*rng.randf_range(.67,1.08)
			ring.append(Vector3(d*cos(a),sign_y*r*rng.randf_range(.38,.76),d*sin(a)*.83))
	var hull=ConvexPolygonShape3D.new()
	hull.points=ring
	hull.margin=.002
	# Use the exact same hull for rendering and contact, including after rotation.
	var points=hull.points
	var volume=0.
	# Build triangular facets from the convex hull of the irregular sample points.
	var mesh=MeshInstance3D.new()
	for a in points.size():
		for b in range(a+1,points.size()):
			for c in range(b+1,points.size()):
				var normal=(points[b]-points[a]).cross(points[c]-points[a])
				if normal.length_squared()<1.e-12: continue
				normal=normal.normalized()
				var d=normal.dot(points[a])
				var outside=true
				for v in points:
					if (normal.dot(v)-d)*signf(d)>.000001:
						outside=false
						break
				if not outside: continue
				triangle(st,points[a],points[b],points[c],tint.darkened(rng.randf_range(0.,.23)))
				volume+=absf(points[a].dot(points[b].cross(points[c])))/6.
	if g.fork_mode:piece.rest_source=st.commit_to_arrays()
	mesh.mesh=st.commit()
	mesh.material_override=finish
	piece.add_child(mesh)
	var col=CollisionShape3D.new()
	col.shape=hull
	piece.add_child(col)
	piece.points=points
	piece.mass=maxf(.08,volume*g.common.rubble_density)
	piece.continuous_cd=true
	piece.linear_damp=.19
	piece.angular_damp=.79
	piece.collision_layer=LAYER
	piece.collision_mask=g.Shared.WORLD|ROAD|LAYER|256
	var material=PhysicsMaterial.new()
	material.friction=.76
	material.bounce=.19
	piece.physics_material_override=material
	piece.freeze=true
	piece.position=Vector3(0,-12-i,0)
	piece.hide()
	g.add_child(piece)
	pool.append(piece)

func setup(g):
	rng.seed=40816
	finish=StandardMaterial3D.new()
	finish.roughness=.96
	finish.vertex_color_use_as_albedo=true
	finish.vertex_color_is_srgb=true
	brick=finish.duplicate()
	brick.albedo_color=Color("da9272")
	for i in g.common.rubble_limit: create(g,i)
	if g.fork_mode:
		resting=preload("res://scripts/resting_masonry.gd").new()
		g.add_child(resting)
		resting.setup(pool)

func scatter(g,center:Vector3,yaw:float,push:Vector3,exploded:bool,small:bool):
	generation+=1
	var count=12 if small else 24
	var cols=count/4
	var rot=Basis(Vector3.UP,yaw)
	var phase=rng.randf_range(0.,TAU)
	for i in count:
		var b=pool[cursor]
		if resting:resting.release(b)
		cursor=(cursor+1)%pool.size()
		var tier=i/cols
		var dx=((i%cols)-.5*(cols-1))*(.65 if small else .53)
		var dz=-.202 if tier%2==0 else .202
		var local=Vector3(dx,.255+.41*(tier/2),dz)
		b.freeze=true
		b.transform=Transform3D(rot,center+rot*local)
		b.set_meta("masonry",false)
		b.get_child(0).material_override=finish
		b.collision_mask=g.Shared.WORLD|ROAD|LAYER|256
		b.born=b.position
		b.batch=generation
		b.marked=false
		b.corrected=0
		b.show()
		b.reset_physics_interpolation()
		b.freeze=false
		b.sleeping=false
		b.linear_velocity=Vector3.ZERO
		b.angular_velocity=Vector3.ZERO
		var angle=phase+i*2.39996
		var spread=Vector3(sin(angle),0,cos(angle))
		var radial=rot*Vector3(dx*.47,0,dz*2.).normalized()
		var dir=(radial*.65+spread*.72).normalized()
		var power=g.common.rubble_kick if exploded else g.common.rubble_kick*.42
		var kick=(dir+Vector3.UP*rng.randf_range(.61,1.16))*power*pow(b.mass,.68)
		b.apply_central_impulse(kick+push*b.mass)
		b.angular_velocity=Vector3(rng.randf_range(-6.,6.),rng.randf_range(-5.,5.),rng.randf_range(-6.,6.))

# A one-way debris collider follows the visual vehicle. DRIVE ignores this layer.
const SHELL_CONTACT:=1024
const PAVING:=2048
var catcher:AnimatableBody3D
var touches:=0
var facade_count:=0

func catcher_box(size:Vector3,offset:Vector3,roll:float=0.,pitch:float=0.):
	var part:=CollisionShape3D.new()
	part.shape=BoxShape3D.new()
	part.shape.size=size
	part.position=offset
	part.rotation=Vector3(pitch,0.,roll)
	catcher.add_child(part)

func connect_shell(g):
	catcher=AnimatableBody3D.new()
	catcher.name="LooseMasonryContact"
	catcher.sync_to_physics=false
	catcher.collision_layer=SHELL_CONTACT
	catcher.collision_mask=0
	catcher.physics_material_override=PhysicsMaterial.new()
	catcher.physics_material_override.friction=.24
	# Leave a real gap below the belly. Both tread bands still touch the road.
	catcher_box(Vector3(2.52,.87,5.58),Vector3(0,.94,0))
	for side in [-1.,1.]:
		catcher_box(Vector3(.64,1.16,5.8),Vector3(side*1.46,.59,0.))
		catcher_box(Vector3(.66,.14,5.68),Vector3(side*1.49,1.34,0.),-side*.32)
		catcher_box(Vector3(2.38,.17,1.47),Vector3(0.,1.51,side*2.24),0.,side*.29)
	catcher_box(Vector3(2.14,.83,2.49),Vector3(0,1.9,0))
	for side in [-1.,1.]:
		catcher_box(Vector3(1.16,.14,2.55),Vector3(side*.53,2.42,0.),-side*.30)
	g.add_child(catcher)
	# Match the raised pavement without adding any layer to the controller mask.
	for x in [-25.75,25.75]:
		for side in [-1.,1.]:
			g._static(Vector3(x,.03,side*24.75),Vector3(33.5,.06,35.5),PAVING)
			g._static(Vector3(x,.03,side*91.),Vector3(33.5,.06,75.),PAVING)
	catcher.transform=g.tank.transform
	for b in pool:
		b.contact_monitor=true
		b.max_contacts_reported=4
		b.body_entered.connect(_contact.bind(b))

func _contact(other,b):
	if other==catcher and b.get_meta("masonry",false):
		touches+=1
		b.set_meta("touched",true)

func masonry(g,at:Vector3,n:Vector3,width:float,advance:float):
	generation+=1
	var t:=n.cross(Vector3.UP)
	var count:=clampi(8+roundi(advance*2.),8,14)
	for i in count:
		var b=pool[cursor]
		if resting:resting.release(b)
		cursor=(cursor+1)%pool.size()
		var low:=i<4
		var z:=width*((float(i%4)+.5)/4.-.5)
		var y:=.24 if low else 2.86+.58*floori((i-4)/4.)+rng.randf_range(-.04,.04)
		var forward:=minf(advance*.45,.31) if low else rng.randf_range(-.5,.15)
		var at_piece:=at+n*forward+t*z+Vector3.UP*y
		b.freeze=true
		b.transform=Transform3D(Basis(Vector3.UP,rng.randf()*TAU),at_piece)
		b.collision_mask=g.Shared.WORLD|ROAD|LAYER|256|SHELL_CONTACT|PAVING
		b.set_meta("masonry",true)
		b.set_meta("touched",false)
		b.get_child(0).material_override=brick if i%3 else finish
		b.born=b.position
		b.batch=generation
		b.corrected=0
		b.marked=false
		b.show()
		b.reset_physics_interpolation()
		b.freeze=false
		b.sleeping=false
		var v:=rng.randf_range(.38,1.2) if low else rng.randf_range(.35,1.95)
		b.linear_velocity=-n*v+t*rng.randf_range(-.77,.77)+Vector3.UP*(.48 if low else -rng.randf_range(.15,1.9))
		b.angular_velocity=Vector3(rng.randf_range(-5.,5.),rng.randf_range(-4.,4.),rng.randf_range(-6.,6.))
		facade_count+=1
