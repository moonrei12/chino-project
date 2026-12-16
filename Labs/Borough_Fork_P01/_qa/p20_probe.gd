extends "res://tests/run.gd"

func run():
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(90)
	var a=g.get_node("Apex")
	g.tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(114.)),a.to_global(Vector3(2.3,0.,10.6)))
	g.tank.reset_physics_interpolation()
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await ticks(70)
	check("native",root.scaling_3d_scale==1.0 and root.msaa_3d==Viewport.MSAA_2X and not g.crowd.enabled)
	for night in [false,true]:
		if night:g._set_night(true)
		await ticks(80)
		var sets={"apex":[],"row":[],"ground":[],"other":[]}
		var lamps=[]
		var types={}
		var casters={}
		for n in g.find_children("*","Light3D",true,false):
			if n==g.sun or not n.is_visible_in_tree():continue
			lamps.append(n)
			var key=str(n.get_class(),"-",n.shadow_enabled)
			types[key]=types.get(key,0)+1
		for n in g.find_children("*","GeometryInstance3D",true,false):
			if not n.is_visible_in_tree() or n.cast_shadow!=1:continue
			var top=n
			while top.get_parent()!=g:top=top.get_parent()
			var kind="other"
			if top==g.roadbed or n.material_override==g.roadbed.flat.mesh.material:kind="ground"
			elif top==a:kind="apex"
			elif top.get_script()==preload("res://scripts/row_frontage.gd"):kind="row"
			sets[kind].append(n)
			if kind=="row" or kind=="apex":
				if n is MeshInstance3D and n.mesh is ArrayMesh:
					var key=String(n.name).get_slice("_",1)
					if not casters.has(key):casters[key]=[n.mesh.shadow_mesh!=null,n.mesh.surface_get_array_len(0)]
		print("LIGHTS ",night," ",types," ",casters)
		for mode in ["full","lamps","shadow","row","apex","ground","other","again"]:
			var items=sets.get(mode,[])
			for obj in items:obj.cast_shadow=0
			if mode=="lamps":
				for obj in lamps:obj.hide()
			if mode=="shadow":g.sun.shadow_enabled=false
			for i in 35:await process_frame
			begin(tag+("_night_" if night else "_day_")+mode)
			for i in 119:await process_frame
			finish()
			var total=Vector3.ZERO
			for r in frames:total+=Vector3(r[1],r[2],r[4])
			print("GPU ",night," ",mode," ",total/frames.size())
			if mode=="full":await snap(phase)
			for obj in items:obj.cast_shadow=1
			if mode=="lamps":
				for obj in lamps:obj.show()
			if mode=="shadow":g.sun.shadow_enabled=true
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
