extends RefCounted

# Tom v09. Pose corrections in skeleton metres, evaluated after clip mixing.
var rig:Skeleton3D
var hips:int
var chest:int
var legs=[]
var breath=0.
var idle=0.

func _init(s:Skeleton3D):
	rig=s
	hips=s.find_bone("Hips")
	chest=s.find_bone("Chest")
	for side in ["Left","Right"]:
		var foot=s.find_bone(side+"Foot")
		var toe=s.find_bone(side+"Toes")
		legs.append({
			thigh=s.find_bone(side+"UpperLeg"),knee=s.find_bone(side+"LowerLeg"),
			foot=foot,toe=toe,heel_y=s.get_bone_global_rest(foot).origin.y,
			toe_y=s.get_bone_global_rest(toe).origin.y
		})

func advance(unit,dt:float):
	var relaxed=not unit.moving and not unit.crew.aim and unit.crew.reloading<0. and unit.crew.swing_left<=0. and unit.pulse<=0.
	idle=move_toward(idle,1. if relaxed else 0.,dt*5.)
	breath=fposmod(breath+dt*TAU/3.8,TAU)

func height(idx:int)->float:
	return rig.get_bone_global_pose(idx).origin.y

func sole(leg)->float:
	return minf(height(leg.foot)-leg.heel_y,height(leg.toe)-leg.toe_y)

func ground(unit):
	var driver=unit.pose_driver
	if not driver.initialized or unit.crew.hp<=0 or unit.crew.grabber>=0:return
	if chest>=0 and idle>0.:
		var tilt=Quaternion(Vector3.RIGHT,.009*idle*sin(breath))
		rig.set_bone_pose_rotation(chest,(rig.get_bone_pose_rotation(chest)*tilt).normalized())
	# Preserve airborne frames. Lift only enough to clear the sole or knee.
	var knee=minf(height(legs[0].knee),height(legs[1].knee))
	var foot=minf(sole(legs[0]),sole(legs[1]))
	var lift=clampf(maxf(.076-knee,-foot),0.,.085)
	if lift<.0001:return
	var parent=rig.get_bone_parent(hips)
	var offset=Vector3.UP*lift
	if parent>=0:offset=rig.get_bone_global_pose(parent).basis.inverse()*offset
	rig.set_bone_pose_position(hips,rig.get_bone_pose_position(hips)+offset)
	# In a kneel the hip correction must not lift the planted front shoe.
	var kneel_weight=1.-smoothstep(.08,.16,knee)
	if kneel_weight<=0.:return
	for leg in legs:
		var ankle=rig.get_bone_global_pose(leg.foot)
		var clearance=sole(leg)
		var planted=1.-smoothstep(.05,.10,clearance-lift)
		var drop=clampf(clearance,0.,.11)*kneel_weight*planted
		if drop<.001:continue
		driver.reach(ankle.origin-Vector3.UP*drop,leg.thigh,leg.knee,leg.foot)
		driver.orient(leg.foot,ankle.basis.orthonormalized())

func palm(wrist:int,finger:int)->Vector3:
	return rig.get_bone_global_pose(wrist).origin.lerp(rig.get_bone_global_pose(finger).origin,.75)

func separate_palms(unit):
	var driver=unit.pose_driver
	if unit.mode!=0 or driver.attached<=0. or unit.crew.grabber>=0 or unit.crew.hp<=0 or unit.crew.reloading>=0. or unit.crew.melee_selected or unit.crew.swing_left>0.:return
	var gap=palm(driver.wrist,driver.fingers[1])-palm(driver.right_hand,driver.fingers[5])
	var shift=clampf(.083-gap.length(),0.,.018)*driver.attached
	if shift<.0001:return
	var hand=rig.get_bone_global_pose(driver.wrist)
	driver.reach(hand.origin+gap.normalized()*shift,driver.upper,driver.elbow,driver.wrist)
	driver.orient(driver.wrist,hand.basis.orthonormalized())
