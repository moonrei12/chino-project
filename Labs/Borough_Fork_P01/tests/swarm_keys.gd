extends "res://tests/flight_check.gd"

func press(code,shift=false):
	var e=InputEventKey.new()
	e.device=61
	e.keycode=code
	e.physical_keycode=code
	e.pressed=true
	e.shift_pressed=shift
	g._unhandled_input(e)

func mode(code,shift=false):
	press(code,shift)
	await scene_changed
	g=current_scene
	await ticks(6)

func run():
	set_meta("recorded_keys",{})
	await boot(false)
	await mode(KEY_K)
	check("packed",g.packed_trial and g.wave.capacity==1200)
	press(KEY_L)
	check("no resistance",not g.wave.resistance)
	press(KEY_L)
	check("resistance",g.wave.resistance)
	await mode(KEY_K,true)
	check("lite",g.packed_trial and g.wave.capacity==840)
	await mode(KEY_J)
	check("road",not g.packed_trial and g.road600 and g.wave.capacity==600)
	await mode(KEY_R)
	check("standard",not g.packed_trial and not g.wave and not g.road600)
	g.crowd.toggle()
	place(Vector3(0,0,82))
	var pt=Vector3(2.,0.,70.)
	g._add_prop("cone",pt,0.)
	var p=g.props.back()
	var e={"point":pt+Vector3.UP*.2-Vector3.RIGHT*.7,"dir":Vector3.RIGHT}
	g.life.area(g,e)
	await ticks(144)
	var rest=p.node.position
	check("cone",p.hit and rest.distance_to(pt)>.2,rest)
	e.point=rest+Vector3.UP*.2-Vector3.RIGHT*.7
	g.life.area(g,e)
	await ticks(64)
	check("scrap slides",p.node.position.distance_to(rest)>.2 and g.matter.sliding.is_empty(),p.node.position)
	var b=g.concrete.blocks[0]
	var original=b.body.position
	g.concrete.area(g,{"point":original+Vector3.BACK*5.,"dir":Vector3.FORWARD})
	await ticks(48)
	check("post shields divider",original.distance_to(b.body.position)<.01,original.distance_to(b.body.position))
	g.concrete.area(g,{"point":original-Vector3.BACK*5.,"dir":Vector3.BACK})
	await ticks(48)
	check("divider shifted",not b.broken and original.distance_to(b.body.position)>.01,original.distance_to(b.body.position))
	var post=g.concrete.blocks[1]
	var original_post=post.body.position
	g.concrete.area(g,{"point":b.body.position,"dir":Vector3.FORWARD})
	await ticks(48)
	check("divider broken",b.broken)
	check("fixed post",not post.broken and post.body.position==original_post)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(290)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
