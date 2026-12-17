extends Node
func press(g,key):
	var ev=InputEventKey.new()
	ev.keycode=key
	ev.physical_keycode=key
	ev.pressed=true
	ev.device=61
	g.get_viewport().push_input(ev,true)
	var up=ev.duplicate()
	up.pressed=false
	g.get_viewport().push_input(up,true)

func wait_ticks(n):
	for i in n:await get_tree().physics_frame

func shot(file):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(get_tree().get_meta("crew_dir").path_join(file+".png"))

func target_at(s,i,pos):
	var z=s.swarm.units[i]
	z.hp=100
	z.p=pos
	z.home=pos
	z.goal=pos
	z.wait=8.
	z.stun=0.
	z.runner=false
	z.next=0.
	z.state="idle"
	z.face=pos.direction_to(s.tank_pos if s.mounted else s.squad[2].p)
	return z

func run(g):
	var tree=get_tree()
	tree.set_meta("recorded_keys",{})
	await wait_ticks(18)
	var s=g.infantry
	var origin=g.tank.position
	print("BASE ",g.tank.position," cars ",s.level.traffic.size()," mounted ",s.mounted)
	await shot("live_tank")
	press(g,KEY_F6)
	print("F6 ",s.ui.crowd_panel.opened," ",s.ui.is_visible_in_tree())
	press(g,KEY_F6)
	press(g,KEY_F)
	await wait_ticks(22)
	print("FOOT ",g.on_foot," ",s.mounted," ",s.squad.map(func(m):return m.p))
	await shot("live_team")
	for i in [1,2,3,0]:
		press(g,KEY_F1+i)
		await wait_ticks(3)
		var a=s.squad[i]
		print("MEMBER ",a.row.id," visible=",a.root.is_visible_in_tree()," selected=",s.active()==a," scale=",a.rig.avatar.global_basis.get_scale()," clip=",a.rig.anim.current_animation)
		assert(s.active()==a and a.root.is_visible_in_tree() and a.rig.avatar.global_basis.get_scale().is_equal_approx(Vector3.ONE))
	tree.set_meta("recorded_keys",{KEY_W:true})
	s.aim=true
	await wait_ticks(40)
	tree.set_meta("recorded_keys",{})
	print("GUARD ",s.squad.map(func(m):return [m.p,m.post]))
	assert(s.squad.any(func(m):return m.post=="후방"))
	await shot("live_walk")
	s.aim=false
	press(g,KEY_C)
	press(g,KEY_F)
	await wait_ticks(10)
	print("LOW ",s.sneaking," LIGHT ",s.team_light)
	press(g,KEY_C)
	press(g,KEY_F)
	press(g,KEY_TAB)
	await wait_ticks(3)
	print("BAG ",s.inventory)
	press(g,KEY_TAB)
	s.fault_rng.seed=510
	for m in s.squad:m.gun().condition="전설"
	var front=s.squad[2]
	var enemy=target_at(s,0,front.p+s.level.at(0.,-1.25))
	s.active().hp-=4
	var initial=s.active().hp
	s.fired=true
	await wait_ticks(22)
	await shot("live_combat")
	await wait_ticks(70)
	print("COMBAT hp=",enemy.hp," fired=",s.squad.map(func(m):return m.fired)," alert=",s.swarm.alerts," heard=",s.swarm.heard)
	assert(s.squad.slice(1).any(func(m):return m.fired>0))
	var ammo=s.squad.map(func(m):return m.gun().mags[0])
	var saved=s.squad.map(func(m):return m.hp)
	var actual_damage=enemy.hp
	var members=s.squad.duplicate()
	press(g,KEY_E)
	await wait_ticks(5)
	print("BOARD ",not g.on_foot," ",s.mounted)
	press(g,KEY_E)
	await wait_ticks(3)
	print("PERSIST ",saved," ",ammo," now ",s.squad.map(func(m):return [m.hp,m.gun().mags[0]])," enemy=",enemy.hp)
	assert(s.active().hp<=initial and not s.mounted and s.squad==members and enemy.hp==actual_damage)
	assert(s.squad.map(func(m):return m.gun().mags[0])==ammo and s.squad.map(func(m):return m.hp)==saved)
	press(g,KEY_E)
	await wait_ticks(5)
	var axis=-g.tip_node.global_basis.z
	var dir=Vector2(axis.x,axis.z).normalized()
	var mg=target_at(s,1,s.tank_pos+dir*5.)
	g.coax.pending=true
	await wait_ticks(4)
	print("COAX ",g.coax.shots," target=",mg.hp," kills=",g.coax.kills)
	tree.set_meta("recorded_keys",{KEY_W:true})
	await wait_ticks(68)
	tree.set_meta("recorded_keys",{})
	print("TANK TRAVEL ",g.tank.position.distance_to(origin)," speed=",g.speed)
	g.pending_fire=true
	await wait_ticks(25)
	print("FIRE ",g.shots.size()," detonations=",g.detonations)
	tree.quit(0 if not g.on_foot and g.tank.position.distance_to(origin)>.1 else 3)
