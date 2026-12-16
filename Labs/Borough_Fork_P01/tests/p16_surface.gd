extends "res://tests/apex_cover.gd"

# Exercise the first damage event while the intact facade is temporarily cut.
# Existing apex_cover also tests subsequent hits after the initial breach.
func run():
	tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	await ticks(45)
	g.set_process(false)
	g.set_physics_process(false)
	a=g.get_node("Apex")
	var stone=a.intact_nodes.Portland[0]
	var glass=a.intact_nodes.Glass[0]
	check("clean_initial",stone.material_override==a.clean_materials.Portland and glass.material_override==a.clean_materials.Glass)
	check("hall_only",g.streets.intact.HallTrim.shader.code.contains("#define MARKET_METAL") and not g.streets.intact.Trim.shader.code.contains("#define MARKET_METAL"))
	for kind in ["Portland","Slate","Stock"]:
		var tex=a.materials[kind].get_shader_parameter("surface_data")
		var row_kind="Trim" if kind=="Portland" else kind
		check("shared_"+kind,tex!=null and tex==g.streets.intact[row_kind].get_shader_parameter("surface_data") and tex.get_image().has_mipmaps())
	await cycle(true,"cover_clean")
	check("cut_material",stone.material_override==a.materials.Portland)
	await cycle(false,"restore_clean")
	check("return_fast",stone.material_override==a.clean_materials.Portland)
	g._set_night(true)
	var face=g.facades.faces[a.facade_ids[1]]
	a.break_pane(face.bays[2],1)
	check("glass_only",glass.material_override==a.materials.Glass and stone.material_override==a.clean_materials.Portland)
	await cycle(true,"cover_first")
	g.facades.open(a.facade_ids[0],0,3.)
	await cycle(false,"restore_broken")
	check("preserve_first",a.mask!=0 and stone.material_override==a.materials.Portland and a.intact_nodes.is_empty())
	g._set_night(false)
	await cycle(true,"second")
	await cycle(false,"end")
	check("no_stale_material",stone.material_override==a.materials.Portland)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
