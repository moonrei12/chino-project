extends SceneTree

func _initialize():
	call_deferred("measure")

func measure():
	var model=load("res://assets/people/crew_female_officer.glb").instantiate()
	root.add_child(model)
	model.scale*=1.2
	var s=model.find_children("*","Skeleton3D",true,false)[0]
	var player=model.find_children("*","AnimationPlayer",true,false)[0]
	for clip in ["pistol_idle","pistol_aim","rifle_idle","rifle_idle_1","rifle_aiming_idle","pistol_shoot","firing_rifle"]:
		player.play(clip)
		player.advance(0.)
		player.seek(player.current_animation_length*.2,true)
		var socket=s.global_transform*s.get_bone_global_pose(s.find_bone("WeaponSocket_R"))
		var pose=socket.basis*Basis(Vector3.RIGHT,-.24 if "rifle" in clip else 0.)
		print(clip," length=",player.current_animation_length," position=",socket.origin," direction=",pose.y.normalized()," head=",(s.global_transform*s.get_bone_global_pose(s.find_bone("Head"))).origin)
	quit()
