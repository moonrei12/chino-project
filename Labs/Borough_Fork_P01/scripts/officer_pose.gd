extends RefCounted
# Per-instance animation finishing for Chloe. All targets use the imported skeleton's space.
var rig:Skeleton3D
var upper:int
var elbow:int
var wrist:int
var socket:int
var hips:int
var spine:int
var fingers=[]
var arm_chain=[]
var prior=[]
var blend_from=[]
var last_layer=""
var transition=0.
var foot_yaw=0.
var turn=0.
var chest_turn=0.
var last_heading=0.
var attached=0.
var last_mode=-1
var initialized=false

func setup(s:Skeleton3D):
	rig=s
	upper=s.find_bone("LeftUpperArm")
	elbow=s.find_bone("LeftLowerArm")
	wrist=s.find_bone("LeftHand")
	socket=s.find_bone("WeaponSocket_R")
	hips=s.find_bone("Hips")
	spine=s.find_bone("Spine")
	for side in ["Left","Right"]:
		for finger in ["Index","Middle","Ring","Little"]:
			fingers.append(s.find_bone(side+finger+"Proximal"))
	for i in s.get_bone_count():
		var parent=i
		while parent>=0 and parent!=spine:parent=s.get_bone_parent(parent)
		if parent==spine:arm_chain.append(i)

func reset():
	initialized=false
	last_mode=-1
	attached=0.
	last_layer=""
	transition=0.
	foot_yaw=0.
	turn=0.
	chest_turn=0.

func motion(heading:float,axis:Vector2,dt:float):
	if initialized:
		var lag=angle_difference(heading,last_heading)
		turn=clampf(turn+lag,-PI,PI)
		chest_turn=clampf(chest_turn+lag,-PI,PI)
	else:initialized=true
	last_heading=heading
	turn=move_toward(turn,0.,dt*17.)
	chest_turn=move_toward(chest_turn,0.,dt*21.)
	var diagonal=atan(axis.x/axis.y) if axis.x!=0. and axis.y!=0. else 0.
	foot_yaw=move_toward(foot_yaw,diagonal,dt*7.)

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

func reach(target:Vector3):
	var a=rig.get_bone_global_pose(upper).origin
	var b=rig.get_bone_global_pose(elbow).origin
	var c=rig.get_bone_global_pose(wrist).origin
	var u=a.distance_to(b)
	var v=b.distance_to(c)
	var line=(target-a).normalized()
	var d=clampf(a.distance_to(target),absf(u-v)+.001,u+v-.002)
	var pole=(b-a).slide(line).normalized()
	if pole.is_zero_approx():return
	var along=(u*u+d*d-v*v)/(2.*d)
	var bend=a+line*along+pole*sqrt(maxf(0.,u*u-along*along))
	point_bone(upper,elbow,bend)
	point_bone(elbow,wrist,a+line*d)

func finish(unit,dt:float):
	if not initialized or unit.mode<0:return
	var overlay=unit.overlay
	var layer=String(overlay.current_animation) if overlay.is_playing() else ""
	var reloading=unit.crew.reloading>=0
	# Only crossfade layer changes. Preserve the original intra-clip timing.
	if layer!=last_layer and prior.size()==arm_chain.size():
		blend_from=prior.duplicate()
		transition=.095 if not layer in unit.FIRE else .055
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
	reach(hand.origin.lerp(goal,amount))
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
