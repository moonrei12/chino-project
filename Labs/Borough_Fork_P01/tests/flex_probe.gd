extends "res://tests/run.gd"

func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	var central="central" in OS.get_cmdline_user_args()
	set_meta("lab_course",17 if central else 7)
	var reference=[]
	for gain in [1.,1.5]:
		change_scene_to_file("res://main.tscn")
		await scene_changed
		g=current_scene
		g.mouse_active=false
		g.crowd.toggle()
		for flex in g.track_rigs: flex.enabled=gain>1.
		g.turret.rotation.y=0.
		g.pan_target=0.
		for layer in g.get_children():
			if layer is CanvasLayer: layer.hide()
		var cam=Camera3D.new()
		g.tank_mesh.add_child(cam)
		cam.position=Vector3(6.9 if central else -6.9,1.05,0.)
		cam.look_at(g.tank_mesh.to_global(Vector3(0,.66,0)),Vector3.UP)
		cam.fov=32.
		cam.current=true
		await ticks(8)
		place(g.tank.position,0,10.)
		key(KEY_W)
		var peak=0.
		var best=0
		var largest_error=0.
		var at_rest=0.
		var guide_error=0.
		var gap=0.
		var driven=0.
		var f=g.track_rigs[1 if central else 0]
		var base=f.belt.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var samples=0
		print("START ",Engine.get_process_frames())
		for i in 180:
			await physics_frame
			var pose=Vector3(g.tank.position.z,g.tank_mesh.position.y,g.tank_mesh.rotation.x)
			if gain==1.: reference.append(pose)
			else: largest_error=maxf(largest_error,reference[i].distance_to(pose))
			var hs=PackedFloat32Array()
			for q in f.guides: hs.append(q[0].position.y-q[2].y)
			var spread=Array(hs).max()-Array(hs).min()
			if spread>peak:
				best=i
				peak=spread
			if gain==1. or i%5!=0: continue
			f.rig.force_update_all_bone_transforms()
			var baked=f.belt.bake_mesh_from_current_skeleton_pose()
			var actual=baked.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			driven=maxf(driven,spread)
			var nearest=PackedFloat32Array()
			nearest.resize(8)
			nearest.fill(1.)
			var delta=PackedFloat32Array()
			delta.resize(8)
			for j in base.size():
				var v=base[j]
				if v.y>.55 or v.z<-2.65 or v.z>2.57:
					at_rest=maxf(at_rest,v.distance_to(actual[j]))
				if v.y>.015: continue
				for n in 8:
					var d=absf(v.z-f.stations[n+1])
					if d<nearest[n]:
						nearest[n]=d
						delta[n]=actual[j].y-v.y
			for n in 8:
				guide_error=maxf(guide_error,absf(delta[n]-hs[n]))
			gap=maxf(gap,Array(delta).max()-Array(delta).min())
			samples+=1
		print("RANGE ",peak," frame ",best," samples ",samples)
		if gain>1.:
			check("contact geometry",guide_error<.014 and absf(gap-driven)<.014 and driven>.0 and at_rest<.001,[guide_error,gap,at_rest,driven])
			if not central: check("offset bend",gap>.045,gap)
			check("same drive",largest_error<.00001,[largest_error])
		key(KEY_W,false)
		g.set_physics_process(false)
		g.tank.reset_physics_interpolation()
		await ticks(4)
		print(g.track_rigs[1 if central else 0].heights)
		print(gain," ",g.tank.position," ",g.tank_mesh.rotation," ",g.tank_mesh.position)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
