extends SceneTree
func _initialize():
	var unit=load("res://assets/people/crew_female_officer.glb").instantiate()
	root.add_child(unit)
	await process_frame
	var player=unit.find_children("*","AnimationPlayer",true,false)[0]
	var s=unit.find_children("*","Skeleton3D",true,false)[0]
	print("anim ",player.get_animation_list())
	print("bones ",s.get_concatenated_bone_names())
	print("skeleton ",s.transform," node ",s.get_parent().transform)
	for k in ["idle","pistol_idle","pistol_aim","pistol_shoot","rifle_idle","rifle_aiming_idle","firing_rifle","pistol_run","rifle_run"]:
		if not player.has_animation(k):continue
		player.play(k)
		player.advance(.05)
		await process_frame
		var a=player.get_animation(k)
		print(k," ",a.length," ",a.get_track_count()," ",a.track_get_path(0))
		var msg=""
		for n in ["Head","RightFoot","RightToes","WeaponSocket_R","WeaponSocket_L","RightHand","LeftHand","RightIndexProximal","LeftIndexProximal"]:
			var i=s.find_bone(n)
			if i>=0:msg+=n+str(s.get_bone_global_pose(i).origin.snapped(Vector3.ONE*.001))+" "
		print(msg)
		print(s.get_bone_global_pose(s.find_bone("WeaponSocket_R")).basis)
	quit()
