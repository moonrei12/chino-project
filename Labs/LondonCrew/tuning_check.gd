extends "res://squad/focus_check.gd"
func click(ui,at):
	mouse(ui,at,MOUSE_BUTTON_LEFT,true)
	mouse(ui,at,MOUSE_BUTTON_LEFT,false)

func drag(ui,area,f):
	var p=Vector2(area.position.x+area.size.x*f,area.get_center().y)
	mouse(ui,area.get_center(),MOUSE_BUTTON_LEFT,true)
	mouse(ui,p)
	mouse(ui,p,MOUSE_BUTTON_LEFT,false)

func shift_event(g,down,repeat=false):
	var e=InputEventKey.new()
	e.keycode=KEY_SHIFT
	e.physical_keycode=KEY_SHIFT
	e.device=61
	e.pressed=down
	e.echo=repeat
	get_tree().set_meta("recorded_keys",{KEY_W:true,KEY_SHIFT:down})
	g.get_viewport().push_input(e,true)
	g.infantry.manual(1./60.)

func check_restart(g,phase):
	var tree=get_tree()
	tree.set_meta("recorded_keys",{})
	tree.set_meta("restart_phase",phase+1)
	if phase==1:
		press(g,KEY_F6)
		expect(tree.paused,"paused panel before F5")
	if not ok:
		tree.quit(1)
		return
	press(g,KEY_F5)
	await tree.create_timer(3.).timeout
	push_error("F5 did not replace the test scene")
	tree.quit(1)

func run(g):
	var tree=get_tree()
	tree.set_meta("recorded_keys",{})
	var s=g.infantry
	await wait_ticks(20)
	var phase=tree.get_meta("restart_phase",0)
	if phase>0:
		expect(s.mounted and not tree.paused and s.squad.size()==4 and s.active().energy==100.,"F5 reset "+str(phase))
		if phase==1:
			check_restart(g,phase)
			return
		print("TUNING RESULT ",ok)
		tree.quit(0 if ok else 1)
		return
	press(g,KEY_E)
	await wait_ticks(36)
	s.swarm.present=false
	s.swarm.hide()
	for z in s.swarm.units:z.hp=0
	var m=s.active()
	var ui=s.ui
	var panel=ui.sway_panel
	var rare=m.Rare
	for r in s.roster:
		var person=s.Member.new(r)
		expect(person.guns.all(func(a):return a.is_empty() or (rare.condition(a)=="고물" and rare.fault_percent(a)==7)),"starter "+str(person.num))
		person.root.free()
		person.flash.free()
		person.tag.free()
	press(g,KEY_K)
	await wait_ticks(5)
	expect(panel.opened,"test tool")
	await shot("tuning_panel")
	for i in 4:
		drag(ui,panel.jam_track(i),.16+i*.1)
		for kind in rare.GUN_TYPES:
			expect(rare.fault_percent({id=kind,condition=rare.QUALITY[i]})==16+i*10,"global "+kind+" "+str(i))
	for i in 4:
		click(ui,panel.tab_rect(i+1).get_center())
		drag(ui,panel.jam_track(0),.2+i*.1)
	for i in 4:
		expect(rare.fault_percent({id=rare.GUN_TYPES[i],condition="고물"})==20+i*10,"independent jam bar "+str(i))
	click(ui,panel.tab_rect(0).get_center())
	drag(ui,panel.TRACK,.6)
	var cfg=ConfigFile.new()
	cfg.set_value("aim","sway_percent",125)
	panel.restore(s,cfg)
	expect(s.sway_scale==1.25 and rare.fault_rates.shotgun["고물"]==40,"legacy sway-only settings")
	s.sway_scale=1.5
	var result=cfg.parse(panel.settings(g.infantry).encode_to_text())
	rare.reset_rates()
	s.sway_scale=1.
	panel.restore(s,cfg)
	expect(result==OK and s.sway_scale==1.5 and rare.fault_rates.shotgun["고물"]==40 and rare.fault_rates.pistol["전설"]==46,"settings round trip")
	await wait_ticks(3)
	await shot("tuning_mixed")
	var before=m.fired
	click(ui,panel.RESET.get_center())
	expect(s.sway_scale==1. and rare.fault_percent(m.gun())==7 and m.fired==before,"reset and no accidental shot")
	var old=m.gun()
	drag(ui,panel.jam_track(0),1.)
	press(g,KEY_K)
	g.set_physics_process(false)
	for kind in rare.GUN_TYPES:
		var a={id=kind,starter=true,condition="고물",mags=[5],worn=true,fault=0.,cap=5}
		m.guns[m.mode]=a
		m.cooldown=0.
		s.shoot(m,-1,Vector2(630,250))
		expect(a.fault==2. and a.mags[0]==5 and not m.start_reload(),"100% jam "+kind)
		m.tick(2.01)
		expect(a.fault==0.,"clears "+kind)
	m.guns[m.mode]=old
	press(g,KEY_K)
	drag(ui,panel.jam_track(0),0.)
	press(g,KEY_K)
	for kind in rare.GUN_TYPES:
		var a={id=kind,starter=true,condition="고물",mags=[5],worn=true,fault=0.,cap=5}
		m.guns[m.mode]=a
		m.cooldown=0.
		s.shoot(m,-1,Vector2(630,250))
		expect(a.fault==0. and a.mags[0]==4,"0% fire "+kind)
		a.mags=[0,3]
		s.fired=true
		s.handle_trigger(m)
		expect(m.reloading>0. and a.mags==[0,3],"reload on empty click "+kind)
		m.tick(m.reloading+.01)
		expect(a.mags==[3,0] and not s.fired,"reload completes "+kind)
		if kind=="rifle":
			var old_auto=m.auto
			m.auto=true
			s.holding=true
			a.mags=[1,2]
			s.handle_trigger(m)
			s.handle_trigger(m)
			expect(m.reloading>0. and a.mags==[0,2],"held trigger reload")
			m.tick(m.reloading+.01)
			s.handle_trigger(m)
			expect(a.mags==[1,0],"held trigger resumes fire")
			s.holding=false
			m.auto=old_auto
		a.mags=[0,0]
		s.fired=true
		s.handle_trigger(m)
		expect(m.reloading<0. and s.note.contains("소진"),"no reserve "+kind)
	m.guns[m.mode]=old
	m.engaged=0.
	var start=s.level.at(0.,7.)
	for keys in [{KEY_W:true},{KEY_W:true,KEY_SHIFT:true},{KEY_W:true,KEY_X:true}]:
		tree.set_meta("recorded_keys",keys)
		m.p=start
		m.energy=100.
		s.manual(1./60.)
		var speed=m.v.length()
		var cost=(100.-m.energy)*60.
		var expected=14.4 if keys.has(KEY_X) else 9.6 if keys.has(KEY_SHIFT) else 0.
		print("MOTION ",keys," ",speed," drain ",cost)
		expect(absf(cost-expected)<.005 and (speed<=2.39 if expected==0. else absf(speed-(4.6 if keys.has(KEY_X) else 3.808))<.002),"speed and energy")
	s.aim=true
	s.manual(1./60.)
	expect(not m.sprinting and not m.focusing,"X during ADS")
	tree.set_meta("recorded_keys",{KEY_SHIFT:true,KEY_W:true})
	s.manual(1./60.)
	expect(not m.sprinting and m.focusing,"shift focus")
	s.aim=false
	shift_event(g,true)
	expect(m.sprinting and not m.full_sprint,"single shift")
	shift_event(g,true,true)
	expect(not m.full_sprint,"key repeat ignored")
	shift_event(g,false)
	shift_event(g,true)
	expect(m.full_sprint,"double shift")
	shift_event(g,false)
	expect(not m.sprinting and not m.full_sprint,"release walks")
	s.shift_input(true,1000)
	s.shift_input(false,1030)
	s.shift_input(true,1301)
	expect(not s.double_shift,"late second press")
	s.aim=true
	shift_event(g,false)
	shift_event(g,true)
	shift_event(g,false)
	shift_event(g,true)
	expect(m.focusing and not m.full_sprint and not s.double_shift,"double shift while aiming")
	check_restart(g,0)
