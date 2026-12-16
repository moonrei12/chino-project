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
	var cars={}
	for c in g.coaches:
		if c.detail:
			for piece in c.p.profile.parts:
				if piece.has_meta("fleet_damage_finish"):cars[piece]=piece.material_override
	print("PARKED ",cars.size())
	var old=FileAccess.get_file_as_string("res://_qa/p47_backup/scripts/borough_rows.gdshader")
	var walls={}
	for k in g.streets.intact:
		var mat=g.streets.intact[k]
		var sh=Shader.new()
		sh.code=mat.shader.code.get_slice("shader_type",0)+old
		walls[mat]=[mat.shader,sh]
	for label in ["old1","new1","old_cars1","old_wall1","old_wall2","old_cars2","new2","old2"]:
		var all_old=label in ["old1","old2"]
		for piece in cars:piece.material_override=piece.get_meta("fleet_damage_finish") if all_old or "cars" in label else cars[piece]
		for mat in walls:mat.shader=walls[mat][int(all_old or "wall" in label)]
		for i in 40:await process_frame
		begin("p47ab_"+label)
		for i in 110:await process_frame
		finish()
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE ",failures)
	quit(failures)
