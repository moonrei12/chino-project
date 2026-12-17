extends SceneTree
func _initialize():call_deferred("run")

func run():
	var avatar=preload("res://assets/people/crew_chloe_bennett.glb").instantiate()
	root.add_child(avatar)
	var r=avatar.find_children("*","Skeleton3D",true,false)[0]
	var a=avatar.find_children("*","AnimationPlayer",true,false)[0]
	print(a.get_animation("idle").track_get_path(0))
	for name in ["Hips","Spine","LeftUpperLeg","LeftLowerLeg","LeftFoot","LeftToes","RightFoot"]:
		var i=r.find_bone(name)
		if i>=0:print(name," p ",r.get_bone_name(r.get_bone_parent(i)), " ",r.get_bone_global_rest(i))
	print(r.global_basis)
	a.add_animation_library("low",load("res://assets/people/low_walk.res"))
	var hip=r.find_bone("Hips")
	var lf=r.find_bone("LeftFoot")
	var rf=r.find_bone("RightFoot")
	for clip in ["low/forward","low/back","low/left","low/right","low/ready","low/aim","low/action"]:
		a.play(clip)
		a.advance(0.)
		var prev=Vector3.ZERO
		for i in range(roundi(a.current_animation_length*30)+1):
			a.seek(i/30.,true)
			var l=r.get_bone_global_pose(lf).origin
			var h=r.get_bone_global_pose(hip)
			var b=h.basis*r.get_bone_global_rest(hip).basis.inverse()
			if i==0 or (clip.begins_with("low/") and i%3==0) or (clip.contains("_to_") and i%6==0):
				print(clip," ",i," root ",h.origin.snapped(Vector3.ONE*.01)," yaw ",roundi(rad_to_deg(b.get_euler().y))," feet ",l.snapped(Vector3.ONE*.01)," ",r.get_bone_global_pose(rf).origin.snapped(Vector3.ONE*.01)," delta ",((l-prev)*36.).snapped(Vector3.ONE*.01))
			prev=l
	quit()
