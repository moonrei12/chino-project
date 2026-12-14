extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	var dir=out+"fleet_film"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var frame=0
	for code in [30,35,31,32,33,34,40]:
		await boot(code)
		for layer in g.get_children():
			if layer is CanvasLayer: layer.hide()
		var c=g.coaches[0]
		var p=c.p
		var label={30:"밴   /   전면 압착",35:"밴   /   후면 밀기",31:"승용차   /   낮은 전면",32:"SUV   /   전면 진입",33:"트럭   /   운전석과 적재함",34:"버스   /   충돌과 변형",40:"밴   /   차량 폭파 효과"}[code]
		var overlay=CanvasLayer.new()
		g.add_child(overlay)
		var back=ColorRect.new()
		back.position=Vector2(34,32)
		back.size=Vector2(412,82)
		back.color=Color(.032,.043,.051,.89)
		overlay.add_child(back)
		var gold=ColorRect.new()
		gold.position=back.position
		gold.size=Vector2(5,82)
		gold.color=Color("ffb555")
		overlay.add_child(gold)
		var font=SystemFont.new()
		font.font_names=PackedStringArray(["Malgun Gothic","Noto Sans CJK KR"])
		font.font_weight=700
		for k in 2:
			var title=Label.new()
			title.position=Vector2(56,41+k*25)
			title.text="LONDON   /   VEHICLES     •     %d KG"%p.mass_kg if not k else label
			title.add_theme_font_size_override("font_size",16 if not k else 24)
			title.add_theme_color_override("font_color",Color("ffbb63") if not k else Color.WHITE)
			if k: title.add_theme_font_override("font",font)
			overlay.add_child(title)
		var eye=Camera3D.new()
		g.add_child(eye)
		var z=26. if code!=34 else 28.
		var v=7. if code in [30,31,32,33] else 8.
		place(Vector3(0,0,z))
		eye.current=true
		eye.fov=56.
		var side=6.9
		var h=4.9
		if code==32: h=9.7
		if code==34: h=8.2
		if code==40: h=6.
		var focus=Vector3(0,1.,17.5 if code!=40 else 15.)
		for i in (91 if code==40 else 81):
			if i==8 and code!=40:
				g.speed=v
				key(KEY_W)
			if i==16 and code==40:
				var event={"vehicle":p,"point":p.origin+Vector3.UP,"dir":Vector3.FORWARD}
				g.blast.apply(g,event)
				g.blast.apply(g,event)
			if code==35 and i==39:
				key(KEY_W,false)
				key(KEY_SPACE)
			if code!=40:
				focus.z=lerpf(focus.z,clampf(lerpf(p.origin.z,g.tank.position.z,.32),5.,18.),.115)
			eye.position=focus+Vector3(side,h-1.,3.8 if code!=34 else 6.8)
			eye.look_at(focus)
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_jpg(dir+"/%04d.jpg"%frame,.94)!=OK:
				quit(1)
				return
			frame+=1
			await process_frame
		key(KEY_W,false)
		key(KEY_SPACE,false)
		print("SHOT ",code," ",[g.tank.position,p.origin,g.stance.top,p.bursts,frame])
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(330)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
