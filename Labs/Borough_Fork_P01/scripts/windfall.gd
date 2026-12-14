extends RefCounted

static func mesh_for(leaf:bool):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if leaf:
		var rim=[Vector3(0,0,-.132),Vector3(.056,0,-.04),Vector3(.061,.008,.036),Vector3(.036,0,.086),Vector3(0,.012,.104),Vector3(-.05,0,.078),Vector3(-.072,0,-.018)]
		for i in rim.size():
			st.add_vertex(Vector3(0,.024,.006))
			st.add_vertex(rim[(i+1)%rim.size()])
			st.add_vertex(rim[i])
	else:
		for seg in [[Vector3(-.17,0,.02),Vector3(.03,.008,0),.013],[Vector3(.022,.008,0),Vector3(.235,0,-.056),.01],[Vector3(.02,.008,0),Vector3(.125,.012,.10),.007]]:
			var across=(seg[1]-seg[0]).normalized().cross(Vector3.UP)*seg[2]
			var ridge=Vector3.UP*seg[2]*1.5
			for d in [1.,-1.]:
				for v in [seg[0]+ridge,seg[0]+d*across,seg[1]+ridge,seg[1]+ridge,seg[0]+d*across,seg[1]+d*across*.5]:
					st.add_vertex(v)
	st.generate_normals()
	var mat=StandardMaterial3D.new()
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.93
	st.set_material(mat)
	return st.commit()

static func scatter(g,bits):
	var rng=RandomNumberGenerator.new()
	rng.seed=40321
	var anchors=[]
	for item in g.props:
		if item.kind=="tree":anchors.append(item.origin)
	for z in range(-98,99,4):
		anchors.append(Vector3(rng.randf_range(-6.8,6.8),0,z))
		anchors.append(Vector3(rng.randf_range(-2.,2.),0,z+rng.randf_range(-1.,1.)))
	for x in range(-40,41,3):anchors.append(Vector3(x,0,rng.randf_range(-5.,5.)))
	for leaf in [true,false]:
		var poses=[]
		for a in anchors:
			var count=(12 if leaf else 3) if absf(a.x)>9. and absf(a.z)>7. else (4 if leaf else 1)
			for i in count:
				var p=a+Vector3(rng.randfn(0.,1.6),0.,rng.randfn(0.,1.65))
				if absf(p.x)>11. and absf(p.z)>6.8:continue
				p.y=.076 if absf(p.x)>9. and absf(p.z)>7. else .016
				poses.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(.74,1.34)),p))
		var node=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=mesh_for(leaf)
		mm.instance_count=poses.size()
		node.multimesh=mm
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.name="Leaves" if leaf else "Twigs"
		g.add_child(node)
		for i in poses.size():
			mm.set_instance_transform(i,poses[i])
			var color=Color("887334").lerp(Color("be8142"),rng.randf()) if leaf else Color("654331")
			if leaf and i%3==0:color=Color("728136")
			mm.set_instance_color(i,color.darkened(rng.randf()*.36))
			bits.register(bits.organic,mm,i,"Leaf" if leaf else "Twig",.003 if leaf else .045,false,poses[i])
