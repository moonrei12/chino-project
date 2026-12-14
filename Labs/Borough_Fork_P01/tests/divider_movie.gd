extends "res://tests/flight_check.gd"
var frame:=0
func film(n):
	for i in n:
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(out+"divider_film/%04d.jpg"%frame,.95)!=OK:
			quit(1)
			return
		frame+=1
		await process_frame

var caption:Label
func card(title:String):
	caption.text=title

func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out+"divider_film"))
	set_meta("recorded_keys",{})
	var layer=CanvasLayer.new()
	layer.layer=50
	root.add_child(layer)
	caption=Label.new()
	var face=SystemFont.new()
	face.font_names=PackedStringArray(["Malgun Gothic","맑은 고딕"])
	caption.add_theme_font_override("font",face)
	caption.add_theme_font_size_override("font_size",23)
	caption.add_theme_color_override("font_color",Color("ffe5ae"))
	var bg=StyleBoxFlat.new()
	bg.bg_color=Color(.035,.046,.055,.88)
	bg.border_color=Color("efaf55")
	bg.border_width_left=4
	bg.content_margin_left=18
	bg.content_margin_right=18
	bg.content_margin_top=9
	bg.content_margin_bottom=11
	caption.add_theme_stylebox_override("normal",bg)
	caption.position=Vector2(32,32)
	layer.add_child(caption)
	await boot(false)
	g.hud.get_parent().visible=false
	g.crowd.alive.fill(false)
	g.view_panel.apply([31.,32.,62.66792334,28.00917671,0.,0.])
	g.turret.rotation.y=-PI*.5
	place(Vector3(8.1,0,16.))
	g._update_camera(1.)
	await ticks(12)
	card("01    포신만 가려질 때   ·   건물 유지")
	await film(60)
	print("TIP ",g.cover.active)
	place(Vector3(9.98,0,16.))
	g._update_camera(1.)
	card("02    차체 중앙을 가릴 때   ·   해당 건물만 투명화")
	await film(60)
	print("DECK ",g.cover.active)
	set_meta("lab_course",4)
	await boot(false)
	g.hud.get_parent().visible=false
	g.crowd.alive.fill(false)
	g.flights.motion_rng.seed=182
	place(Vector3(0.,0.,30.),0.,4.)
	for i in 6:
		actor(i,Vector3((i%3-1)*1.,0.,22.4-floori(i/3.)*1.22))
	g.view_panel.apply([12.,35.,47.,65.,0.,2.5])
	g._update_camera(1.)
	Engine.time_scale=.46
	card("03    바리케이드가 먼저 닿을 때   ·   감속 재생")
	key(KEY_W)
	await film(127)
	key(KEY_W,false)
	print("CONTACT ",g.crowd.dividers.falls)
	Engine.time_scale=1.
	set_meta("lab_course",0)
	await boot(false)
	g.hud.get_parent().visible=false
	g.crowd.alive.fill(false)
	place(Vector3(0,0,22.))
	g.view_panel.apply([16.,36.,57.,19.,0.,3.6])
	g._update_camera(1.)
	g.coax.dice.seed=114
	g.flights.motion_rng.seed=182
	for i in 12:
		actor(i,Vector3(0.,0.,17.9-i*.9))
	for i in 6:actor(i+12,Vector3(1.48 if i%2 else -1.48,0.,16.-i*1.14))
	card("04    우클릭 한 번   ·   한 줄에서 2~3명까지")
	Engine.time_scale=.47
	await film(18)
	var e=InputEventMouseButton.new()
	e.device=61
	e.button_index=MOUSE_BUTTON_RIGHT
	e.pressed=true
	g._unhandled_input(e)
	g.mouse_active=false
	e.pressed=false
	g._input(e)
	await film(48)
	print("SINGLE ",g.coax.shots," ",g.coax.kills)
	card("05    우클릭 유지   ·   연속 공격")
	e.pressed=true
	g._unhandled_input(e)
	g.mouse_active=false
	await film(41)
	e.pressed=false
	g._input(e)
	await film(39)
	print("HOLD ",g.coax.shots," ",g.coax.kills)
	Engine.time_scale=1.
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	print("DONE ",frame)
	quit()
