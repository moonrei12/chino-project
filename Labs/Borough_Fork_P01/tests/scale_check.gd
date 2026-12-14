extends SceneTree
func _initialize(): call_deferred("test")
var g
var tag:String
func snap(id):
	for j in 6: await process_frame
	await RenderingServer.frame_post_draw
	print(id," ",root.get_texture().get_image().save_png("res://_qa/"+tag+"_"+id+".png"))
func test():
	tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	for i in 5: await physics_frame
	g.set_physics_process(false)
	g.set_process(false)
	g.camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.crowd.hide()
	g.wave.group.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mm=g.wave.people
	var frame_tex=mm.mesh.surface_get_material(0).get_shader_parameter("poses").get_image()
	var bounds=AABB()
	var initialized=false
	for node in g.tank_mesh.find_children("*","MeshInstance3D",true,false):
		var box=node.global_transform*node.get_aabb()
		if not initialized: bounds=box
		else: bounds=bounds.merge(box)
		initialized=true
	print("R22 model extent ",bounds.size)
	if tag=="after": await snap("raw")
	var s=g.wave.height[0]
	var lean=.70
	print("horde min/max body multiplier ",Array(g.wave.height).min()," ",Array(g.wave.height).max())
	var low=10.
	var high=0.
	for f in 24:
		var bot=10.
		var top=0.
		for j in frame_tex.get_width():
			var pt=frame_tex.get_pixel(j,2*f)
			top=maxf(top,pt.g)
			bot=minf(bot,pt.g)
		low=minf(low,top-bot)
		high=maxf(high,top-bot)
	print("walk frame min/max ",low," ",high)
	var stand=Vector3(3.3,0,12)
	for test in [[stand,"side"],[Vector3(3.3,0,-4),"far"]]:
		var pt:Vector3=test[0]
		print(test[1]," px 180cm ",g.camera.unproject_position(pt).distance_to(g.camera.unproject_position(pt+Vector3.UP*1.8))," sample torso ",g.camera.unproject_position(pt+Vector3.UP))
	g.wave.hide()
	var inst=MultiMeshInstance3D.new()
	inst.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=g.crowd.WALK
	mm.instance_count=8
	inst.multimesh=mm
	g.add_child(inst)
	for i in 8:
		var scale=1.005 if tag=="after" else 1.0
		var size=Vector3.ONE*scale
		var posture=.7
		if tag=="after":
			posture=.4
			size.x=1.04
			size.z=1.04
		var p=Vector3(3.25 if i<4 else -3.25,0,9.5+(i%4)*1.64)
		var pose=Transform3D(Basis(Vector3.UP,(i%4)*PI*.5).scaled_local(size),p)
		mm.set_instance_transform(i,pose)
		mm.set_instance_custom_data(i,Color(.18+.11*i,posture,0))
		
	for node in g.find_children("*","CanvasLayer",true,false): node.hide()
	await snap("scale")
	for item in g.props: item.node.hide()
	for n in g.get_children():
		if n is Node3D and n!=inst and n!=g.tank and n!=g.camera and n!=g.sun and not n is Light3D:
			n.hide()
	var floorbox=MeshInstance3D.new()
	floorbox.mesh=BoxMesh.new()
	floorbox.mesh.size=Vector3(30,.2,30)
	floorbox.position=Vector3(0,-.1,12)
	g.add_child(floorbox)
	mm.visible_instance_count=2
	mm.set_instance_transform(0,Transform3D(Basis(Vector3.UP,PI/2).scaled_local(Vector3(1.04,1.005,1.04)),Vector3(0,0,16.7)))
	mm.set_instance_transform(1,Transform3D(Basis.IDENTITY.scaled_local(Vector3(1.04,1.005,1.04)),Vector3(0,0,5.6)))
	g.camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	g.camera.size=8.0
	g.camera.position=Vector3(6,1.4,11.2)
	g.camera.look_at(Vector3(0,1.4,11.2))
	g.camera.fov=24
	await snap("side")
	g.queue_free()
	await process_frame
	OS.delay_msec(225)
	await process_frame
	quit()
