extends "res://tests/run.gd"

func run():
	var args=OS.get_cmdline_user_args()
	var profile=ConfigFile.new()
	if profile.load("user://camera_view.cfg")!=OK:profile.load("res://saved_view.cfg")
	var saved=[]
	for f in ["height","fov","pitch","yaw","pan_x","pan_y"]:saved.append(profile.get_value("view",f))
	if "fork_swarm" in args:out+="p02_drive_"
	elif "before" in args:out+="before_"
	else:out+="apex_"
	var capture="snap" in args
	var bench_run=not headless and "bench" in args
	root.title="Borough Fork   /   Drive QA"
	print("RUN ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size," ",OS.get_processor_name())
	if not headless:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for label in ["left","right","wall"]:
		if "single" in args and not label in args:continue
		if has_meta("recorded_keys"):remove_meta("recorded_keys")
		change_scene_to_file("res://fork.tscn")
		await scene_changed
		g=current_scene
		set_meta("recorded_keys",{})
		g.mouse_active=false
		await ticks(58)
		if "fork_swarm" in args:
			check("wave",g.wave!=null and g.wave.remaining==600)
			if not g.wave:
				quit(1)
				return
			print("BEGIN_SWARM ",g.wave.remaining," frustum ",g.wave.count_in_view(g.camera))
			if capture:await snap("start")
		if label=="left":
			for v in g.props:print("VEH ",v.kind," ",v.width*2.," x ",v.length*2.," pose ",v.node.position," delta ",v.node.position.distance_to(v.origin))
		var arm=g.WEST if label=="left" else (g.EAST if label=="right" else g.APPROACH)
		var base=g.tank.position
		var off=g.camera.position-base
		print("CAM ",off," euler ",g.camera.rotation_degrees," fov ",g.camera.fov)
		check("camera",g.view_panel.values==saved and absf(g.camera.fov-saved[1])<.02 and off.distance_to(g.view_panel.offset+g.view_panel.pan)<.1 and absf(angle_difference(g.camera.rotation.y,deg_to_rad(saved[3])))<.002 and absf(g.camera.rotation_degrees.x+saved[2])<.1)
		check("no_legacy_deck",g.terrain.surfaces.is_empty())
		check("spawn",g._clear(g.tank,g.hull_col,g.tank.transform) and base.distance_to(g.point(0,19))<.01)
		if capture and label=="left":await snap("fork_start")
		var dist=0.
		var peak=0.
		var turn=false
		var brake=false
		var overlap=0
		var drift=0.
		var pic=0
		var parked_drift=0.
		var last_pos=base
		var stopped=0
		var track=PackedStringArray(["tick,x,z,s_m,lateral_m,speed_kmh,yaw,braking"])
		if bench_run:begin("fork_"+label+"_rush")
		var keys=get_meta("recorded_keys")
		for i in 900:
			var p=g.tank.position
			var q=p.rotated(Vector3.UP,-deg_to_rad(g.APPROACH))
			var r=p.rotated(Vector3.UP,-deg_to_rad(arm))
			if q.z<(8.9 if label=='right' else 6.):turn=true
			var angle=deg_to_rad(arm)+atan2(r.x,10.)*smoothstep(0.,6.,-r.z) if turn else deg_to_rad(g.APPROACH)
			var delta_y=angle_difference(g.tank.rotation.y,angle)-g.inertia.yaw_rate*.24
			if -r.z>=24.5 and label!="wall":brake=true
			keys[KEY_W]=not brake
			keys[KEY_A]=not brake and delta_y>.012
			keys[KEY_D]=not brake and delta_y<-.012
			keys[KEY_SPACE]=brake
			if not g._clear(g.tank,g.hull_col,g.tank.transform):overlap+=1
			var actual=last_pos.distance_to(p)
			dist+=actual
			peak=maxf(peak,actual*216.)
			if turn and -r.z>12.:drift=maxf(drift,absf(r.x))
			if actual<.0002 and dist>12.:stopped+=1
			else:stopped=0
			last_pos=p
			track.append("%d,%.4f,%.4f,%.4f,%.4f,%.3f,%.3f,%d"%[i,p.x,p.z,-r.z,r.x,actual*216.,g.tank.rotation_degrees.y,int(brake)])
			for prop in g.props:parked_drift=maxf(parked_drift,prop.node.position.distance_to(prop.origin))
			if capture and pic<2 and -r.z>[1.,15.][pic] and label!="wall":
				snap("fork_"+label+str(pic))
				pic+=1
			if stopped>38:break
			await physics_frame
		if bench_run:finish()
		if "fork_swarm" in args:
			check("contacts",g.wave.remaining<600 and g.wave.down.count(0.)==g.wave.remaining,[g.wave.remaining,g.flights.tossed,g.flights.pressed])
			print("END_SWARM ",g.wave.remaining," frustum ",g.wave.count_in_view(g.camera))
		if not "movie" in args:
			var t=FileAccess.open(out+"route_"+label+".csv",FileAccess.WRITE)
			t.store_string("\n".join(track))
			t.close()
		var dest=g.tank.position.rotated(Vector3.UP,-deg_to_rad(arm))
		print("TRAVEL ",label," end=",dest," path=",dist," peak=",peak," max_x=",drift," overlap=",overlap," hits=",g.hit_count," ticks=",track.size()-1)
		check(label+"_no_overlap",overlap==0)
		if label=="wall":
			var shop=g.get_node("Apex")
			var intrusion=-dest.z-16.60269
			var ray=PhysicsRayQueryParameters3D.create(shop.to_global(Vector3(0,1.,4.)),shop.to_global(Vector3(0,1.,-4.)),g.HARD|g.WALL)
			var hit=g.get_world_3d().direct_space_state.intersect_ray(ray)
			check("solid_stop",stopped>38 and not brake and intrusion>2.4 and intrusion<3.01 and g.facades.deepest<=3.,intrusion)
			check("exposed_core",hit and hit.collider==shop.core_body and shop.mask==515 and shop.glass_state==2,shop.mask)
			check("adjacent",g.facades.faces[shop.facade_ids[2]].bays[1].depth==0.)
			if capture:
				await snap("contact")
			keys.clear()
			keys[KEY_S]=true
			await ticks(183)
			keys.clear()
			keys[KEY_SPACE]=true
			await ticks(70)
			check("clear_and_persistent",g.tank.position.distance_to(last_pos)>3. and shop.mask==515 and g._clear(g.tank,g.hull_col,g.tank.transform))
			keys.clear()
			if capture:await snap("fork_wall")
			if "reentry" in args:
				var baseline=g.tank.position
				var old_count=shop.debris.piles.size()
				var second_overlap=0
				keys[KEY_W]=true
				for n in 230:
					await physics_frame
					if not g._clear(g.tank,g.hull_col,g.tank.transform):second_overlap+=1
				keys.clear()
				var error=g.tank.position.distance_to(last_pos)
				check("rubble_reentry",error<.18 and second_overlap==0,[error,second_overlap,baseline.distance_to(g.tank.position)])
				check("rubble_retained",shop.debris.piles.size()==old_count and old_count==3 and shop.mask==515)
				keys[KEY_S]=true
				await ticks(185)
				keys.clear()
				check("exit_again",g.tank.position.distance_to(last_pos)>3.3)
				# The second reverse ends under power. Settle before the independent pivot test.
				keys[KEY_SPACE]=true
				await ticks(85)
				keys.clear()
				check("stopped_after_reverse",absf(g.measured)<.01,g.measured)
			if headless:
				keys.clear()
				keys[KEY_A]=true
				var contact=g.tank.position
				var spin_overlap=0
				for i in 110:
					await physics_frame
					if not g._clear(g.tank,g.hull_col,g.tank.transform):spin_overlap+=1
				check("stopped_rotation",spin_overlap==0 and contact.distance_to(g.tank.position)<.03,spin_overlap)
				keys.clear()
				keys[KEY_S]=true
				await ticks(165)
				check("reverse_release",contact.distance_to(g.tank.position)>3.,contact.distance_to(g.tank.position))
		else:
			check(label+"_turn",drift<2. and -dest.z>=31. and -dest.z<39.6 and g.hit_count==0)
			check(label+"_brake",brake and stopped>38 and absf(g.speed)<.1)
		keys.clear()
		if label!="wall" and not "movie" in args:
			var travel_back=0.
			var brake_back=false
			var blocked=0
			var old=g.tank.position
			var worst=0.
			var cross_count=0
			for tick in 1290:
				var p=g.tank.position
				var u=p.rotated(Vector3.UP,-deg_to_rad(g.APPROACH))
				var b=p.rotated(Vector3.UP,-deg_to_rad(arm))
				var yaw=deg_to_rad(arm)-atan2(b.x,6.)
				if b.z>-(3.9 if label=="right" else 3.2):
					yaw=deg_to_rad(g.APPROACH)-atan2(u.x,6.)*smoothstep(0.,4.,u.z)
				var error=angle_difference(g.tank.rotation.y,yaw)-g.inertia.yaw_rate*.23
				if u.z>=16.75:brake_back=true
				keys[KEY_W]=false
				keys[KEY_S]=not brake_back
				keys[KEY_SPACE]=brake_back
				keys[KEY_A]=not brake_back and error>.011
				keys[KEY_D]=not brake_back and error<-.011
				var step=old.distance_to(p)
				travel_back+=step
				if -b.z>11.:worst=maxf(worst,absf(b.x))
				if step<.0001 and travel_back>2.:blocked+=1
				else:blocked=0
				if not g._clear(g.tank,g.hull_col,g.tank.transform):cross_count+=1
				old=p
				for prop in g.props:parked_drift=maxf(parked_drift,prop.node.position.distance_to(prop.origin))
				if blocked>28:break
				await physics_frame
			var gap=g.tank.position.distance_to(base)
			print("TRAVEL back ",label," path=",travel_back," spawn gap=",gap," drift=",worst," hits=",g.hit_count," overlap=",cross_count)
			check(label+"_return",gap<1. and brake_back and blocked>28 and cross_count==0 and g.hit_count==0)
			keys.clear()
		check(label+"_parked",parked_drift<.01,parked_drift)
		await ticks(12)
	current_scene.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(280)
	print("DONE failures=",failures)
	quit(failures)
