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

func hit(face,i,x=.315):
	var at=face.bays[i].at+Vector3.UP*1.28+face.t*x
	var a=at-face.n*2.
	var solid=g.flights.trace(g,a,face.n,4.,0.,false)
	s.aux_contact(solid,a,solid.point)

func run():
	var tag=OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	fx=g.fixture_damage
	s=g.surface_hits
	var stock=s.stock
	g.mouse_active=false
	set_meta("recorded_keys",{})
	await ticks(90)
	var street=closest("street")
	var px=g.camera.unproject_position(street.pos)
	print("SCREEN post ",px," arc ",g.camera.unproject_position(g.facades.faces[0].at+Vector3.UP*1.3))
	await snap(tag+"_day")
	g._set_night(true)
	await ticks(50)
	await snap(tag+"_lit")
	var near=px+Vector2(24.,0.)
	click(near,false,MOUSE_BUTTON_RIGHT)
	await ticks(480)
	check("outside_direct",not fx.under_cursor(g.camera.project_ray_origin(near),g.camera.project_ray_normal(near)))
	click(near,true,MOUSE_BUTTON_RIGHT)
	await ticks(4)
	click(near,false,MOUSE_BUTTON_RIGHT)
	await ticks(23)
	print("INPUT ",fx.by_cause," ",g.coax.shots," ",fx.near_lamp.get("kind","-"))
	check("glancing",street.dead and not street.lamp.visible and fx.by_cause.get("fragment",0)>0)
	if not street.dead:fx.strike(street,3)
	await ticks(30)
	await snap(tag+"_dark")
	g._set_night(false)
	g.mouse_active=false
	await ticks(45)
	await snap(tag+"_off")
	var f=g.facades.faces[0]
	var baseline=stock.bursts
	for j in 3:hit(f,0,0.)
	check("rail_no_loot",stock.bursts==baseline)
	var shop=f.bays[0].at+f.t*.315+Vector3.UP*g.tip_node.to_global(g.tip_offset).y
	var target=g.camera.unproject_position(shop)
	click(target,false,MOUSE_BUTTON_RIGHT)
	await ticks(490)
	click(target,true,MOUSE_BUTTON_RIGHT)
	await ticks(24)
	await snap(tag+"_spray")
	await ticks(8)
	click(target,false,MOUSE_BUTTON_RIGHT)
	print("STORE ",g.coax.shots," ",s.last," ",f.apex.shattered," ",stock.bursts," ",stock.active," ",target)
	check("shop_input",stock.bursts==baseline+2)
	for j in 4:hit(f,0)
	await ticks(8)
	await snap(tag+"_spread")
	check("curved_shelves",stock.bursts==baseline+2 and f.apex.mask==0)
	await ticks(48)
	await snap(tag+"_fallen")
	var lit_before=fx.failures
	var lamp=closest("pendant")
	fx.aux_splash(lamp.pos+Vector3.UP,lamp.pos-Vector3.UP*.91,true)
	check("bounded_lamp",fx.failures==lit_before+1)
	var rows=0
	var market=0
	for face in g.facades.faces:
		if not face.get("apex") or not "hall" in face.apex or not face.apex.hall:continue
		var n=stock.bursts
		for i in face.bays.size():
			for j in 4:hit(face,i,.17)
		market+=stock.bursts-n
	check("market",market>0,market)
	for idx in [1,2,3,4,5]:
		var face=g.facades.faces[idx]
		for i in face.bays.size():
			var n=stock.bursts
			for j in 4:hit(face,i,.173)
			if n!=stock.bursts:
				print("ROW ",idx," ",i," ",stock.bursts-n)
				if idx>=3:rows+=1
			await physics_frame
	check("terraces",rows>0)
	var f3=g.facades.faces[3]
	var n=stock.bursts
	for j in 4:hit(f3,2,.23)
	check("no_door_goods",stock.bursts==n)
	g.facades.open(3,0,1.9)
	await ticks(5)
	for j in 4:hit(f3,0,.12)
	check("no_breach_goods",stock.bursts==n)
	check("pool_cap",stock.peak==stock.LIMIT,[stock.peak,stock.bursts])
	await ticks(345)
	check("idle",stock.active==0 and not stock.is_processing(),stock.active)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)