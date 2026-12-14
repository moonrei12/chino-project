extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var scene=Node3D.new()
	root.add_child(scene)
	var cam=Camera3D.new()
	scene.add_child(cam)
	cam.position=Vector3(0.,65.,0.)
	cam.rotation.x=-PI*.5
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=60.
	cam.current=true
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color.BLACK
	cam.environment=env
	var wall=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2(99.,55.)
	wall.mesh=plane
	wall.position.y=2.
	var cover=preload("res://scripts/cover_view.gd").new()
	var base=ShaderMaterial.new()
	base.shader=Shader.new()
	base.shader.code="shader_type spatial;\nrender_mode unshaded;\nvoid fragment(){ALBEDO=vec3(1.);}"
	wall.material_override=cover.variant(base)
	scene.add_child(wall)
	wall.set_instance_shader_parameter("cover_center",Vector4(0,0,0,1))
	for i in 12:await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	var display=image.get_pixelv(Vector2i(cam.unproject_position(Vector3(37.5,2.,0.))))
	print("FXAA centre pixel ",display)
	# Count coverage before the display filter blends adjacent pixels.
	root.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	for t in 6:await RenderingServer.frame_post_draw
	image=root.get_texture().get_image()
	var samples=[]
	for r in [10.,34.,36.,37.5,39.,41.]:
		var center=Vector2i(cam.unproject_position(Vector3(r,2.,0.)))
		var lit=0.
		for x in range(-3,4):
			for y in range(-44,45):
				lit+=image.get_pixel(center.x+x,center.y+y).r
		samples.append(snappedf(lit/623.,.001))
	image.save_png("res://_qa/street_gradient.png")
	var ok=samples[1]<.01 and samples[2]>.02 and samples[2]<.3 and samples[3]>.35 and samples[3]<.65 and samples[4]>.7 and samples[5]>.98
	print("CHECK gradient ",ok," ",samples)
	print("DONE failures=",int(not ok))
	scene.queue_free()
	await process_frame
	quit(int(not ok))