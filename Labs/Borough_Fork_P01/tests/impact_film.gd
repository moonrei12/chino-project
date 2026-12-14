extends "res://tests/long_road.gd"
var frame=0
var cam:Camera3D

func view_at(eye:Vector3,target:Vector3,fov:float):
	cam=Camera3D.new()
	g.add_child(cam)
	cam.fov=fov
	cam.make_current()
	cam.position=eye
	cam.look_at(target)
	cam.reset_physics_interpolation()
	g.hud.get_parent().visible=false
	g.cover.enabled=false

func record(n:int):
	for i in n:
		await physics_frame
		if i%2==1:continue
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(out+"impacts/%04d.jpg"%frame,.95)!=OK:
			quit(1)
			return
		frame+=1

func run():
	set_meta("recorded_keys",{})
	await boot(false)
	g.crowd.toggle()
	place(Vector3(2.8,0,-21),-PI/2,9.5)
	view_at(Vector3(2.6,5.25,-15.35),Vector3(8.8,1.55,-21),49.)
	key(KEY_W)
	await record(101)
	key(KEY_W,false)
	key(KEY_S)
	await record(178)
	key(KEY_S,false)
	check("depth",g.facades.deepest==3. and g.concrete.pieces.touches>0,[g.facades.deepest,g.concrete.pieces.touches])
	await course(KEY_J,true)
	key(KEY_W)
	await ticks(204)
	view_at(Vector3(10.,8.,8.2),Vector3(0.,.93,15.),53.)
	await record(184)
	key(KEY_W,false)
	check("bus",g.crowd.dividers.falls>0,[frame,g.crowd.dividers.by_kind])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(280)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
