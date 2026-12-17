extends SceneTree

func _initialize():
	call_deferred("measure")

func measure():
	var model=load("res://assets/people/crew_female_officer.glb").instantiate()
	root.add_child(model)
	model.scale*=1.2
	var s=model.find_children("*","Skeleton3D",true,false)[0]
	var player=model.find_children("*","AnimationPlayer",true,false)[0]
	print("basis ",s.global_basis, " parent ",s.get_bone_parent(s.find_bone("Hips")))
	for name in player.get_animation_list():
		if not ("walk" in name or "run" in name or "strafe" in name):continue
		player.play(name,0)
		var duration=player.current_animation_length
		var samples=[]
		for side in ["LeftFoot","RightFoot"]:
			var id=s.find_bone(side)
			var points=[]
			var low=INF
			for step in 101:
				player.seek(step*.01*duration,true)
				var p=s.to_global(s.get_bone_global_pose(id).origin)
				low=minf(low,p.y)
				points.append(p)
			for j in range(1,99):
				if points[j].y<low+.035:
					var velocity=(points[j-1]-points[j+1])/(.02*duration)
					samples.append(Vector2(velocity.x,velocity.z))
		var total=Vector2.ZERO
		for v in samples:total+=v
		print(name," time ",duration," speed ",total/samples.size())
	quit()
