extends "res://tests/flight_check.gd"
var frame:=0
func film(n):
	for i in n:
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(out+"street_film/%04d.jpg"%frame,.95)!=OK:
			quit(1)
			return
		frame+=1
		await process_frame

func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out+"street_film"))
	set_meta("recorded_keys",{})
	await boot(true)
	g.supply.enabled=true
	g.flights.motion_rng.seed=12456
	await film(12)
	key(KEY_W)
	await film(136)
	key(KEY_W,false)
	print("group ",g.flights.tossed," ",g.flights.pressed)
	await boot(false)
	g.hud.get_parent().visible=false
	g.crowd.alive.fill(false)
	for i in 12:
		actor(i,Vector3([-1.79,-1.32,.1,1.42,1.79,-.7][i%6],0,23.-int(i/6)*4.4))
		g.crowd.walk[i]=.9*i
		g.crowd.harm.time[i]=.48
		g.crowd.harm.duration[i]=.48
		g.crowd.harm.rhythm[i]=1.
		g.crowd.harm.axis[i]=Vector3.RIGHT
	place(Vector3(0.,0.,29.),0.,7.)
	g.camera.current=true
	var cam=Camera3D.new()
	g.add_child(cam)
	cam.position=Vector3(-8.,9.,14.)
	cam.look_at(Vector3(0.,.6,21.))
	cam.fov=43.
	cam.make_current()
	Engine.time_scale=.44
	key(KEY_W)
	await film(145)
	key(KEY_W,false)
	print("close ",g.flights.tossed," ",g.flights.pressed)
	Engine.time_scale=1.
	set_meta("lab_course",10)
	await boot(false)
	g.hud.get_parent().visible=false
	g.crowd.toggle()
	place(Vector3(0.,0.,34.),0.,7.)
	key(KEY_W)
	await film(83)
	key(KEY_W,false)
	print("trees ",g.matter.split_count)
	set_meta("lab_course",0)
	await boot(false)
	g.hud.get_parent().visible=false
	place(Vector3(9.98,0.,16.))
	g._update_camera(1.)
	g.cover.enabled=false
	await film(26)
	g.cover.enabled=true
	await film(40)
	print("camera ",g.cover.active)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE ",frame)
	quit()