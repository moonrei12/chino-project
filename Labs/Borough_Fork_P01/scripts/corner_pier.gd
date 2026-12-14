extends Node3D
# Quoin at the inside turn. A triangular footprint joins the two party walls.
func build(game,at:Vector3,axis:float,angle:float,heel:float,finishes):
	name="CornerPier"
	position=at
	rotation.y=deg_to_rad(axis)
	var half=heel*cos(angle*.5)
	var front=-heel*sin(angle*.5)
	var back=-3./cos(angle*.5)
	var surf=SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var bottom=.71*i
		var cap=i in [0,4,5,10,15]
		var z=front+(.22 if cap else .11)+(.047 if i%2==0 else .0)
		var x=half+(.062 if cap else .028)
		var shade=Color("af9f85") if cap else Color("827463")
		for strip in [[bottom,bottom+.65,x,z],[bottom+.65,bottom+.71,x+.014,z+.027]]:
			var low:float=strip[0]
			var high:float=strip[1]
			var w:float=strip[2]
			var lip:float=strip[3] if low==bottom else front+.02
			var pts=[Vector3(-w,low,lip),Vector3(w,low,lip),Vector3(0,low,back),Vector3(-w,high,lip),Vector3(w,high,lip),Vector3(0,high,back)]
			for k in [0,3,1,1,3,4,1,4,2,4,5,2,2,5,0,0,5,3,3,5,4,0,1,2]:
				surf.set_color(shade.srgb_to_linear())
				surf.set_uv(Vector2(pts[k].x,pts[k].y)*.45)
				surf.add_vertex(pts[k])
	surf.generate_normals()
	surf.generate_tangents()
	var mi=MeshInstance3D.new()
	mi.mesh=surf.commit()
	mi.material_override=finishes.Trim
	add_child(mi)
	var body=StaticBody3D.new()
	body.collision_layer=game.HARD
	body.collision_mask=0
	add_child(body)
	var hull=CollisionShape3D.new()
	var shape=ConvexPolygonShape3D.new()
	var points=PackedVector3Array()
	for y in [0.,11.36]:
		points.append_array([Vector3(-half,y,front+.12),Vector3(half,y,front+.12),Vector3(0,y,back)])
	shape.points=points
	hull.shape=shape
	body.add_child(hull)
	set_meta("screen_wall",AABB(Vector3(-half,0,back),Vector3(half*2,11.36,-back)))
