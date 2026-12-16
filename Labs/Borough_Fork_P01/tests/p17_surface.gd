extends "res://tests/run.gd"

func verify_slots(r):
	var valid=true
	var n=r.flat.visible_instance_count
	var edge_count=0
	for slot in n:
		var key=r.key_for_slot[slot]
		valid=valid and key>=0 and r.slot_for_key[key]==slot and not r.cells.has(key)
		var at=r.flat.get_instance_transform(slot).origin
		if key>=r.NX*r.NZ:
			edge_count+=1
			valid=valid and (absf(at.x)==75. or absf(at.z)==129.5)
		else:
			var target=Vector3((key%r.NX)*r.TILE-r.X0+r.HALF,0.,int(key/r.NX)*r.TILE-r.Z0+r.HALF)
			valid=valid and at.distance_to(target)<.001
	for key in r.cells:
		valid=valid and r.slot_for_key[key]==-1 and bool(r.cells[key].layers&r.ASPHALT_RECEIVER)
	check("tile_map",valid and edge_count==4,[n,r.cells.size(),edge_count])

func probe_point(p:Vector3):
	var hit=g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.5,p-Vector3.UP*1.5,32))
	return hit.position.y if hit else 10.

func sample(img:Image,p:Vector3):
	return img.get_pixelv(Vector2i(g.camera.unproject_position(p)))

func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(75)
	var r=g.roadbed
	var count=r.flat.visible_instance_count
	check("pruned",count>4 and count<r.flat.instance_count,[count,r.flat.instance_count])
	verify_slots(r)
	var center=g.point(g.WIDTHS.x,16.)
	var road=g.point(g.WIDTHS.x-1.,16.)
	var paving=g.point(g.WIDTHS.x+1.,16.)+Vector3.UP*.09
	r.pattern_rng.seed=232
	g.set_process(false)
	g.set_physics_process(false)
	for ui in g.get_children():
		if ui is CanvasLayer:ui.hide()
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.camera.set_orthogonal(6.,.1,140.)
	g.camera.global_position=center+Vector3.UP*12.
	g.camera.look_at(center,-g.point(0.,1.))
	# This diagnostic is the only place a coloured marker is created.
	var img=Image.create(32,32,false,Image.FORMAT_RGBA8)
	img.fill(Color(.05,.08,.93,1.))
	var marker=Decal.new()
	marker.texture_albedo=ImageTexture.create_from_image(img)
	marker.cull_mask=r.ASPHALT_RECEIVER
	marker.size=Vector3(4.,2.,2.)
	marker.rotation.y=deg_to_rad(g.APPROACH)
	marker.position=center
	g.add_child(marker)
	var reference:Image
	for mode in ["baseline","flat","paving","hole","dent"]:
		marker.visible=mode not in ["baseline","hole"]
		if mode=="paving":marker.cull_mask=r.PAVING_RECEIVER
		if mode=="hole":
			marker.cull_mask=r.ASPHALT_RECEIVER
			check("curb_dent",r.dent(road))
		await ticks(24)
		await snap(tag+"_"+mode)
		var shot=root.get_texture().get_image()
		if not marker.visible:
			reference=shot
			continue
		var ca=sample(shot,road)
		var cb=sample(shot,paving)
		var da=ca-sample(reference,road)
		var db=cb-sample(reference,paving)
		var asphalt=Vector3(da.r,da.g,da.b).length()
		var sidewalk=Vector3(db.r,db.g,db.b).length()
		var hit=sidewalk if mode=="paving" else asphalt
		var miss=asphalt if mode=="paving" else sidewalk
		check(mode,hit>.20 and miss<.04,[hit,miss,ca,cb])
	marker.queue_free()
	check("paving_protected",not r.dent(paving) and absf(probe_point(paving)-.09)<.005,probe_point(paving))
	check("center",r.dent(Vector3.ZERO))
	check("overlap",r.dent(Vector3.ZERO))
	for arm in [g.EAST,g.WEST]:
		for j in 4:check("arm",r.dent(g.point(.44,-17.-5.*j,arm)))
	await ticks(5)
	verify_slots(r)
	check("compact_once",count-r.cells.size()==r.flat.visible_instance_count,[count,r.cells.size(),r.flat.visible_instance_count])
	var err=0.
	for i in range(-14,15):
		for j in range(-14,15):
			for off in [Vector3.ZERO,Vector3(.046,0,.067)]:
				var p=Vector3(i*.125,0.,j*.125)+off
				err=maxf(err,absf(probe_point(p)-r.height_at(p)))
	check("surface_1682",err<.003,err)
	check("depth_limit",absf(probe_point(Vector3.ZERO)+r.LIMIT)<.004,probe_point(Vector3.ZERO))
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
