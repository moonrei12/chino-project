extends "res://tests/run.gd"
var s
func click(at,down=true,button=MOUSE_BUTTON_LEFT):
	var e=InputEventMouseButton.new()
	e.device=61
	e.position=at
	e.pressed=down
	e.button_index=button
	g._input(e)
	g._unhandled_input(e)

var fx
func closest(kind):
	var d=INF
	var match_lamp
	for f in fx.sockets:
		if f.kind!=kind:continue
		var r=f.pos.distance_to(g.tank.global_position)
		if r<d:
			d=r
			match_lamp=f
	return match_lamp

func run():
	var tag=OS.get_cmdline_user_args()[0]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	fx=g.fixture_damage
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(45)
	g._set_night(true)
	await ticks(115)
	check("real_shop_heat",fx.by_cause.get("heat",0)>0,fx.by_cause)
	var tracked={}
	for f in fx.sockets:
		if f.lamp:tracked[f.lamp]=true
	var untracked=[]
	for lamp in g.find_children("*","Light3D",true,false):
		if lamp in tracked or lamp.get_parent()==g:continue
		if lamp.get_parent().get("flame")!=null:continue
		untracked.append(lamp.get_path())
	check("fixture_coverage",untracked.is_empty(),[tracked.size(),untracked])
	await snap(tag+"_before")
	var lens=closest("vehicle_lens")
	check("lenses",fx.by_kind.get("vehicle_lens",0)==12)
	if lens:
		fx.strike(lens,1)
		check("isolated_lens",lens.parent.get_meta("failed_lenses")==lens.bit)
		print("LAMP lens ",lens.pos," ",g.camera.unproject_position(lens.pos))
	var marker=closest("vehicle_sign")
	print("LAMP taxi ",marker.pos)
	var street=closest("street")
	var first=closest("pendant")
	var px=g.camera.unproject_position(street.pos)
	click(px,false,MOUSE_BUTTON_RIGHT)
	await ticks(490)
	print("FOCUS ",g.pointer_uv," ",px," ",g.camera.unproject_position(street.pos)," ",g.mouse_active," ",g.pan_target," ",g.turret.global_rotation.y)
	var aim_hit=fx.under_cursor(g.camera.project_ray_origin(px),g.camera.project_ray_normal(px))
	print("FOCUS selected=",aim_hit.get("type","-")," clear ",fx.clear_to(g.tank.global_position+Vector3.UP*1.28,street))
	click(px,true,MOUSE_BUTTON_RIGHT)
	await ticks(30)
	click(px,false,MOUSE_BUTTON_RIGHT)
	await ticks(15)
	print("ACTUAL mg ",street.dead," ",g.surface_hits.count," ",fx.by_cause," ",g.surface_hits.last)
	check("mouse_aux",street.dead and not street.lamp.visible)
	await snap(tag+"_post")
	await tap(KEY_F)
	await ticks(10)
	check("foot",g.on_foot)
	for keycode in [KEY_1,KEY_2]:
		await tap(keycode)
		var wanted="pendant" if keycode==KEY_1 else "lantern"
		var target
		var min_d=INF
		for f in fx.sockets:
			if f.kind!=wanted or not fx.available(f):continue
			var src=g.foot.global_position+Vector3.UP*1.41
			var d=f.pos.distance_to(src)
			if d>=min_d or not fx.clear_to(src,f,true):continue
			px=g.camera.unproject_position(f.pos)
			if not root.get_visible_rect().has_point(px):continue
			var found=fx.under_cursor(g.camera.project_ray_origin(px),g.camera.project_ray_normal(px))
			if found and found.fixture.id==f.id:
				min_d=d
				target=f
		if target:
			px=g.camera.unproject_position(target.pos)
			click(px)
			click(px,false)
			await ticks(2)
			await snap(tag+"_hit"+str(keycode))
			await ticks(20)
			print("ACTUAL ",wanted," ",target.dead," ",px," ",g.surface_hits.count)
		check("foot_"+wanted,target!=null and target.dead and not target.lamp.visible)
	await tap(KEY_F)
	await ticks(10)
	await snap(tag+"_local")
	var bus=g.crowd.parked[0]
	var hot=OmniLight3D.new()
	bus.node.add_child(hot)
	hot.position=Vector3(0.,1.,5.15)
	bus.flare=hot
	await ticks(138)
	var burned=0
	for f in fx.sockets:
		if f.kind=="vehicle_lens" and f.vehicle==bus.node and f.dead:burned+=1
	check("vehicle_fire",burned>=2,burned)
	bus.flare=null
	hot.queue_free()
	await snap(tag+"_burn")
	var signal_lamp=closest("signal")
	var where=signal_lamp.pos
	var travel=Vector3.LEFT
	g.shots.append({"p":where-travel*.97,"dir":travel,"left":2.3,"actor_gap":5.})
	var before=g.detonations
	await ticks(25)
	check("direct_blast",signal_lamp.dead and g.detonations==before+1,[g.detonations,fx.by_cause])
	var beam=closest("headlamp")
	var other=g.lights[0] if g.lights[0]!=beam.lamp else g.lights[1]
	fx.heat(beam.pos,.55,.4)
	check("short_heat",not beam.dead)
	for n in 9:fx.heat(beam.pos,.55,.2)
	await ticks(15)
	check("heat",beam.dead and not beam.lamp.visible and other.visible)
	var prior=fx.failures
	fx.strike(beam,1)
	check("idempotent",prior==fx.failures)
	for f in fx.sockets:
		if fx.available(f):fx.strike(f,3)
	await ticks(20)
	g._set_night(false)
	await ticks(7)
	g._set_night(true)
	g.get_node("Apex").shop_lights(true,true)
	await ticks(30)
	var wrong=[]
	for node in tracked:
		if node.visible:wrong.append(node.get_path())
	check("all_dark",wrong.is_empty(),wrong)
	check("bulb_mask",fx.lost==Vector2i(16777215,1023),fx.lost)
	check("bounded",fx.pending.is_empty() and g.surface_hits.bits.size()<=96)
	check("not_fire",fx.fires.all(func(n):return n.visible))
	check("all_sockets",fx.failures==fx.sockets.size(),fx.failures)
	print("POWER ",fx.failures," ",fx.by_cause)
	await snap(tag+"_dark")
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)