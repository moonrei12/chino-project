extends MultiMeshInstance3D
# Four independent contact paths. Only displaced vehicles submit samples.
const LIMIT=1024
var written:=0
var centers:=PackedVector3Array()

# Remove unsupported rubber when the road is cut away after a slide.
func surface_changed(center:Vector3,road):
	for i in mini(written,LIMIT):
		var q=centers[i]
		if q.distance_squared_to(center)>10.:continue
		if absf(road.height_at(q)+(road.paving_height(q) if road.fork_layout else 0.)+.013-q.y)>.018:
			multimesh.set_instance_color(i,Color.BLACK)
			centers[i]=Vector3(0.,-100.,0.)

var paths:={}
var wheels:=PackedInt32Array([0,0,0,0])

func _init():
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.mesh=PlaneMesh.new()
	multimesh.mesh.size=Vector2.ONE
	centers.resize(LIMIT)
	multimesh.instance_count=LIMIT
	multimesh.visible_instance_count=0
	material_override=ShaderMaterial.new()
	material_override.shader=preload("res://scripts/tyre_scrub.gdshader")

func record(g,p,from:Transform3D,to:Transform3D,speed:float):
	var hubs=p.profile.skin.hub_x
	var axle=p.profile.spec.axle_z
	var id=p.node.get_instance_id()
	var state=paths.get_or_add(id,[])
	var width=clampf(p.profile.skin.tyre_radius*.56,.17,.29)
	var road=g.roadbed
	for i in 4:
		var q=Vector3(hubs if i%2 else -hubs,0.,axle if i>=2 else -axle)
		var a=from*q
		var b=to*q
		a.y=0.
		b.y=0.
		if state.size()<=i:state.append(a)
		if state[i].distance_squared_to(a)<.025:a=state[i]
		var d=b-a
		d.y=0.
		var run=d.length()
		if run<.103:continue
		state[i]=b
		if run>.85:continue
		var along=d/run
		var scrub=absf(along.dot(to.basis.x))
		var force=smoothstep(.08,3.9,speed)*.63+.37*scrub
		if force<.035:continue
		a.y=road.height_at(a)+(road.paving_height(a) if road.fork_layout else 0.)
		b.y=road.height_at(b)+(road.paving_height(b) if road.fork_layout else 0.)
		if absf(b.y-a.y)>.085:continue
		var span=(b-a)
		var lateral=Vector3.UP.cross(along)
		var normal=span.normalized().cross(lateral)
		var frame=Basis(lateral*width,normal,span*1.035)
		var slot=written%LIMIT
		centers[slot]=(a+b)*.5+Vector3.UP*.013
		multimesh.set_instance_transform(slot,Transform3D(frame,centers[slot]))
		multimesh.set_instance_color(slot,Color(scrub,.10+.38*force,0.,1.))
		written+=1
		wheels[i]+=1
		if written<=LIMIT:multimesh.visible_instance_count=written
