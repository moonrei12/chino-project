extends "res://squad/verify.gd"

func across(r,part):
	var v=r.get_bone_global_pose(r.find_bone("Left"+part)).origin-r.get_bone_global_pose(r.find_bone("Right"+part)).origin
	return Vector2(v.x,v.z).angle()

func run(g):
	get_tree().set_meta("recorded_keys",{})
	var s=g.infantry
	await wait_ticks(20)
	press(g,KEY_E)
	await wait_ticks(36)
	var travel_ok=slide_trials(s)
	if "walk_only" in OS.get_cmdline_user_args():
		get_tree().quit(0 if travel_ok else 1)
		return
	g.set_physics_process(false)
	s.markers.set_process(false)
	s.swarm.hide()
	s.aim=true
	var m=s.active()
	var d=m.rig.pose_driver
	var origin=s.level.at(0.,7.)
	var forward=s.level.at(0.,-1.)
	m.p=origin
	g.foot.position=s.level.world(origin)
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	s.note_time=0.
	for j in 4:
		var a=s.squad[j]
		a.p=origin+s.level.at([0.,-2.,1.7,2.8][j],[0.,1.,1.,2.5][j])
		a.aim=true
		a.dir=forward
		a.v=Vector2.ZERO
		a.draw(s.level,true,.016,false)
		a.root.reset_physics_interpolation()
	await wait_ticks(6)
	if "stress" in OS.get_cmdline_user_args():
		await check_turns(s)
		get_tree().quit()
		return
	var peaks=[0.,0.,0.,0.]
	var error=0.
	var target=s.level.world(origin+forward*6.)
	var pixel=g.camera.unproject_position(target)
	for step in 9:
		var angle=(step-1)*PI*.25
		for tick in 21:
			for a in s.squad:
				a.v=forward.rotated(angle)*1.28 if step else Vector2.ZERO
				a.draw(s.level,true,1./60.,false)
			s.camera_step(0.)
			s.markers.prepare(pixel)
			s.ui.refresh()
			await get_tree().process_frame
			var angles=[]
			for j in 4:
				var a=s.squad[j]
				var r=a.rig.pose_driver.rig
				var twist=rad_to_deg(angle_difference(across(r,"UpperLeg"),across(r,"UpperArm")))
				angles.append(roundi(twist))
				peaks[j]=maxf(peaks[j],absf(twist))
			if tick==20:
				var prop=m.rig.gear[m.mode].emitter
				var aim_err=rad_to_deg(prop.global_basis.y.angle_to(prop.global_position.direction_to(m.rig.cursor_goal)))
				error=maxf(error,aim_err)
				print("POSE ",step," ",m.rig.anim.current_animation," step ",roundi(rad_to_deg(d.foot_yaw))," ",angles," aim ",aim_err)
		if step==2:await shot("optics_road")
	print("MAX ",peaks," aim ",error)
	var v=s.vision
	print("FOV ",v.visible," forward ",s.visible_from(m,m.p+forward*2.)," rear ",s.visible_from(m,m.p-forward*2.)," range ",Array(v.limits).min()," ",Array(v.limits).max())
	var pass_cone=true
	for degrees in [-61.,-59.,0.,59.,61.,180.]:
		var pt=m.p+forward.rotated(deg_to_rad(degrees))*2.
		if s.visible_from(m,pt)!=(absf(degrees)<60.):pass_cone=false
	var blocked=false
	for i in range(0,v.N-1,2):
		if v.limits[i]>12.:continue
		var ray=Vector2.from_angle(i*v.STEP-PI)
		var beyond=m.p+ray*(v.limits[i]+1.5)
		if not s.level.sight_line(m.p,beyond):
			blocked=true
			break
	print("CONE ",pass_cone," OCCLUSION ",blocked)
	# Use the live street vehicle as a second projection target.
	m.p=s.level.at(2.6,15.)
	g.foot.position=s.level.world(m.p)
	g._update_camera(1.)
	g.camera.reset_physics_interpolation()
	await wait_ticks(6)
	var car=Vector3(16.38,1.34,12.57)
	pixel=g.camera.unproject_position(car)
	m.v=Vector2.ZERO
	for tick in 32:
		s.steer(m,Vector2.ZERO,pixel)
		m.draw(s.level,true,1./60.,false)
		s.camera_step(0.)
		s.markers.prepare(pixel)
		s.ui.refresh()
		await get_tree().process_frame
	await shot("optics_vehicle")
	print("CAR aim ",m.rig.cursor_goal," hit ",s.markers.contacts[0])
	var steady=await check_sway(g,s,m,pixel)
	get_tree().quit(0 if steady and travel_ok and pass_cone and blocked and peaks.max()<36. and error<.1 else 1)

func check_sway(g,s,m,pixel):
	if "focused_shot" in OS.get_cmdline_user_args():
		for tick in 18:m.update_exertion(true,1./60.)
		if not m.focusing or m.focus_amount<1.:return false
		print("FOCUSED SHOT residual ",m.focus_scale(m.stat("aim")))
	var peaks=[]
	for skill in [30.,40.,65.,80.]:
		var peak=0.
		for frame in 600:
			peak=maxf(peak,s.Member.sway_sample(frame/60.,skill,0.,0.).length()*300.)
		peaks.append(peak)
	var base=pixel
	var furthest=0.
	var best_time=0.
	for j in 120:
		m.update_sway(j/60.,0.)
		var dist=s.aim_pixel(base).distance_to(base)
		if dist>furthest:
			best_time=j/60.
			furthest=dist
	m.update_sway(best_time,0.)
	for i in 12:
		s.markers.prepare(base)
		m.draw(s.level,true,1./60.,false)
		await get_tree().process_frame
	await shot("aim_vehicle")
	var actual=s.aim_pixel(base)
	var planned=s.surface_contact(m,-1,actual,0.)
	if not planned or not planned.has("obj"):
		print("SWAY missing car ",planned.get("type","none"))
		return false
	var laser=s.markers.contacts[0].distance_to(planned.point)
	for z in s.swarm.units:z.hp=0
	m.gun().worn=false
	m.gun().condition="전설"
	m.cooldown=0.
	m.spread=0.
	s.shoot(m,-1,base)
	var scars=g.surface_hits.surfaces.get(planned.obj.get_instance_id(),[])
	var hit=not scars.is_empty() and scars[0].anchor.distance_to(planned.local)<.001
	s.aim=false
	var reset=s.aim_pixel(base)==base
	print("SWAY 300px peaks ",peaks," drift ",furthest," laser m ",laser," actual impact ",hit," reset ",reset)
	return hit and reset and furthest>1. and laser<.03 and peaks[0]>peaks[1] and peaks[1]>peaks[2] and peaks[2]>peaks[3]


# Exercise the real rotated vehicle footprints, not just a synthetic axis-aligned wall.
func slide_trials(s):
	var level=s.level
	var m=s.active()
	var restore=[m.p,m.v]
	var failed=0
	var cases=0
	var sample_count=0
	var total=0.
	var lowest=INF
	var highest=0.
	var swings=0
	var overlaps=0
	var head_on=0
	for box in level.traffic:
		if box[2].y<1.1:continue
		for side in [-1.,1.]:
			var normal=Vector2(side,0.).rotated(-box[1])
			var tangent=Vector2.DOWN.rotated(-box[1])
			var mid=box[0]+normal*(box[2].x+.321)
			var free=true
			for j in range(-10,11):
				if not level.clear(mid+tangent*.10*j,.32):free=false
			if not free:continue
			# Square-on contact must stop, and the player must be able to back out.
			m.p=mid
			for i in 8:s.move_actor(m,-normal*2.38,1./60.)
			if m.p.distance_to(mid)>.002 or not level.clear(m.p,.32):head_on+=1
			var base=m.p
			s.move_actor(m,normal*2.38,1./60.)
			if m.p.distance_to(base)<.038:head_on+=1
			for hz in [30,60,120]:
				for sign_dir in [-1.,1.]:
					for slope in [0.,.18,.65]:
						var travel=tangent*sign_dir
						m.p=mid-travel*.86
						var velocity=(travel-normal*slope).normalized()*2.38
						var previous=0.
						var ok=true
						for tick in int(hz*.7):
							s.move_actor(m,velocity,1./hz)
							if not level.clear(m.p,.32):overlaps+=1
							if tick<2:continue
							var speed=m.v.dot(travel)
							if previous>0. and absf(speed-previous)>.1:swings+=1
							previous=speed
							if speed<2.35 or speed>2.39:ok=false
							total+=speed
							sample_count+=1
							lowest=minf(lowest,speed)
							highest=maxf(highest,speed)
						cases+=1
						if not ok:failed+=1
	m.p=restore[0]
	m.v=restore[1]
	print("SLIDE cases ",cases," failed ",failed," min/avg/max ",lowest," ",total/maxi(1,sample_count)," ",highest," fluctuations ",swings," inside ",overlaps," head-on faults ",head_on)
	return cases>=18 and failed==0 and overlaps==0 and head_on==0


# Measure the pose after the lower and upper animation layers are both applied.
func check_turns(s):
	for phase in ["walk","aim","low","reverse","release","sprint"]:
		var peaks=[0.,0.,0.,0.]
		var peak_joint=0.
		var peak_swing=0.
		var when=""
		var prev=[]
		for tick in 72:
			var look=Vector2.UP.rotated(tick*.109 if phase!="reverse" else PI*(tick/12))
			for a in s.squad:
				a.aim=phase in ["aim","low","reverse"] or (phase=="release" and tick%18<9)
				a.sprinting=phase=="sprint"
				a.dir=look
				a.v=Vector2(0.,-1.37 if a.aim else -3.65 if a.sprinting else -2.2)
				a.rig.cursor_goal=s.level.world(a.p+look*6.) if a.aim else Vector3.INF
				a.draw(s.level,true,1./60.,phase=="low")
			await get_tree().process_frame
			for j in 4:
				var a=s.squad[j]
				var d=a.rig.pose_driver
				var r=d.rig
				var leg=across(r,"UpperLeg")
				var joint=leg
				for k in 2:
					var axis=d.basis_at(d.spine if k==0 else d.chest)*d.back_axes[k]
					var angle=Vector2(axis.x,axis.z).angle()
					peak_joint=maxf(peak_joint,absf(rad_to_deg(angle_difference(joint,angle))))
					joint=angle
				var shoulders=across(r,"UpperArm")
				var diff=absf(rad_to_deg(angle_difference(leg,shoulders)))
				if diff>peaks.max():when=str(j,"/",tick," ",a.rig.anim.current_animation)
				peaks[j]=maxf(peaks[j],diff)
				var absolute=leg-a.rig.avatar.rotation.y
				if tick>0:
					peak_swing=maxf(peak_swing,absf(rad_to_deg(angle_difference(prev[j],absolute))))
					prev[j]=absolute
				else:prev.append(absolute)
		print("TURN ",phase," hips-shoulders ",peaks," joint ",peak_joint," delta ",peak_swing," at ",when)
