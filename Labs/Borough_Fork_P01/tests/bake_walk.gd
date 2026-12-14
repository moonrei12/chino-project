extends SceneTree
# Run offline with a rendering device after importing the source GLB.
func _initialize():
	call_deferred("bake")

func bake():
	var actor=load("res://assets/people/crew_young_man.glb").instantiate()
	root.add_child(actor)
	await process_frame
	var model=actor.find_children("*","MeshInstance3D",true,false)[0]
	var sk=actor.find_children("*","Skeleton3D",true,false)[0]
	var anim=actor.find_children("*","AnimationPlayer",true,false)[0]
	print(anim.get_animation_list()," ",model.global_transform," ",sk.global_transform)
	print("toe ",sk.get_bone_global_rest(sk.find_bone("RightToes")).origin if sk.find_bone("RightToes")>=0 else "-", " ankle ",sk.get_bone_global_rest(sk.find_bone("RightFoot")).origin)
	anim.play("walk")
	anim.speed_scale=0.0
	var tex
	var original
	var n=0
	var distance=0.0
	var src=model.get_active_material(0)
	print("skin ",src.albedo_texture," normal ",src.normal_texture)
	for frame in 24:
		anim.seek(anim.current_animation_length*frame/24.0,true)
		await process_frame
		await RenderingServer.frame_post_draw
		var pose=model.bake_mesh_from_current_skeleton_pose()
		var a=pose.surface_get_arrays(0)
		if frame==0:
			n=a[Mesh.ARRAY_VERTEX].size()
			tex=Image.create(n,48,false,Image.FORMAT_RGBAH)
			original=a
			print("verts ",n," bbox ",pose.get_aabb()," uv ",a[Mesh.ARRAY_TEX_UV].size())
		for j in n:
			var v=model.global_transform*a[Mesh.ARRAY_VERTEX][j]
			var norm=(model.global_transform.basis*a[Mesh.ARRAY_NORMAL][j]).normalized()
			distance=maxf(distance,original[Mesh.ARRAY_VERTEX][j].distance_to(a[Mesh.ARRAY_VERTEX][j]))
			tex.set_pixel(j,2*frame,Color(v.x,v.y,v.z,1))
			tex.set_pixel(j,2*frame+1,Color(norm.x,norm.y,norm.z,1))
	print("max change ",distance)
	if distance<0.05: quit(1);return
	original[Mesh.ARRAY_BONES]=null
	original[Mesh.ARRAY_WEIGHTS]=null
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,original)
	mesh.custom_aabb=AABB(Vector3(-.8,-.2,-.9),Vector3(1.6,2.4,1.8))
	var mat=ShaderMaterial.new()
	mat.shader=load("res://scripts/pedestrian.gdshader")
	mat.set_shader_parameter("poses",ImageTexture.create_from_image(tex))
	mat.set_shader_parameter("diffuse_map",src.albedo_texture)
	mesh.surface_set_material(0,mat)
	print("saved ",ResourceSaver.save(mesh,"res://assets/people/walk.res",ResourceSaver.FLAG_COMPRESS))
	quit()
