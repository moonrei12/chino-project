extends RefCounted
const ARTHUR_ID="crew_arthur_bell"
const ARTHUR=preload("res://assets/people/crew_arthur_bell.glb")
const TOM_ID="crew_tom_whitcombe"
const TOM=preload("res://assets/people/crew_tom_whitcombe.glb")
const CALLUM_ID="crew_callum_reid"
const CALLUM=preload("res://assets/people/crew_callum_reid.glb")
# These rigs are exported at their actual height, unlike the scaled officer.
const RIG_RATIOS={ARTHUR_ID:1.80/1.68,TOM_ID:1.78/1.68,CALLUM_ID:1.78/1.68}
static var scaled_low={}
static var tweed:StandardMaterial3D

static func visual_scale(id:String)->float:
	return 1.0 if id in RIG_RATIOS else 1.2

static func low_library(id:String)->AnimationLibrary:
	var lib=preload("res://assets/people/low_walk.res")
	if id not in RIG_RATIOS:return lib
	if id in scaled_low:return scaled_low[id]
	var adjusted=AnimationLibrary.new()
	for key in lib.get_animation_list():
		var clip=lib.get_animation(key).duplicate()
		for track in clip.get_track_count():
			if clip.track_get_type(track)!=Animation.TYPE_POSITION_3D:continue
			for idx in clip.track_get_key_count(track):
				clip.track_set_key_value(track,idx,clip.track_get_key_value(track,idx)*RIG_RATIOS[id])
		adjusted.add_animation(key,clip)
	scaled_low[id]=adjusted
	return adjusted

const CHLOE_ID="crew_chloe_bennett"
const CHLOE=preload("res://assets/people/crew_chloe_bennett.glb")
const MODEL=preload("res://assets/people/crew_female_officer.glb")

static func create_avatar(id:String):
	if id==CALLUM_ID:
		var mechanic=CALLUM.instantiate()
		mechanic.name="CallumReid"
		var hair=preload("res://assets/people/callum_hair/curl_layer.gd").new()
		hair.name="CurlLayer"
		mechanic.add_child(hair)
		return mechanic
	if id==TOM_ID:
		var tom=TOM.instantiate()
		tom.name="TomWhitcombe"
		var garment=preload("res://scripts/garment_pose.gd").new()
		garment.name="GarmentPose"
		tom.add_child(garment)
		if not garment.bind(tom.find_children("*","Skeleton3D",true,false)[0],tom.find_child("TomWhitcombe_v10",true,false)):
			push_error("Tom garment is missing corrective keys or joints")
		return tom
	if id==ARTHUR_ID:
		var bell=ARTHUR.instantiate()
		bell.name="ArthurBell"
		var coat=bell.find_child("Arthur_Tweed",true,false)
		if tweed==null:
			tweed=coat.mesh.surface_get_material(0).duplicate()
			tweed.metallic_specular=.055
			tweed.normal_scale=.68
		coat.material_override=tweed
		var rig=bell.find_children("*","Skeleton3D",true,false)[0]
		var jacket=preload("res://scripts/arthur_jacket.gd").new()
		jacket.name="JacketMotion"
		jacket.coat=coat
		rig.add_child(jacket)
		return bell
	var actor=(CHLOE if id==CHLOE_ID else MODEL).instantiate()
	actor.name="ChloeBennett" if id==CHLOE_ID else "FemaleOfficer"
	if id==CHLOE_ID:
		var skeleton=actor.find_children("*","Skeleton3D",true,false)[0]
		var tail=preload("res://scripts/ponytail.gd").new()
		tail.name="PonytailMotion"
		skeleton.add_child(tail)
	return actor

var running=false
var carry=preload("res://scripts/carry.gd").new()
var tail_motion
const RELOAD=["pistol_reload","rifle_reload"]
var crew
const READY=["pistol_idle","rifle_idle_1"]
const AIM=["pistol_aim","rifle_aiming_idle"]
const FIRE=["pistol_shoot","firing_rifle"]
var avatar:Node3D
var pose_driver=preload("res://scripts/officer_pose.gd").new()
var tom_motion
var anim:AnimationPlayer
var overlay:AnimationPlayer
var gear=[]
var lights=[]
var sounds=[]
var mode=-1
var marker_visible=false
var cursor_goal:=Vector3.INF
const KNEEL="pistol_kneel_idle"
const LOW_READY="low/ready"
const LOW_AIM="low/aim"
const LOW_ACTION="low/action"
var grace=0.
var pulse=0.
var shots=[0,0]
var face=Vector3.FORWARD
var swing_model=null
var swing_key=""
var moving=false
# Measured on the 1.2-scale character from foot travel during ground contact.
const STEP_SPEED={
	"low/forward":2.46,"low/back":2.46,"low/left":2.46,"low/right":2.46,
	"run":3.74,
	"pistol_walk":2.78, "rifle_walk":.89,
	"pistol_walk_backward":1.57, "rifle_walk_backward":1.14,
	"pistol_run":3.09, "rifle_run":3.08,
	"pistol_run_backward":3., "rifle_run_backward":2.60,
	"strafe":2.38, "rifle_strafe_b":1.86,
	"pistol_strafe":1.29, "pistol_strafe_b":1.20
}
var stride_axis=Vector2.ZERO
var long_walk=false
var quick_strafe=false
var controlled=true

func locomotion(axis:Vector2,fast:bool,speed:float)->String:
	if axis.is_zero_approx():
		stride_axis=Vector2.ZERO
		return ""
	# Hysteresis prevents tiny mouse motions from swapping clips near diagonals.
	var side=absf(axis.x)>absf(axis.y)
	if stride_axis!=Vector2.ZERO and absf(absf(axis.x)-absf(axis.y))<(.14 if controlled else .31):
		side=stride_axis.x!=0.
	if side:
		stride_axis=Vector2(signf(axis.x),0.)
		quick_strafe=speed>(1.5 if quick_strafe else 1.8)
		if not quick_strafe and mode==0:return "pistol_strafe_b" if axis.x>0. else "pistol_strafe"
		return "strafe" if axis.x>0. else "rifle_strafe_b"
	stride_axis=Vector2(0.,signf(axis.y))
	# For brisk travel, reuse the longer stride under the independent upper body.
	long_walk=speed>(1.60 if long_walk else 1.95)
	var long_stride=mode==0 or (not fast and long_walk)
	var prefix="pistol_" if long_stride else "rifle_"
	return prefix+("run" if fast else "walk")+("_backward" if axis.y>0. else "")


func setup(root,member,preview_model=null):
	crew=member
	avatar=create_avatar(member.row.id) if preview_model==null else preview_model
	avatar.scale *= visual_scale(member.row.id)
	root.add_child(avatar)

	anim=avatar.find_children("*","AnimationPlayer",true,false)[0]

	anim.add_animation_library("low",low_library(member.row.id))
	var rig:Skeleton3D=avatar.find_children("*","Skeleton3D",true,false)[0]
	tail_motion=rig.get_node_or_null("PonytailMotion")
	carry.setup(rig)
	pose_driver.setup(rig)
	if member.row.id in [TOM_ID,CALLUM_ID]:
		tom_motion=preload("res://scripts/tom_motion.gd").new(rig)
	var hand=BoneAttachment3D.new()
	hand.name="HeldItem"
	rig.add_child(hand)
	hand.bone_name="WeaponSocket_R"
	var lib=AnimationLibrary.new()
	var low_lib=AnimationLibrary.new()
	for k in [0,1]:
		var art=preload("res://scripts/officer_item.gd").new()
		art.build(hand,k,avatar.scale.y)
		gear.append(art)
		lights.append(art.flash)
		sounds.append(art.sound)
		var layers=[READY[k],AIM[k],FIRE[k],RELOAD[k]]
		if k==0:layers.append("run")
		if k==1:layers.append_array([LOW_READY,LOW_ACTION])
		for name in layers:
			var pose=anim.get_animation(name).duplicate()
			for i in range(pose.get_track_count()-1,-1,-1):
				var bone=rig.find_bone(pose.track_get_path(i).get_subname(0))
				while bone>=0 and rig.get_bone_name(bone)!="Spine":
					bone=rig.get_bone_parent(bone)
				if bone<0:
					pose.remove_track(i)
			pose.loop_mode=Animation.LOOP_LINEAR if name in READY or name in AIM or name=="run" else Animation.LOOP_NONE
			if name.begins_with("low/"):
				pose.loop_mode=Animation.LOOP_NONE if name==LOW_ACTION else Animation.LOOP_LINEAR
				low_lib.add_animation(name.get_slice("/",1),pose)
			else:lib.add_animation(name,pose)
	for name in anim.get_animation_list():
		if name==KNEEL or name in READY or name in AIM or name.ends_with("_run") or name.ends_with("_walk") or name.ends_with("_backward") or name in ["run","walk","idle","strafe","pistol_strafe","pistol_strafe_b","rifle_strafe_b"]:
			anim.get_animation(name).loop_mode=Animation.LOOP_LINEAR
	overlay=AnimationPlayer.new()
	overlay.name="UpperBody"
	avatar.add_child(overlay)
	overlay.add_animation_library("",lib)
	overlay.add_animation_library("low",low_lib)
	overlay.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim.mixer_applied.connect(apply_overlay)
	anim.active=true
	equip(member.mode)
	carry.refresh(self)
	rig.skeleton_updated.connect(sync_lamp)

func sync_lamp():
	if crew!=null and crew.flash.visible:crew.align_lamp()

func apply_overlay():
	if crew==null:return
	if overlay.is_playing():
		overlay.advance(anim.get_process_delta_time())
	if tom_motion!=null:tom_motion.ground(self)
	pose_driver.finish(self,anim.get_process_delta_time())
	if tom_motion!=null:tom_motion.separate_palms(self)

func equip(k):
	# Borrowing and returning a spare can change visuals without changing slots.
	gear[k].show_kind(crew.kind())
	if mode==k:return
	for l in lights:l.hide()
	mode=k
	overlay.stop()
	carry.refresh(self)
	if running:return
	for i in 2:
		gear[i].lens.visible=i==k and crew.flashlight
	anim.play(READY[k],.12)
	anim.advance(0.)

func reload():
	overlay.play(RELOAD[mode])
	overlay.advance(0.)

func swing_pose():
	var striking=crew.swing_left>0.
	var held=crew.swing_item if striking else crew.melee_kind() if crew.melee_selected else ""
	if held!="" and swing_key!=held:
		if swing_model!=null:
			swing_model.hide()
			swing_model.queue_free()
		swing_key=held
		swing_model=crew.Melee.prop(swing_key)
		gear[0].get_parent().add_child(swing_model)
	if swing_model!=null:swing_model.visible=held!="" and not running
	if striking:
		var phase=1.-crew.swing_left/crew.Melee.period(swing_key)
		swing_model.rotation.x=lerpf(.65,-.45,smoothstep(.08,.56,phase)-smoothstep(.6,1.,phase))
	elif held!="":swing_model.rotation.x=.65

func update(dt,axis,fast,low=false):
	equip(crew.mode)
	var speed=crew.v.length() if controlled else crew.gait_velocity.length()
	var was_running=running
	running=not low and fast and speed>.1 and crew.hp>0 and crew.grabber<0 and not crew.aim and crew.swing_left<=0. and crew.reloading<0. and pulse<=0.
	if running!=was_running:
		carry.begin(running)
		if running:overlay.stop()
	carry.advance(self,dt)
	swing_pose()
	pulse=maxf(0.,pulse-dt)
	lights[mode].visible=pulse>0. and not running
	# The player can look around even while the item is stowed. Keep the
	# automatic follow gait of other squad members facing their travel.
	var follow_run=running and not crew.sprinting
	var facing=crew.gait_velocity if follow_run else crew.dir
	var yaw=atan2(facing.x,facing.y)
	if not controlled and not crew.aim:
		yaw=rotate_toward(avatar.rotation.y,yaw,dt*9.)
	avatar.rotation.y=yaw
	if tail_motion!=null:tail_motion.speed=speed if crew.hp>0 else 0.
	var gait="run" if follow_run else locomotion(axis,fast,speed)
	if running and (follow_run or stride_axis==Vector2.UP):
		gait="run"
		stride_axis=Vector2.UP
	if low and gait!="":
		if stride_axis.x!=0.:gait="low/right" if stride_axis.x>0. else "low/left"
		else:gait="low/back" if stride_axis.y>0. else "low/forward"
	moving=gait!=""
	if tom_motion!=null:tom_motion.advance(self,dt)
	var correction=axis.angle_to(stride_axis) if moving and not follow_run else 0.
	pose_driver.motion(avatar.rotation.y,correction,dt,crew.aim)
	# Only an explicit aim request raises the stance. Light, pointer and
	# combat timers stay independent of the animation.
	var available=crew.hp>0 and not running and not crew.melee_selected and crew.swing_left<=0.
	var raised=available and crew.aim and crew.reloading<0.
	var stance=AIM[mode] if raised else READY[0 if crew.melee_selected else mode]
	var low_rifle=low and mode==1 and not crew.melee_selected
	if low_rifle:stance=LOW_AIM if raised else LOW_READY
	var label=gait if moving else KNEEL if low and not low_rifle else stance
	anim.speed_scale=clampf(speed/STEP_SPEED[gait],.15 if low else .35,2.1) if moving else 1.
	if moving and crew.row.id in RIG_RATIOS:anim.speed_scale*=1.2/RIG_RATIOS[crew.row.id]
	# One-shot actions may cross a walk/stop or RMB transition.
	var acting=overlay.is_playing() and (overlay.current_animation in [FIRE[mode],LOW_ACTION] or (crew.reloading>=0. and overlay.current_animation==RELOAD[mode]))
	var forward_hold=available and mode==1 and not raised
	if running and gait!="run":
		# Use the side/back leg cycle with the same free arm swing as forward.
		if overlay.current_animation!="run":overlay.play("run")
	elif (not available and not (low and crew.melee_selected)) or (not moving and not low and not acting and not forward_hold):
		if overlay.is_playing():overlay.stop()
	elif not acting and crew.reloading<0.:
		# The two Mixamo low idles share the same dropped arms.
		var upper=LOW_READY if forward_hold else AIM[1] if stance==LOW_AIM else stance
		if overlay.current_animation!=upper:overlay.play(upper)
	if anim.current_animation!=label:
		var cycle=moving and STEP_SPEED.has(anim.current_animation)
		var phase=anim.current_animation_position/maxf(.001,anim.current_animation_length) if cycle else 0.
		var blend=.21 if low or anim.current_animation==KNEEL else .11 if moving else .16
		if tom_motion!=null:
			var was_low=anim.current_animation.begins_with("low/") or anim.current_animation==KNEEL
			if was_low!=low:blend=.32
			elif low and moving!=STEP_SPEED.has(anim.current_animation):blend=.27
		anim.play(label,blend)
		if cycle:anim.seek(fposmod(phase,1.)*anim.get_animation(label).length,false)

func fire(low=false):
	pulse=.06
	var player=overlay
	var action=LOW_ACTION if mode==1 and low else FIRE[mode]
	if mode==0 or player.current_animation!=action or not player.is_playing():
		player.play(action,.045)
		player.seek(0.,true)
	sounds[mode].play()
