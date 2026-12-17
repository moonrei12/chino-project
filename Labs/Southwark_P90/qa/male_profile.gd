extends SceneTree
func _initialize():review.call_deferred()

func review():
	var state=GLTFState.new()
	var doc=GLTFDocument.new()
	if doc.append_from_file(OS.get_cmdline_user_args()[0],state)!=OK:
		quit(1)
		return
	var original=doc.generate_scene(state)
	var scene=Node3D.new()
	root.add_child(scene)
	var cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=2.42
	scene.add_child(cam)
	cam.position=Vector3(8,.94,0)
	cam.look_at(Vector3(0,.94,0))
	cam.environment=Environment.new()
	cam.environment.background_mode=Environment.BG_COLOR
	cam.environment.background_color=Color("d2dbe0")
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color.WHITE
	cam.environment.ambient_light_energy=.93
	var lamp=DirectionalLight3D.new()
	scene.add_child(lamp)
	lamp.rotation_degrees=Vector3(-35,45,0)
	lamp.light_energy=1.35
	var names=["Idle","Walk","Run","Sprint","P87 Walker","P87 Runner"]
	var corrected="--preview" in OS.get_cmdline_user_args()
	for i in 6:
		var pivot=Node3D.new()
		scene.add_child(pivot)
		pivot.position.z=(2.5-i)*1.39
		var label=Label3D.new()
		pivot.add_child(label)
		label.text=names[i]
		label.position=Vector3(0,2.,0)
		label.rotation.y=PI*.5
		label.font_size=32
		label.pixel_size=.004
		label.modulate=Color("102638")
		label.outline_size=0
		if i<4:
			var guy=original.duplicate()
			pivot.add_child(guy)
			var anim=guy.find_children("*","AnimationPlayer",true,false)[0]
			var sk=guy.find_children("*","Skeleton3D",true,false)[0]
			anim.play(names[i].to_lower())
			anim.speed_scale=0.
			anim.seek(anim.current_animation_length*.24,true)
			anim.advance(0.)
			if corrected:
				anim.active=false
				for key in ["Chest","Neck","Head"]:
					var id=sk.find_bone(key)
					var pose=sk.get_bone_global_pose(id)
					var angle={"Chest":[0.,1.,5.,6.][i],"Neck":6.,"Head":5.}[key]
					pose.basis=Basis(Vector3.RIGHT,-deg_to_rad(angle))*pose.basis
					sk.set_bone_global_pose(id,pose)
			for bone in ["Hips","Spine","Chest","Neck","Head"]:
				if sk.find_bone(bone)>=0:print(label.text," ",bone," ",sk.global_transform*sk.get_bone_global_pose(sk.find_bone(bone)).origin-pivot.global_position)
		else:
			var obj=MultiMeshInstance3D.new()
			pivot.add_child(obj)
			var mm=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.use_custom_data=true
			mm.use_colors=true
			mm.mesh=load("res://assets/people/walk.res")
			mm.instance_count=1
			mm.set_instance_transform(0,Transform3D(Basis(Vector3.RIGHT,.16 if i==5 else 0.),Vector3.ZERO))
			mm.set_instance_custom_data(0,Color(.24,.16 if corrected else .34+.027*4.,0,0))
			mm.set_instance_color(0,Color.WHITE)
			obj.multimesh=mm
	original.free()
	for j in 5:await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	print("saved ",im.save_png("res://qa/male_preview.png" if corrected else "res://qa/male_profile.png"))
	quit()
