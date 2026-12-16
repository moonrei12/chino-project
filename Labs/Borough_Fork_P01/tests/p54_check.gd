extends "res://tests/run.gd"

func run():
	set_meta("recorded_keys",{})
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	g.view_panel.apply(g.view_panel.saved.duplicate())
	await ticks(90)
	g.set_physics_process(false)
	var tank_pose=g.tank.global_transform
	var camera_pose=g.camera.global_transform
	var old=preload("res://_qa/p54_prior/cover_view.gd").new()
	var now=preload("res://scripts/cover_view.gd").new()
	for section in g.cover.groups:
		for view in [old,now]:
			var clone=section.duplicate()
			clone.parts=[]
			view.groups.append(clone)
	var count=0
	var matches=0
	var spent=[0,0]
	var candidates=0
	var opens=0
	var additions=0
	for j in 2000:
		var dir=-tank_pose.basis.z
		var pos=tank_pose.origin+dir*(float(j%500)*.073)
		g.tank.global_position=pos
		g.camera.global_position=pos+(camera_pose.origin-tank_pose.origin).rotated(Vector3.UP,float(j/500)*1.57)
		if j>=1000:
			g.camera.global_position+=Vector3(sin(.23*j),cos(.09*j),0.)
		g.on_foot=j>=1200 and j<1240
		if j==1100:
			# A new non-static group must be processed immediately, even with
			# both query endpoints still inside the previous guard distance.
			var node=Node3D.new()
			g.add_child(node)
			node.global_position=pos.lerp(g.camera.global_position,.5)
			for v in [old,now]:v.add(node,AABB(Vector3.ONE*-3.,Vector3.ONE*6.))
			additions+=1
		if additions:
			old.groups.back().root.global_position=pos.lerp(g.camera.global_position,.5)
		for pass_id in 2:
			var idx=(pass_id+j)%2
			var test=now if idx else old
			var t=Time.get_ticks_usec()
			test.step(g,1./60.)
			spent[idx]+=Time.get_ticks_usec()-t
		candidates+=now.candidates.size()
		opens+=now.active
		for k in old.groups.size():
			count+=1
			var x=old.groups[k]
			var y=now.groups[k]
			if x.mix==y.mix and x.radius==y.radius and x.hold==y.hold:matches+=1
	check("path cover",matches==count and opens>0 and candidates<count,[matches,count,candidates,opens,spent])
	g.on_foot=false
	g.tank.global_transform=tank_pose
	g.camera.global_transform=camera_pose
	test_trail()
	g.tank.global_transform=tank_pose
	test_stock(camera_pose)
	g.camera.global_transform=camera_pose
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)

func test_trail():
	var reference=preload("res://_qa/p54_prior/district_visuals.gd").new()
	var trial=preload("res://scripts/district_visuals.gd").new()
	for v in [reference,trial]:
		v.g=g
		v.last=g.point(0.,5.)
		v.last_night=int(g.night)
		for i in v.SEGMENTS:
			var d=Decal.new()
			g.add_child(d)
			d.hide()
			v.trail.append(d)
	var bad=0
	var fading=0
	var idle=0
	var spent=[0,0]
	for i in 2400:
		if i<540 and i%10==0:
			g.tank.global_position=g.point(0.,5.+float(i/10)*1.135)
			for v in [reference,trial]:v._physics_process(.016)
		if i==480:
			for v in [reference,trial]:v.clear_patch(g.tank.global_position)
		for j in 2:
			var v=trial if j else reference
			var t=Time.get_ticks_usec()
			v._process(.02)
			spent[j]+=Time.get_ticks_usec()-t
		if is_inf(trial.next_fade):idle+=1
		for k in trial.SEGMENTS:
			var a=reference.trail[k]
			var b=trial.trail[k]
			if a.visible!=b.visible or a.modulate!=b.modulate:bad+=1
			if b.visible and b.modulate.a<.7:fading+=1
	check("trail fade",bad==0 and fading>0 and idle>10 and trial.stamps>28,[bad,fading,idle,trial.stamps,spent])
	reference.free()
	trial.free()

func test_stock(pose):
	var ref=preload("res://_qa/p54_prior/shop_stock.gd").new()
	var opt=preload("res://scripts/shop_stock.gd").new()
	var at=g.tank.global_position+Vector3.UP*1.9
	for v in [ref,opt]:
		g.add_child(v)
		v.setup(g)
		for j in 4:v.scatter(at,Vector3.FORWARD,2)
		v.set_process(false)
	var err=0
	var hidden=0
	var returned=0
	var transforms=0
	var spent=[0,0]
	var back=[0,0]
	for i in 350:
		var far=i<34 or (i>80 and i<188) or i>=252
		g.camera.global_position=pose.origin+(Vector3.RIGHT*180. if far else Vector3.ZERO)
		for j in 2:
			var idx=(i+j)%2
			var v=opt if idx else ref
			var t=Time.get_ticks_usec()
			v._process(1./60.)
			if i<34:spent[idx]+=Time.get_ticks_usec()-t
			elif not far:back[idx]+=Time.get_ticks_usec()-t
		if opt.active!=ref.active:err+=1
		if opt.deferred_upload:hidden+=1
		for k in 2:
			var a=ref.groups[k]
			var b=opt.groups[k]
			if far and b.mm.visible_instance_count!=0:err+=1
			if not far and b.mm.visible_instance_count!=a.mm.visible_instance_count:err+=1
			for h in b.bits.size():
				if a.bits[h].p!=b.bits[h].p or a.bits[h].life!=b.bits[h].life:err+=1
				if far:continue
				transforms+=1
				if a.mm.get_instance_transform(h)!=b.mm.get_instance_transform(h) or a.mm.get_instance_color(h)!=b.mm.get_instance_color(h):err+=1
				if i==34 or i==188:returned+=1
	check("shop return",err==0 and hidden>0 and returned>0 and opt.active==0 and not opt.is_processing(),[err,hidden,returned,transforms,spent,back])
