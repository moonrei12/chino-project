extends "res://tests/p47_drive.gd"
# Diagnostic only. Restore visibility and retain the vehicle physics in both samples.
func sample(label,n):
	await ticks(32)
	begin("p47audit_"+label)
	await ticks(n)
	finish()
	print("SAMPLE ",label," frames ",buf.size()," camera ",g.view_panel.values)

func run():
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	g.view_panel.path=g.view_panel.PROFILE
	g.view_panel._load_settings()
	g.view_panel.apply(g.view_panel.saved.duplicate())
	await ticks(110)
	print("RUN ",RenderingServer.get_video_adapter_name()," ",OS.get_processor_name()," ",root.size," camera ",g.view_panel.values," scale ",root.scaling_3d_scale," cars ",g.coaches.size()," crowd ",g.crowd.enabled)
	var parts=[]
	var test_car
	for c in g.coaches:
		if c.detail:
			if c.detail.kind=="suv" and not test_car:test_car=c
			for mesh in c.p.profile.parts:
				if mesh.visible:parts.append(mesh)
	for label in ["idle1","hide1","hide2","idle2"]:
		for mesh in parts:mesh.visible=label.begins_with("idle")
		await sample(label,196)
	# Dry-run real panel extraction. Distinguish first use from mesh cache hits.
	var util=preload("res://scripts/fleet_debris.gd")
	for c in g.coaches:
		if not c.detail:continue
		var obj=c.p.node.get_node("Shell")
		var slot=0
		var times=[]
		for n in 3:
			var start=Time.get_ticks_usec()
			var panel=util.leaf(obj,slot,Vector3.ZERO)
			times.append((Time.get_ticks_usec()-start)*.001)
			if panel:panel.free()
		print("PANEL ",c.detail.kind," ",times)
	for i in 6:await process_frame
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE ",failures)
	quit(failures)
