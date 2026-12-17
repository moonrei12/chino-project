extends Node3D
const Member=preload("res://scripts/member.gd")
var level=preload("res://scripts/station.gd").new()
var london=false
var comparing=false
var swarm
var density=1
var runner_percent=preload("res://scripts/walkers.gd").BASE_PERCENT
var verifier
var ui=preload("res://scripts/interface.gd").new()
var vision=preload("res://scripts/vision.gd").new()
var markers=preload("res://scripts/world_markers.gd").new()
var cam=Camera3D.new()
var tank=preload("res://assets/tanks/tiger/tiger.glb").instantiate()
var tank_pos=Vector2(0,17)
var tank_speed=0.
var tank_yaw=0.
var mounted=true
var parked=true
var selected=[]
var replaced=[]
var team=[]
var roster=[]
var squad=[]
var lights_auto=false
var team_light=false
var manual_light=false
var lead=0
var driver=0
var deck=true
var rerolled=false
var inventory=false
var viewed=0
var sneaking=false
var formation=preload("res://scripts/formation.gd").new()
var crates=preload("res://scripts/crates.gd").new()
var tutorial_shown=false
var opened={}
var has_key=false
var empty_wait=0.
var note=""
var note_time=0.
var kills=0
var elapsed=0.
var holding=false
var fired=false
var press_at=Vector2.INF
const DOUBLE_SHIFT_MS=300
var last_shift_ms=-1
var double_shift=false
var aim=false:
	set(value):
		aim=value
		if value:reset_shift()
		if not value and lead<squad.size():active().stop_focus()
var sway_scale=1.
var busy=0.
var context={}
var last_id=""
var rescue_time=0.
var bonus=0.
var recharge=0.
var load_meter=0.
var stall=0.
var restarted=false
var engine_noise=0.
var fuel=44.
var integrity=62
var cargo=[]
var spare=true
var borrower
var stored_rifle={}
var completed=false
var lost=false
var tests=false
var damage_table
var next_shove=0.
const SHOVE_COST=30.
var last_shot=-1
var last_noise=""
var sound_time=0.
var use_action=false
var signal_flash=0.
var serial=0
var guide=Label3D.new()
var recent_event=""
var feedback=preload("res://scripts/feedback.gd").new()
var watch=preload("res://scripts/watch.gd").new()
var fault_rng=RandomNumberGenerator.new()
var wound_rng=RandomNumberGenerator.new()
var events=preload("res://scripts/run_events.gd").new()
var colors=["ffc669","68e4b6","8dcdf5","d2b1f7"]

func read(filename):
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/"+filename+".json"))

func _ready():
	roster=read("roster").rows
	damage_table=read("combat_hits_trial")
	randomize()
	wound_rng.randomize()
	fault_rng.randomize()
	var pool=roster.duplicate()
	pool.shuffle()
	team=pool.slice(0,4)
	add_child(level)
	level.build()
	add_child(tank)
	tank.position=level.world(tank_pos,.045)
	add_child(cam)
	cam.current=true
	vision.setup(cam)
	cam.fov=34.5
	add_child(guide)
	guide.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	guide.pixel_size=.012
	guide.font_size=36
	guide.outline_size=8
	guide.modulate=Color("ffd588")
	guide.no_depth_test=true
	add_child(feedback)
	camera_step(1.)
	add_child(ui)
	ui.setup(self)
	add_child(markers)
	markers.setup(self)
	ui.show_deck()
	if "--check-route" in OS.get_cmdline_user_args():
		tests=true
		verifier=preload("res://scripts/verify.gd").new()
		verifier.call_deferred("run",self)
	elif "--crew-demo" in OS.get_cmdline_user_args():
		team.clear()
		for id in [Member.Rig.TOM_ID,Member.Rig.ARTHUR_ID,Member.Rig.CHLOE_ID,Member.Rig.CALLUM_ID]:
			team.append(roster.filter(func(row):return row.id==id)[0])
		launch()
		for member in squad:
			print("Crew demo ",member.hotkey," ",member.row.id," ",member.rig.avatar.name)
	elif "--callum" in OS.get_cmdline_user_args():
		launch_with(pool,Member.Rig.CALLUM_ID)
	elif "--tom" in OS.get_cmdline_user_args():
		launch_with(pool,Member.Rig.TOM_ID)
	elif "--arthur" in OS.get_cmdline_user_args() or "--chloe" in OS.get_cmdline_user_args():
		launch_with(pool,Member.Rig.ARTHUR_ID if "--arthur" in OS.get_cmdline_user_args() else Member.Rig.CHLOE_ID)
	elif "--crowd-demo" in OS.get_cmdline_user_args():
		ui.crowd_panel.toggle(ui)
	elif "--bag-demo" in OS.get_cmdline_user_args():
		# A separate launcher leaves the normal random draw unchanged.
		team=[roster[3],roster[10],roster[7],roster[13]]
		launch()
		inventory=true
		viewed=0
		ui.bag()

func launch_with(pool,first):
	team=pool.filter(func(r):return r.id!=first).slice(0,3)
	team.push_front(roster.filter(func(r):return r.id==first)[0])
	launch()

func toast(msg):
	note=msg
	note_time=2.4

func change(i):
	if not deck or rerolled:return
	if selected.has(i):selected.erase(i)
	elif selected.size()<2:selected.append(i)
	ui.show_deck()

func reroll():
	if not deck or rerolled or selected.is_empty():return
	var pool=roster.filter(func(r):return not team.has(r))
	pool.shuffle()
	for i in selected:team[i]=pool.pop_back()
	replaced=selected.duplicate()
	selected.clear()
	rerolled=true
	ui.show_deck()

func launch():
	if not deck or not selected.is_empty():return
	deck=false
	events.begin(roster,team)
	ui.close_panel()
	for row in team:
		var m=Member.new(row)
		m.hotkey="F%d"%(squad.size()+1)
		m.build(self)
		squad.append(m)
		if row.seat=="운전수":driver=squad.size()-1
	level.party=squad
	swarm=preload("res://scripts/walkers.gd").new()
	add_child(swarm)
	swarm.build(self)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	toast("E  하차    ·    Tab  분대 장비    ·    WASD  전차 이동")
	ui.refresh()

func active():
	return squad[lead]

func camera_step(dt):
	var target=tank_pos if mounted else active().p
	var h=21. if mounted else 14.7
	var focus=level.world(target,.75)
	var offset=Vector3(.22*h,h,.906*h)
	cam.position=cam.position.lerp(focus+offset,1.-exp(-dt*10.))
	cam.look_at(cam.position-offset)
	if deck:return
	if mounted:vision.hide()
	else:
		vision.refresh(level,active())
		for a in squad:
			a.tag.visible=a==active() or visible_from(active(),a.p)
	if swarm:swarm.update_visibility()
	var dest=level.world(Vector2(0,8.5))
	if not mounted:
		var pt=active().p
		if secured("parts") and secured("fuel"):
			dest=level.world(Vector2(0,-46) if pt.y< -46 else Vector2(0,7) if pt.y< -1 else tank_pos)
		elif pt.y<7:
			if not secured("parts") or pt.y<=-46:
				guide.hide()
				return
			dest=level.world(Vector2(0,-46))
		var d=dest-level.world(pt)
		var tagpos=pt+Vector2(d.x,d.z).limit_length(4.3)
		guide.position=level.world(tagpos,1.15)
		guide.text="◇  %dm"%int(d.length())
		guide.visible=d.length()>3. and level.illuminated(active(),tagpos)
	else:guide.hide()

func secured(name):
	if cargo.has(name):return true
	for m in squad:
		if m.looted.has(name):return true
	return false

func near_party(p,r):
	for m in squad:
		if m.hp>0 and m.p.distance_squared_to(p)<r*r:return true
	return false

func touches_tank(p):
	var d=(p-tank_pos).rotated(tank_yaw)
	return absf(d.x)<2.08 and absf(d.y)<3.42

func outside_tank(p):
	var d=(p-tank_pos).rotated(tank_yaw)
	if 2.08-absf(d.x)<3.42-absf(d.y):d.x=2.1 if d.x>=0 else -2.1
	else:d.y=3.45 if d.y>=0 else -3.45
	return tank_pos+d.rotated(-tank_yaw)

func mount_change():
	if squad.any(func(a):return a.grabber>=0):
		toast("붙잡힌 대원을 먼저 구하세요")
		return
	if mounted:
		if events.vacancy(self)>=0:
			toast("수색에는 4명이 필요합니다. 지상 DEPOT 앞에서 정차 후 G")
			return
		if absf(tank_speed)>.55:
			toast("Space 로 정차하세요")
			return
		var spots=[]
		for i in range(4):
			var at=tank_pos+Vector2(2.62 if i%2==0 else -2.62,-2.3+1.6*floori(i/2.)).rotated(-tank_yaw)
			if not level.clear(at,.4):
				toast("하차 공간이 부족합니다")
				return
			spots.append(at)
		for i in 4:
			squad[i].p=spots[i]
			squad[i].root.show()
		mounted=false
		tank_speed=0.
		toast("북쪽 계단 ▼   ·   F 분대 손전등    C 은신    Tab 장비")
	else:
		events.refill(self)
		if active().p.distance_to(tank_pos)>5.:return
		for m in squad:
			if m.hp>0 and m.p.distance_to(tank_pos)>8.:
				toast("분대 합류 대기 중")
				return
			if m.hp<=0 and m.down>0:
				toast("쓰러진 동료를 먼저 구조하세요")
				return
		for m in squad:
			m.root.hide()
			m.melee_selected=false
			m.flashlight=false
			m.reloading=-1.
			for id in m.looted.keys():
				if cargo.size()>=20:break
				cargo.append(id)
				m.remove_item(m.looted[id])
				m.looted.erase(id)
				if id=="parts":integrity=mini(100,integrity+30)
				if id=="fuel":fuel=minf(100,fuel+35)
		mounted=true
		lights_auto=false
		manual_light=false
		team_light=false
		if cargo.has("parts") and cargo.has("fuel"):completed=true
		toast("분대 탑승 완료   /   보급품 적재")
	for idx in swarm.units.size():
		var z=swarm.units[idx]
		if z.attack!="":swarm.release_runner(idx)
		z.target=-1
		z.seen=-1
		z.wind=-1.
		if z.state=="chase":z.state="search"
	holding=false
	aim=false
	sneaking=false
	busy=0.

func crush():
	if stall>0:return
	load_meter=minf(100.,load_meter+(2.5 if squad[driver].num==18 else 5.))
	if load_meter>=100:
		if squad[driver].num==7 and not restarted:
			load_meter=50.
			restarted=true
			toast("Arthur  ·  즉시 재시동    과부하 50")
		else:
			stall=10.
			tank_speed=0.

func held(key):
	return Input.is_physical_key_pressed(key) and not tests

func drive(dt):
	load_meter=maxf(0.,load_meter-2.*dt)
	stall=maxf(0.,stall-dt)
	var x=float(held(KEY_A))-float(held(KEY_D))
	var y=float(held(KEY_W))-float(held(KEY_S))
	if stall>0 or fuel<=0:return
	tank_speed=move_toward(tank_speed,0. if held(KEY_SPACE) else y*5.,dt*(6. if held(KEY_SPACE) else 2.))
	var angle=tank_yaw+x*dt*.7
	var p=tank_pos+Vector2.UP.rotated(-angle)*tank_speed*dt
	var ok=true
	for s in [-1,1]:
		for f in [-1,0,1]:
			var q=p+Vector2(s*1.8,f*3.).rotated(-angle)
			if (not london and q.y<7.6) or not level.clear(q,.35):ok=false
	if ok:
		tank_yaw=angle
		tank_pos=p
	else:tank_speed=0.
	tank.rotation.y=tank_yaw
	tank.position=level.world(tank_pos,.045)
	engine_noise-=dt
	if absf(tank_speed)>.1 or absf(x)>.1:
		fuel-=dt*.21
		if engine_noise<=0.:
			engine_noise=2.
			swarm.noise(p,70.,false)

func switch_to(i):
	if not opened.is_empty():close_search()
	if mounted or i==lead:return
	if squad[i].hp<=0:
		toast("쓰러진 대원은 조작할 수 없습니다")
		return
	reset_shift()
	fired=false
	aim=false
	active().turn_rate=0.
	active().aim_sway=Vector2.ZERO
	active().sprinting=false
	active().melee_selected=false
	lead=i
	busy=0.
	holding=false
	toast("지휘  ·  "+active().row.name)

func choose_gun(k):
	var m=active()
	fired=false
	if not m.equip(k):
		if k==1 and spare and m.p.distance_to(tank_pos)<5.:
			take_spare(m)
		else:toast("미보유   ·   전차 옆에서 예비 소총 수령 가능")
	holding=false

func choose_melee():
	var m=active()
	if m.melee_kind()=="":
		toast("해나는 근접 장비를 사용할 수 없습니다" if m.num==19 else "Tab  ·  근접 무기를 착용하세요")
		return
	m.melee_selected=true
	m.reloading=-1.
	m.rig.overlay.stop()
	holding=false
	fired=false
	aim=false
	m.aim=false

func take_spare(m):
	if not spare or (not mounted and m.p.distance_to(tank_pos)>5.):return
	if not m.guns[1].is_empty():
		if m.guns[1].id=="rifle":return
		stowed=m.guns[1]
		m.guns[1]={}
	m.reloading=-1.
	if stored_rifle.is_empty():m.add_gun("rifle",90)
	else:
		m.guns[1]=stored_rifle
		stored_rifle={}
	if m.packs.has("rifle"):
		var n=m.packs.rifle
		m.debit_rounds("rifle",n)
		m.receive_rounds("rifle",n)
	m.equip(1)
	borrower=m
	spare=false
	toast("전차 예비 소총 수령")

var stowed={}

func return_spare(m):
	if borrower!=m or (not mounted and m.p.distance_to(tank_pos)>5.):return
	stored_rifle=m.guns[1]
	m.guns[1]=stowed

	m.reloading=-1.
	m.equip(0 if stowed.is_empty() else 1)
	stowed={}
	borrower=null
	spare=true
	toast("전차 예비 소총 반납")

func reset_shift():
	last_shift_ms=-1
	double_shift=false

func shift_input(pressed:bool,now:int):
	if not pressed:
		double_shift=false
		return
	if aim or mounted or deck or lost or inventory or events.opened or not opened.is_empty() or ui.help_open or ui.crowd_panel.opened or ui.sway_panel.opened:
		reset_shift()
		return
	double_shift=last_shift_ms>=0 and now-last_shift_ms<=DOUBLE_SHIFT_MS
	last_shift_ms=-1 if double_shift else now

func release_controls():
	reset_shift()
	if ui.sway_panel.opened:ui.sway_panel.close(self)
	aim=false
	fired=false
	holding=false
	if squad.size()==4:
		active().aim_sway=Vector2.ZERO
		active().aim=false
		active().sprinting=false

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not tests:release_controls()

func _unhandled_input(e):
	if tests or deck or not opened.is_empty() or events.opened:return
	if e is InputEventKey and e.pressed and not e.echo:
		var k=e.keycode
		if k==KEY_F11:
			var win=get_window()
			win.mode=Window.MODE_WINDOWED if win.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		if lost:return
		if not mounted and active().grabber>=0:
			if k==KEY_SPACE:shove()
			elif k>=KEY_F1 and k<=KEY_F4:switch_to(k-KEY_F1)
			return
		if k==KEY_TAB or k==KEY_I or (k==KEY_ESCAPE and inventory):
			if not inventory:busy=0.
			inventory=not inventory
			holding=false
			fired=false
			aim=false
			viewed=driver if mounted else lead
			if inventory:
				ui.equipment=true
				ui.bag()
			else:ui.close_panel()
			return
		if inventory:return
		if k==KEY_G:
			events.meet(self)
			return
		if k==KEY_E:
			if mounted:mount_change()
			else:interact()
			return
		if mounted:return
		var m=active()
		match k:
			KEY_C:
				sneaking=not sneaking
				toast("앉기  ·  발소리와 수색 소음 감소" if sneaking else "일어서기")
			KEY_V:
				if m.melee_selected:return
				if m.kind()=="rifle":
					m.auto=not m.auto
					holding=false
					toast("소총   /   "+("연발" if m.auto else "단발"))
				else:toast("돌격소총 선택 시 전환 가능")
			KEY_F:
				team_light=not team_light
				if not lights_auto:manual_light=team_light
				sync_lamps()
			KEY_R:m.start_reload()
			KEY_1:choose_gun(0)
			KEY_2:choose_gun(1)
			KEY_3:choose_melee()
			KEY_F1,KEY_F2,KEY_F3,KEY_F4:switch_to(k-KEY_F1)
			KEY_SPACE:shove()
			KEY_Q:Member.Melee.start(self)
	if e is InputEventMouseButton and not inventory and not mounted and not lost and not completed:
		if active().grabber>=0:return
		if e.button_index==MOUSE_BUTTON_RIGHT:aim=e.pressed and not active().melee_selected and not ui.help_open
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed and (ui.help_open or not ui.stealth_offer.is_empty()):
				# Consume this press, including its hold, even if the target just moved.
				holding=false
				fired=false
				if not ui.help_open:stealth(ui.stealth_offer)
				ui.refresh()
				return
			if active().melee_selected:
				if e.pressed:Member.Melee.start(self)
				return
			holding=e.pressed
			if e.pressed:
				fired=true
				press_at=e.position

func _physics_process(dt):
	if deck or lost or events.opened:return
	step_game(dt)

func _exit_tree():
	if events.reserve_member!=null:events.reserve_member.rig.crew=null
	for m in squad:
		m.rig.crew=null

func sync_lamps():
	for m in squad:
		m.flashlight=team_light and not mounted and m.hp>0 and not m.departed
		if not m.flashlight:m.flash.hide()

func update_lamps():
	# Switch on before reaching the dark floor, with a wider exit margin to avoid flicker.
	var near_blackout=false
	var margin=5.5 if lights_auto else 4.
	for m in squad:
		if m.hp>0 and not m.departed and level.near_blackout(m.p,margin):
			near_blackout=true
			break
	if near_blackout!=lights_auto:
		lights_auto=near_blackout
		team_light=lights_auto or manual_light
	sync_lamps()

func step_game(dt):
	if events.opened:return
	elapsed+=dt
	if not completed and not lost:
		for m in squad:
			advance_health(m,dt)
			if lost:return
		if events.reserve_member!=null:
			var reserve=events.reserve_member
			reserve.tick_survival(dt)
			if reserve.hp<=0:
				reserve.rig.crew=null
				reserve.root.queue_free()
				events.reserve_member=null
				toast(reserve.row.name+"  ·  전차 대기 중 사망")
		events.refill(self)
	feedback.wait=maxf(0.,feedback.wait-dt)
	note_time-=dt
	empty_wait=maxf(0.,empty_wait-dt)
	sound_time-=dt
	bonus=maxf(0.,bonus-dt)
	recharge=maxf(0.,recharge-dt)
	next_shove=maxf(0.,next_shove-dt)
	if mounted:
		if not inventory:drive(dt)
	else:
		for m in squad:
			m.tick(dt)
			m.sprinting=false
			if m.grabber>=0:
				m.energy=minf(100.,m.energy+dt*7.)
				m.v=Vector2.ZERO
				continue
			Member.Melee.advance(self,m,dt)
			if m.hp<=0:m.down=maxf(0.,m.down-dt)
		if active().grabber<0 and not inventory and opened.is_empty() and not tests:manual(dt)
		if not tutorial_shown and active().p.y<=-1.:
			tutorial_shown=true
			toast("E  가구 수색    ·    G  직원실 앞 대화    ·    F  분대 손전등")
			note_time=5.
		update_lamps()
		formation.update_heading(active())
		watch.update(self,dt)
		for i in 4:
			var m=squad[i]
			if m.hp>0 and m.grabber<0 and i!=lead:follow(i,m,dt)
		formation.separate(self)
		for m in squad:m.draw(level,m==active(),dt,sneaking)
		if busy>0:work(dt)
		if not opened.is_empty() and not in_reach(opened):close_search()
	swarm.step(dt)
	camera_step(dt)
	events.update(self,dt)
	ui.refresh()

func melee_pointer(at):
	var ray=cam.project_ray_normal(at)
	var origin=cam.project_ray_origin(at)
	var y=level.height(active().p)+1.
	var q=origin+ray*((y-origin.y)/ray.y)
	return Vector2(q.x,q.z)

func move_actor(m,d,dt):
	if m.grabber>=0:
		m.v=Vector2.ZERO
		return
	var q=level.slide(m.p,d*dt)
	if touches_tank(q):q=outside_tank(q)
	m.v=(q-m.p)/dt
	m.p=q

func steer(m,axis:Vector2,mouse:Vector2)->Vector2:
	m.aim=aim
	# The screen axes never change with the stance, cursor or selected item.
	var right=Vector2(cam.global_basis.x.x,cam.global_basis.x.z).normalized()
	var travel=(right*axis.x+right.rotated(PI/2)*axis.y).limit_length()
	var to:Vector2
	if m.melee_selected:to=melee_pointer(mouse)-m.p
	else:
		var contact=markers.cursor_contact(mouse,m)
		to=Vector2(contact.x,contact.z)-m.p
	if to.length_squared()>.01:m.dir=to.normalized()
	return travel

const WALK_SPEED=2.38

func travel_speed(m,direction:Vector2)->float:
	if m.sprinting:
		return m.run_speed() if m.full_sprint else m.run_speed()*(WALK_SPEED*1.6/4.6)
	var facing=clampf(direction.dot(m.dir),-1.,1.)
	var scale=.9+.1*smoothstep(0.,1.,facing)-.15*smoothstep(0.,1.,-facing)
	var rate=WALK_SPEED*scale*(.45 if sneaking else 1.)*(.6 if aim else 1.)
	if holding or fired or m.engaged>0.:
		# Ease into the existing retreat cap instead of stepping down at one angle.
		rate=lerpf(rate,minf(rate,1.16),smoothstep(0.,.65,-facing))
	return rate*m.walk_factor()

func manual(dt):
	var preview=ui.sway_panel.opened
	var axis=Vector2(float(held(KEY_D))-float(held(KEY_A)),float(held(KEY_S))-float(held(KEY_W))).normalized()
	var shift=held(KEY_SHIFT)
	player_motion(active(),Vector2.ZERO if preview else axis,aim_input(),shift,dt,held(KEY_X) or (shift and double_shift))
	active().update_sway(elapsed,20. if bonus>0. else 0.,sway_scale)
	if not preview:handle_trigger(active())

func aim_input()->Vector2:
	if ui.sway_panel.opened:return get_viewport().get_visible_rect().size*Vector2(.4,.30)
	return get_viewport().get_mouse_position()

func aim_pixel(mouse:Vector2)->Vector2:
	if not aim or squad.is_empty():return mouse
	var m=active()
	if not m.aim or m.aim_sway==Vector2.ZERO or m.melee_selected or m.reloading>=0 or m.grabber>=0:return mouse
	var pivot=cam.unproject_position(level.world(m.p,1.35-.34*m.crouch))
	return mouse+m.aim_sway*mouse.distance_to(pivot)

func player_motion(m,axis:Vector2,mouse:Vector2,shift:bool,dt:float,dash:bool=false):
	if m.energy<=2. and not m.focusing:m.winded=true
	elif m.energy>=15.:m.winded=false
	m.sprinting=(shift or dash) and not axis.is_zero_approx() and not m.winded and not sneaking and not aim and not holding and not fired and m.swing_left<=0.
	m.full_sprint=m.sprinting and dash
	var direction=steer(m,axis,mouse)
	var rate=travel_speed(m,direction)*m.move_factor()
	if m.mass()>m.limit():rate*=.68
	if busy>0 and axis.length()>0:busy=0.
	move_actor(m,direction*rate,dt)
	m.update_exertion(shift,dt)
	m.update_spread(dt)
	m.step+=m.v.length()*dt
	if m.step>1.35:
		m.step=0.
		swarm.noise(m.p,(12. if m.sprinting else 1.25 if sneaking else 5.)*clampf((70.+m.mass())/80.,.7,1.5)*m.footstep_factor())

func handle_trigger(m):
	if m.melee_selected:return
	if not fired and not (holding and m.auto and m.kind()=="rifle"):return
	var pressed=fired
	fired=false
	busy=0.
	if m.reloading>=0:return
	if m.gun().mags[0]>0:
		shoot(m,-1,press_at if pressed else Vector2.INF)
	elif m.gun().mags.max()>0:
		if m.start_reload() and pressed:feedback.click_empty()
	elif pressed or (empty_wait<=0. and m.cooldown<=0.):
		feedback.click_empty()
		empty_wait=.2
		toast("탄약 소진   ·   예비 탄약 없음")

func _process(dt):
	if events.opened and not tests:events.animate(self,dt)

func visible_from(m,p):
	var delta=p-m.p
	return delta.length_squared()<=324. and m.dir.dot(delta.normalized())>=.49999 and level.illuminated(active(),p) and level.sight_line(m.p,p)
func sight(m,z):
	return m.p.distance_squared_to(z.p)<196 and visible_from(m,z.p)

# Keep a single NPC on a contact between shots. Compound hits and player
# input reserve the same contact, including in the current physics tick.
func assigned_elsewhere(z,i):
	var owner=z.claimed_by
	if owner<0 or owner==i or elapsed>=z.claim_until:return false
	if elapsed-z.get("last_attempt",-1.)<.15:return true
	var a=squad[owner]
	if a.hp<=0 or a.reloading>=0 or a.gun().fault>0. or not sight(a,z):return false
	return owner==lead or (a.gun().mags[0]>0 and a.focus!=null and swarm.units[a.focus]==z)

func claim(z,i):
	z.claimed_by=i
	z.last_attempt=elapsed
	z.claim_until=elapsed+(.56 if i==lead else maxf(.65,squad[i].cooldown+.08))

func sees_threat(m,z):
	return sight(m,z) or (z.target>=0 and m.p.distance_squared_to(z.p)<10. and level.illuminated(active(),z.p) and level.sight_line(m.p,z.p))

func follow(i,m,dt):
	var leader=active()
	m.energy=minf(100.,m.energy+dt*7.)
	m.check-=dt
	if m.check<=0.:
		m.check=.13+i*.012
		formation.pressure(self,m)
		m.focus=null
		var dist=INF
		for j in swarm.units.size():
			var z=swarm.units[j]
			if z.hp<=0:continue
			if z.target<0 and leader.engaged<=0.:continue
			var d=z.p.distance_squared_to(m.p)
			if d<dist and not assigned_elsewhere(z,i) and sees_threat(m,z):
				m.focus=j
				dist=d
	var threat=false
	var guarding=m.post!=""
	m.aim=guarding
	if m.focus!=null:
		var z=swarm.units[m.focus]
		if z.hp>0 and (leader.engaged>0 or z.target>=0) and sees_threat(m,z) and not assigned_elsewhere(z,i):
			threat=true
			m.turn_rate=0.
			m.dir=m.p.direction_to(z.p)
			m.aim=true
		else:
			m.focus=null
			m.check=0.
	var wish=formation.velocity(self,i,m,dt,threat)
	move_actor(m,wish*m.move_factor(),dt)
	m.update_spread(dt)
	if threat:
		if m.gun().mags[0]==0:m.start_reload()
		elif m.cooldown<=0:shoot(m,m.focus)
	else:
		watch.orient(m,dt)

func hit_limit(item):
	var rule=damage_table.rules[item.id]
	if item.get("starter",false) and rule.has("starter_limit"):return int(rule.starter_limit)
	return int(rule.limit) if rule.limit!=null else 99

# Districts with destructible scenery can stop a live round before its next target.
func surface_contact(_member,_target,_cursor,_spread):
	return {}

func surface_damage(_hit,_kind):
	pass

func shoot(m,target,click_position=Vector2.INF):
	if m.grabber>=0:return
	if m.cooldown>0 or m.reloading>=0 or m.gun().fault>0. or m.gun().mags[0]<=0:return
	var i=squad.find(m)
	var npc=m!=active()
	if npc:
		if target<0 or swarm.units[target].hp<=0 or assigned_elsewhere(swarm.units[target],i):return
		# Avoid spending a round on another member's target in front.
		var distance=m.p.distance_squared_to(swarm.units[target].p)
		for z in swarm.units:
			if z.hp<=0 or not assigned_elsewhere(z,i):continue
			var d=z.p-m.p
			if d.length_squared()<distance and d.dot(m.dir)>0 and absf(d.cross(m.dir))<=.44 and sight(m,z):
				m.focus=null
				return
	var item=m.gun()
	var chance=Member.Rare.fault_percent(item)
	if chance>0 and fault_rng.randi_range(1,100)<=chance:
		item.fault=Member.FAULT_DURATION
		return
	var kind=m.kind()
	if recharge<=0:
		for officer in squad:
			if officer.num==13 and officer.hp>0:
				bonus=10.
				recharge=60.
	m.gun().mags[0]-=1
	m.fired+=1
	m.cooldown=Member.GUNS[kind][2]
	if m!=active():m.cooldown=maxf(.52,m.cooldown)
	if npc:claim(swarm.units[target],i)
	m.engaged=.9
	m.rig.fire(sneaking)
	swarm.noise(m.p,Member.GUNS[kind][4])
	var picks=[]
	var offset=randf_range(-m.spread,m.spread) if m.spread>0. else 0.
	var cursor=click_position if click_position.is_finite() else get_viewport().get_mouse_position()
	var bearing=m.dir
	if not npc and aim:
		cursor=aim_pixel(cursor)
		var goal=markers.cursor_contact(cursor,m)
		var delta=Vector2(goal.x,goal.z)-m.p
		if delta.length_squared()>.01:bearing=delta.normalized()
	var shot_dir=bearing.rotated(offset)
	var impact=surface_contact(m,target,cursor,offset)
	var stop_distance=impact.get("distance",INF)
	for j in swarm.units.size():
		var z=swarm.units[j]
		if z.hp<=0 or not sight(m,z):continue
		var d=z.p-m.p
		if d.length()>stop_distance+.28:continue
		var lateral=absf(d.cross(shot_dir))
		var zone="torso"
		if target<0 and aim:
			var base=cam.unproject_position(level.world(z.p))
			var tip=cam.unproject_position(level.world(z.p,1.79))
			var u=clampf((cursor-base).dot(tip-base)/maxf(1.,base.distance_squared_to(tip)),0.,1.)
			var near=cursor.distance_to(base.lerp(tip,u))
			if near<base.distance_to(tip)*.34:
				zone="head" if u>.78 else "limb" if u<.42 else "torso"
				lateral=absf(sin(offset))*d.length()
		if d.dot(shot_dir)<0 or lateral>(.48+d.length()*.20 if kind=="shotgun" else .44):continue
		picks.append([d.length(),j,zone])
	picks.sort_custom(func(a,b):return a[0]<b[0])
	var remaining=hit_limit(item)
	for hit in picks:
		var zone=hit[2]
		if target>=0 and randf()>.55+.004*(m.stat("aim")+(20 if bonus>0 else 0)):continue
		var value=damage_table.damage.shotgun[zone] if kind=="shotgun" else ceili(100./damage_table.hits_required[damage_table.rules[kind].profile][zone])
		claim(swarm.units[hit[1]],i)
		swarm.damage(hit[1],int(value),m.dir*1.9)
		last_shot=hit[1]
		remaining-=1
		if remaining<=0:break
	if not impact.is_empty() and remaining==hit_limit(item):
		surface_damage(impact,kind)

func advance_health(m,dt):
	if m.hp<=0:return
	var was_infected=m.infected
	var fed=m.hunger>0.
	var hydrated=m.water>0.
	m.tick_survival(dt)
	if m.hp<=0:
		var dry=m.dehydration>=m.DRY_LIMIT-.000001
		var fatal=dry or m.starvation>=m.DAY_SECONDS-.000001
		resolve_down(m,fatal)
		if fatal:toast(m.row.name+("  ·  갈증으로 사망" if dry else "  ·  굶주림으로 사망"))
	elif was_infected and not m.infected:toast(m.row.name+"  ·  감염 자연 회복")
	elif fed and m.hunger<=0.:toast(m.row.name+"  ·  굶주림   근력 −5")
	elif hydrated and m.water<=0.:toast(m.row.name+"  ·  갈증   걷기 70%   달리기 50%")

func hurt(m):
	if m.hp<=0:return
	var value=12 if m.shield<=0 else 4
	if m.shield<=0:m.shield=.6
	m.blink=.32
	m.hp=maxi(0,m.hp-m.absorb_impact(value))
	var before=m.conditions()
	m.apply_exposure(wound_rng.randi_range(0,99),wound_rng.randi_range(0,99))
	if before!=m.conditions():toast(m.row.name+"  ·  "+m.conditions()+"    Tab  치료")
	feedback.hurt(m,level.world(m.p,1.),m.hp<=0)
	if m.hp<=0:resolve_down(m,false)

func resolve_down(m,fatal):
	if m.grabber>=0:swarm.release_runner(m.grabber)
	if not fatal:m.morale_loss+=15.
	m.down=0. if fatal else 300.
	m.reloading=-1.
	m.v=Vector2.ZERO
	m.flashlight=false
	if not fatal and m.num==8 and not m.daily:
		m.daily=true
		m.hp=roundi(m.row.hp*.3)
		m.down=0.
		toast("리아  ·  자동 부활")
		return
	if m!=active() and m!=squad[driver]:return
	if m==active():
		busy=0.
		close_search()
	for i in 4:
		if squad[i].hp<=0:continue
		if m==squad[driver]:driver=i
		if m==active():
			if mounted:lead=i
			else:switch_to(i)
		return
	lost=true
	close_search()
	ui.close_panel()
	ui.refresh()

func grab(m,i):
	m.grabber=i
	m.v=Vector2.ZERO
	m.aim=false
	m.sprinting=false
	m.focus=null
	m.reloading=-1.
	m.swing_left=0.
	m.swing_pending=false
	m.post=""
	m.rig.overlay.stop()
	m.engaged=1.
	m.dir=m.p.direction_to(swarm.units[i].p)
	if m.dir.is_zero_approx():m.dir=-swarm.units[i].jump_dir
	if m==active():
		release_controls()
		busy=0.
		close_search()
		inventory=false
		ui.help_open=false
		ui.close_panel()
	else:toast(m.row.name+"  ·  러너에게 붙잡힘")

func break_hold(m):
	if m.grabber<0 or m.energy<SHOVE_COST:return
	var i=m.grabber
	var z=swarm.units[i]
	m.energy-=SHOVE_COST
	swarm.damage(i,0,-z.jump_dir*7.)
	if m==active():
		next_shove=.72
		toast("러너 밀쳐내기  ·  스태미나 −30")

func shove():
	var m=active()
	if m.grabber>=0:
		break_hold(m)
		return
	if m.swing_left>0. or m.energy<SHOVE_COST or next_shove>0:return
	var n=0
	for i in swarm.units.size():
		var z=swarm.units[i]
		if z.hp>0 and z.p.distance_to(m.p)<2.05 and level.line(m.p,z.p):
			swarm.damage(i,0,m.p.direction_to(z.p)*6.5)
			n+=1
	if n>0:
		m.energy-=SHOVE_COST
		next_shove=.72
		toast("밀치기  ·  %d마리"%n)

func stealth_target(m,skip=-1):
	if m.grabber>=0:return -1
	if m.hp<=0 or m.swing_left>0. or m.num==19 or not m.worn.get("근접","").contains("나이프"):return -1
	var best=-1
	var nearest=2.5 if m.num==15 else 1.5
	for i in swarm.units.size():
		var z=swarm.units[i]
		if i==skip or z.hp<=0 or z.state=="chase":continue
		var distance=z.p.distance_to(m.p)
		if distance>nearest or z.face.dot(z.p.direction_to(m.p))>=-.5:continue
		if not visible_from(m,z.p) or not level.line(m.p,z.p):continue
		if m!=active() and not visible_from(active(),z.p):continue
		best=i
		nearest=distance
	return best

func pair():
	var first=stealth_target(active())
	if first<0:return []
	for m in squad:
		if m==active() or m.hp<=0 or m.engaged>0:continue
		var second=stealth_target(m,first)
		if second>=0:return [first,second]
	return [first]

func stealth(shown):
	var targets=pair()
	if targets.is_empty() or targets[0]!=shown[0]:
		toast("암살 기회를 놓쳤습니다")
		return
	if targets.size()>1 and targets!=shown:targets.resize(1)
	busy=0.
	for i in targets:swarm.damage(i,100,Vector2.ZERO)
	toast("동시 암살 성공" if targets.size()==2 else "암살 성공")

func near():
	var m=active()
	for a in squad:
		if a.hp<=0 and a.down>0 and a.p.distance_to(m.p)<1.9 and level.line(a.p,m.p):
			return {title="구조  "+a.row.name,id="rescue",patient=a}
	var nearest={}
	var distance=INF
	for d in level.doors:
		var gap=d.p.distance_to(m.p)
		if gap>1.7 or absf(m.p.y-d.p.y)>1.1:continue
		d.title=("열쇠로 열기" if has_key else "잠긴 문") if d.locked else ("문 닫기" if d.open else "문 열기")
		distance=gap
		nearest=d
	for s in level.stations:
		var gap=s.at.distance_to(m.p)
		if gap>=distance or not in_reach(s):continue
		nearest=s
		distance=gap
	if not nearest.is_empty():return nearest
	if m.p.distance_to(tank_pos)<=5.:return {id="board",title="분대 탑승 / 적재"}
	return {}

func in_reach(box):
	var p=active().p
	return active().hp>0 and p.distance_squared_to(box.at)<=1.95*1.95 and p.y>box.at.y+.4 and level.line(p,box.p) and level.illuminated(active(),box.at+Vector2(0,.48))

func toggle_door(d):
	if d.locked:
		if not has_key:
			toast("의무실 잠김   ·   서쪽 정비실에서 열쇠 찾기")
			return
		d.locked=false
	if d.open:
		var area=d.boundary.grow(.38)
		for a in squad:
			if area.has_point(a.p):
				toast("문 앞에 대원이 있습니다")
				return
		for z in swarm.units:
			if z.hp>0 and area.has_point(z.p):
				toast("문 앞에 좀비가 있습니다")
				return
	level.set_door(d,not d.open)
	swarm.noise(d.p,4.,true)

func pose_box(value,index):
	var box=level.stations[index]
	level.props.pose(box,value)
	box.opened=value

func animate_box(box,amount):
	if box.has("motion") and box.motion.is_valid():box.motion.kill()
	box.motion=create_tween()
	box.motion.tween_method(pose_box.bind(level.stations.find(box)),float(box.opened),float(amount),.26).set_trans(Tween.TRANS_SINE)

func replace_objective(id):
	for box in level.stations:
		if box.id!=id or box.contents==null:continue
		var slot=box.contents.find(null)
		if slot<0:return
		box.contents[slot]=crates.OBJECTIVES[id]
		box.used=false
		if box.display!=null:box.display.queue_free()
		level.props.reveal(box)
		return

func open_search(box):
	if box.contents==null:
		box.contents=crates.search(box)
		box.used=crates.remaining(box)==0
		level.props.reveal(box)
	opened=box
	viewed=lead
	holding=false
	fired=false
	aim=false
	active().v=Vector2.ZERO
	active().aim=false
	active().dir=active().p.direction_to(box.at)
	active().spread=0.
	note_time=0.
	ui.help_open=false
	ui.close_panel()
	animate_box(box,1.)

func close_search():
	if opened.is_empty():return
	animate_box(opened,1. if opened.used else .23)
	opened={}
	ui.close_panel()

func search_radius(r):
	return r*(.32 if sneaking else 1.)
func interact():
	if active().swing_left>0.:return
	if not opened.is_empty():
		close_search()
		return
	if busy>0:
		busy=0.
		return
	context=near()
	events.update(self,0.)
	if events.available() and context.is_empty():
		events.meet(self)
		return
	if context.is_empty():return
	var m=active()
	match context.id:
		"board":mount_change()
		"door":toggle_door(context)
		"rescue":
			if m.num==4 and m.use_count>0:
				m.use_count-=1
				revive(m,context.patient)
			else:
				busy=6.*(1.15-.003*m.stat("medic"))*(.7 if m.num==17 else 1.)/m.treatment_speed()
		_:
			if context.contents!=null:
				open_search(context)
				return
			busy=3.2-m.stat("scavenge")*.02
			swarm.noise(m.p,search_radius(6.),true,level.stations.find(context))
			sound_time=.5
	last_id=context.id

func revive(m,target):
	target.down=0.
	target.hp=roundi(target.row.hp*(.255+m.stat("medic")*.0009))
	toast(target.row.name+"  ·  구조 완료")

func work(dt):
	var m=active()
	var current=near()
	if current.get("id","")!=last_id or (last_id!="rescue" and current!=context):
		busy=0.
		return
	busy=maxf(0.,busy-dt)
	if context.id=="rescue":
		if busy<=0:revive(m,context.patient)
		return
	if sound_time<=0:
		swarm.noise(m.p,search_radius(6.+(3.-busy)*1.2),true,level.stations.find(context))
		sound_time=.5
	if busy>0:return
	open_search(context)

func bandage(i):
	treat(squad[i],"붕대")

func treat(m,kind,index=-1):
	if m.hp<=0:return
	if kind=="붕대":
		if not m.bleeding and m.hp>=m.row.hp:return
		if not m.spend_supply(kind,index):return
		m.stop_bleeding()
		m.hp=mini(int(m.row.hp),m.hp+25+int(m.stat("medic")*.15))
		toast(m.row.name+"  ·  붕대 사용")
	elif kind=="항생제":
		if not m.infected or not m.spend_supply(kind,index):return
		m.cure()
		toast(m.row.name+"  ·  감염 치료")
	ui.bag()

func transfer(src,index,dst):
	var a=squad[src]
	var b=squad[dst]
	if a.locked(index) or a==b or a.stuff[index]=="" or a.stuff[index].begins_with("#"):return
	var item=a.stuff[index]
	if b.num==19 and b.category(item)=="근접":
		toast("해나는 근접 장비를 사용할 수 없습니다")
		return
	if not b.accepts(item) or not can_give(a,b):
		toast("거리, 남은 칸 또는 무게를 확인하세요")
		ui.bag()
		return
	for key in a.looted.keys():
		if a.looted[key]==item:
			a.looted.erase(key)
			b.looted[key]=item
	a.stuff[index]=""
	b.place(item)
	toast(b.row.name+"에게 전달했습니다")
	ui.bag()

func can_give(a,b):
	return a!=b and a.hp>0 and b.hp>0 and (mounted or (a.p.distance_to(b.p)<=5. and level.line(a.p,b.p)))

func move_slot(m,src,dst):
	if m.locked(src) or m.locked(dst) or src==dst:return
	var old=m.stuff[dst]
	m.stuff[dst]=m.stuff[src]
	m.stuff[src]=old

func ammo_limit(a,b,kind):
	if not can_give(a,b) or a.reloading>=0 or b.reloading>=0:return 0
	if b.matching(kind).is_empty() and not b.packs.has(kind) and b.slots()>=b.capacity:return 0
	var by_mass=floori((b.limit()*1.25-b.mass())/a.unit_mass(kind))
	return clampi(by_mass,0,a.rounds(kind))

func give_ammo(src,dst,kind,n):
	if src<0 or dst<0 or src>=4 or dst>=4 or n<=0:return false
	var a=squad[src]
	var b=squad[dst]
	if n>ammo_limit(a,b,kind) or not b.receive_rounds(kind,n):
		toast("거리, 재장전 및 남은 수량을 확인하세요")
		return false
	a.debit_rounds(kind,n)
	toast(b.row.name+"에게 %d발 전달했습니다"%n)
	return true

const FOOD={"통조림":35,"배달 도시락":30,"단백질 바":25,"에너지 바":20,"초콜릿":15}

func hydration(s):
	if s=="물병":return 50
	if s.begins_with("커피"):return 25
	return 0

func feed_reserve(m,i):
	var target=events.reserve_member
	if target==null or m.hp<=0 or i<0 or i>=m.stuff.size():return
	if not mounted and m.p.distance_to(tank_pos)>5.:
		toast("전차 근처에서 건넬 수 있습니다")
		return
	var item=m.stuff[i]
	if nutrition(item)<=0 and hydration(item)<=0:return
	target.eat(nutrition(item))
	target.drink(hydration(item))
	m.stuff[i]=""
	toast(target.row.name+"  ·  "+item+" 섭취")
	ui.reset_input()
	ui.refresh()

func nutrition(s):
	for word in FOOD:
		if s.get_slice(" (",0).contains(word):return FOOD[word]
	return 0

func can_use(s):
	if nutrition(s)>0 or hydration(s)>0:return true
	for word in ["경유 반 통","연료 통","엔진 오일"]:
		if s.get_slice(" (",0).contains(word):return true
	return false

func use_supply(m,i):
	if i<0 or i>=m.stuff.size():return
	var s=m.stuff[i]
	if Member.Rare.packed(s):
		toast(Member.Rare.equip(m,i,borrower))
		return
	if not m.contents(s).is_empty():
		toast(m.open_bag(i))
		return
	for kind in ["붕대","항생제"]:
		if m.doses(s,kind)>0:
			treat(m,kind,i)
			return
	if not can_use(s) or m.hp<=0:return
	if s.contains("연료 통") or s.contains("경유") or s.contains("오일"):
		if not mounted and m.p.distance_to(tank_pos)>5.:
			toast("전차 가까이에서 사용하세요")
			return
		if s.contains("오일"):integrity=mini(100,integrity+10)
		else:fuel=minf(100.,fuel+(5 if s.contains("경유") else 10))
	else:
		m.eat(nutrition(s))
		m.drink(hydration(s))
		m.energy=minf(100.,m.energy+35)
		m.hp=mini(int(m.row.hp),m.hp+8)
	m.stuff[i]=""
	var detail="    수분 %d / 100"%ceili(m.water) if hydration(s)>0 else "    포만도 %d / 100"%ceili(m.hunger) if nutrition(s)>0 else ""
	toast("사용  ·  "+s+detail)
