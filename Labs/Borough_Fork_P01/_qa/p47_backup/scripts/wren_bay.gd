extends RefCounted
# Shared, car-local insert. Map coordinates in texels, vehicle dimensions in metres.
static var shared:ArrayMesh
static func install(root:Node3D)->MeshInstance3D:
	if not shared:
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var xs=[0,20,32,98,112,124,369,381,395,405,472,484,512]
		var zs=[0,14,73,88,105,158,168,179,205,215,284,299,313,374,386,440,465,512]
		for j in zs.size()-1:
			for i in xs.size()-1:
				var a=_pos(xs[i],zs[j])
				var b=_pos(xs[i+1],zs[j])
				var c=_pos(xs[i+1],zs[j+1])
				var d=_pos(xs[i],zs[j+1])
				_quad(st,a,b,c,d,true)
				for edge in [[a,b,j==0],[b,c,i==xs.size()-2],[c,d,j==zs.size()-2],[d,a,i==0]]:
					if edge[2]:
						var p:Vector3=edge[0]
						var q:Vector3=edge[1]
						_quad(st,p,q,Vector3(q.x,.23,q.z),Vector3(p.x,.23,p.z),false)
		# Wheel-house liners and inner lips close the gap to the wing.
		for sign_x in [-1.,1.]:
			var stations=[Vector2(-2.15,.696),Vector2(-1.94,.748),Vector2(-1.68,.794),Vector2(-1.33,.835),Vector2(-.94,.872)]
			for k in stations.size()-1:
				var s:Vector2=stations[k]
				var t:Vector2=stations[k+1]
				var a=Vector3(.708*sign_x,s.y,s.x)
				var b=Vector3(.708*sign_x,t.y,t.x)
				var lip=Vector3(.066*sign_x,.009,0.)
				_quad(st,a,b,Vector3(b.x,.49,b.z),Vector3(a.x,.49,a.z),false)
				_quad(st,a,a+lip,b+lip,b,false)
		st.index()
		shared=st.commit()
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://scripts/wren_bay.gdshader")
		mat.set_shader_parameter("pigment",preload("res://assets/borough/Hatch28/Bay_Color.res"))
		mat.set_shader_parameter("detail_map",preload("res://assets/borough/Hatch28/Bay_Structure.res"))
		shared.surface_set_material(0,mat)
	var insert=MeshInstance3D.new()
	insert.name="Wren_Bay"
	insert.mesh=shared
	insert.visible=false
	insert.extra_cull_margin=.5
	root.add_child(insert)
	return insert

static func _pos(x:int,z:int)->Vector3:
	var h=.585
	if z>=14 and z<=73:h=.65
	if x>=124 and x<=369 and z>=105 and z<=158:h=.69
	if x>=124 and x<=369 and z>=179 and z<=374:h=.759
	if x>=405 and x<=472 and z>=105 and z<=284:h=.696
	if x>=32 and x<=98 and z>=105 and z<=205:h=.675
	if z>=465:h=.721
	if x==0 or x==512:h=.66
	return Vector3((float(x)/512.-.5)*1.56,h,-2.17+float(z)/512.*1.27)

static func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,top:bool):
	var normal=(d-b).cross(c-a).normalized()
	for p in [a,b,c,a,c,d]:
		st.set_normal(normal)
		st.set_uv(Vector2(p.x/1.56+.5,(p.z+2.17)/1.27))
		st.set_color(Color.WHITE if top else Color.BLACK)
		st.add_vertex(p)
