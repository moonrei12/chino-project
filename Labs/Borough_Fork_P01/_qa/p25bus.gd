extends "res://tests/run.gd"
var s
func click(at,down=true,button=MOUSE_BUTTON_LEFT):
	var e=InputEventMouseButton.new()
	e.device=61
	e.position=at
	e.pressed=down
	e.button_index=button
	g._input(e)
	g._unhandled_input(e)

func probe(f,i,x,y):
	var at=f.bays[i].at+f.t*x+Vector3.UP*y
	return s.pick(at-f.n*2.,f.n,4.,true)

func run():
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	s=g.surface_hits
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(85)
	var car=g.crowd.parked[0]
	for m in car.profile.parts:
		var mat=m.get_active_material(0)
		print("PIECE ",m.name," ",m.mesh.get_aabb()," ",mat.shader.resource_path if mat is ShaderMaterial else mat," ",m.is_visible_in_tree())
	for m in car.node.get_children():
		if m is MultiMeshInstance3D and m.visible:print("EXTRA ",m.name," ",m.material_override)
	for y in [.6,1.15,1.45,1.9,2.3,2.8,3.2,3.5,3.9]:
		var data=""
		for i in range(-10,11):
			var h=s.vehicle_hit(car,car.node.to_global(Vector3(2.,y,i*.5)),car.node.to_global(Vector3(.1,y,i*.5)))
			data+=("G" if h.get("type")=="car_glass" else "X") if h else "-"
			if h and i==2:
				var mat=h.obj.get_active_material(0)
				if mat.get_shader_parameter("enamel"):print("UV ",y," ",h.local," ",h.uv," ",s.channel(mat.get_shader_parameter("enamel"),h.uv)," ",s.channel(mat.get_shader_parameter("packed_orm"),h.uv))
		print("SIDE ",y," ",data)
	quit()
