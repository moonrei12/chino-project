extends "res://tests/flight_check.gd"
var frame:=0
func film(n):
	for i in n:
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(out+"fall_film/%04d.jpg"%frame,.96)!=OK:
			quit(1)
			return
		frame+=1
		await process_frame

func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out+"fall_film"))
	set_meta("recorded_keys",{})
	await boot(true)
	await ticks(12)
	g.flights.motion_rng.seed=4321
	await film(14)
	fire_click()
	await film(87)
	print("horde ",g.flights.launched)
	await boot(false)
	g.crowd.alive.fill(false)
	g.hud.get_parent().visible=false
	g.guide.visible=false
	place(Vector3(0,0,27))
	var cam=Camera3D.new()
	g.add_child(cam)
	cam.fov=39.
	cam.position=Vector3(1.4,6.3,16.4)
	cam.look_at(Vector3(0,.75,7.1))
	cam.make_current()
	Engine.time_scale=.43
	for seed_val in [6551,1295]:
		var first=0 if seed_val==6551 else 12
		for j in 6:
			actor(j+first,Vector3((j%3-1)*2.2,0,8.9-int(j/3)*1.75))
			g.crowd.walk[j+first]=j*.99
			g.crowd.heading[j+first]=.17*(j-2)
		await film(11)
		g.flights.motion_rng.seed=seed_val
		print("sample ",g.flights.area(g,Vector3(0,2.19,11.4),Vector3.FORWARD))
		await film(133)
		await ticks(48)
	Engine.time_scale=1.
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE ",frame)
	quit()