extends SceneTree
# Rebuild alongside bake_walk.gd whenever the walk animation or mesh changes.
const CHAINS=["LeftUpperArm","LeftLowerArm","LeftHand","RightUpperArm","RightLowerArm","RightHand","LeftUpperLeg","LeftLowerLeg","LeftFoot","RightUpperLeg","RightLowerLeg","RightFoot"]
func _initialize():
	call_deferred("bake")

func bake():
	var actor=load("res://assets/people/crew_young_man.glb").instantiate()
	root.add_child(actor)
	await process_frame
	var m=actor.find_children("*","MeshInstance3D",true,false)[0]
	var sk=actor.find_children("*","Skeleton3D",true,false)[0]
	var anim=actor.find_children("*","AnimationPlayer",true,false)[0]
	var walk=load("res://assets/people/walk.res")
	var arrays=m.mesh.surface_get_arrays(0)
	var vat=walk.surface_get_material(0).get_shader_parameter("poses").get_image()
	var size=arrays[0].size()
	assert(size==vat.get_width())
	var map=[]
	for i in m.skin.get_bind_count():
		var b=sk.find_bone(m.skin.get_bind_name(i))
		var id=0
		while b>=0:
			var n=CHAINS.find(String(sk.get_bone_name(b)))
			if n>=0:
				id=int(n/3)*2+mini(n%3,1)+1
				break
			b=sk.get_bone_parent(b)
		map.append(id)
	var weights=Image.create(size,1,false,Image.FORMAT_RGBAF)
	var totals=PackedFloat32Array()
	totals.resize(9)
	var stride=int(arrays[Mesh.ARRAY_BONES].size()/size)
	for v in size:
		var amounts=PackedFloat32Array()
		amounts.resize(9)
		for j in stride:
			var index=v*stride+j
			amounts[map[arrays[Mesh.ARRAY_BONES][index]]]+=arrays[Mesh.ARRAY_WEIGHTS][index]
		amounts[0]=0.
		var a=amounts.find(Array(amounts).max())
		var w=amounts[a]
		amounts[a]=0.
		var b=amounts.find(Array(amounts).max())
		totals[a]+=w
		totals[b]+=amounts[b]
		weights.set_pixel(v,0,Color(a,b,w,amounts[b]))
	var anchors=PackedFloat32Array()
	anim.play("walk")
	anim.speed_scale=0.
	var error=0.
	for frame in 24:
		anim.seek(anim.current_animation_length*frame/24.,true)
		await process_frame
		await RenderingServer.frame_post_draw
		var verts=m.bake_mesh_from_current_skeleton_pose().surface_get_arrays(0)[0]
		for i in size:
			var v=m.global_transform*verts[i]
			var t=vat.get_pixel(i,frame*2)
			error=maxf(error,v.distance_to(Vector3(t.r,t.g,t.b)))
		for bone in CHAINS:
			var pivot=(sk.global_transform*sk.get_bone_global_pose(sk.find_bone(bone))).origin
			if frame==0: print(bone," ",pivot)
			anchors.append_array(PackedFloat32Array([pivot.x,pivot.y,pivot.z,0.]))
	print("VAT max deviation ",error," weights ",totals)
	if error>.01 or Array(totals.slice(1)).min()<=0.:
		quit(1)
		return
	var skin=ImageTexture.create_from_image(weights)
	skin.set_meta("anchors",anchors)
	var status=ResourceSaver.save(skin,"res://assets/people/fall_skin.res",ResourceSaver.FLAG_COMPRESS)
	print("saved ",status)
	quit(status)