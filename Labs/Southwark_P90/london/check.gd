extends RefCounted
var bad=0
func check(ok,msg):
	print("PASS " if ok else "FAIL ",msg)
	if not ok:bad+=1
func snap(g,who):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	g.get_viewport().get_texture().get_image().save_png("res://qa/London_"+who+".png")
func run(g):
	var tree=g.get_tree()
	for i in 22:await tree.process_frame
	await snap(g,"line")
	g.toggle_size()
	for i in 5:await tree.process_frame
	await snap(g,"scale")
	check(g.squad[2].rig.avatar.scale.is_equal_approx(Vector3.ONE),"native size")
	g.toggle_size()
	check(g.level.traffic.size()==3 and g.level.nav.size()>1000,"street and traffic")
	check(g.squad.size()==4 and g.comparing and not g.mounted,"lineup")
	var start=[]
	for i in 4:
		var m=g.squad[i]
		start.append(m.p)
		g.switch_to(i)
		check(g.active()==m and m.row.id==g.IDS[i] and g.level.clear(m.p,.34),"F%d crew and location"%(i+1))
		var top=0.
		for part in m.rig.avatar.find_children("*","MeshInstance3D",true,false):
			if part.skin!=null:top=maxf(top,part.mesh.get_aabb().end.y*part.global_basis.y.length())
		print("CROWN ",m.row.name," ",top)
	g.switch_to(1)
	g.comparing=false
	g.mount_change()
	check(g.mounted,"board")
	g.mount_change()
	check(not g.mounted,"dismount")
	for i in 4:g.squad[i].p=start[i]
	g.switch_to(0)
	var detail=g.level.at(-1,23.)
	check(not g.level.clear(detail,.32) and not g.level.line(detail-g.direction*2.,detail+g.direction*2.),"solid car")
	check(g.swarm.units.size()==28 and g.level.positions(140).size()==140,"zombie placements")
	for tick in 320:
		var a=g.active()
		var move=g.level.at(0,-1)
		a.dir=move
		g.move_actor(a,move*3.,1./60.)
		await tree.process_frame
		if tick==79:await snap(g,"travel")
	for i in 4:
		var m=g.squad[i]
		print("TRAVEL ",i," ",start[i].distance_to(m.p)," gap ",m.p.distance_to(g.active().p))
		check(start[i].distance_to(m.p)>2. and m.p.distance_to(g.active().p)<7.5 and g.level.clear(m.p,.25),"formation "+str(i))
	await snap(g,"play")
	var m=g.active()
	m.gun().fault=0.
	var total=m.fired
	for i in 4:
		if m.fired>total:break
		m.gun().fault=0.
		g.shoot(m,-1)
	check(m.fired>total,"fire")
	print("LONDON RESULT ",bad)
	tree.quit(bad)
