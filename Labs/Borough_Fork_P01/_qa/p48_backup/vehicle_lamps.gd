extends RefCounted
# R19 reference silhouette, rebuilt for the imported R22 display mesh.
# Both sides share geometry. Lamp visibility follows the existing day/night switches.
const N=16

func ring_mesh(st:SurfaceTool, profile:Array, vertical:bool):
	for j in range(1,profile.size()):
		var a:Vector3=profile[j-1]
		var b:Vector3=profile[j]
		var slope=Vector2(b.y-a.y,a.x-b.x).normalized()
		for i in N:
			for k in [0,1,3,0,3,2]:
				var t=TAU*(i+(k%2))/N
				var q=a if k<2 else b
				var d=Vector3(cos(t),0.,sin(t)) if vertical else Vector3(cos(t),sin(t),0.)
				var axis=Vector3.UP if vertical else Vector3.FORWARD
				var col=Color("aba17a") if b.z==0 else (Color("574d3f") if b.z==1 else Color("81775b"))
				st.set_color(col)
				st.set_normal(d*slope.x+axis*slope.y)
				st.add_vertex(d*q.x+axis*q.y)

func build(g):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	ring_mesh(st,[Vector3(.084,-.155,0),Vector3(.084,-.135,2),Vector3(.073,-.126,0),Vector3(.038,-.126,2),Vector3(.038,-.079,2)],true)
	ring_mesh(st,[Vector3(.001,-.126,2),Vector3(.056,-.104,2),Vector3(.088,-.066,0),Vector3(.099,-.025,0),Vector3(.097,.064,0),Vector3(.104,.069,1),Vector3(.105,.097,2),Vector3(.097,.109,0),Vector3(.081,.109,0),Vector3(.076,.099,1)],false)
	st.index()
	var shell=st.commit()
	var metal=StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo=true
	metal.vertex_color_is_srgb=true
	metal.metallic=.24
	metal.roughness=.56
	metal.cull_mode=BaseMaterial3D.CULL_DISABLED
	shell.surface_set_material(0,metal)
	var glass=SphereMesh.new()
	glass.radius=.077
	glass.height=.154
	glass.radial_segments=N
	glass.rings=5
	for light in g.lights:
		var body=MeshInstance3D.new()
		body.mesh=shell
		body.name="HeadlampL" if light.position.x<0 else "HeadlampR"
		g.tank_mesh.add_child(body)
		body.position=Vector3(signf(light.position.x)*1.426,1.957,-1.966)
		var lens=MeshInstance3D.new()
		lens.name="Lens"
		body.add_child(lens)
		lens.mesh=glass
		lens.position.z=-.099
		lens.scale.z=.17
		var finish=StandardMaterial3D.new()
		finish.albedo_color=Color("87867a")
		finish.roughness=.19
		finish.metallic=.36
		finish.emission=light.light_color
		finish.emission_energy_multiplier=6.8
		finish.emission_enabled=light.visible
		lens.material_override=finish
		light.reparent(body,false)
		light.position=lens.position+Vector3.FORWARD*.025
		light.visibility_changed.connect(func():finish.emission_enabled=light.visible)
