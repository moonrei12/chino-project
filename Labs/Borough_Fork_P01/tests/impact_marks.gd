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
	await snap(tag+"_before")
	var f=g.facades.faces[0]
	var shop=f.apex
	var arc=probe(f,0,.315,1.28)
	var rail=probe(f,0,0.,1.28)
	var upstairs=probe(g.facades.faces[1],0,.105,5.62)
	check("arc",arc.get("type")=="pane")
	check("rail",rail.get("type")=="frame")
	check("upper",upstairs.get("type")=="upper")
	await tap(KEY_F)
	check("foot",g.on_foot)
	if arc:
		await ticks(12)
		await snap(tag+"_clean")
		var px=g.camera.unproject_position(arc.point)
		print("CLICK ",px," ",arc.point," ",g.foot.position)
		click(px)
		click(px,false)
		await ticks(7)
		await snap(tag+"_crack")
		await ticks(5)
		check("pistol_crack",s.count[0]==1 and shop.cracked==1 and shop.shattered==0)
		await tap(KEY_2)
		click(px)
		await ticks(21)
		await snap(tag+"_shards")
		await ticks(11)
		click(px,false)
		check("rifle_break",s.count[1]>=2 and shop.shattered==1 and shop.mask==0)
		await snap(tag+"_after")
	await tap(KEY_F)
	check("return",not g.on_foot)
	check("no_transfer",not g.pending_fire and not s.held and not s.queued)
	await ticks(6)
	var at=f.bays[0].at+Vector3.UP*g.tip_node.to_global(g.tip_offset).y
	var ui=g.camera.unproject_position(at)
	click(ui,true,MOUSE_BUTTON_RIGHT)
	await ticks(74)
	click(ui,false,MOUSE_BUTTON_RIGHT)
	print("HIT ",s.count," last ",s.last," MG ",g.coax.shots)
	await snap(tag+"_coax")
	check("aux",s.count[2]>0)
	check("release",not g.coax.held and not s.held)
	if upstairs:
		s.apply(upstairs,2)
		s.apply(upstairs,2)
		check("upper_break",shop.upper_broken!=0 and shop.mask==0)
	if rail:
		for i in 3:s.apply(rail,2)
		var slots=s.surfaces[rail.obj.get_instance_id()]
		check("frame_loss",slots.any(func(hit):return hit.permanent))
	await ticks(9)
	await snap(tag+"_frame")
	var row=g.facades.faces[3]
	var side=probe(row,0,.0,1.28)
	check("row",side.get("type")=="pane")
	if side.get("type")=="pane":
		for i in 2:s.apply(side,2)
		check("row_break",row.apex.shattered&2!=0)
	var estate=g.crowd.parked[1]
	var visible_car=estate
	var examples=[]
	for car in g.crowd.parked:
		var n=car.node
		# Fixed samples on each model's side glazing. The van cargo wall and bus pillar are opaque.
		var glass_at=Vector3(2.,1.25,.5)
		if n.has_meta("fleet42"):
			match n.get_meta("crush_type"):
				"van":glass_at=Vector3(2.,1.55,-1.)
				"truck":glass_at=Vector3(2.,1.55,-2.5)
				"bus":glass_at=Vector3(2.,3.2,.5)
			if glass_at.z!=.5 or glass_at.y!=1.25:
				var panel=s.pick(n.to_global(Vector3(2.,1.25,.5)),-n.global_basis.x,1.8,false)
				check(n.name+"_solid_panel",panel.get("type")=="body")
		var pane=s.pick(n.to_global(glass_at),-n.global_basis.x,1.8,false)
		var body=s.pick(n.to_global(Vector3(2.,.71,.5)),-n.global_basis.x,1.8,false)
		print("CAR ",n.name," ",pane.get("type")," ",body.get("type")," ",s.skins[n.get_instance_id()].size())
		if car==g.crowd.parked[0]:check("bus_overlays",s.skins[n.get_instance_id()].size()>=4)
		check(n.name+"_glass",pane.get("type")=="car_glass")
		check(n.name+"_paint",body.get("type")=="body")
		if pane.get("type")=="car_glass":
			var m=pane.obj
			var prev=m.get_meta("impact_surface","")
			m.set_meta("impact_surface","body")
			var forced=s.vehicle_hit(car,n.to_global(glass_at),n.to_global(Vector3(.1,glass_at.y,glass_at.z)))
			check("new_asset_override",forced.get("type")=="body")
			if prev=="":m.remove_meta("impact_surface")
			else:m.set_meta("impact_surface",prev)
			if car==estate:
				var sign_x=signf(n.to_local(g.camera.global_position).x)
				for x in [1.25,.71]:
					var hh=s.vehicle_hit(car,n.to_global(Vector3(2.*sign_x,x,.5)),n.to_global(Vector3(.1*sign_x,x,.5)))
					examples.append(hh)
			else:
				for i in 2:s.apply(pane,2)
				s.apply(body,2)
	if examples.size()==2:
		g.tank.global_position=visible_car.node.global_position+Vector3(4.,0.,-2.9)
		g.tank.reset_physics_interpolation()
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		await ticks(16)
		print("SAMPLE car screen ",g.camera.unproject_position(examples[0].point)," ",examples[0].type," ",examples[1].type)
		await snap(tag+"_auto_before")
		s.apply(examples[0],1)
		await ticks(8)
		await snap(tag+"_auto_crack")
		s.apply(examples[0],2)
		s.apply(examples[1],2)
		await ticks(3)
		await snap(tag+"_auto_after")
		await ticks(28)
		await snap(tag+"_auto_settled")
		var parts=s.surfaces[examples[0].obj.get_instance_id()]
		check("auto_break",parts.any(func(hit):return hit.material==30 and hit.permanent))
		var paint_parts=s.surfaces.get(examples[1].obj.get_instance_id(),[])
		check("auto_mark",examples[1].type=="body" and paint_parts.any(func(hit):return hit.material==20))
		var temp=examples[0].obj
		temp.set_blend_shape_value(0,.15)
		var pos=visible_car.node
		var warped=s.vehicle_hit(visible_car,pos.to_global(Vector3(2.,.71,.5)),pos.to_global(Vector3(.1,.71,.5)))
		check("blend_pose",not warped.is_empty())
		temp.set_blend_shape_value(0,0.)
	var tank=g.tank.global_position+Vector3.UP
	var delta=g.tank.global_basis.x
	var stopped=s.pick(tank+delta*2.5,-delta,4.,true)
	check("tank_blocks_foot_click",not stopped)
	var ground={"type":"street","point":g.tank.position+Vector3(2.,0.,1.),"normal":Vector3.UP}
	for j in 40:s.apply(ground,1)
	check("pool",s.bits.size()<=96 and s.stamps.size()==24)
	await ticks(50)
	check("settled",s.bits.is_empty() and not s.is_processing())
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
