extends "res://tests/run.gd"
var a
var tag
func cycle(on:bool,name:String):
	var c=g.camera
	var old=c.global_transform
	var target=g.tank.global_position
	c.global_position=a.to_global(Vector3(.6,13.,-9.)) if on else target+g.view_panel.offset
	c.look_at(target+Vector3.UP)
	for i in (21 if on else 32):g.cover.step(g,1./60.)
	var wrong=0
	var seen=0
	for section in g.cover.groups:
		if section.root!=a:continue
		check("fade_"+name,(section.mix>.99 if on else section.mix<.01),section.mix)
		for obj in section.parts:
			var node=obj.node
			if not node is MeshInstance3D:continue
			var mat=node.material_override
			if not mat is ShaderMaterial:continue
			if not mat.shader.code.contains("breached"):continue
			seen+=1
			if (mat.get_shader_parameter("breached") if mat.get_shader_parameter("breached")!=null else 0)!=a.mask:wrong+=1
	check("live_mask_"+name,seen>=32 and wrong==0,[wrong,seen,a.mask])
	c.global_transform=old
	await ticks(3)
	if not headless: await snap(tag+"_"+name)

func run():
	tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	set_meta("recorded_keys",{})
	g.mouse_active=false
	await ticks(25)
	g.set_process(false)
	g.set_physics_process(false)
	g.tank.visible=false
	for child in g.get_children():
		if child is CanvasLayer:child.visible=false
	a=g.get_node("Apex")
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.camera.global_position=a.to_global(Vector3(-4.6,5.1,10.7))
	g.camera.look_at(a.to_global(Vector3(.0,1.62,1.9)))
	g.camera.fov=37.
	await cycle(true,"warm")
	await cycle(false,"before")
	g.facades.open(a.facade_ids[0],0,3.)
	await ticks(128)
	await cycle(true,"covered")
	g.facades.open(a.facade_ids[2],1,1.38)
	await cycle(true,"hit_while_hidden")
	await cycle(false,"restored")
	await cycle(true,"second")
	await cycle(false,"after")
	if "verify" in OS.get_cmdline_user_args():
		check("pile_count",a.debris.piles.size()==4,a.debris.piles.size())
		var pile=a.debris.piles[0]
		check("persistent",is_instance_valid(pile) and pile.is_visible_in_tree() and pile.get_meta("depth")==3.)
		g.facades.open(a.facade_ids[2],1,2.7)
		check("reuse",a.debris.piles.size()==4 and a.debris.piles[10].get_meta("depth")>2.6)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(310)
	print("DONE failures=",failures)
	quit(failures)
