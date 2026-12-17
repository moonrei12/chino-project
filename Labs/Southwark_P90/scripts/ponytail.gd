extends SkeletonModifier3D
# Add to the imported pose only during skeleton evaluation. Godot restores
# the original pose after skinning, so stopped clips cannot accumulate drift.
var speed=0.
var bones=[]
var bend=[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
var rate=[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
var previous_yaw=0.
var previous_speed=0.
var head=-1
var head_ref=Basis.IDENTITY
var turning=0.
var tracking=false
var phase=0.

func _ready():
	var s=get_skeleton()
	head=s.find_bone("Head")
	head_ref=s.get_bone_global_rest(head).basis.inverse()
	for i in range(1,4):
		var idx=s.find_bone("Ponytail_"+str(i))
		if idx<0:
			active=false
			return
		bones.append(idx)
	visibility_changed.connect(reset)

func reset():
	tracking=false
	turning=0.
	for i in 3:
		bend[i]=Vector2.ZERO
		rate[i]=Vector2.ZERO

func _process_modification():
	if bones.size()!=3 or not is_visible_in_tree():return
	var s=get_skeleton()
	var dt=clampf(get_process_delta_time(),0.,.05)
	var forward=(s.global_basis*s.get_bone_global_pose(head).basis*head_ref).z
	var yaw=atan2(forward.x,forward.z)
	if not tracking:
		previous_yaw=yaw
		previous_speed=speed
		tracking=true
	# Integrate angular displacement, including a sudden direction change.
	turning=clampf(turning*exp(-dt*10.)+angle_difference(previous_yaw,yaw),-.95,.95)
	var accel=clampf(speed-previous_speed,-4.,4.)
	previous_speed=speed
	previous_yaw=yaw
	var travel=clampf(speed/3.74,0.,1.2)
	phase=fposmod(phase+dt*TAU*speed/2.74,TAU)
	var substeps=maxi(1,ceili(dt*120.))
	var step=dt/substeps
	for i in 3:
		var wave=phase-i*.58
		var goal=Vector2(.034+travel*(.238+.058*sin(2.*wave)),.081*travel*cos(wave)+.28*turning)
		rate[i].x+=accel*(.52+.11*i)
		if i>0:goal=goal.lerp(bend[i-1],.38)
		var freq=24.-4.*i
		for j in substeps:
			rate[i]+=((goal-bend[i])*freq*freq-rate[i]*(1.18*freq))*step
			bend[i]=(bend[i]+rate[i]*step).clamp(Vector2(.012,-.20),Vector2(.34,.20))
		var bone=bones[i]
		var q=s.get_bone_pose_rotation(bone)
		s.set_bone_pose_rotation(bone,(q*Quaternion(Vector3.RIGHT,bend[i].x)*Quaternion(Vector3.BACK,bend[i].y)).normalized())
