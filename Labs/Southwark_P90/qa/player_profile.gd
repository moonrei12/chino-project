extends SceneTree
const Member=preload("res://scripts/member.gd")
func _initialize():review.call_deferred()

func transfer_clips(src,dst):
	var from=src.find_children("*","AnimationPlayer",true,false)[0]
	var to=dst.find_children("*","AnimationPlayer",true,false)[0]
	var sk=dst.find_children("*","Skeleton3D",true,false)[0]
	var target=to.get_node(to.root_node).get_path_to(sk)
	var lib=AnimationLibrary.new()
	for key in from.get_animation_list():
		var a=from.get_animation(key).duplicate()
		for t in a.get_track_count():
			var bone=a.track_get_path(t).get_subname(0)
			assert(sk.find_bone(bone)>=0)
			a.track_set_path(t,NodePath(str(target)+":"+str(bone)))
			if a.track_get_type(t)==Animation.TYPE_POSITION_3D:
				for f in a.track_get_key_count(t):
					a.track_set_key_value(t,f,a.track_get_key_value(t,f)*(180./168.))
		lib.add_animation(key,a)
	for key in to.get_animation_library_list():to.remove_animation_library(key)
	to.add_animation_library("",lib)
	print("QA mapped ",lib.get_animation_list().size()," clips to ",sk.get_bone_count()," bones")

func review():
	var state=GLTFState.new()
	var doc=GLTFDocument.new()
	if doc.append_from_file(OS.get_cmdline_user_args()[0],state)!=OK:
		quit(1)
		return
	var original=doc.generate_scene(state)
	var src=preload("res://assets/people/crew_female_officer.glb").instantiate()
	transfer_clips(src,original)
	src.free()
	var scene=Node3D.new()
	root.add_child(scene)
	var cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=5.65
	scene.add_child(cam)
	cam.position=Vector3(8,2.47,0)
	cam.look_at(Vector3(0,2.47,0))
	cam.environment=Environment.new()
	cam.environment.background_mode=Environment.BG_COLOR
	cam.environment.background_color=Color("d2dbe0")
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color.WHITE
	cam.environment.ambient_light_energy=.98
	var lamp=DirectionalLight3D.new()
	scene.add_child(lamp)
	lamp.rotation_degrees=Vector3(-35,45,0)
	lamp.light_energy=1.3
	var names=["Ready","Walk","Run","Aim","Crouch","Side step"]
	var roster=JSON.parse_string(FileAccess.get_file_as_string("res://data/roster.json")).rows
	var players=[]
	for j in 12:
		var i=j%6
		var m=Member.new(roster[16])
		players.append(m)
		scene.add_child(m.root)
		m.root.position=Vector3(0,2.56 if j<6 else 0.,(2.5-i)*1.65-.25)
		m.root.add_child(m.flash)
		m.root.add_child(m.tag)
		m.tag.hide()
		m.rig.setup(m.root,m,original.duplicate())
		var label=Label3D.new()
		m.root.add_child(label)
		label.text=names[i]+("  A" if j<6 else "  B")
		label.position=Vector3(0,2.34,.21)
		label.rotation.y=PI*.5
		label.font_size=32
		label.pixel_size=.0046
		label.modulate=Color("102638")
		label.outline_size=0
		m.dir=Vector2.DOWN
		m.aim=i>=3
		m.v=Vector2.RIGHT*1.28 if i==5 else Vector2.DOWN*(3.8 if i==2 else 2.14) if i in [1,2] else Vector2.ZERO
		m.crouch=1. if i==4 else 0.
		m.rig.pose_target=m.root.position+Vector3(0,1.12,7.)
		m.rig.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	original.free()
	var record="--movie" in OS.get_cmdline_user_args()
	var foot_error=0.
	var shoulder_gap=0.
	var step=1./30.
	for k in (136 if record else 32):
		for j in 6:
			var i=j%6
			var m=players[j]
			m.rig.update(step,Vector2.UP if i in [1,2] else Vector2.LEFT if i==5 else Vector2.ZERO,i==2)
			m.rig.anim.advance(step)
		for j in 6:
			var baseline=players[j].rig.pose_driver.rig
			var revised=players[j+6].rig.pose_driver.rig
			# Start B from the exact sampled A frame. Unkeyed transforms
			# otherwise retain the last correction between animation updates.
			for bone in baseline.get_bone_count():
				revised.set_bone_pose(bone,baseline.get_bone_pose(bone))
			correct(revised,j)
			for side in ["LeftFoot","RightFoot"]:
				var id=baseline.find_bone(side)
				foot_error=maxf(foot_error,baseline.get_bone_global_pose(id).origin.distance_to(revised.get_bone_global_pose(id).origin))
			var rs=revised.find_bone("RightShoulder")
			var ls=revised.find_bone("LeftShoulder")
			var shoulder=revised.get_bone_global_pose(ls).origin.lerp(revised.get_bone_global_pose(rs).origin,.5)
			var head=revised.get_bone_global_pose(revised.find_bone("Head")).origin
			shoulder_gap=maxf(shoulder_gap,absf(head.z-shoulder.z))
		if k==15:
			await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image()
			print("saved ",im.save_png("res://qa/player_profile.png"))
		await process_frame
	print("Max A/B foot joint difference (mm) ",foot_error*1000.," max B head/shoulder depth difference (cm) ",shoulder_gap*100.)
	quit()

func correct(sk,j):
	# Redirect the pelvis under the chest while keeping both legs planted.
	var pelvis=[9.,3.,4.,2.,1.,2.][j%6]
	var legs={}
	for side in ["LeftUpperLeg","RightUpperLeg"]:
		var leg=sk.find_bone(side)
		legs[leg]=sk.get_bone_global_pose(leg)
	var hips=sk.find_bone("Hips")
	var h=sk.get_bone_global_pose(hips)
	h.basis=Basis(Vector3.RIGHT,deg_to_rad(pelvis))*h.basis
	sk.set_bone_global_pose(hips,h)
	for leg in legs:sk.set_bone_global_pose(leg,legs[leg])
	var spine=[12.,9.,7.,18.,21.,18.][j%6]
	for key in ["Spine","Chest","UpperChest","LeftShoulder","RightShoulder","Neck","Head"]:
		var id=sk.find_bone(key)
		var pose=sk.get_bone_global_pose(id)
		var angle={"Spine":-spine,"Chest":spine*.55,"UpperChest":spine*.45+pelvis+10.,"LeftShoulder":-10.,"RightShoulder":-10.,"Neck":2.,"Head":3.}[key]
		pose.basis=Basis(Vector3.RIGHT,-deg_to_rad(angle))*pose.basis
		sk.set_bone_global_pose(id,pose)
