extends "res://tests/damage_check.gd"
# Original v16 T04 route now has a concrete divider behind the patrol car.
func run():
	set_meta("recorded_keys",{})
	await boot(0)
	var prop=g.crowd.parked[0]
	var b=Basis(Vector3.UP,prop.yaw)
	prop.origin+=b.z*6.
	prop.node.position=prop.origin
	prop.profile.form.body.transform=prop.node.transform
	place(prop.origin+b.z*(prop.length+3.45),prop.yaw,10.)
	key(KEY_W)
	var first=-1
	var second=-1
	var drop=0.
	for i in 130:
		await ticks(1)
		if prop.hit and first<0: first=i
		if g.concrete.loss>.1 and second<0:
			second=i
			drop=g.concrete.loss
	key(KEY_W,false)
	check("separate events",first>=0 and second>first and drop>.1,[first,second,drop])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(350)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
