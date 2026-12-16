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

var fx
func closest(kind):
	var d=INF
	var match_lamp
	for f in fx.sockets:
		if f.kind!=kind:continue
		var r=f.pos.distance_to(g.tank.global_position)
		if r<d:
			d=r
			match_lamp=f
	return match_lamp

func run():
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	fx=g.fixture_damage
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(40)
	for car in g.crowd.parked:
		var obj=car.deform[0]
		var a=obj.mesh.surface_get_arrays(0)
		var bins={}
		var im=obj.get_active_material(0).get_shader_parameter("enamel").get_image()
		if im.is_compressed():im.decompress()
		var z=obj.mesh.get_aabb().end.z
		for k in a[0].size():
			var v=a[0][k]
			if v.x<0. or absf(v.z)<z-.33 or v.y<.17 or v.y>1.35:continue
			var uv=a[Mesh.ARRAY_TEX_UV][k]
			var col=im.get_pixel(floori(uv.x*im.get_width()),floori(uv.y*im.get_height()))
			var key=str(signf(v.z)," ",col.to_html(false).substr(0,2),col.to_html(false).substr(2,2))
			if not bins.has(key):bins[key]=[AABB(v,Vector3.ZERO),0]
			bins[key][0]=bins[key][0].expand(v)
			bins[key][1]+=1
		print("CAR ",obj.name," ",obj.mesh.get_aabb()," ",bins.size())
		var keys=bins.keys()
		keys.sort_custom(func(a1,b1):return bins[a1][1]>bins[b1][1])
		for key in keys.slice(0,16):print("AREA ",key," ",bins[key])
	quit()