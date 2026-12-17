extends RefCounted
# Per-instance animation finishing for Chloe. All targets use the imported skeleton's space.
var rig:Skeleton3D
var swinging_arm:int
var right_elbow:int
var right_hand:int
var upper:int
var elbow:int
var wrist:int
var socket:int
var hips:int
var spine:int
var chest:int
var upper_chest:int
var left_leg:int
var right_leg:int
var back_axes=[]
var hip_tracks={}
var fingers=[]
var arm_chain=[]
var prior=[]
var blend_from=[]
var last_layer=""
var transition=0.
var foot_yaw=0.
var last_pelvis=Vector3.ZERO
var turn=0.
var chest_turn=0.
var last_heading=0.
var attached=0.
var last_mode=-1
var initialized=false

func setup(s:Skeleton3D):
	rig=s
	swinging_arm=s.find_bone("RightUpperArm")
	right_elbow=s.find_bone("RightLowerArm")
	right_hand=s.find_bone("RightHand")
	upper=s.find_bone("LeftUpperArm")
	elbow=s.find_bone("LeftLowerArm")
	wrist=s.find_bone("LeftHand")
	socket=s.find_bone("WeaponSocket_R")
	hips=s.find_bone("Hips")
	spine=s.find_bone("Spine")
	chest=s.find_bone("Chest")
	upper_chest=s.find_bone("UpperChest")
	left_leg=s.find_bone("LeftUpperLeg")
	right_leg=s.find_bone("RightUpperLeg")
	if mini(mini(chest,upper_chest),mini(left_leg,right_leg))>=0:
		var lateral=s.get_bone_global_rest(left_leg).origin-s.get_bone_global_rest(right_leg).origin
		for bone in [spine,chest]:
			back_axes.append(s.get_bone_global_rest(bone).basis.inverse()*lateral.normalized())
	for side in ["Left","Right"]:
		for finger in ["Index","Middle","Ring","Little"]:
			fingers.append(s.find_bone(side+finger+"Proximal"))
	for i in s.get_bone_count():
		var parent=i
		while parent>=0 and parent!=spine:parent=s.get_bone_parent(parent)
		if parent==spine:arm_chain.append(i)

func reset():
	last_pelvis=Vector3.ZERO
	initialized=false
	last_mode=-1
	attached=0.
	last_layer=""
	transition=0.
	foot_yaw=0.
	turn=0.
	chest_turn=0.

func motion(heading:float,step_angle:float,dt:float,aiming=false):
	if initialized:
		var lag=angle_difference(heading,last_heading)
		turn=clampf(turn+lag,-PI,PI)
		chest_turn=clampf(chest_turn+lag,-PI,PI)
	else:initialized=true
	last_heading=heading
	turn=move_toward(turn,0.,dt*14.)
	chest_turn=move_toward(chest_turn,0.,dt*15.)
	# Only rotate by the difference from the selected forward/side/back clip.
	# Keep the correction continuous when RMB changes mid-stride.
	foot_yaw=lerpf(foot_yaw,step_angle*(.30 if aiming else .38),1.-exp(-dt*10.))

func lateral_axis(left:int,right:int)->Vector3:
	return (rig.get_bone_global_pose(left).origin-rig.get_bone_global_pose(right).origin).slide(Vector3.UP).normalized()

func balance_torso(unit,dt:float):
	if back_axes.is_empty():return
	# Measure the final mixed pose, including the stance already in the clip.
	var pelvis=lateral_axis(left_leg,right_leg)
	var shoulders=lateral_axis(upper,swinging_arm)
	var yaw=pelvis.signed_angle_to(shoulders,Vector3.UP)
	var limit=deg_to_rad(lerpf(24.,19.,unit.crew.crouch))
	var soft=limit*.52
	var span=limit-soft
	var twist=signf(yaw)*(soft+span*tanh((absf(yaw)-soft)/span)) if absf(yaw)>soft else yaw
	# Filter in world space so crossing +/-PI or changing gait cannot flip
	# the pelvis. When the shoulders turn quickly, bring the feet with them.
	var heading=unit.avatar.rotation.y
	var desired=shoulders.rotated(Vector3.UP,heading-twist)
	if not last_pelvis.is_zero_approx():
		var step=last_pelvis.signed_angle_to(desired,Vector3.UP)
		var rate=clampf(step*(1.-exp(-dt*19.)),-dt*11.,dt*11.)
		var filtered=last_pelvis.rotated(Vector3.UP,rate-heading)
		twist=clampf(filtered.signed_angle_to(shoulders,Vector3.UP),-limit,limit)
	last_pelvis=shoulders.rotated(Vector3.UP,heading-twist)
	var top=basis_at(upper_chest)
	var lower=basis_at(spine)
	var mid=basis_at(chest)
	orient(hips,Basis(Vector3.UP,yaw-twist)*basis_at(hips))
	# Only change yaw. Retain the clip's lean, recoil and shoulder elevation.
	for i in 2:
		var pose=lower if i==0 else mid
		var axis=(pose*back_axes[i]).slide(Vector3.UP).normalized()
		var goal=shoulders.rotated(Vector3.UP,-twist*(.67 if i==0 else .33))
		orient(spine if i==0 else chest,Basis(Vector3.UP,axis.signed_angle_to(goal,Vector3.UP))*pose)
	orient(upper_chest,top)
	# The new ribcage position can move the socket a few millimetres.
	if unit.crew.aim and unit.cursor_goal.is_finite() and unit.crew.reloading<0. and not unit.carry.reaching():
		var fix=cursor_rotation(unit.gear[unit.mode],rig.to_local(unit.cursor_goal),rig.get_bone_global_pose(upper_chest).origin)
		if fix.get_angle()<.09:orient(upper_chest,Basis(fix)*top)

func basis_at(i:int)->Basis:
	return rig.get_bone_global_pose(i).basis.orthonormalized()

func orient(i:int,world:Basis):
	var parent=basis_at(rig.get_bone_parent(i))
	rig.set_bone_pose_rotation(i,(parent.transposed()*world).orthonormalized().get_rotation_quaternion())

func point_bone(i:int,child:int,target:Vector3):
	var origin=rig.get_bone_global_pose(i).origin
	var old=rig.get_bone_global_pose(child).origin-origin
	var delta=Quaternion(old.normalized(),(target-origin).normalized())
	orient(i,Basis(delta)*basis_at(i))

func reach(target:Vector3,shoulder:int,bend_joint:int,hand_joint:int):
	var a=rig.get_bone_global_pose(shoulder).origin
	var b=rig.get_bone_global_pose(bend_joint).origin
	var c=rig.get_bone_global_pose(hand_joint).origin
	var u=a.distance_to(b)
	var v=b.distance_to(c)
	var line=(target-a).normalized()
	var d=clampf(a.distance_to(target),absf(u-v)+.001,u+v-.002)
	var pole=(b-a).slide(line).normalized()
	if pole.is_zero_approx():return
	var along=(u*u+d*d-v*v)/(2.*d)
	var bend=a+line*along+pole*sqrt(maxf(0.,u*u-along*along))
	point_bone(shoulder,bend_joint,bend)
	point_bone(bend_joint,hand_joint,a+line*d)

func cursor_rotation(prop,goal:Vector3,pivot:Vector3)->Quaternion:
	var pose:Transform3D=rig.get_bone_global_pose(socket)*prop.transform
	var origin:Vector3=pose*prop.emitter.position
	var forward:=pose.basis.y.normalized()
	var radial:=goal-pivot
	var off_axis:=(origin-pivot).slide(forward)
	var reach:=sqrt(maxf(.001,radial.length_squared()-off_axis.length_squared()))
	return Quaternion((off_axis+forward*reach).normalized(),radial.normalized())

func face_cursor(unit):
	# Keep the grip and wrist animation intact. Both shoulders turn around
	# their common axis, then steer the torso as a single rigid frame.
	var goal:=rig.to_local(unit.cursor_goal)
	var center:=rig.get_bone_global_pose(spine).origin
	var flat:=(goal-center).slide(Vector3.UP)
	if flat.length_squared()<.01 or flat.z<=0.:return
	var prop=unit.gear[unit.mode]
	var left:=rig.get_bone_global_pose(upper).origin
	var right:=rig.get_bone_global_pose(swinging_arm).origin
	var axis:=right.direction_to(left)
	var delta:=cursor_rotation(prop,goal,(left+right)*.5)
	var pitch:=clampf(delta.get_axis().dot(axis)*delta.get_angle(),-.57,.57)
	var tilt:=Basis(axis,pitch)
	for bone in [upper,swinging_arm]:orient(bone,tilt*basis_at(bone))
	var residual:=cursor_rotation(prop,goal,center)
	var angle:=residual.get_angle()
	if angle>.41:residual=Quaternion.IDENTITY.slerp(residual,.41/angle)
	orient(spine,Basis(residual)*basis_at(spine))

func finish(unit,dt:float):
	if not initialized or unit.mode<0:return
	apply_layers(unit,dt)
	# Finish after every branch, including sprint, stowing, recoil and reload.
	if unit.crew.hp>0 and unit.crew.grabber<0:
		balance_torso(unit,dt)
	else:last_pelvis=Vector3.ZERO

func apply_layers(unit,dt:float):
	var overlay=unit.overlay
	var layer=String(overlay.current_animation) if overlay.is_playing() else ""
	var reloading=unit.crew.reloading>=0
	# Restore the source clip's torso orientation above any lower-body cycle.
	if layer!="":
		var clip=unit.anim.get_animation(layer)
		if not hip_tracks.has(layer):
			var path=NodePath(str(unit.anim.get_node(unit.anim.root_node).get_path_to(rig))+":Hips")
			hip_tracks[layer]=clip.find_track(path,Animation.TYPE_ROTATION_3D)
		var track:int=hip_tracks[layer]
		if track>=0:
			var source=clip.rotation_track_interpolate(track,overlay.current_animation_position)
			var relative=rig.get_bone_pose_rotation(hips).inverse()*source
			rig.set_bone_pose_rotation(spine,(relative*rig.get_bone_pose_rotation(spine)).normalized())
	# Fixed pose-space offsets for the imported clips, before the crossfade.
	# They are independent of camera, cursor, world height and distance.
	if unit.mode==1 and not reloading and not unit.running and not unit.crew.melee_selected:
		var key=layer if layer!="" else String(unit.anim.current_animation)
		var pitch=.46 if key==unit.LOW_READY else .35 if key==unit.LOW_ACTION else .28 if key==unit.AIM[1] else 0.
		if pitch>0.:
			var offset=Basis(Vector3.UP,.16)*Basis(Vector3.RIGHT,pitch)
			for arm in [swinging_arm,upper]:orient(arm,offset*basis_at(arm))
	# Only crossfade layer changes. Preserve the original intra-clip timing.
	if layer!=last_layer and prior.size()==arm_chain.size():
		blend_from=prior.duplicate()
		transition=.055 if layer in unit.FIRE or layer==unit.LOW_ACTION else .14 if layer in unit.AIM or layer in unit.READY else .095
	last_layer=layer
	var weight=minf(1.,dt/maxf(.0001,transition))
	prior.clear()
	for j in arm_chain.size():
		var index:int=arm_chain[j]
		var q=rig.get_bone_pose_rotation(index)
		if transition>0.:
			q=blend_from[j].slerp(q,weight)
			rig.set_bone_pose_rotation(index,q)
			blend_from[j]=q
		prior.append(q)
	transition=maxf(0.,transition-dt)

	# The game controller continues to face the pointer. Turn the leg animation
	# toward the travel direction without rotating the chest away from the cursor.
	if absf(foot_yaw)+absf(turn)+absf(chest_turn)>.0001:
		var chest=basis_at(spine)
		orient(hips,Basis(Vector3.UP,foot_yaw+turn)*basis_at(hips))
		orient(spine,Basis(Vector3.UP,chest_turn)*chest)

	if not unit.crew.melee_selected and unit.carry.reaching() and right_hand>=0:
		var target=unit.carry.hand_goal(unit.mode)
		var now=rig.get_bone_global_pose(right_hand).origin
		var t=sin(PI*unit.carry.progress)
		var outwards=Vector3.LEFT*.12*sin(TAU*minf(.5,unit.carry.progress))
		reach(now.lerp(target,t)+outwards,swinging_arm,right_elbow,right_hand)
		attached=0.
		return
	if unit.running:
		attached=0.
		return
	if unit.crew.swing_left>0. and swinging_arm>=0:
		var phase=1.-unit.crew.swing_left/unit.crew.Melee.period(unit.crew.swing_item)
		var sweep=.95*smoothstep(0.,.16,phase)-1.95*smoothstep(.16,.5,phase)+smoothstep(.5,.96,phase)
		orient(spine,Basis(Vector3.UP,.32*sweep)*basis_at(spine))
		orient(swinging_arm,Basis(Vector3.UP,sweep)*basis_at(swinging_arm))
		return
	if unit.crew.melee_selected:
		attached=0.
		return
	if unit.crew.aim and unit.cursor_goal.is_finite() and not reloading and unit.crew.hp>0:
		face_cursor(unit)
	if last_mode!=unit.mode:
		last_mode=unit.mode
		attached=0.
	attached=move_toward(attached,0. if reloading or unit.crew.hp<=0 else 1.,dt*8.)
	if attached<=0.:return
	var long_item=unit.mode==1
	var item=rig.get_bone_global_pose(socket)*unit.gear[unit.mode].transform
	var hand=rig.get_bone_global_pose(wrist)
	var desired=Vector3(-.030,.182,.006) if long_item else Vector3(-.053,-.060,-.009)
	var goal=item*desired
	# Don't pull the hand across the body during a swap or a free-hand clip.
	var amount=attached*(1.-smoothstep(.135,.23,goal.distance_to(hand.origin)))
	if amount<.001:return
	reach(hand.origin.lerp(goal,amount),upper,elbow,wrist)
	var axes=item.basis.orthonormalized()
	var twist=Basis(axes.y,.23*amount) if long_item else Basis(axes.z,-.15*amount)
	orient(wrist,twist*hand.basis.orthonormalized())
	for j in fingers.size():
		var digit:int=fingers[j]
		var rot=Basis.IDENTITY
		if j<4:
			if long_item:rot=Basis(axes.y,.69*amount)
			else:rot=Basis(axes.z,-(.31+.054*j)*amount)
		elif long_item and j>4:rot=Basis(axes.z,-.45*amount)
		else:continue
		orient(digit,rot*basis_at(digit))
