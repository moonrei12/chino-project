extends RefCounted
# Borough's default dismounted player. The other labs and crowd keep their original rigs.
const MODEL=preload("res://assets/people/crew_female_officer.glb")
const RELOAD=["pistol_reload","rifle_reload"]
var crew=preload("res://scripts/chloe.gd").new()
const READY=["pistol_idle","rifle_idle"]
const AIM=["pistol_aim","rifle_aiming_idle"]
const FIRE=["pistol_shoot","firing_rifle"]
var g
var avatar:Node3D
var pose_driver=preload("res://scripts/officer_pose.gd").new()
var anim:AnimationPlayer
var overlay:AnimationPlayer
var gear=[]
var lights=[]
var sounds=[]
var mode=-1
var aiming=false
var grace=0.
var pulse=0.
var shots=[0,0]
var face=Vector3.FORWARD
var moving=false
var stride_rate=1.
var reticle:Control

func setup(game):
	g=game
	avatar=MODEL.instantiate()
	avatar.scale *= 1.2  # Visual only, keep the foot collider and camera unchanged.
	avatar.name="FemaleOfficer"
	g.foot.add_child(avatar)
	g.walker=avatar
	anim=avatar.find_children("*","AnimationPlayer",true,false)[0]
	g.movement=anim
	var rig:Skeleton3D=avatar.find_children("*","Skeleton3D",true,false)[0]
	pose_driver.setup(rig)
	var hand=BoneAttachment3D.new()
	hand.name="HeldItem"
	rig.add_child(hand)
	hand.bone_name="WeaponSocket_R"
	var lib=AnimationLibrary.new()
	for k in [0,1]:
		var art=preload("res://scripts/officer_item.gd").new()
		art.build(hand,k)
		gear.append(art)
		lights.append(art.flash)
		sounds.append(art.sound)
		for name in [AIM[k],FIRE[k],RELOAD[k]]:
			var pose=anim.get_animation(name).duplicate()
			for i in range(pose.get_track_count()-1,-1,-1):
				var bone=rig.find_bone(pose.track_get_path(i).get_subname(0))
				while bone>=0 and rig.get_bone_name(bone)!="Spine":
					bone=rig.get_bone_parent(bone)
				if bone<0:
					pose.remove_track(i)
			pose.loop_mode=Animation.LOOP_NONE if name!=AIM[k] else Animation.LOOP_LINEAR
			lib.add_animation(name,pose)
	for name in anim.get_animation_list():
		if name in READY or name in AIM or name.ends_with("_run") or name.ends_with("_walk") or name.ends_with("_backward") or name in ["run","walk","idle","pistol_strafe","pistol_strafe_b","rifle_strafe_b"]:
			anim.get_animation(name).loop_mode=Animation.LOOP_LINEAR
	overlay=AnimationPlayer.new()
	overlay.name="MovingAim"
	avatar.add_child(overlay)
	overlay.add_animation_library("",lib)
	overlay.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim.mixer_applied.connect(apply_overlay)
	anim.active=false
	reticle=preload("res://scripts/officer_cursor.gd").new()
	g.add_child(reticle)
	reticle.mouse_filter=Control.MOUSE_FILTER_IGNORE
	reticle.hide()
	# Layer 32 also contains pavement and road. Keep the capsule clear of the kerb.
	g.foot.collision_mask|=32
	g.foot_col.shape.height=1.52
	g.foot_col.position.y=.92

func apply_overlay():
	if (moving or crew.reloading>=0) and overlay.is_playing() and g.on_foot:
		overlay.advance(anim.get_process_delta_time())
	if g.on_foot:pose_driver.finish(self,anim.get_process_delta_time())

func reload_mag():
	if g.view_panel.panel.visible or g.life.disabled:return
	if crew.begin(mode,anim.get_animation(RELOAD[mode]).length):
		g.surface_hits.cancel()
		overlay.play(RELOAD[mode])
		overlay.advance(0.)

func reset_input():
	crew.cancel()
	aiming=false
	grace=0.
	pulse=0.
	overlay.stop()
	for l in lights:l.hide()
	if g.surface_hits:g.surface_hits.cancel()
	g.coax.cancel()
	g.pending_fire=false

func mount_change():
	pose_driver.reset()
	crew.show_card=false
	reset_input()
	g.foot.velocity=Vector3.ZERO
	anim.active=g.on_foot
	reticle.hide()
	if g.on_foot:
		hit_timer=0.
		if g.get_meta("combat_waiting",false):
			g.set_meta("combat_waiting",false)
			if not g.crowd.enabled:g.crowd.toggle()
		face=-g.tank.basis.z
		face.y=0.
		face=face.normalized()
		# The cursor can already be stationary when leaving the vehicle.
		if not g.get_tree().has_meta("recorded_keys"):
			var view=g.get_viewport()
			var cursor=view.get_mouse_position()
			if view.get_visible_rect().has_point(cursor):
				g.pointer_uv=cursor/view.get_visible_rect().size
				g.mouse_active=true
		g._update_camera(1.)
		avatar.rotation.y=atan2(face.x,face.z)
		mode=-1
		equip(g.surface_hits.selected)
		avatar.reset_physics_interpolation()
	else:
		anim.stop()
		for sound in sounds:sound.stop()

func equip(k):
	if mode==k:return
	var keep_aim=aiming
	reset_input()
	aiming=keep_aim
	mode=k
	for i in 2:gear[i].visible=i==k
	anim.play(READY[k],.12)
	anim.advance(0.)

func aim_at_pointer():
	var pos=g.pointer_uv*g.get_viewport().get_visible_rect().size
	var start:Vector3=g.camera.project_ray_origin(pos)
	var ray:Vector3=g.camera.project_ray_normal(pos)
	if ray.y>=-.001:return
	var delta:Vector3=start+ray*((avatar.global_position.y-start.y)/ray.y)-avatar.global_position
	delta.y=0.
	if delta.length_squared()>.01:face=delta.normalized()

func update(dt):
	crew.step(dt)
	if g.get_meta("foot_combat",false) and g.crowd.enabled and crew.cooldown<=0. and crew.hp>0:
		for i in g.wave.capacity:
			if g.wave.down[i]!=0. or g.wave.harm.time[i]>0.:continue
			if g.wave.pos[i].distance_squared_to(g.foot.position)>.95*.95:continue
			crew.hp=maxi(0,crew.hp-10)
			crew.cooldown=1.
			break
	if crew.hp<=0:
		reset_input()
		g.foot.velocity=Vector3.ZERO
		reticle.hide()
		if anim.current_animation!=READY[mode]:anim.play(READY[mode])
		return
	hit_timer=maxf(0.,hit_timer-dt)
	var blocked=g.view_panel.panel.visible or g.bench or g.life.disabled
	equip(g.surface_hits.selected)
	grace=maxf(0.,grace-dt)
	pulse=maxf(0.,pulse-dt)
	lights[mode].visible=pulse>0.
	if blocked:reset_input()
	reticle.visible=not blocked and g.mouse_active
	reticle.position=g.pointer_uv*g.get_viewport().get_visible_rect().size
	reticle.set_state(mode,pulse>0.)
	var axis=Vector2.ZERO
	if not blocked:
		axis=Vector2(float(g._held(KEY_D))-float(g._held(KEY_A)),float(g._held(KEY_S))-float(g._held(KEY_W))).normalized()
	# Sample the pointer before movement, including when stationary or running.
	# The imported character looks down local +Z. Its right side is local -X.
	if not blocked and g.mouse_active:aim_at_pointer()
	avatar.rotation.y=atan2(face.x,face.z)
	pose_driver.motion(avatar.rotation.y,axis,dt)
	var dir=face.cross(Vector3.UP)*axis.x-face*axis.y
	var engaged=crew.reloading>=0 or aiming or grace>0. or g.surface_hits.queued or g.surface_hits.held
	var fast=not engaged and g._held(KEY_SHIFT)
	var body:CharacterBody3D=g.foot
	body.velocity=dir*(4.6 if fast else 1.65)
	var from=body.position
	body.move_and_slide()
	body.position.y=from.y
	avatar.position.y=g.roadbed.paving_height(body.position)+g.roadbed.height_at(body.position)
	moving=body.position.distance_squared_to(from)>.000001
	var label=READY[mode]
	var rate=1.
	if moving:
		var prefix="pistol_" if mode==0 else "rifle_"
		label=prefix+("run" if fast else "walk")
		rate=1.23 if fast else (.52 if mode==0 else 1.38)
		if axis.y>0.:
			label+="_backward"
			rate=(1.33 if mode==0 else 1.65) if fast else (.94 if mode==0 else 1.25)
		elif is_zero_approx(axis.y):
			if mode==0:
				label="pistol_strafe_b" if axis.x>0. else "pistol_strafe"
				rate=1.65 if fast else (.55 if axis.x>0. else .62)
			else:
				# Only a left strafe is available on the rifle rig.
				label="rifle_strafe_b"
				rate=-axis.x*(1.62 if fast else .51)
	elif engaged:
		label=AIM[mode]
	if crew.reloading>=0:
		if not moving:label=READY[mode]
	elif moving and engaged:
		if overlay.current_animation!=FIRE[mode] and overlay.current_animation!=AIM[mode]:overlay.play(AIM[mode])
	else:
		overlay.stop()
	if not moving and engaged and anim.current_animation==FIRE[mode] and anim.is_playing():return
	if anim.current_animation!=label:
		anim.play(label,.12,rate,rate<0.)
	elif not is_equal_approx(stride_rate,rate):
		anim.play(label,0.,rate,rate<0.)
	stride_rate=rate

func fire(direction:Vector3):
	crew.mags[mode][0]-=1
	var flat=Vector3(direction.x,0,direction.z)
	if flat.length_squared()>.0001:face=flat.normalized()
	avatar.rotation.y=atan2(face.x,face.z)
	grace=.85
	pulse=.06
	lights[mode].show()
	reticle.set_state(mode,true)
	shots[mode]+=1
	var player=overlay if moving else anim
	if mode==0 or player.current_animation!=FIRE[mode] or not player.is_playing():
		player.play(FIRE[mode],.045)
		player.seek(0.,true)
	if not g.motors.muted:sounds[mode].play()

const Zones=preload("res://scripts/zombie_zones.gd")
var zones=Zones.new()
var hit_note=""
var hit_timer=0.
var last_zone=-1
var last_actor=-1
var hits=0

func crowd_pick(start:Vector3,ray:Vector3,limit:float)->Dictionary:
	return zones.pick(g,start,ray,limit)

func contact(hit,dir):
	var unit=hit.pool
	var i:int=hit.index
	last_zone=hit.zone
	last_actor=i
	hits+=1
	var dead=unit.harm.hurt(i,Zones.DAMAGE[mode][last_zone],dir)
	if dead:
		g.flights.collapse(unit,i,dir,.95,false)
	else:
		# A brief flinch leaves the walker upright for the next animation frame.
		unit.harm.duration[i]=.24
		unit.harm.time[i]=.24
	hit_timer=.85
	hit_note=Zones.NAMES[last_zone]+"   /   "+("DOWN" if dead else "%d HP"%roundi(unit.harm.hp[i]))
