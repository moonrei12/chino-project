extends "res://tests/run.gd"
func boot(code):
	set_meta("breakthrough",false)
	set_meta("lab_course",code)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	g.blast.dice.seed=6058
	g.mouse_active=false
	g.turret.rotation.y=0.
	g.diagnostic=false
	g.crowd.toggle()
	await ticks(6)

func run():
	set_meta("recorded_keys",{})
	var movie="movie" in OS.get_cmdline_user_args()
	if not headless: RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for code in [17,18,0]:
		await boot(code)
		var label="saloon" if code==17 else ("bus" if code==18 else "van")
		var prop
		for p in g.crowd.parked:
			if p.node.get_meta("crush_type")==label:
				prop=p
				break
		if code==0: place(Vector3(-5,0,40))
		else: place(Vector3(0,0,29))
		g._update_camera(1.)
		g.camera.reset_physics_interpolation()
		if movie:
			for n in g.get_children():
				if n is CanvasLayer: n.hide()
			var eye=Camera3D.new()
			g.add_child(eye)
			eye.position=prop.origin+Vector3(9.,8.,9.)
			eye.look_at(prop.origin+Vector3(0,1.1,1.6))
			eye.fov=51.
			eye.current=true
		await ticks(19)
		check(label+" locked",g._predict().get("vehicle")==prop,[g.prediction.point,prop.origin])
		if not movie: await snap(label+"_before")
		var adjacent=g.crowd.parked.filter(func(q):return q.node.get_meta("crush_type")=="van")[0]
		var hp=prop.hp
		g.pending_fire=true
		await ticks(16)
		check(label+" first",g.detonations==1 and prop.hp<hp and prop.destroyed==(code==17) and prop.profile.peak>.01,[prop.hp,prop.profile.peak,g.last_impact])
		if code==18: check("adjacent damaged",adjacent.hp>0. and adjacent.hp<adjacent.max_hp and not adjacent.destroyed,adjacent.hp)
		if code==17: check("outside intact",adjacent.hp==adjacent.max_hp,adjacent.hp)
		await ticks(28)
		if code!=17:
			g.pending_fire=true
			await ticks(15)
		check(label+" wreck",prop.destroyed and prop.hp==0. and g.last_impact.vehicles==(2 if code==18 else 1) and prop.flare!=null and prop.deform.size()>0 and prop.deform[0].get_instance_shader_parameter("ash_sites").x>0.,g.last_impact)
		if code==18:
			check('adjacent wreck',adjacent.destroyed and adjacent.flare!=null and adjacent.hp==0.,adjacent.hp)
		for light in prop.node.find_children("*","Light3D",true,false):
			if light!=prop.flare: check("beacon disabled",not light.visible)
		await ticks(31)
		if not movie: await snap(label+"_wreck")
		await ticks(50)
		if movie: continue
		var old=prop.flare
		g.pending_fire=true
		await ticks(50)
		check(label+" no duplicates",prop.flare==old and g.last_impact.vehicles==0 if code!=17 else prop.flare==old)
		if code==17:
			var before=prop.profile.depth.duplicate()
			key(KEY_W)
			await ticks(388)
			key(KEY_W,false)
			var min_delta=0.
			for j in before.size(): min_delta=minf(min_delta,prop.profile.depth[j]-before[j])
			check("wreck traversable",g.crush_count==1 and g.tank.position.z<9 and min_delta>=-.0001,[min_delta,g.tank.position])
		else:
			key(KEY_W)
			await ticks(392)
			key(KEY_W,false)
			var reaction=g.measured<.01 if code==18 else g.coaches[prop.actor_id].slides>.5
			check(label+" still blocks",g.wrecks.is_empty() and reaction and prop.solid.collision_layer!=0 and g.tank.position.z>prop.node.position.z and g._clear(g.tank,g.hull_col,g.tank.transform),[g.measured,g.tank.position])
	if not movie:
		await boot(0)
		for kind in ["cab","saloon"]:
			var target=g.crowd.parked.filter(func(q):return q.node.get_meta("crush_type")==kind and (kind=="cab" or q.origin.x>18))[0]
			place(target.origin+Vector3.RIGHT*(13. if kind=="cab" else -13.),PI/2 if kind=="cab" else -PI/2)
			g.cooldown=0.
			g.pending_fire=true
			await ticks(12)
			check(kind+" rotated hit",target.destroyed and target.flare!=null and g.last_impact.vehicles>=1,[target.origin,g.last_impact])
		var blast=g.blast
		var prev=INF
		for d in [0.,3.,6.,6.01,7.,7.99,8.,8.01]:
			var n=0
			var total=0.
			for j in 10000:
				var x=blast.roll(d)
				n+=int(x>0.)
				total+=x
			check("decreasing "+str(d),total<prev and (n==10000 if d<=6. else (n>0 and n<10000 if d<=8. else n==0)),[n,total/10000.])
			prev=total
		g.crowd.toggle()
		g.crowd.alive.fill(false)
		g.crowd.alive[0]=true
		g.crowd.pos[0]=Vector3(0,0,7.)
		for i in 40:
			g.flights.area(g,Vector3.UP*2.19,Vector3.FORWARD)
			if g.flights.injured>0: break
		check("outer survives",g.crowd.alive[0] and g.crowd.harm.time[0]>0. and is_equal_approx(g.crowd.harm.hp[0],45.),g.crowd.harm.hp[0])
		await ticks(102)
		check("outer stands",g.crowd.alive[0] and g.crowd.harm.time[0]==0. and g.crowd.harm.hp[0]==45.)
		g.crowd.pos[0]=Vector3(0,0,7.)
		for i in 40:
			if g.flights.area(g,Vector3.UP*2.19,Vector3.FORWARD)==1: break
		check("cumulative",not g.crowd.alive[0] and g.crowd.harm.hp[0]==0.)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(360)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
