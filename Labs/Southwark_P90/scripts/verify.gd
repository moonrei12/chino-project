extends RefCounted
var errors=[]
var g
var rendered=false
var checks=0

func check(ok,msg):
	checks+=1
	if not ok:
		errors.append(msg)
		print("FAIL ",msg)
	else:print("PASS ",msg)

func frame(n=2):
	for i in n:await g.get_tree().process_frame

func snap(id):
	if not rendered:return
	g.ui.refresh()
	await frame(4)
	await RenderingServer.frame_post_draw
	var image=g.get_viewport().get_texture().get_image()
	var dimensions=str(image.get_width())+"x"+str(image.get_height())
	image.save_png("res://qa/"+dimensions+"_"+id+".png")
	if id=="01_team":print("OUTPUT ",dimensions)

func go(to):
	var m=g.active()
	var dt=1./60.
	for t in 8000:
		if m.p.distance_to(to)<.32:return true
		g.move_actor(m,g.level.toward(m.p,to)*2.38,dt)
		for j in 4:
			if j!=g.lead:g.follow(j,g.squad[j],dt)
	print("BLOCK ",m.p," toward ",to)
	return false

func press(code):
	var event=InputEventKey.new()
	event.keycode=code
	g.tests=false
	for state in [true,false]:
		event.pressed=state
		g.get_viewport().push_input(event,true)
	g.tests=true

# Run the regular team, crowd, perception and combat updates at 60 Hz.
# Only the leader's steering and mouse target selection are scripted.
func traverse():
	g.team=[g.roster[16],g.roster[6],g.roster[3],g.roster[12]]
	g.launch()
	press(KEY_E)
	var bands_seen={}
	var dt=1./60.
	var points=[Vector2(0,4),Vector2(0,-5),Vector2(-4.9,-14),Vector2(-9,-17),Vector2(3,-198),Vector2(0,-5),Vector2(0,5),Vector2(2.5,15)]
	var stage=0
	var lowest=INF
	var close_ticks=0
	var count=0
	var worst=[]
	for tick in 18500:
		if g.lost or stage==points.size():break
		var m=g.active()
		var dst=points[stage]
		g.aim=stage in [1,4,5]
		if m.grabber>=0:
			g.aim=false
			if m.energy>=g.SHOVE_COST:press(KEY_SPACE)
		elif not g.opened.is_empty():
			press(KEY_SPACE)
			press(KEY_E)
		elif g.busy<=0.:
			if m.p.distance_to(dst)<.45:
				if stage==4:
					m.dir=m.p.direction_to(g.level.stations[5].at+Vector2(0,.48))
				if stage in [2,3,4]:press(KEY_E)
				if stage==0:check(g.swarm.alerts==0,"quiet approach")
				stage+=1
			else:
				m.dir=g.level.toward(m.p,dst)
				g.move_actor(m,m.dir*2.38,dt)
				m.step+=m.v.length()*dt
				if m.step>1.35:
					m.step=0.
					g.swarm.noise(m.p,5.)
				var target=-1
				var best=7.5
				for j in g.swarm.units.size():
					var z=g.swarm.units[j]
					var dist=m.p.distance_to(z.p)
					if z.hp>0 and dist<best and g.sight(m,z):
						best=dist
						target=j
				if target>=0:
					m.dir=m.p.direction_to(g.swarm.units[target].p)
					if m.gun().mags[0]==0:m.start_reload()
					else:g.shoot(m,target)
		m.update_spread(dt)
		g.step_game(dt)
		for band in g.level.DARK_BANDS:
			if m.p.y<band.x or m.p.y>band.y or bands_seen.has(band):continue
			bands_seen[band]=true
			check(g.lights_auto and g.squad.all(func(a):return a.hp<=0 or a.flashlight and a.flash.is_visible_in_tree()),"live squad torch entry "+str(band))
			await snap("60_route_"+str(bands_seen.size()))
		var distance=spacing()
		count+=1
		if distance<lowest:
			lowest=distance
			worst=g.squad.map(func(a):return a.p)
		if distance<1.5:close_ticks+=1
		if tick%60==0:await frame(1)
	check(bands_seen.size()==4,"visited four blackouts")
	check(close_ticks==0,"route spacing")
	print("SPACING ",lowest," close ticks ",close_ticks," of ",count," positions ",worst)
	for tick in 480:
		g.step_game(dt)
		if g.lost:break
		if tick%60==0:press(KEY_E)
		if g.mounted:break
	print("LIVE stage ",stage," pos ",g.active().p," pickups ",g.cargo," kills ",g.kills," health ",g.squad.map(func(a):return a.hp)," time ",g.elapsed)
	check(g.events.met.is_empty(),"no remote trades on round trip")
	check(g.completed and g.kills>0 and g.swarm.alerts>0,"live round trip")
	g.get_tree().quit(0 if errors.is_empty() else 1)

func click_at(p,release=null,shifted=false):
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		e.shift_pressed=shifted
		e.position=g.ui.position+(p if down or release==null else release)
		g.get_viewport().push_input(e,true)
	await frame(2)

func check_starting_effects(m):
	match m.num:
		1:
			check(m.gear_stat("aim")==0 and m.change_gear("머리") and m.gear_stat("mechanic")==-10 and m.gear_stat("aim")==-10,"Maggie needs her glasses")
		2:check(m.armor()==0,"hi-vis is clothing")
		4:check(is_equal_approx(m.treatment_speed(),1.05) and m.worn.has("소품"),"watch and latex gloves coexist")
		5:check(is_equal_approx(m.reload_speed(),1.3),"bandolier applies to shells")
		7:
			check(m.slots()==1 and m.slots()==int(m.row.slots_used) and m.stuff[0].begins_with("전차병 수첩") and m.capacity==6,"Arthur starts with notebook only in pack")
			check(m.worn.get("머리","").contains("eqp_beret") and m.worn.get("도구","").contains("eqp_compass"),"Arthur retains beret and compass")
		8:check(m.gear_stat("morale")==7,"family photo first day")
		10:check(m.gear_stat("mechanic")==1,"toolbelt mechanic bonus")
		12:check(m.armor()==10 and m.absorb_impact(15)==5 and m.armor()==0,"helmet depletion and overflow")
		13:
			m.worn["머리"]="자전거 헬멧"
			check(m.armor()==35 and m.absorb_impact(27)==0 and m.Gear.durability(m.worn["몸통"])==0 and m.armor()==8,"body then helmet")
		18:check(m.armor()==3 and m.absorb_impact(12)==9,"padding durability")

func check_gear_transfer():
	var a=g.squad[0]
	var b=g.squad[3]
	var saved=[a.worn.duplicate(),a.stuff.duplicate(),b.worn.duplicate(),b.stuff.duplicate()]
	check(g.squad.all(func(person):return person.melee_kind()==""),"station party starts without demo melee items")
	check(a.gear_stat("morale")==5,"Arthur shares morale")
	a.worn["머리"]="연대 베레모"
	check(a.gear_stat("morale")==5,"duplicate berets do not stack")
	a.worn["손"]="장갑"
	a.worn["몸통"]="작업복·멜빵"
	a.worn["허리"]="구급 파우치"
	a.worn["발"]="군화·등산화"
	check(a.gear_stat("mechanic")==5 and a.gear_stat("strength")==5 and a.gear_stat("medic")==5 and is_equal_approx(a.treatment_speed(),1.1),"wearable attributes applied")
	check(is_equal_approx(a.move_factor(),1.05) and is_equal_approx(a.footstep_factor(),.8),"boots movement and noise")
	check(b.absorb_impact(12)==0 and b.armor()==13 and b.change_gear("몸통"),"damaged armor removable")
	var slot=b.stuff.find_custom(func(s):return s.contains("방검"))
	if slot>=0:g.transfer(3,slot,0)
	var target=a.stuff.find_custom(func(s):return s.contains("방검"))
	check(target>=0 and a.change_gear("몸통",target) and a.armor()==13 and a.gear_stat("strength")==0 and b.armor()==0,"armor durability travels with item and effects follow current gear")
	a.worn=saved[0]
	a.stuff=saved[1]
	b.worn=saved[2]
	b.stuff=saved[3]
	g.note_time=0.

func bag_equipment_check(person):
	var expected={3:"꽉 찬 배낭",4:"구급 가방",8:"핸드백",11:"약 가방",12:"보온 배달 가방",14:"운동 가방"}
	var bag=person.worn.get("가방","")
	check(bag.get_slice(" (",0)==expected.get(person.num,"") and person.bag_bonus(bag)==int(person.row.inventory_bag),"initial bag "+str(person.num))
	if bag=="":return
	var base=int(person.row.inventory_base)
	var original=person.capacity
	var packed={4:["붕대 4","지혈대 2","진통제 2"],8:["진통제"],11:["항생제 2","진통제 4","진정제"]}
	if packed.has(person.num):
		var before=person.stuff.duplicate()
		var kg=person.mass()
		person.stuff.fill("물병")
		person.open_bag()
		check(person.worn["가방"]==bag and person.stuff.count("물병")==original,"full bag remains sealed")
		person.stuff=before
		check(person.change_gear("가방") and person.capacity==base,"remove sealed bag")
		var idx=person.stuff.find(bag)
		check(idx>=0 and person.doses(bag,"붕대")==0 and person.doses(bag,"항생제")==0,"cannot use contents through closed bag")
		g.use_supply(person,idx)
		check(person.stuff[idx]==expected[person.num] and packed[person.num].all(func(t):return person.stuff.has(t)) and is_equal_approx(kg,person.mass()),"exact stacks after opening loose bag "+str(person.num))
		var opened=person.stuff.duplicate()
		person.open_bag(idx)
		check(person.stuff==opened and person.change_gear("가방",idx) and person.capacity==original,"reuse opened bag without duplication")
		if person.num==11:
			person.infected=true
			g.use_supply(person,person.stuff.find("항생제 2"))
			check(not person.infected and person.antibiotics==1 and person.stuff.has("진통제 4"),"opened antibiotics cure once")
	if person.num==14:
		check(person.change_gear("가방") and person.capacity==8,"base size 8 after gym bag removal")
		person.place(g.Member.unpack(g.roster[11])[0]["가방"])
		check(person.change_gear("가방",person.stuff.find(g.Member.unpack(g.roster[11])[0]["가방"])) and person.capacity==11,"delivery bag on eight-slot member")
	else:
		person.stuff.fill("물병")
		person.stuff[0]=""
		check(not person.change_gear("가방") and person.capacity==original and person.worn.has("가방"),"no overflow on unequip")

func check_kit_panel():
	var p=g.squad[2]
	var items=p.stuff.duplicate()
	var gear=p.worn.duplicate()
	var nearby=p.p
	var kg=p.mass()
	var other=g.squad[0]
	var other_items=other.stuff.duplicate()
	p.p=other.p+Vector2(.5,0.)
	press(KEY_F3)
	await frame(3)
	check(g.viewed==2 and p.bandages==0 and p.worn.has("가방"),"Priya starts wearing sealed bag")
	await snap("55_kit")
	if rendered:await click_at(g.ui.gear_rect(4).position+Vector2(218,28))
	else:p.open_bag()
	check(p.bandages==4 and p.stuff.has("지혈대 2") and p.stuff.has("진통제 2") and p.worn.get("가방","")=="구급 가방" and is_equal_approx(kg,p.mass()),"kit button opens into three separate stacks")
	await snap("56_unpacked")
	var once=p.stuff.duplicate()
	p.open_bag()
	check(p.stuff==once and p.slots()==items.size()-items.count("")+3 and p.bandages==4,"no second dispense")
	var i=p.stuff.find("붕대 4")
	if i>=0:
		g.transfer(2,i,0)
		check(other.bandages==4 and p.bandages==0,"transfer opened stack")
		for n in 4:
			other.spend_supply("붕대")
			check(other.bandages==3-n,"single dose "+str(n))
		check(other.slots()==other_items.size()-other_items.count(""),"last dose frees slot")
	if rendered:
		await click_at(g.ui.gear_rect(4).position+Vector2(294,28))
		check(not p.worn.has("가방") and p.capacity==6,"remove empty bag via button")
		var slot=p.stuff.find("구급 가방")
		if slot>=0:await click_at(g.ui.slot_rect(slot).get_center(),g.ui.gear_rect(4).get_center())
		check(p.worn.has("가방") and p.capacity==8,"drag empty bag back into equipment")
	p.stuff=items
	p.worn=gear
	p.capacity=items.size()
	p.p=nearby
	other.stuff=other_items
	g.note_time=0.
	press(KEY_F1)
	await frame()

func test_panels():
	var a=g.squad[0]
	var orig=a.stuff.duplicate()
	press(KEY_3)
	check(g.viewed==2,"direct selection")
	press(KEY_1)
	await frame()
	await click_at(Vector2(520,274))
	check(not g.ui.equipment,"stats tab")
	await snap("19_stats")
	await click_at(Vector2(230,274))
	check(g.ui.equipment,"gear tab")
	press(KEY_RIGHT)
	check(g.viewed==1,"keyboard next")
	await snap("74_beret")
	press(KEY_LEFT)
	check(g.viewed==0,"keyboard previous")
	await click_at(Vector2(1660,275))
	var sorted=a.stuff.duplicate()
	var before=orig.duplicate()
	before.sort()
	sorted.sort()
	check(before==sorted,"sort preserves items")
	a.stuff=orig
	var large=g.Member.new(g.roster[13])
	g.squad[0]=large
	large.p=a.p
	for item in ["나이프","정비 부품","기념품점 초콜릿","박물관 지도 (정비고·창고 표시)","붕대"]:
		large.place(item)
	check(large.capacity==10 and large.slots()==10,"ten slots")
	press(KEY_F7)
	await frame()
	await click_at(g.ui.slot_rect(5).get_center())
	check(g.ui.high_contrast and g.ui.item_idx==5,"large high contrast inventory")
	await snap("20_large")
	press(KEY_ESCAPE)
	check(g.inventory and g.ui.item_idx==-1,"escape clears selection")
	large.stuff[5]=g.Member.unpack(g.roster[11])[0]["가방"]
	check(large.change_gear("가방",5) and large.place("항생제 2"),"equip larger pack and fill 11th slot")
	await frame(2)
	await click_at(g.ui.slot_rect(10).get_center())
	check(g.ui.item_idx==10,"eleventh inventory slot clickable")
	await snap("57_maximum")
	press(KEY_ESCAPE)
	press(KEY_F7)
	g.squad[0]=a
	large.root.free()
	large.tag.free()
	large.flash.free()
	await frame()
	await click_at(Vector2(1660,60))
	check(not g.inventory,"close by mouse")
	press(KEY_H)
	check(g.ui.help_open,"controls")
	await snap("21_help")
	press(KEY_H)
	press(KEY_TAB)
	await frame()

func inventory_check():
	var a=g.squad[0]
	var b=g.squad[1]
	var c=g.squad[3]
	var cpos=c.p
	c.p=a.p+Vector2(1.,0.)
	var old=a.stuff.duplicate()
	await click_at(Vector2(1190,452),Vector2(1470,452))
	check(a.stuff[2]=="" and a.stuff[3]==old[2],"drag into empty slot")
	await click_at(Vector2(1470,452),Vector2(1190,452))
	check(a.stuff==old,"drag back")
	check(a.stuff.count("기념품점 초콜릿")==2,"two individual supplies")
	await click_at(g.ui.gear_rect(6).get_center())
	check(not a.worn.has("통신") and a.stuff[3].contains("무전기"),"unequip radio")
	await click_at(Vector2(1420,452),g.ui.gear_rect(6).get_center())
	check(a.stuff==old and a.worn.has("통신"),"drag to equip radio")
	a.place("나이프")
	await click_at(Vector2(1430,443))
	await snap("17_detail")
	await click_at(Vector2(1630,614))
	check(a.worn.get("근접","")=="나이프","equip selected knife")
	await snap("14_gear")
	await click_at(Vector2(242,349))
	check(not a.worn.has("근접") and a.stuff.has("나이프"),"unequip knife")
	a.remove_item("나이프")
	await click_at(Vector2(1420,367),Vector2(1590,172))
	check(c.stuff.has(old[1]) and a.stuff[1]=="","drag onto teammate")
	g.transfer(3,c.stuff.find(old[1]),0)
	await click_at(Vector2(653,763),null,true)
	check(g.ui.ammo=="rifle","shift click ammo")
	await snap("18_recipients")
	await click_at(Vector2(801,667))
	check(g.ui.recipient==3,"recipient")
	await click_at(Vector2(760,602))
	await click_at(Vector2(1358,600))
	var n=g.ui.amount
	check(n>1 and n<45,"slider and increment")
	await snap("11_transfer")
	await click_at(Vector2(1050,767))
	check(c.rounds("rifle")==60+n and a.rounds("rifle")==90-n and a.guns[1].mags[0]==30,"exact transfer")
	check(g.give_ammo(3,0,"rifle",n) and a.guns[1].mags==[30,30,30],"return split")
	var count=b.slots()
	check(g.give_ammo(0,1,"rifle",6) and b.slots()==count+1,"carry spare ammo")
	check(not g.give_ammo(1,0,"rifle",7) and b.rounds("rifle")==6,"reject overdraft")
	check(g.give_ammo(1,0,"rifle",6) and b.slots()==count,"empty pouch")
	var pos=b.p
	b.p=a.p+Vector2(7,0)
	check(not g.give_ammo(0,1,"rifle",1),"no remote trade")
	b.p=pos
	c.p=cpos

func left_button(down):
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=down
	event.position=g.ui.position+Vector2(675,415)
	g.tests=false
	g.get_viewport().push_input(event,true)
	g.tests=true

func facing_check():
	var dt=1./60.
	var saved=g.watch
	var heading=g.formation.heading
	var poses=g.squad.map(func(a):return [a.p,a.dir,a.v,a.turn_rate,a.settle,a.glance_wait,a.glance_index,a.glance_offset])
	g.watch=preload("res://scripts/watch.gd").new()
	g.formation.heading=Vector2.UP
	var m=g.active()
	var old_aim=g.aim
	g.aim=false
	for i in 4:
		var a=g.squad[i]
		a.p=Vector2(0,-5.85)+[Vector2.ZERO,Vector2(-1.83,1.78),Vector2(1.83,1.78),Vector2(0,3.2)][i]
		a.dir=Vector2.UP
		a.v=Vector2.ZERO
		a.turn_rate=0.
		a.check=0.
	var biggest=0.
	for j in 144:
		g.watch.update(g,dt)
		for i in range(1,4):
			var a=g.squad[i]
			var prev=a.dir
			g.follow(i,a,dt)
			biggest=maxf(biggest,absf(prev.angle_to(a.dir)))
	check(biggest<=4.1*dt,"quiet turns respect angular speed")
	var initial=g.squad.map(func(a):return a.dir)
	check(initial[1].x<-.42 and initial[2].x>.42 and initial[3].y>.9,"distinct idle sectors at ticket hall")
	var drift=0.
	for j in 60:
		m.dir=Vector2.UP.rotated(PI*(j+1)/60.)
		g.watch.update(g,dt)
		for i in range(1,4):
			var a=g.squad[i]
			g.follow(i,a,dt)
			drift=maxf(drift,absf(initial[i].angle_to(a.dir)))
	check(drift<.56 and g.watch.rear==g.squad[3],"180 degree pointer sweep leaves squad covering sectors")
	var notice=g.note_time
	g.note_time=0.
	for a in g.squad:a.draw(g.level,a==m,.25,false)
	g.camera_step(1.)
	await snap("47_independent")
	g.note_time=notice
	var last=g.watch.rear
	var stable=true
	for j in 90:
		last.v=Vector2.UP.rotated(.014 if j%2 else -.014)*2.3
		g.watch.orient(last,dt)
		if j>60 and absf(last.dir.x)<.33:stable=false
	check(stable,"rear member holds one shoulder across small steering changes")
	g.aim=true
	g.watch.update(g,.25)
	var assignment=g.watch.role.duplicate()
	for j in 8:
		m.dir=m.dir.rotated(PI*.25)
		g.watch.update(g,.22)
	check(g.watch.role==assignment and g.watch.forward==Vector2.UP,"aim sweep while still keeps left right and rear")
	g.aim=old_aim
	g.watch=saved
	g.formation.heading=heading
	for i in 4:
		var a=g.squad[i]
		var state=poses[i]
		a.p=state[0]
		a.dir=state[1]
		a.v=state[2]
		a.turn_rate=state[3]
		a.settle=state[4]
		a.glance_wait=state[5]
		a.glance_index=state[6]
		a.glance_offset=state[7]
		a.post=""
		a.check=0.
		a.draw(g.level,a==m,.016,false)
	g.camera_step(1.)

func watch_check():
	var poses=g.squad.map(func(a):return [a.p,a.dir,a.v])
	var m=g.active()
	for i in 4:
		var a=g.squad[i]
		a.p=Vector2(0,-5)+[Vector2.ZERO,Vector2(-1,1),Vector2(1,1),Vector2(0,2)][i]
		a.dir=Vector2.UP
		a.v=Vector2.UP
	g.aim=true
	g.watch.update(g,.2)
	check(g.squad[3].post=="후방" and g.squad[3].watch_dir.dot(Vector2.DOWN)>.99,"rear follows actual last member")
	g.level.set_door(g.level.doors[0],true)
	check(g.watch.opening(g.level,Vector2(-5,-15.5),Vector2.LEFT,-1,false).y>0.,"look to open corridor")
	g.level.set_door(g.level.doors[0],false)
	check(g.squad[1].post=="좌측" and g.squad[2].post=="우측","separate flanks")
	g.squad[1].p.y+=2.5
	g.watch.update(g,.21)
	check(g.watch.rear==g.squad[1],"rear changes on overtaking")
	g.busy=1.8
	g.aim=false
	g.watch.update(g,.2)
	for j in 34:
		for i in range(1,4):g.follow(i,g.squad[i],.016)
	check(g.squad[2].dir.dot(g.squad[3].dir)<0. and g.watch.mode=="수색","search facing spread")
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	g.note_time=0.
	g.context={title="탄약"}
	await snap("15_watch")
	g.busy=0
	g.watch.update(g,.2)
	check(g.squad.all(func(a):return a.post==""),"watch released")
	for i in 4:
		var a=g.squad[i]
		a.p=poses[i][0]
		a.dir=poses[i][1]
		a.v=poses[i][2]
		a.check=0.
	g.camera_step(1.)
	var z=g.swarm.units[0]
	var original=z.duplicate()
	z.p=m.p+Vector2.UP
	z.face=Vector2.UP
	z.state="idle"
	m.place("나이프")
	check(g.stealth_target(m)==-1,"carried knife not active")
	m.change_gear("근접",m.stuff.find("나이프"))
	check(g.stealth_target(m)==0,"equipped knife enables action")
	var backup=g.squad.map(func(a):return a.p)
	for j in range(1,4):g.squad[j].p=Vector2(0,-5)
	z.target=-1
	z.seen=-1
	z.notice=0.
	var before_kills=g.kills
	for j in 8:g.swarm.scan(z,.21)
	check(z.state!="chase" and g.stealth_target(m)==0,"close rear approach survives multiple scans")
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	g.camera_step(1.)
	g.swarm.draw(0,z,0.)
	g.note_time=0.
	if rendered:await snap("34_stealth")
	else:g.ui.update_stealth_offer()
	check(g.ui.stealth_offer==[0],"stealth prompt on eligible target")
	press(KEY_X)
	check(z.hp==100,"X no longer triggers stealth")
	var rounds=m.gun().mags[0]
	z.state="chase"
	left_button(true)
	check(z.hp==100 and not g.fired and not g.holding,"stale prompt cannot fire")
	left_button(false)
	z.state="idle"
	m.auto=true
	left_button(true)
	for j in 4:g.handle_trigger(m)
	check(z.hp==0 and g.kills==before_kills+1,"left click resolves once")
	check(not g.holding and not g.fired and m.gun().mags[0]==rounds,"held stealth never fires")
	left_button(false)
	m.auto=false
	g.ui.update_stealth_offer()
	check(g.ui.stealth_offer.is_empty(),"dead target clears prompt")
	left_button(true)
	left_button(false)
	check(g.fired and not g.holding,"unmarked left click still queues shot")
	g.fired=false
	var friend=g.squad[1]
	var gear=friend.worn.duplicate()
	var facing=friend.dir
	var second=g.swarm.units[1]
	var saved=second.duplicate()
	friend.worn["근접"]="나이프"
	friend.p=m.p+Vector2(1.55,-.5)
	friend.dir=Vector2.UP
	friend.draw(g.level,false,.016,false)
	z.hp=100
	z.state="idle"
	z.pain=0.
	second.p=friend.p+Vector2.UP*1.2
	second.face=Vector2.UP
	second.state="idle"
	g.camera_step(1.)
	g.swarm.draw(1,second,0.)
	g.note_time=0.
	if rendered:await snap("35_duo")
	else:g.ui.update_stealth_offer()
	check(g.ui.stealth_offer==[0,1],"paired prompt on two targets")
	left_button(true)
	left_button(false)
	check(z.hp==0 and second.hp==0 and g.kills==before_kills+3 and not g.fired,"paired click resolves both")
	g.swarm.units[1]=saved
	friend.dir=facing
	friend.worn=gear
	g.kills=before_kills
	z.hp=100
	z.face=Vector2.DOWN
	z.state="idle"
	g.swarm.scan(z,.21)
	check(z.state=="chase" and g.stealth_target(m)==-1,"front still detected")
	z.face=Vector2.UP
	z.state="idle"
	z.target=-1
	for j in 4:g.squad[j].p=backup[j]
	m.place("쇠파이프")
	m.change_gear("근접",m.stuff.find("쇠파이프"))
	check(g.stealth_target(m)==-1 and m.stuff.has("나이프"),"swap disables action and retains knife")
	m.change_gear("근접")
	m.remove_item("나이프")
	m.remove_item("쇠파이프")
	g.swarm.units[0]=original

func sensory_check():
	var a=g.active()
	var pos=a.p
	var dir=a.dir
	a.p=Vector2(0,-18)
	a.dir=Vector2.UP
	check(g.visible_from(a,a.p+a.dir.rotated(deg_to_rad(59.))) and not g.visible_from(a,a.p+a.dir.rotated(deg_to_rad(61.))),"120 degree field")
	a.p=Vector2(5,-58.5)
	var behind=Vector2(5,-63.75)
	g.vision.refresh(g.level,a)
	check(g.vision.limits[180]>a.p.distance_to(behind) and g.visible_from(a,behind) and not g.level.line(a.p,behind),"bench passes sight but blocks movement")
	a.p=Vector2(0,-151)
	a.flashlight=false
	check(not g.visible_from(a,Vector2(0,-157)),"new dark gallery masks unlit target")
	a.flashlight=true
	check(g.visible_from(a,Vector2(0,-162.5)) and not g.visible_from(a,Vector2(0,-163.5)),"torch range in gallery")
	a.flashlight=false
	a.p=Vector2(5,-16)
	a.dir=Vector2.RIGHT
	check(not g.visible_from(a,Vector2(8,-16)),"blocked by office wall")
	g.vision.refresh(g.level,a)
	check(g.vision.limits[360]<1.,"wall fog buffer")
	a.p=Vector2(5,-14)
	var door=g.level.doors[1]
	g.interact()
	check(door.locked and not door.open and not g.visible_from(a,Vector2(8,-14)),"locked room")
	g.vision.refresh(g.level,a)
	check(g.vision.limits[360]<1. and not g.level.clear(Vector2(6,-14),.32),"closed door blocks view and walking")
	g.has_key=true
	g.interact()
	check(g.visible_from(a,Vector2(8,-14)) and g.level.nav.has(Vector2i(6,-14)),"open doorway")
	g.vision.refresh(g.level,a)
	check(g.vision.limits[360]>3.,"doorway fog buffer")
	a.p=Vector2(6,-14)
	g.interact()
	check(door.open,"occupied door remains open")
	a.p=Vector2(5,-14)
	g.interact()
	check(not door.open and not g.level.nav.has(Vector2i(6,-14)),"closed door invalidates navigation")
	door.locked=true
	g.has_key=false
	check(g.level.line(Vector2(5,-23),Vector2(8,-23)),"stockroom open")
	a.p=pos
	a.dir=dir
	var z=g.swarm.units[0].duplicate()
	z.p=a.p+Vector2.UP*5.
	z.face=Vector2.DOWN
	z.target=-1
	z.seen=-1
	press(KEY_C)
	for i in 8:g.swarm.scan(z,.2)
	check(z.target==-1 and g.search_radius(6.)<2.,"crouch stealth")
	press(KEY_C)
	for i in 8:g.swarm.scan(z,.2)
	check(z.target==0 and g.search_radius(6.)==6.,"standing detected")
	check(g.level.height(Vector2(0,-54))==-8. and g.level.height(Vector2(0,-46))==-4.,"lower floor")
	check(g.swarm.units.all(func(u):return g.level.clear(u.home,.32)),"spawn clearance")

func audio_check():
	var capture=AudioEffectCapture.new()
	AudioServer.add_bus_effect(0,capture)
	var m=g.active()
	var p=g.level.world(m.p,1.)
	for clip in [g.feedback.ALERT,g.feedback.hits[1],g.feedback.voices[1],g.feedback.empty_player.stream]:
		await g.get_tree().create_timer(.55).timeout
		capture.clear_buffer()
		if clip==g.feedback.empty_player.stream:g.feedback.click_empty()
		else:g.feedback.play_at(clip,p,-7.,1.)
		await g.get_tree().create_timer(.20).timeout
		var frames=capture.get_frames_available()
		var peak=0.
		if frames>0:
			for sample in capture.get_buffer(frames):
				peak=maxf(peak,sample.length())
		print("MIX ",clip.resource_path," frames ",frames," peak ",peak)
		check(peak>.0001 and peak<1.,"audio mix "+clip.resource_path)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)

func check_stair_sight(m):
	var origin=m.p
	var facing=m.dir
	var rig=m.rig.avatar.find_children("*","Skeleton3D",true,false)[0]
	for bone in rig.get_bone_count():
		if rig.get_bone_name(bone).to_lower().ends_with("head"):
			var head=rig.global_transform*rig.get_bone_global_pose(bone).origin
			print("Stair head joint above feet ",head.y-m.root.global_position.y)
	m.p=Vector2(0,-50)
	for side in [-1,1]:
		var other=Vector2(2*side,-52)
		m.dir=Vector2.UP
		g.vision.refresh(g.level,m)
		var ray=roundi((m.p.direction_to(other).angle()+PI)/g.vision.STEP)
		check(g.vision.limits[ray]>m.p.distance_to(other),"fog clears adjacent stair "+str(side))
		check(g.visible_from(m,other) and g.level.sight_line(other,m.p),"two-way stair sight "+str(side))
		check(not g.level.line(m.p,other,.32) and not g.level.clear(Vector2(side,-50),.32),"rail still blocks movement "+str(side))
		check(not g.level.sight_line(m.p,Vector2(4*side,-51)),"solid stair side wall "+str(side))
		m.dir=Vector2.DOWN
		check(not g.visible_from(m,other),"rear stays hidden "+str(side))
		m.p=Vector2(-2*side,-50)
		check(g.level.sight_line(m.p,other) and not g.level.line(m.p,other),"cross both rails "+str(side))
		m.p=Vector2(0,-50)
	m.p=origin
	m.dir=facing
	g.camera_step(1.)

func spacing():
	var gap=INF
	for i in 4:
		for j in range(i):gap=minf(gap,g.squad[i].p.distance_to(g.squad[j].p))
	return gap

func grab_objective(id):
	if not g.opened.is_empty():
		var idx=g.opened.contents.find(g.crates.OBJECTIVES[id])
		if idx>=0:g.ui.grab(idx)
		press(KEY_E)

func check_shelf_ammo():
	# Exercise the same row and recipient as the reported failure, regardless of the loot seed.
	var shelf=g.level.stations[8].duplicate()
	var priya=g.squad[2]
	var original=priya.guns.duplicate(true)
	var bag=priya.stuff.duplicate()
	var key=g.has_key
	g.has_key=false
	g.lead=2
	priya.p=shelf.p+Vector2(0,.65)
	priya.gun().mags=[17,17]
	shelf.contents=[null,null,{kind="pistol",n=4},null,null,null]
	# Use the actual station so that opening and closing also animate the physical drawer.
	var real=g.level.stations[8]
	real.contents=shelf.contents
	g.level.props.reveal(real)
	g.interact()
	check(g.opened==real and priya.num==4 and priya.rounds("pistol")==34,"Priya facing shelf with four rounds in slot 3")
	if not g.opened.is_empty():
		g.camera_step(1.)
		for a in g.squad:a.draw(g.level,a==priya,.016,false)
		if rendered:
			await g.get_tree().create_timer(.32).timeout
			await snap("31_ammo_before")
			await click_at(Vector2(345,474))
		else:g.ui.grab(2)
		check(priya.rounds("pistol")==38 and real.contents[2]==null and real.used,"pistol 34 + 4 = 38 and row cleared")
		check(priya.stuff==bag and not g.has_key and g.note.contains("38"),"uses reserve and shows total, no key or slot consumed")
		await snap("32_ammo_after")
		g.close_search()
		g.interact()
		press(KEY_SPACE)
		check(priya.rounds("pistol")==38,"reopening cannot duplicate rounds")
		g.close_search()
		real.contents=[{kind="rifle",n=6},null,{kind="pistol",n=3},null,null,{kind="shotgun",n=2}]
		real.used=false
		priya.stuff.fill("물병")
		g.interact()
		await frame(3)
		press(KEY_SPACE)
		check(priya.rounds("pistol")==41 and g.crates.remaining(real)==2,"full bag accepts matching rounds only")
		priya.stuff[0]=""
		priya.stuff[1]=""
		press(KEY_SPACE)
		check(priya.rounds("rifle")==6 and priya.rounds("shotgun")==2 and real.used,"mixed ammo packs via take all")
		g.close_search()
	real.display.queue_free()
	real.display=null
	real.contents=null
	real.used=false
	priya.guns=original
	priya.packs.clear()
	priya.stuff=bag
	g.has_key=key
	g.lead=0

func handoff_checks():
	var art=g.ui.art
	check(art.textures.size()==81 and art.textures.values().all(func(t):return t!=null and t.get_size()==Vector2(256,256)),"81 original item textures loaded")
	check(art.lookup("정비 부품")==art.textures.tank_spare_parts and art.lookup("물병 2")==art.textures.food_water and art.lookup("항생제")==art.textures.med_antibiotic and art.lookup({kind="pistol"})==art.textures.ammo_pistol,"mission, numbered, medical and shelf icons")
	var shelf=g.level.stations[8]
	var old=[]
	for i in 4:
		var a=g.squad[i]
		old.append([a.stuff.duplicate(),a.p,a.looted.duplicate(),a.packs.duplicate(),a.guns.duplicate(true)])
		a.p=shelf.p+Vector2([0.,1.2,-1.2,0.][i],.8 if i==0 else 1.95)
	var m=g.squad[0]
	var b=g.squad[1]
	m.stuff=["버스 구급상자","버스 차고 열쇠","사이펀 호스","통조림","정비 부품","물병"]
	m.looted={"parts":"정비 부품"}
	b.stuff.fill("")
	g.squad[2].stuff.fill("물병")
	shelf.contents=[null,null,null,null,null,"물병"]
	g.level.props.reveal(shelf)
	g.open_search(shelf)
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	await frame(3)
	await click_at(g.ui.cargo_rect(4).get_center())
	await snap("52_transfer")
	await click_at(g.ui.carrier_rect(2).get_center())
	check(m.stuff[4]=="정비 부품" and g.ui.item_idx==4,"full recipient refused without losing selection")
	press(KEY_F2)
	check(m.stuff[4]=="" and b.looted.has("parts") and not m.looted.has("parts") and g.viewed==0,"F2 gives objective and keeps source open")
	await click_at(Vector2(345,715))
	check(m.stuff[4]=="물병" and shelf.used,"take water into freed slot")
	await snap("53_after")
	await click_at(g.ui.cargo_rect(3).get_center(),g.ui.carrier_rect(1).get_center())
	check(b.stuff.has("통조림") and m.stuff[3]=="","drag inventory to teammate")
	m.stuff[3]="#shotgun"
	m.packs.shotgun=6
	await click_at(g.ui.cargo_rect(3).get_center())
	press(KEY_F2)
	press(KEY_2)
	press(KEY_ENTER)
	check(b.rounds("shotgun")==2 and m.rounds("shotgun")==4,"split rounds from open search")
	shelf.contents[1]="붕대"
	shelf.used=false
	var nearby=b.p
	b.p+=Vector2(8,0)
	await click_at(Vector2(345,391),g.ui.carrier_rect(1).get_center())
	check(not b.stuff.has("붕대") and not shelf.used,"no remote shelf pickup")
	b.p=nearby
	await click_at(Vector2(345,391),g.ui.carrier_rect(1).get_center())
	check(b.stuff.has("붕대") and shelf.used and g.viewed==0,"drag directly from shelf without changing carrier")
	g.close_search()
	shelf.display.queue_free()
	shelf.display=null
	shelf.contents=null
	shelf.used=false
	for i in 4:
		var a=g.squad[i]
		a.stuff=old[i][0]
		a.p=old[i][1]
		a.looted=old[i][2]
		a.packs=old[i][3]
		a.guns=old[i][4]

func tutorial_checks():
	g.completed=false
	g.mount_change()
	g.lead=0
	var m=g.active()
	await check_shelf_ammo()
	await handoff_checks()
	var box=g.level.stations[6]
	g.note_time=0.
	var walkers=g.swarm.units
	check(walkers.size()==28 and walkers.all(func(z):return z.home.y< -1.) and walkers.filter(func(z):return z.home.x< -6. and z.home.y> -20. and z.home.y< -12.).size()==2 and walkers.filter(func(z):return abs(z.home.x)<6 and z.home.y> -29. and z.home.y< -12.).size()==1,"two in staff room and one in corridor")
	check(walkers.filter(func(z):return z.home.y> -11.).size()==5 and walkers.filter(func(z):return z.home.y< -29 and z.home.y> -46).size()==5 and walkers.filter(func(z):return z.home.y< -54 and z.home.y> -99).size()==6 and walkers.filter(func(z):return z.home.y< -99).size()==9,"hall counts 5 5 6")
	check(g.level.clear(Vector2(2.5,-18),.32) and g.level.clear(Vector2(6,-36),.32),"existing station passage and concourse clear")
	check(7-g.level.END_Z==212 and walkers.all(func(z):return g.level.clear(z.home,.25)),"double length and all spawn points clear")
	var counts=[0,0,0,0]
	var rates={"drawer":[0,0],"shelf":[0,0],"chest":[0,0]}
	var same=false
	var different=false
	var valid=true
	for b in g.level.stations:
		valid=valid and g.level.clear(b.p,.32)
		for j in 250:
			var result=g.crates.roll(b)
			var n=b.capacity-result.count(null)
			valid=valid and result.size()==b.capacity and n<=3
			if g.crates.OBJECTIVES.has(b.id):
				valid=valid and result.has(g.crates.OBJECTIVES[b.id])
				continue
			counts[n]+=1
			rates[b.kind][0]+=int(n>0)
			rates[b.kind][1]+=1
			var seen={}
			for item in result:
				if item==null:continue
				var id=item.kind if item is Dictionary else item
				if seen.has(id):same=true
				seen[id]=true
			if seen.size()>1:different=true
	print("LOOT draws [0,1,2,3] ",counts)
	for kind in rates:
		var fraction=float(rates[kind][0])/rates[kind][1]
		print("FOUND ",kind," ",fraction)
		check(absf(fraction-{"drawer":.275,"chest":.35,"shelf":.32}[kind])<.045,"half find rate "+kind)
	check(valid and counts.min()>0 and counts[1]>counts[2] and same and different,"sparse random loot and objective guarantee")
	random_ammo_checks()
	for a in g.squad:
		a.p=box.p+Vector2(0,.25)
		a.stuff.fill("물병")
		a.dir=Vector2.UP
	m.p=box.p+Vector2(0,.7)
	g.interact()
	g.interact()
	check(box.contents==null and g.busy==0.,"cancel leaves box unopened")
	g.crates.rng.seed=90
	g.interact()
	g.work(5.)
	check(box.contents!=null and g.opened==box,"completed interaction reveals loot")
	var first=box.contents.duplicate(true)
	press(KEY_E)
	g.interact()
	check(box.contents==first and g.busy==0.,"reopen without reroll")
	g.close_search()
	var other=g.level.stations[4]
	for a in g.squad:a.p=other.p+Vector2(.25,.65)
	m.stuff[0]=""
	other.contents=["물병","통조림","붕대"]
	g.open_search(other)
	press(KEY_SPACE)
	check(m.stuff[0]=="물병" and other.contents==[null,"통조림","붕대"] and not other.used,"partial pickup")
	g.ui.grab(1)
	check(other.contents==[null,"통조림","붕대"],"no reroll on full")
	m.stuff[1]=""
	m.stuff[2]=""
	if rendered:
		await frame(3)
		await click_at(Vector2(345,474))
	else:g.ui.grab(2)
	check(other.contents==[null,"통조림",null] and m.stuff[1]=="붕대","selected slot only")
	g.squad[1].stuff[0]=""
	press(KEY_2)
	press(KEY_SPACE)
	check(other.used and g.squad[1].stuff[0]=="통조림","send remaining loot to second member")
	press(KEY_ESCAPE)
	check(g.opened.is_empty(),"leave search panel")
	m.p=g.level.stations[10].p
	g.interact()
	g.work(4.)
	grab_objective("key")
	check(g.has_key,"keyring works without consuming slots")
	m.p=Vector2(5,-14)
	g.interact()
	check(g.level.doors[1].open,"retrieved key opens infirmary")
	for b in g.level.stations:
		m.p=b.p
		m.flashlight=true
		m.dir=Vector2.UP
		check(g.near()==b and g.level.toward(Vector2(0,-5),b.p)!=Vector2.ZERO,"reachable furniture "+b.id)
	m.p=Vector2(8,-22.9)
	m.dir=Vector2.UP
	g.note_time=0.
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	await snap("29_staff")
	m.p=Vector2(-4.9,-14)
	m.dir=Vector2.LEFT
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	await snap("30_workshop")
	for j in [12,6,8]:
		var b=g.level.stations[j]
		m.p=b.p+Vector2(0,.69)
		m.dir=Vector2.UP
		for i in range(1,4):g.squad[i].p=m.p+Vector2(2*i,2)
		m.stuff=["붕대","단백질 바","물병","","",""]
		g.camera_step(1.)
		for a in g.squad:a.draw(g.level,a==m,.016,false)
		if j==12:await snap("24_explore")
		m.p=b.p+Vector2(0,.59)
		m.dir=Vector2.UP
		g.interact()
		if g.busy>0:g.work(5.)
		check(g.opened==b,"reach "+b.kind)
		if rendered:await g.get_tree().create_timer(.33).timeout
		await snap("25_"+b.kind)
		press(KEY_E)
		check(g.opened.is_empty(),"close "+b.kind)

	for slot in [0,1]:
		m.equip(slot)
		m.gun().mags=[0,5]
		m.reloading=-1.
		m.cooldown=0.
		g.fired=true
		var clicks=g.feedback.clicks
		g.handle_trigger(m)
		check(g.feedback.clicks==clicks+1 and m.gun().mags==[0,5],"empty click slot "+str(slot))
		var timer=m.reloading
		check(timer>0.,"empty press starts reload "+str(slot))
		g.fired=true
		g.handle_trigger(m)
		check(g.feedback.clicks==clicks+1 and m.reloading==timer,"silent reload "+str(slot))
		m.tick(timer+.01)
		check(m.gun().mags==[5,0] and not g.fired,"auto reload completes without extra shot "+str(slot))
	m.reloading=-1.
	m.auto=true
	m.gun().mags=[0]
	g.holding=true
	g.handle_trigger(m)
	var previous=g.feedback.clicks
	g.empty_wait=0.
	g.handle_trigger(m)
	g.handle_trigger(m)
	check(g.feedback.clicks==previous+1 and g.note.contains("소진"),"held click throttled")
	g.holding=false
	m.gun().mags=[30]
	m.v=Vector2.DOWN*1.2
	m.update_spread(.4)
	var moving=m.spread
	m.v=Vector2.ZERO
	m.update_spread(.4)
	check(moving>.12 and m.spread==0.,"backward spread recovers")
	var base=Vector2(0,-64)
	for i in 4:
		var a=g.squad[i]
		a.p=base+Vector2(.13*i,.08*i)
		a.v=Vector2.ZERO
		a.hp=int(a.row.hp)
		a.focus=null
		a.check=0.
		a.cooldown=0.
		a.reloading=-1.
		a.dir=Vector2.UP
		a.fired=0
		a.gun().fault=0.
		a.post=""
	for t in 12:g.formation.separate(g)
	check(spacing()>=1.499 and m.p==base,"spread out without displacing player")
	for i in 4:
		g.squad[i].p=base+[Vector2.ZERO,Vector2(-2,0),Vector2(2,0),Vector2(0,2)][i]
	# This simulated approach now enters the expanded platform blackout.
	g.update_lamps()
	check(g.squad.all(func(a):return a.flashlight),"squad illuminated before perception")
	for z in g.swarm.units:z.hp=0
	var enemy=g.swarm.units[0]
	enemy.p=base+Vector2(0,-3)
	enemy.hp=100
	enemy.target=0
	enemy.state="chase"
	enemy.claimed_by=-1
	m.engaged=0.
	var dt=1./60.
	next_fault_draw(8)
	var start=g.squad[1].p
	var minimum=INF
	for t in 25:
		g.elapsed+=dt
		for j in range(1,4):
			g.squad[j].tick(dt)
			g.follow(j,g.squad[j],dt)
		g.formation.separate(g)
		minimum=minf(minimum,spacing())
	check(g.squad[1].fired+g.squad[2].fired+g.squad[3].fired==1,"single responder per threat")
	check(g.squad[1].p.distance_to(enemy.p)>start.distance_to(enemy.p)+.25 and g.squad[2].p.x>2. and m.p==base and minimum>=1.499,"independent retreat and spacing")
	var owner=enemy.claimed_by
	if owner>=0:g.squad[owner].reloading=1.
	check(owner>0 and not g.assigned_elsewhere(enemy,0),"handoff during reload")
	g.claim(enemy,0)
	check(g.assigned_elsewhere(enemy,1) and g.assigned_elsewhere(enemy,2),"respect player contact")
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	g.swarm.draw(0,enemy,0.)
	g.note_time=0.
	g.camera_step(1.)
	await snap("23_spacing")
	for i in 3:
		var z=g.swarm.units[i]
		z.p=base+Vector2((i-1)*2.7,-3.5)
		z.target=0
		z.hp=100
		z.claimed_by=-1
		z.state="chase"
	for i in range(1,4):
		var a=g.squad[i]
		a.p=base+[Vector2.ZERO,Vector2(-2,0),Vector2(2,0),Vector2(0,2)][i]
		a.fired=0
		a.dir=Vector2.UP
		a.cooldown=0.
		a.check=0.
		a.reloading=-1.
		a.spread=0.
		a.stride=0.
		# Isolate the existing allocation test from the independent fault roll.
		next_fault_draw(8)
		g.follow(i,a,dt)
	print("ALLOCATION ",g.squad.map(func(a):return [a.p,a.focus,a.fired,a.gun(),a.reloading])," units ",g.swarm.units.slice(0,3).map(func(a):return [a.hp,a.claimed_by]))
	var responders={}
	for i in 3:responders[g.swarm.units[i].claimed_by]=true
	check(responders.has(1) and responders.has(2) and responders.has(3),"divide three contacts")
	var npc=g.squad[1]
	var clip=npc.gun().mags[0]
	npc.cooldown=0.
	enemy.claimed_by=-1
	enemy.hp=100
	next_fault_draw(1)
	var prior_audio=g.feedback.emitted
	g.shoot(npc,0)
	check(g.feedback.emitted==prior_audio,"NPC fault stays silent")
	# This scenario moves actors without refreshing the camera's visibility mask.
	var tag_visible=npc.tag.visible
	npc.tag.hide()
	check(not g.ui.fault_speaker(npc),"hidden NPC does not reveal a fault bubble")
	npc.tag.show()
	check(g.ui.fault_speaker(npc),"visible NPC keeps the fault bubble")
	npc.tag.visible=tag_visible
	check(npc.gun().fault==2. and npc.gun().mags[0]==clip and enemy.claimed_by==-1,"NPC fault leaves target free")
	npc.tick(2.1)
	for z in g.swarm.units:z.hp=0
	enemy.p=base+Vector2.UP*9.
	enemy.target=0
	enemy.hp=100000
	m.dir=Vector2.UP
	m.gun().mags=[300]
	var hits=[]
	for moving_state in [false,true]:
		m.v=Vector2.DOWN*1.16 if moving_state else Vector2.ZERO
		m.update_spread(.4)
		var before_hp=enemy.hp
		for n in 100:
			if m.gun().fault>0.:m.tick(2.01)
			m.cooldown=0.
			g.shoot(m,0)
		hits.append(before_hp-enemy.hp)
	print("STATIONARY vs MOVING ",hits)
	check(hits[0]>0 and hits[1]<hits[0]*.65,"moving spread affects hits")

func squad_controls():
	var contrast=g.ui.high_contrast
	for k in [KEY_F2,KEY_F3,KEY_F4,KEY_F1]:
		press(k)
		var seat=k-KEY_F1
		check(g.lead==seat and g.active().hotkey=="F%d"%(seat+1) and g.active().tag.text.contains(g.active().hotkey),"control "+str(seat+1))
	check(not g.ui.help_open and g.ui.high_contrast==contrast,"direct keys do not change UI settings")
	var a=g.squad[1]
	var c=g.squad[0]
	check(a.num==7 and is_equal_approx(a.run_speed(),3.45) and is_equal_approx(a.run_speed()/c.run_speed(),.75),"Arthur 75 percent run")
	check(g.squad.all(func(person):return ceili(person.hunger)==60),"all start hunger 60")
	var hunger=c.hunger
	var water=c.water
	var saved=c.stuff.duplicate()
	var day=c.DAY_SECONDS
	c.tick_survival(day*.1)
	check(is_equal_approx(c.hunger,hunger-5.) and is_equal_approx(c.water,water-10.),"daily consumption")
	var index=c.stuff.find("기념품점 초콜릿")
	g.use_supply(c,index)
	check(is_equal_approx(c.hunger,hunger+10.) and ceili(a.hunger)==60,"food only affects eater")
	c.hunger=99.
	c.stuff[index]="통조림"
	g.use_supply(c,index)
	check(c.hunger==100.,"food capped")
	c.hunger=hunger
	c.water=water
	c.stuff=saved
	g.note_time=0.

func survival_checks():
	var m=g.active()
	var day=m.DAY_SECONDS
	var hp=m.hp
	var food=m.hunger
	var water=m.water
	var saved=m.stuff.duplicate()
	var count=[0,0,0]
	for i in 100:
		for j in 100:
			m.stop_bleeding()
			m.cure()
			m.apply_exposure(i,j)
			if m.bleeding:count[0]+=1
			if m.infected:count[1]+=1
			if m.infected and m.bleeding:count[2]+=1
	check(count==[1000,700,70],"independent exposure thresholds 10% 7%")
	var state=g.wound_rng.state
	for seed_id in 5000:
		g.wound_rng.seed=seed_id
		if g.wound_rng.randi_range(0,99)<10 and g.wound_rng.randi_range(0,99)<7:
			g.wound_rng.seed=seed_id
			break
	g.hurt(m)
	check(m.bleeding and m.infected and m.hp==hp-12,"zombie hit can cause both ailments together")
	await snap("41_hit")
	g.wound_rng.state=state
	m.hp=hp
	m.shield=0.
	m.voice_wait=0.
	m.tick_survival(19.9)
	check(m.hp==hp and m.bleeding and m.infected,"no early bleed")
	m.apply_exposure(0,0)
	m.tick_survival(.1)
	check(m.hp==hp-1,"repeat hit keeps next 20s tick")
	m.tick_survival(40.)
	check(m.hp==hp-3 and m.recovery==0.,"multiple bleed ticks block recovery")
	check(m.STATS.all(func(k):return is_equal_approx(m.stat(k),(m.row[k]+m.gear_stat(k))*.8)),"eight effective stats reduced once")
	m.stuff=["붕대","항생제 2","물병","배달 도시락","통조림","진통제 4"]
	m.hunger=0.
	m.water=0.
	m.tick_survival(10.)
	check(m.stat("strength")==m.row.strength*.8-5. and m.walk_factor()==.7 and is_equal_approx(m.run_speed(),2.3),"hunger and thirst impairments")
	g.note_time=0.
	if rendered:
		await snap("36_vitals")
		press(KEY_TAB)
		await frame()
		await click_at(Vector2(520,274))
		await click_at(g.ui.slot_rect(1).get_center())
		await snap("37_health")
		await click_at(Vector2(1700,614))
		check(not m.infected and m.antibiotics==1 and m.bleeding,"mouse cures infection alone")
		await click_at(Vector2(610,945))
		press(KEY_TAB)
	else:
		g.use_supply(m,1)
		g.bandage(0)
	check(not m.bleeding and m.bleed_elapsed==0. and m.hp==hp and m.bandages==0,"bandage stops bleeding")
	g.use_supply(m,1)
	check(m.antibiotics==1 and m.stuff[5]=="진통제 4","preserve mixed medicine and avoid waste")
	g.use_supply(m,2)
	check(m.water==50. and m.hunger==0. and m.dehydration==0. and m.walk_factor()==1.,"drink cancels thirst alone")
	g.use_supply(m,3)
	check(m.hunger==30. and m.starvation==0. and m.stat("strength")==m.row.strength,"food restores strength")
	m.apply_exposure(99,0)
	m.tick_survival(100.)
	m.apply_exposure(99,0)
	check(m.recovery==0.,"reinfection resets recovery")
	m.tick_survival(20.)
	m.apply_exposure(0,99)
	check(m.recovery==0.,"new bleeding resets recovery")
	m.stop_bleeding()
	m.hunger=1.
	m.tick_survival(30.)
	check(m.recovery==0.,"starving resets recovery")
	m.eat(70)
	m.drink(100)
	m.tick_survival(day-1.)
	check(m.infected and m.hp==hp,"still infected before full day")
	m.tick_survival(1.)
	check(not m.infected and m.stat("strength")==m.row.strength,"full day recovery")
	m.water=1.
	m.tick_survival(day*.51-.1)
	check(m.hp>0 and m.water==0.,"alive until half day dry")
	m.tick_survival(.1)
	check(m.hp==0,"half day dehydration death")
	m.hp=hp
	m.drink(100.)
	m.eat(1.)
	m.tick_survival(day*.5)
	m.drink(100.)
	m.tick_survival(day*.52-.1)
	check(m.hp>0 and m.hunger==0.,"alive until one day unfed")
	m.tick_survival(.1)
	check(m.hp==0,"one full day starving death")
	m.hp=hp
	m.starvation=0.
	m.hunger=food
	m.water=water
	m.stuff=saved
	m.blink=0.
	g.note_time=0.
	var buddy=g.squad[1]
	var ally_hp=buddy.hp
	var ally_food=buddy.hunger
	var ally_water=buddy.water
	var driver=g.driver
	buddy.water=0.
	check(is_equal_approx(buddy.run_speed(),3.45*.5),"thirst applies to Arthur base speed")
	buddy.dehydration=buddy.DRY_LIMIT-.5
	g.advance_health(buddy,.5)
	check(buddy.hp==0 and buddy.down==0. and g.driver!=1,"permanent thirst death replaces driver")
	buddy.dehydration=0.
	buddy.hp=1
	buddy.water=ally_water
	buddy.apply_exposure(0,99)
	g.advance_health(buddy,20.)
	check(buddy.hp==0 and buddy.down>0. and buddy.bleeding,"blood loss enters ordinary down state")
	buddy.stop_bleeding()
	buddy.hp=ally_hp
	buddy.down=0.
	buddy.hunger=ally_food
	buddy.water=ally_water
	buddy.blink=0.
	buddy.morale_loss=0.
	g.driver=driver
	g.note_time=0.

func prepare_die(ev,face):
	for n in 1000:
		ev.roller.seed=n
		if ev.roller.randi_range(1,10)==face:
			ev.roller.seed=n
			return

func finish_roll(ev):
	prepare_die(ev,10)
	ev.roll(g)
	ev.animate(g,.8)
	ev.animate(g,.9)
	ev.animate(g,2.1)

func check_beam_pixels():
	# Change only one physical light at a time. Leave the visibility mask and lens intact.
	await frame(5)
	await RenderingServer.frame_post_draw
	var base=g.get_viewport().get_texture().get_image()
	for j in range(1,4):
		var member=g.squad[j]
		var lens=member.rig.gear[member.mode].lens
		check(lens.is_visible_in_tree() and member.flash.global_position.distance_to(lens.global_position)<.025,"animated light origin "+str(j))
		var energy=member.flash.light_energy
		member.flash.light_energy=0.
		await frame(4)
		await RenderingServer.frame_post_draw
		var off=g.get_viewport().get_texture().get_image()
		member.flash.light_energy=energy
		var brighter=0
		for y in range(80,base.get_height()*2/3,3):
			for x in range(base.get_width()/4,base.get_width()*3/4,3):
				if base.get_pixel(x,y).get_luminance()-off.get_pixel(x,y).get_luminance()>.035:brighter+=1
		check(brighter>50,"physical beam "+str(j)+" lit samples "+str(brighter))
		await frame(3)

func blackout_checks():
	var m=g.active()
	m.gun().fault=0.
	g.note_time=0.
	for a in g.squad:
		a.p=Vector2(0,-140)
		a.dir=Vector2.UP
	g.update_lamps()
	if g.team_light:press(KEY_F)
	m.p=Vector2(0,-72)
	g.update_lamps()
	press(KEY_F)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	m.draw(g.level,true,.016,false)
	g.camera_step(1.)
	check(not g.visible_from(m,m.p+Vector2(0,-4)),"power cut without torch")
	var mate=g.squad[1]
	mate.p=m.p+Vector2(0,2)
	mate.dir=m.dir
	mate.draw(g.level,false,.016,false)
	var target={p=m.p+Vector2(0,-4),target=0}
	check(not g.sees_threat(mate,target),"companion cannot auto-target through blackout")
	check(is_equal_approx(g.vision.shader_mat.get_shader_parameter("darkness_amount"),.97),"blackout shader configured at 97 percent")
	g.markers.set_process(false)
	g.markers.refresh(g.cam.unproject_position(g.level.world(m.p+Vector2(-1.,-5.))))
	await frame(10)
	await snap("44_blackout")
	press(KEY_F)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	g.camera_step(1.)
	check(g.visible_from(m,m.p+Vector2(0,-4)) and not g.visible_from(m,m.p+Vector2(3,-3)),"torch reveals only lit cone")
	check(g.sees_threat(mate,target),"companion sees illuminated threat")
	var edge=4.*tan(deg_to_rad(26.))*.7
	check(g.level.lights_point(m,m.p+Vector2(edge-.01,-4)) and not g.level.lights_point(m,m.p+Vector2(edge+.01,-4)),"torch detection width 70 percent at 4m")
	check(g.level.BEAM_RANGE==12. and g.squad.all(func(a):return is_equal_approx(tan(deg_to_rad(a.flash.spot_angle))/tan(deg_to_rad(44.)),.70)),"all four spill widths 70 percent, range unchanged")
	await snap("45_beam")
	g.markers.set_process(true)
	for a in g.squad:a.p.y=-140.
	g.update_lamps()
	check(not g.team_light,"leave band with previous manual state")
	m.p.y=-146.
	g.update_lamps()
	check(g.lights_auto and g.squad.all(func(a):return a.flashlight),"switch all on 3m before dark boundary")

	var before=g.squad.map(func(a):return [a.p,a.dir,a.hp])
	var point=Vector2(2.9,-155.3)
	g.note_time=0.
	m.gun().fault=0.
	for j in 4:
		var a=g.squad[j]
		a.p=[Vector2(0,-151.2),Vector2(1.6,-153.5),Vector2(-1.6,-153.5),Vector2(0,-154.8)][j]
		a.dir=[Vector2.UP,a.p.direction_to(point),Vector2(-.55,-.84).normalized(),Vector2.UP][j]
	g.update_lamps()
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	g.camera_step(1.)
	check(g.lights_auto and g.squad.all(func(a):return a.flashlight and a.flash.visible) and g.vision.beam_count==3,"first member in dark switches on four beams")
	check(not g.level.lights_point(m,point) and g.visible_from(m,point),"ally beam reveals within player sight")
	await snap("54_lights")
	if rendered:await check_laser()
	if rendered:await check_beam_pixels()
	press(KEY_F)
	g.update_lamps()
	check(g.squad.all(func(a):return not a.flashlight) and not g.visible_from(m,point),"group off persists in blackout")
	press(KEY_F)
	g.squad[2].hp=0
	g.update_lamps()
	check(not g.squad[2].flashlight and m.flashlight,"incapacitated does not emit")
	for a in g.squad:a.p.y=-140.
	g.update_lamps()
	check(not g.lights_auto and g.squad.all(func(a):return not a.flashlight),"restore on exit")
	press(KEY_F)
	press(KEY_F2)
	g.update_lamps()
	check(g.active()==mate and g.squad.all(func(a):return a.hp<=0 or a.flashlight),"switching active character preserves all lights")
	press(KEY_F1)
	m.p.y=-155.
	g.update_lamps()
	m.p.y=-140.
	g.update_lamps()
	check(m.flashlight and mate.flashlight,"manual team light restored")
	press(KEY_F)
	for j in 4:
		var a=g.squad[j]
		a.p=before[j][0]
		a.dir=before[j][1]
		a.hp=before[j][2]
		a.flashlight=false
		a.draw(g.level,a==m,.016,false)

func contact_checks():
	var ev=g.events
	var m=g.active()
	m.stuff=["배달 도시락","장갑","초콜릿","커피","붕대","정비 부품"]
	m.gun().mags=[10]
	g.busy=0.
	m.p=Vector2(0,-4)
	ev.update(g,.01)
	press(KEY_G)
	check(not ev.opened,"cannot meet across ticket hall")
	var door=g.level.shelters.ticket
	m.p=door.outside-Vector2(.58,0.)
	m.dir=Vector2.RIGHT
	m.draw(g.level,true,.016,false)
	g.camera_step(1.)
	check(g.level.clear(m.p,.3) and not g.level.line(m.p,door.inside),"physical shelter locked")
	var trial=preload("res://scripts/run_events.gd").new()
	trial.begin(g.roster,g.team)
	trial.meet(g)
	for i in 3:
		prepare_die(trial,1)
		trial.roll(g)
		trial.animate(g,.8)
	trial.close()
	trial.meet(g)
	check(trial.visits.ticket.tries==2 and not door.open and not trial.trading(),"two refusals persist across re-entry")
	trial.close()
	ev.update(g,.01)
	await snap("41_door")
	press(KEY_E)
	check(ev.opened and ev.zone=="ticket" and ev.stage=="talk","E at ticket shelter")
	if not ev.opened:return
	var v=ev.visits.ticket
	var want=v.want
	var saved=[]
	for member in g.squad:
		saved.append(member.stuff)
		member.stuff=[""]
	var base=ev.options(g)
	g.squad[1].stuff[0]=want
	var bonus=ev.options(g)
	check(base.skill==3 and base.speech==65 and base.chance==30 and bonus.chance==50,"best speech and shared item bonus")
	ev.recruit(g)
	check(ev.reserve_member==null and not ev.trading(),"no trade or recruit behind locked door")
	prepare_die(ev,1)
	await snap("42_talk")
	if rendered:await click_at(Vector2(1100,805))
	else:ev.roll(g)
	ev.roll(g)
	ev.animate(g,.8)
	check(v.tries==1 and not door.open and g.squad[1].stuff[0]==want,"failed roll consumes one attempt and no item")
	for i in 4:g.squad[i].stuff=saved[i]
	press(KEY_ESCAPE)
	press(KEY_G)
	check(v.want==want and v.tries==1 and ev.stage=="talk","reopening retains item and attempts")
	prepare_die(ev,10)
	if rendered:
		await frame(3)
		await click_at(Vector2(1100,805))
		g.tests=false
		await g.get_tree().create_timer(.76).timeout
		g.tests=true
	else:
		ev.roll(g)
		ev.animate(g,.8)
	check(ev.stage=="success","D10 success timer")
	await snap("42_success")
	ev.animate(g,1.)
	await g.get_tree().create_timer(.34).timeout
	ev.animate(g,1.68)
	check(door.open and g.level.line(m.p,door.inside) and g.vision.revision==g.level.revision and ev.stage=="exit" and not ev.trading(),"door opens before trade")
	await snap("43_emerge")
	ev.animate(g,1.)
	check(ev.trading() and v.tries==2 and v.at.x<door.p.x,"trade only after exit")
	if not ev.opened:return
	var other=ev.speaker.id
	ev.toggle(1,true)
	ev.toggle(0,false)
	ev.barter(g)
	check(ev.quote(g)[1]==13 and ev.quote(g)[0]==7 and m.stuff[1]=="장갑" and ev.markets.ticket[0]=="물병","reject underpayment without changes")
	ev.select(0)
	if rendered:
		await frame(3)
		await click_at(Vector2(222,486))
		await click_at(Vector2(1082,486))
		await snap("38_trade")
		await click_at(Vector2(1560,912))
	else:
		ev.toggle(0,true)
		ev.toggle(0,false)
		ev.barter(g)
	check(ev.markets.ticket[0]=="" and m.stuff[0]=="물병" and not m.stuff.has("배달 도시락"),"barter at 130 percent in full bag")
	check(ev.price("정비 부품")==0 and ev.price("#rifle")==0,"mission and reserved supplies excluded")
	press(KEY_ESCAPE)
	ev.update(g,.01)
	press(KEY_G)
	check(ev.speaker.id==other and ev.met.size()==1 and ev.markets.ticket[0]=="","reopen same survivor and stock")
	if rendered:
		await frame(3)
		await click_at(Vector2(1560,204))
	else:ev.recruit(g)
	check(ev.reserve_member!=null and ev.headcount(g)==5 and g.squad.size()==4,"fifth recruit stays in reserve")
	if ev.reserve_member==null:return
	press(KEY_ESCAPE)
	g.feed_reserve(m,3)
	check(m.stuff[3]=="커피" and ev.reserve_member.water==60.,"no remote reserve feeding")
	m.p=g.tank_pos+Vector2(2.6,-1.)
	g.feed_reserve(m,3)
	check(m.stuff[3]=="" and ev.reserve_member.water==85.,"hand one drink to reserve at tank")
	m.p=g.level.shelters.hall_radio.outside
	m.dir=Vector2.LEFT
	m.flashlight=false
	ev.update(g,.01)
	check(not ev.available(),"dark shelter requires light")
	m.flashlight=true
	ev.update(g,.01)
	press(KEY_G)
	prepare_die(ev,10)
	ev.roll(g)
	ev.animate(g,.8)
	ev.animate(g,1.)
	await g.get_tree().create_timer(.32).timeout
	ev.animate(g,1.58)
	check(g.visible_from(m,ev.visits.hall_radio.at) and ev.visits.hall_radio.at.x>ev.visits.hall_radio.door.p.x,"flashlight follows emerging survivor")
	await snap("46_exit_dark")
	ev.animate(g,.5)
	check(ev.trading() and ev.zone=="hall_radio","second shelter accessible")
	ev.recruit(g)
	check(ev.speaker.id!=other and ev.reserve_member.row.id==other and ev.headcount(g)==5,"full squad cannot replace or recruit")
	await snap("39_full")
	press(KEY_ESCAPE)
	var owned=m.worn.duplicate()
	m.morale_loss=m.row.morale+m.gear_stat("morale")-11.
	m.cure()
	check(not ev.eligible(m,0),"morale above 10 never leaves")
	m.morale_loss+=1.
	check(ev.eligible(m,9) and not ev.eligible(m,10),"low morale threshold inclusive, ten percent")
	m.p=g.level.shelters.platform.outside
	m.dir=Vector2.LEFT
	m.flashlight=true
	ev.update(g,.01)
	for n in 1000:
		ev.rng.seed=n
		if ev.rng.randi_range(0,99)<10:
			ev.rng.seed=n
			break
	press(KEY_G)
	finish_roll(ev)
	check(ev.trading() and ev.zone=="platform","platform shelter accessible")
	check(ev.departures.size()==1 and g.active().row.id==other and ev.headcount(g)==4 and ev.reserve_member==null,"departure promotes waiting member")
	if not ev.departures.is_empty():
		var gone=ev.departures[0]
		check(gone.id==m.row.id and gone.items[0]=="물병" and gone.gear==owned and not gone.guns.is_empty(),"departure carries belongings")
	await snap("40_farewell")
	press(KEY_ESCAPE)
	press(KEY_G)
	check(ev.departures.size()==1 and ev.met.size()==3,"no second departure check on reentry")
	press(KEY_ESCAPE)

func random_ammo_checks():
	# Force repeated ammo in a private loot table. Exercise the whole search path
	# without changing the live RNG, the first-search bonus or the actual map.
	var trial=preload("res://scripts/crates.gd").new()
	trial.rng.seed=28314
	trial.rare_enabled=false
	trial.first_search=false
	trial.settings.ordinary_rate=1.
	trial.settings.pools.general={"탄약":1}
	trial.settings.furniture.shelf={count_weights=[0,0,1],empty_percent=0,repeat_percent=100}
	var shelf={kind="shelf",capacity=6,id="test",theme="general"}
	var counts={"pistol":0,"rifle":0,"shotgun":0}
	var shell_sizes={}
	var mixed=false
	var valid=true
	for i in 4000:
		var first=""
		for stack in trial.search(shelf):
			if stack==null:continue
			var limits=trial.settings.rounds[stack.kind]
			valid=valid and stack.n>=limits[0] and stack.n<=limits[1]
			counts[stack.kind]+=1
			if stack.kind=="shotgun":shell_sizes[stack.n]=true
			if first=="":first=stack.kind
			elif first!=stack.kind:mixed=true
	print("AMMO 12000 ",counts)
	check(shell_sizes.size()==4 and [2,3,4,5].all(func(n):return shell_sizes.has(n)),"shotgun stacks 2 to 5 only")
	check(valid and mixed,"ammo can vary per stack within the same shelf and respects quantity limits")
	check(counts.values().all(func(n):return abs(n-4000)<300),"equal random ammo weights without a character")

func next_fault_draw(number):
	for n in 5000:
		g.fault_rng.seed=n
		if g.fault_rng.randi_range(1,100)==number:
			g.fault_rng.seed=n
			return
	check(false,"seed found")

func fault_check(m):
	check(g.squad.all(func(person):return person.guns.all(func(item):return item.is_empty() or item.worn)),"all starting gear worn")
	next_fault_draw(7)
	var before=m.gun().mags[0]
	var emitted=g.feedback.emitted
	var shots=m.fired
	g.shoot(m,-1)
	check(m.gun().fault==2. and m.gun().mags[0]==before and g.feedback.emitted==emitted and m.fired==shots and g.bonus==0.,"silent player fault without consumption")
	var state=g.fault_rng.state
	for j in 20:g.shoot(m,-1)
	check(g.fault_rng.state==state and g.feedback.emitted==emitted and not m.start_reload(),"fault suppresses extra events")
	m.draw(g.level,true,.016,false)
	await snap("48_fault")
	check(g.ui.fault_speaker(m) and not m.tag.text.contains("고장"),"fault callout belongs to the speaker above their name")
	m.tick(1.95)
	check(m.gun().fault>0. and m.guns[0].fault==0.,"per item timer")
	m.tick(.06)
	check(m.gun().fault==0.,"fault clears after two seconds")
	check(not g.ui.fault_speaker(m),"fault bubble expires with item timer")
	next_fault_draw(8)

func check_laser():
	var fx=g.markers
	var prior=g.aim
	g.aim=true
	var m=g.active()
	var vp=g.get_viewport()
	var pos=g.cam.unproject_position(g.level.world(m.p+Vector2(.22,-5.6)))
	fx.set_process(false)
	fx.refresh(pos)
	await frame(14)
	await RenderingServer.frame_post_draw
	var origin=fx.origins[g.lead]
	var end=fx.contacts[g.lead]
	var item=m.rig.gear[m.mode]
	check(fx.dots[g.lead].is_visible_in_tree() and item.emitter.is_visible_in_tree() and origin.distance_to(item.emitter.global_position)<.001,"beam starts at animated emitter")
	check(fx.beams[g.lead].global_position.distance_to(origin.lerp(end,.5))<.001,"beam spans scene")
	check(absf(end.y-g.level.height(Vector2(end.x,end.z)))<.07,"marker reaches actual floor")
	await snap("63_laser")
	var first=vp.get_texture().get_image()
	var center=Vector2i(g.cam.unproject_position(end)*Vector2(first.get_size())/vp.get_visible_rect().size)
	if not Rect2i(Vector2i.ZERO,first.get_size()).grow(-11).has_point(center):
		check(false,"laser inside test frame")
		g.aim=prior
		fx.set_process(true)
		return
	await g.get_tree().create_timer(.22).timeout
	await RenderingServer.frame_post_draw
	var next=vp.get_texture().get_image()
	var red=0
	var moving=0
	for x in range(-10,11):
		for y in range(-10,11):
			var px=center+Vector2i(x,y)
			var c=first.get_pixelv(px)
			if c.r>c.g+.21:
				red+=1
				if absf(c.g-next.get_pixelv(px).g)>.005 or absf(c.r-next.get_pixelv(px).r)>.005:moving+=1
	print("MARKER ",origin," -> ",end," pixels ",center," red ",red," noise ",moving)
	check(red>8 and moving>1,"red speckle on lit floor")
	g.aim=prior
	fx.set_process(true)

func marker_checks():
	var fx=g.markers
	check(g.mounted and not g.inventory and not fx.in_play(),"test starts inside vehicle")
	var a=Vector3(4,-2.97,-16.)
	var b=Vector3(8,-2.97,-16.)
	var wall=fx.surface(a,b)
	check(absf(wall.x-5.8)<.01,"first wall intercepts beam")
	# Start beyond the pillar occupying x=3.2..4.2 beside the door.
	a.x=4.75
	a.z=-13.95
	b.z=-13.95
	var door=g.level.doors[1].panel
	var old=door.position
	print("CLOSED ",fx.surface(a,b))
	check(absf(fx.surface(a,b).x-6.)<.2,"closed door intercepts beam")
	door.position.z=-2.07
	print("OPEN ",fx.surface(a,b))
	check(fx.surface(a,b).is_equal_approx(b),"sliding door clears marker")
	door.position=old
	check(g.squad.all(func(m):return m.rig.gear.all(func(item):return item.emitter.is_inside_tree())),"modules on all prop variants")

func click_melee():
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=Vector2(900,500)
	g.tests=false
	for down in [true,false]:
		e.pressed=down
		g.get_viewport().push_input(e,true)
	g.tests=true

func melee_checks():
	var m=g.active()
	var start=m.p
	var heading=m.dir
	var held=m.worn.duplicate()
	var ready=m.cooldown
	var n=g.kills
	var unit=g.swarm.units[0]
	var z=unit.duplicate(true)
	g.swarm.units[0]=z
	var awards={}
	var trial=preload("res://scripts/crates.gd").new()
	trial.rng.seed=578
	var valid=true
	var empty={kind="drawer",theme="general",capacity=3,id="empty"}
	trial.settings.ordinary_rate=0.
	check(trial.search(empty).count(null)==3 and trial.first_search,"empty drawers preserve first find")
	trial.settings.ordinary_rate=.5
	for j in 10000:
		var box=g.level.stations[3 if j%2==0 else 6]
		trial.first_search=true
		var loot=trial.search(box)
		if trial.first_search:
			valid=valid and loot.count(null)==loot.size()
			loot=trial.search({kind="chest",theme="general",id="parts",capacity=4})
			valid=valid and loot.has("정비 부품")
		var weapons=loot.filter(func(s):return s is String and s in m.Melee.HITS)
		valid=valid and not trial.first_search and weapons.size()<=1 and (box.id!="parts" or loot.has("정비 부품"))
		for weapon in weapons:awards[weapon]=awards.get(weapon,0)+1
		var second=trial.search(empty)
		valid=valid and not trial.first_search and second.all(func(s):return not (s is String and s in m.Melee.HITS))
	print("FIRST LOOT 10000 ",awards)
	check(valid and awards.size()==4 and awards.values().all(func(count):return count>425 and count<575),"one 20 percent first-search roll and objective retained")
	m.p=Vector2(0,-10.)
	m.dir=Vector2.UP
	m.cooldown=0.
	m.worn.erase("근접")
	press(KEY_3)
	check(not m.melee_selected,"empty melee slot keeps current selection")
	press(KEY_Q)
	check(m.swing_left==0.,"empty slot prevents strike")
	g.note_time=0.
	z.state="chase"
	z.face=Vector2.DOWN
	z.death=0.
	for key in ["쇠파이프","야구방망이","빠루","나이프"]:
		m.worn["근접"]=key
		var clip=m.gun().mags[0]
		press(KEY_3)
		m.draw(g.level,true,.016,false)
		g.markers.refresh(Vector2.ZERO)
		check(m.melee_selected and m.rig.swing_model.visible and m.rig.swing_key==key and not m.rig.gear[m.mode].visible and not g.markers.dots[g.lead].visible,"slot 3 holds "+key)
		var required={"쇠파이프":3,"야구방망이":4,"빠루":2,"나이프":3}[key]
		z.hp=100
		var interval=.5 if key=="나이프" else .6
		var reach=1.1 if key=="나이프" else 2.2
		z.p=m.p+m.dir*(reach+.01)
		check(m.Melee.target(g,m,key)<0,"outside reach "+key)
		z.p=m.p+m.dir*(reach-.05)
		var tally=true
		for j in required:
			if j==0:click_melee()
			else:press(KEY_Q)
			tally=tally and is_equal_approx(m.swing_left,interval)
			m.tick(interval*.1)
			m.Melee.advance(g,m,interval*.1)
			var prev=z.hp
			press(KEY_Q)
			tally=tally and m.swing_left<interval and prev==z.hp
			m.tick(interval*.25)
			m.Melee.advance(g,m,interval*.25)
			tally=tally and z.hp<prev and ((z.hp==0)==(j+1==required))
			m.draw(g.level,true,.016,false)
			if rendered and j==0 and key=="빠루":
				g.camera_step(1.)
				g.swarm.draw(0,z,0.)
				await snap("62_melee")
			m.tick(interval*.65+.000001)
			m.Melee.advance(g,m,interval*.65+.000001)
		check(tally and m.gun().mags[0]==clip and not g.fired and not g.holding,"click and quick hits, range and speed "+key)
		press(KEY_1 if m.mode==0 else KEY_2)
		m.draw(g.level,true,.016,false)
		g.markers.refresh(g.cam.unproject_position(g.level.world(m.p+m.dir*4.)))
		check(not m.melee_selected and m.rig.gear[m.mode].visible and m.rig.gear[m.mode].emitter.visible,"return from melee "+key)
	m.worn["근접"]="빠루"
	z.hp=100
	m.p=Vector2(5.4,-16)
	m.dir=Vector2.RIGHT
	z.p=Vector2(6.6,-16)
	check(m.Melee.target(g,m,"빠루")==-1,"solid wall blocks melee")
	g.swarm.units[0]=unit
	m.p=start
	m.dir=heading
	m.cooldown=ready
	m.worn=held
	g.kills=n
	g.last_shot=-1
	g.note_time=0.
	g.camera_step(1.)
	g.swarm.draw(0,unit,0.)
	m.draw(g.level,true,.016,false)

func right_mouse(pressed):
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_RIGHT
	event.pressed=pressed
	g.tests=false
	g.get_viewport().push_input(event,true)
	g.tests=true

func travel_checks():
	var m=g.active()
	var fx=g.markers
	fx.set_process(false)
	m.p=Vector2(4.8,11.)
	for actor in g.squad:actor.draw(g.level,actor==m,.016,false)
	g.camera_step(1.)
	var right=Vector2(g.cam.global_basis.x.x,g.cam.global_basis.x.z).normalized()
	var up=right.rotated(-PI/2.)
	var cursor=g.cam.unproject_position(g.level.world(m.p-right*4.))
	var other=g.cam.unproject_position(g.level.world(m.p+up*3.))
	for i in 8:
		var axis=Vector2.UP.rotated(i*PI/4.)
		var expected=right*axis.x-up*axis.y
		var free=g.steer(m,axis,cursor)
		var first_dir=m.dir
		var turned=g.steer(m,axis,other)
		right_mouse(true)
		var aimed=g.steer(m,axis,cursor)
		right_mouse(false)
		m.melee_selected=true
		var close=g.steer(m,axis,other)
		m.melee_selected=false
		check(first_dir.dot(-right)>.999 and free.is_equal_approx(expected) and free.is_equal_approx(turned) and free.is_equal_approx(aimed) and free.is_equal_approx(close),"screen heading fixed across mouse and modes "+str(i))
	var valid=true
	var start=m.p
	m.equip(1)
	for tick in 64:
		if tick==20:right_mouse(true)
		if tick==40:right_mouse(false)
		var mouse=g.cam.unproject_position(g.level.world(m.p-right*4.))
		var direction=g.steer(m,Vector2.UP,mouse)
		g.move_actor(m,direction*(1.428 if g.aim else 2.38),1./60.)
		m.draw(g.level,true,1./60.,false)
		g.camera_step(1.)
		fx.refresh(mouse)
		valid=valid and m.dir.dot(-right)>.999 and m.v.normalized().dot(up)>.999 and m.rig.stride_axis==Vector2.RIGHT
		await frame(1)
		if tick==55:await snap("67_strafe")
	check(valid and absf((m.p-start).dot(right))<.001,"W continuous strafe through RMB press and release")
	for axis in [Vector2(.999,.005),Vector2(.999,-.005),Vector2(.71,.70),Vector2(.70,.71)]:
		m.rig.locomotion(axis.normalized(),false,2.38)
		check(m.rig.stride_axis==Vector2.RIGHT,"stable strafe near boundary "+str(axis))
	var facing=m.dir
	var free_mouse=g.cam.unproject_position(g.level.world(m.p+right*3.6-up*1.9))
	for tick in 25:
		var path=g.steer(m,Vector2.UP,free_mouse)
		g.move_actor(m,path*2.38,1./60.)
		m.draw(g.level,true,1./60.,false)
		g.camera_step(1.)
		fx.refresh(free_mouse)
		await frame(1)
	await RenderingServer.frame_post_draw
	var forward=Vector2(sin(m.rig.avatar.rotation.y),cos(m.rig.avatar.rotation.y))
	check(not g.aim and m.dir.dot(facing)<-.75 and m.v.normalized().dot(up)>.999 and forward.dot(m.dir)>.999,"free moving pointer reverses torso without steering")
	await snap("68_strafe_right")
	# Leave room for a continuous 57-tick sprint before the station wall.
	m.p=Vector2(5.3,12.2)
	g.camera_step(1.)
	var behind=g.cam.unproject_position(g.level.world(m.p-up*2.))
	var dt=1./60.
	m.dir=up
	for pair in [[up,1.],[right,.9],[-up,.75]]:
		check(is_equal_approx(g.travel_speed(m,pair[0]),2.38*pair[1]),"walk scale "+str(pair[1]))
	for i in 8:
		var axis=Vector2.UP.rotated(i*PI/4.)
		var start_pos=m.p
		g.player_motion(m,axis,behind,true,dt)
		check(m.sprinting and absf(m.v.length()-3.808)<.001 and m.dir.dot(up)<-.999 and m.v.normalized().dot(right*axis.x-up*axis.y)>.999,"sprint keeps cursor independent of travel "+str(i))
		m.p=start_pos
	var sprint_start=m.p
	for look in [-right,right,-up]:
		var mouse=g.cam.unproject_position(g.level.world(m.p+look*3.))
		var running=true
		for tick in 19:
			g.player_motion(m,Vector2.UP,mouse,true,dt)
			m.draw(g.level,true,dt,false)
			g.camera_step(1.)
			fx.refresh(mouse)
			if not (m.sprinting and m.dir.dot(look)>.99 and m.v.normalized().dot(up)>.999):
				if running:print("Unexpected turn ",tick," ",m.p," ",m.dir," ",look," ",m.v)
				running=false
			await frame(1)
		await RenderingServer.frame_post_draw
		check(running and fx.cursor_screen==mouse and not fx.dots[g.lead].visible and not fx.beams[g.lead].visible,"free cursor, no stored beam "+str(look))
		var model_forward=m.rig.avatar.global_basis.z
		check(Vector2(model_forward.x,model_forward.z).normalized().dot(look)>.99 and g.vision.facing.dot(look)>.99,"sprint model and vision turn with cursor "+str(look))
		if look==right:await snap("70_sprint_side")
	check(absf((m.p-sprint_start).dot(right))<.001 and m.rig.stride_axis==Vector2.DOWN and m.rig.running,"backward sprint without lateral drift")
	await snap("69_sprint")
	g.player_motion(m,Vector2.UP,behind,false,dt)
	check(not m.sprinting and m.dir.dot(up)<-.99 and m.v.normalized().dot(up)>.999,"release shift preserves cursor without turning travel")
	right_mouse(true)
	g.player_motion(m,Vector2.UP,behind,true,dt)
	check(not m.sprinting and g.aim and m.dir.dot(up)<-.99 and absf(m.v.length()-2.38*.75*.6)<.001,"aim overrides sprint")
	right_mouse(false)
	g.holding=true
	g.player_motion(m,Vector2.UP,behind,true,dt)
	check(not m.sprinting and m.dir.dot(up)<-.99 and absf(m.v.length()-1.16)<.001,"click overrides sprint and retains retreat cap")
	g.holding=false
	g.sneaking=true
	g.player_motion(m,Vector2.UP,behind,true,dt)
	check(not m.sprinting and absf(m.v.length()-2.38*.75*.45)<.001,"sneak overrides sprint")
	g.sneaking=false
	m.energy=1.
	for tick in 30:g.player_motion(m,Vector2.UP,behind,true,dt)
	check(not m.sprinting and m.energy>2. and m.winded,"no stutter near exhaustion")
	m.energy=100.
	g.player_motion(m,Vector2.ZERO,behind,true,dt)
	check(not m.sprinting and not m.winded and m.v.is_zero_approx(),"stationary shift keeps cursor")
	m.v=Vector2.ZERO
	fx.set_process(true)

func sprint_to_cursor():
	var m=g.active()
	var fx=g.markers
	fx.set_process(false)
	var dt=1./60.
	var right=Vector2(g.cam.global_basis.x.x,g.cam.global_basis.x.z).normalized()
	for slot in [0,1]:
		check(m.equip(slot),"equipped for transition "+str(slot))
		m.p=Vector2(-6.,23.)
		var start=m.p
		g.camera_step(1.)
		var worst=0.
		for tick in 54:
			if tick==21:right_mouse(true)
			var cursor=g.cam.unproject_position(g.level.world(m.p+right*4.8))
			g.player_motion(m,Vector2.UP,cursor,true,dt)
			m.draw(g.level,true,dt,false)
			g.camera_step(dt)
			fx.prepare(cursor)
			await frame(1)
			await RenderingServer.frame_post_draw
			if tick==19:
				var forward=m.rig.avatar.global_basis.z
				check(m.rig.running and Vector2(forward.x,forward.z).normalized().dot(right)>.99 and m.p.distance_to(start)>.5,"side look during sprint "+str(slot))
			if tick==21:check(m.aim and not m.rig.running and m.rig.gear[slot].visible,"RMB interrupts side run "+str(slot))
			if tick>=35:
				var err=g.cam.unproject_position(fx.contacts[g.lead]).distance_to(cursor)
				worst=maxf(worst,err if fx.dots[g.lead].visible else INF)
		check(worst<2.,"moving follow camera %d worst %.3f px"%[slot,worst])
		right_mouse(false)
	m.v=Vector2.ZERO
	fx.set_process(true)

func stair_markers():
	var m=g.active()
	m.p=Vector2(.8,8.45)
	m.dir=Vector2(-.82,.57).normalized()
	g.note_time=0.
	for i in 4:
		var mate=g.squad[i]
		if mate!=m:
			mate.p=[Vector2(-3.,10.),Vector2(3.,9.),Vector2(-1.8,8.6),Vector2(1.,11.)][i]
			mate.dir=Vector2.from_angle(i*1.7)
		mate.draw(g.level,mate==m,.016,false)
	g.camera_step(1.)
	var fx=g.markers
	var target=g.level.world(m.p+m.dir*5.4)
	var mouse=g.cam.unproject_position(target)
	fx.set_process(false)
	var last=m.dir
	g.steer(m,Vector2.ZERO,mouse)
	fx.prepare(mouse)
	var home=m.dir
	var away=Vector2(815,807)
	g.steer(m,Vector2.ZERO,away)
	fx.prepare(away)
	check(not g.aim and last.dot(m.dir)<.98 and home!=m.dir,"pointer turns upper body without RMB")
	var left=g.steer(m,Vector2.LEFT,away)
	check(left.is_equal_approx(g.steer(m,Vector2.LEFT,mouse)),"free movement independent of pointer")
	right_mouse(true)
	g.steer(m,Vector2.ZERO,mouse)
	check(g.aim and m.dir.dot(last)>.999,"RMB follows cursor")
	for slot in [1,0]:
		m.equip(slot)
		for state in ["still","aim","walk","crouch"]:
			m.v=m.dir*2. if state=="walk" else Vector2.ZERO
			m.aim=true
			for tick in 20:
				m.draw(g.level,true,.03,state=="crouch")
				fx.refresh(mouse)
				await frame(1)
			await RenderingServer.frame_post_draw
			var prop=m.rig.gear[slot]
			var axis=prop.global_basis.y.normalized()
			var src=prop.emitter.global_position
			var pixels=g.cam.unproject_position(fx.contacts[g.lead]).distance_to(mouse)
			check(pixels<2.0,"%d %s cursor error %.3f px"%[slot,state,pixels])
			check(fx.beams[g.lead].is_visible_in_tree() and fx.origins[g.lead].distance_to(src)<.001 and axis.angle_to(fx.beams[g.lead].global_basis.y.normalized())<.0001,"%d %s follows rendered attachment"%[slot,state])
			check(Vector2(sin(m.rig.avatar.rotation.y),cos(m.rig.avatar.rotation.y)).dot(m.dir)>.999,"%d %s body follows yaw"%[slot,state])
			print("AXIS ",slot," ",state," dir ",axis," src ",src," err ",rad_to_deg(axis.angle_to(fx.contacts[g.lead]-src))," goal ",rad_to_deg(axis.angle_to(target-src))," lag ",fx.origins[g.lead].distance_to(src))
			if slot==1 and state=="still":await snap("65_stairs")
	m.equip(1)
	m.v=Vector2.ZERO
	for world in [target,Vector3(1.9,-1.4375,4.125),Vector3(5.,1.52,7.2)]:
		mouse=g.cam.unproject_position(world)
		g.steer(m,Vector2.ZERO,mouse)
		var hit=fx.cursor_contact(mouse,m)
		var flat=g.melee_pointer(mouse)
		var from_plane=absf(rad_to_deg((flat-m.p).angle_to(m.dir)))
		var from_surface=absf(rad_to_deg((Vector2(hit.x,hit.z)-m.p).angle_to(m.dir)))
		for tick in 25:
			m.draw(g.level,true,.02,false)
			fx.refresh(mouse)
			await frame(1)
		await RenderingServer.frame_post_draw
		var err=g.cam.unproject_position(fx.contacts[g.lead]).distance_to(mouse)
		check(err<2.0,"rendered cursor error %.3f px"%err)
		print("COMPARE surface ",hit," old yaw ",from_plane," new yaw ",from_surface," screen error ",err," origin ",fx.origins[g.lead]," result ",fx.contacts[g.lead]," angle ",rad_to_deg((fx.contacts[g.lead]-fx.origins[g.lead]).angle_to(hit-fx.origins[g.lead])))
		if world.y<0:await snap("66_steps")
		check(from_surface<.01 and fx.beams[g.lead].visible and (fx.contacts[g.lead]-fx.origins[g.lead]).normalized().dot(m.rig.gear[1].global_basis.y.normalized())>.999,"projection at "+str(world))
	right_mouse(false)
	var released=m.dir
	g.steer(m,Vector2.ZERO,away)
	check(not g.aim and m.dir.dot(released)<.98,"release RMB keeps free pointer tracking")
	right_mouse(true)
	press(KEY_TAB)
	check(not g.aim and g.inventory,"inventory cancels aim")
	press(KEY_TAB)
	fx.set_process(true)

func stance_checks():
	var m=g.active()
	var fx=g.markers
	m.p=Vector2(-7.,24.)
	m.dir=Vector2.RIGHT
	g.note_time=0.
	g.camera_step(1.)
	g.ui.hide()
	m.tag.hide()
	fx.set_process(false)
	var center=g.level.world(m.p,1.13)
	g.cam.position=center+Vector3(1.35,1.4,3.65)
	g.cam.look_at(center+Vector3(.24,0.,0.))
	var mouse=g.cam.unproject_position(g.level.world(m.p+Vector2.RIGHT*6.))
	for slot in [1,0]:
		m.equip(slot)
		var rig=m.rig
		var base_y=0.
		for stage in ["ready","aim","release","walk","strafe","lower","sprint","crouch"]:
			var raised=stage in ["aim","strafe","crouch"]
			var moving=stage in ["walk","strafe","lower","sprint"]
			right_mouse(raised)
			g.steer(m,Vector2.ZERO,mouse)
			m.sprinting=stage=="sprint"
			m.v=Vector2.UP*(3.808 if m.sprinting else 1.28 if raised else 2.14) if moving else Vector2.ZERO
			m.flashlight=stage=="lower"
			m.engaged=.5 if stage=="release" else 0.
			var expected=rig.AIM[slot] if raised else rig.READY[slot]
			for tick in 26:
				m.draw(g.level,true,1./60.,stage=="crouch")
				fx.refresh(mouse)
				await frame(1)
			await RenderingServer.frame_post_draw
			var layer=rig.overlay if moving or stage=="crouch" else rig.anim
			if moving and not raised and slot==1:expected=rig.LOW_READY
			if stage=="crouch" and slot==1:check(rig.anim.current_animation==rig.LOW_AIM,"low base with raised upper body")
			var height=rig.gear[slot].global_position.y
			if stage=="sprint":
				var free_arms=rig.anim.current_animation=="run" and not layer.is_playing() or layer.current_animation=="run" and layer.is_playing()
				check(free_arms and rig.carry.stored[slot].visible and not rig.gear[slot].visible,"free arm running "+str(slot))
				continue
			check(layer.current_animation==expected and layer.is_playing() and (not moving or rig.anim.current_animation in rig.STEP_SPEED),"%d %s uses %s at %.3f"%[slot,stage,expected,height])
			if stage=="ready":base_y=height
			if stage=="aim":check(height>base_y+.09,"raised pose visibly lifts hands "+str(slot))
			if stage in ["ready","aim"]:await snap("75_%d_%s"%[slot,stage])
		right_mouse(false)
		g.steer(m,Vector2.ZERO,mouse)
		m.v=Vector2.ZERO
		m.rig.fire()
		m.draw(g.level,true,.016,false)
		check(rig.overlay.current_animation==rig.FIRE[slot],"action overrides idle "+str(slot))
		m.reloading=.25
		rig.reload()
		m.draw(g.level,true,.016,false)
		check(rig.overlay.current_animation==rig.RELOAD[slot],"reload overrides action "+str(slot))
		m.reloading=-1.
		m.draw(g.level,true,.016,false)
		var rested=rig.overlay.current_animation==rig.LOW_READY if slot==1 else not rig.overlay.is_playing()
		check(rested and rig.anim.current_animation==rig.READY[slot],"returns to ready "+str(slot))
		rig.sounds[slot].stop()
	await frame(4)

func rare_checks():
	var rare=g.Member.Rare
	var c=g.crates
	c.rng.seed=81627
	var samples={}
	var thrown={}
	var conditions={}
	var valid=true
	for spec in [["general","drawer",.3,3.],["general","chest",1.,5.],["general","shelf",.5,4.],["workshop","chest",2.,8.],["medical","shelf",0.,2.]]:
		var b={id="test",theme=spec[0],kind=spec[1],capacity=int(c.settings.furniture[spec[1]].slots)}
		var guns=0
		var throws=0
		for n in 20000:
			var items=c.search(b)
			for item in items:
				if rare.packed(item):
					var a=rare.unpack(item)
					samples[a.title]=item
					conditions[a.condition]=true
					var expected=0 if a.id=="utility" else rare.table.fault_percent[a.condition]
					valid=valid and a.mags[0]>=0 and a.mags[0]<=a.cap and rare.fault_percent(a)==expected
					guns+=1
				elif rare.throw_grades.has(item):
					thrown[item]=true
					throws+=1
		print("RARE ",spec[0]," ",spec[1]," gun ",guns/200.," throw ",throws/200.)
		check(absf(guns/200.-spec[2])<.32 and absf(throws/200.-spec[3])<.65 and (spec[2]>0 or guns==0),"rare rates "+spec[0]+"/"+spec[1])
	check(valid and conditions.size()==4 and samples.size()==12 and thrown.size()==11,"all temporary entries and conditions")
	g.team=[g.roster[8],g.roster[3],g.roster[16],g.roster[15]]
	g.launch()
	press(KEY_E)
	var m=g.active()
	var other=g.squad[1]
	var b=g.level.stations[8]
	m.p=b.p
	other.p=b.p+Vector2(.7,0)
	m.dir=m.p.direction_to(b.at)
	b.contents=[samples["볼트액션 소총"],"야광봉",samples["신호탄 발사기"],null,null,null]
	g.open_search(b)
	await snap("87_rare_search")
	var token=b.contents[0]
	check(c.take(g,b,0,m) and c.take(g,b,1,other),"rare loot pickup")
	g.close_search()
	g.open_search(b)
	check(b.contents[0]==null and b.contents[1]==null,"no duplication when opened again")
	g.close_search()
	g.inventory=true
	g.viewed=0
	g.ui.bag()
	var idx=m.stuff.find(token)
	g.ui.item_idx=idx
	await snap("87_rare_bag")
	var mass=m.mass()
	var old=m.gun().mags.duplicate()
	g.ui.use_selected()
	check(g.hit_limit(m.gun())==3 and is_equal_approx(mass,m.mass()),"swapped to found item without changing mass")
	g.use_supply(m,idx)
	check(g.hit_limit(m.gun())==2 and m.gun().mags==old and m.stuff[idx]==token,"starter hit limit and exact stock restored")
	g.transfer(0,idx,1)
	check(other.stuff.has(token) and not m.stuff.has(token),"transfer retains exact instance")
	g.use_supply(other,other.stuff.find(token))
	check(g.hit_limit(other.gun())==3 and other.gun().condition==rare.unpack(token).condition,"recipient retains condition and grade")
	for title in samples:
		m.stuff[idx]=samples[title]
		g.ui.item_idx=idx
		g.ui.refresh()
		if rendered:await frame(2)
		if title=="신호탄 발사기":continue
		g.use_supply(m,idx)
		check(m.gun().get("title","")==title and not m.gun().mags.is_empty(),"temporary equipment "+title)
		g.use_supply(m,idx)
	if rendered:check(g.ui.trimmed.is_empty(),"rare loot text fits "+str(g.ui.trimmed))

func bolt_checks():
	g.team=[g.roster[8],g.roster[15],g.roster[18],g.roster[3]]
	g.launch()
	press(KEY_E)
	for j in 3:
		var issued=g.squad[j].gun()
		check(issued.id=="bolt_action" and g.hit_limit(issued)==2,"issued limit "+str(g.squad[j].num))
		check(g.squad[j].weapon_sway()==.70,"issued bolt sway "+str(g.squad[j].num))
	var m=g.active()
	g.take_spare(m)
	check(g.hit_limit(m.gun())==1,"ordinary rifle limit")
	g.return_spare(m)
	check(g.hit_limit(m.gun())==2,"issued item retains limit after storage")
	check(m.weapon_sway()==.70,"issued bolt retains sway after storage")
	m.gun().condition="전설"
	m.p=Vector2(-8.,23.)
	m.dir=Vector2.RIGHT
	m.spread=0.
	g.aim=false
	for z in g.swarm.units:z.hp=0
	# Deliberately shuffle distances to check that the closest contacts win.
	for i in 4:g.swarm.units[i].p=m.p+m.dir*[8.,2.,6.,4.][i]
	for trial in 3:
		if trial==1:
			m.guns[1]={}
			m.add_gun("bolt_action",5)
			m.gun().condition="전설"
			m.equip(1)
			check(g.hit_limit(m.gun())==3,"new item on same character has independent limit")
			check(m.weapon_sway()==1.,"non-starter bolt retains ordinary sway")
		if trial==2:g.level.walls.append(Rect2(-3.,22.,.4,2.))
		for i in 4:g.swarm.units[i].hp=100
		m.cooldown=0.
		g.shoot(m,-1)
		var hp=g.swarm.units.slice(0,4).map(func(z):return z.hp)
		var expected=[100,50,50,50] if trial==1 else [100,50,100,50]
		check(hp==expected,["issued","upgraded","wall blocks third"][trial]+" HP "+str(hp))

func appearance_checks():
	var seen=[]
	g.ui.hide()
	g.guide.hide()
	g.markers.set_process(false)
	g.markers.hide()
	g.vision.hide()
	var center=Vector2(-6.,23.)
	var dir=Vector2(.92,.39).normalized()
	for i in 4:
		var m=g.squad[i]
		var prop=m.rig.gear[m.mode]
		check(m.kind()==["rifle","shotgun","bolt_action","pistol"][i] and prop.skin==m.kind(),"roster appearance "+m.kind())
		check(prop.body.mesh.get_surface_count()==1 and not seen.has(prop.body.mesh),"one distinct surface "+m.kind())
		seen.append(prop.body.mesh)
		print("ART ",m.kind()," triangles ",prop.body.mesh.surface_get_array_index_len(0)/3)
		m.tag.hide()
		m.p=center+Vector2((i-1.5)*2.65,0.)
		m.dir=dir
		m.aim=true
	for tick in 30:
		for m in g.squad:m.draw(g.level,false,.016,false)
		await frame(1)
	for i in 4:
		var m=g.squad[i]
		var point=g.level.world(m.p,1.36)
		g.cam.position=point+Vector3(.91,.93,2.46)
		g.cam.look_at(point+Vector3(.26,0.,.14))
		await snap("76_"+m.kind())
	for scale in [14.7,8.6]:
		var point=g.level.world(center,1.)
		g.cam.position=point+Vector3(.22,1.,.906)*scale
		g.cam.look_at(point)
		await snap("76_group_"+str(int(scale)))
	for i in [1,2,3]:
		var m=g.squad[i]
		m.p=g.tank_pos+Vector2.RIGHT*3.
		g.take_spare(m)
		check(m.mode==1 and m.rig.gear[1].body.mesh==seen[0],"borrow changes displayed model "+str(i))
		g.return_spare(m)
		check(m.rig.gear[m.mode].body.mesh==seen[i],"return restores original model "+str(i))

func runner_checks():
	var s=g.swarm
	var runners=s.units.filter(func(u):return u.runner)
	check(s.units.size()==28 and runners.size()==4 and runners.all(func(u):return u.home.y< -29.),"four runners after tutorial")
	var z=runners[0]
	var idx=s.units.find(z)
	for u in s.units:
		if u!=z:u.hp=0
	var m=g.active()
	var base=Vector2(-8.,23.)
	m.p=base
	m.dir=Vector2.RIGHT
	m.energy=29.
	for a in g.squad:
		a.cooldown=100.
		a.draw(g.level,a==m,.016,false)
	g.camera_step(1.)
	g.note_time=0.
	z.p=base+Vector2.RIGHT*6.
	z.goal=z.p
	z.face=Vector2.LEFT
	z.speed=1.
	s.noise(base+Vector2.RIGHT*5.,12.)
	check(z.state=="listen" and z.target<0,"runner turns to sound without pursuing")
	s.scan(z,.2)
	check(z.state!="chase","runner delays recognition of stationary member")
	m.v=Vector2.RIGHT*4.
	s.scan(z,.2)
	m.v=Vector2.ZERO
	check(z.state=="chase" and z.target==g.lead,"runner sees moving member")
	var dt=1./60.
	var start=z.p
	for tick in 24:s.step(dt)
	check(z.p.distance_to(start)>1.9,"runner faster than walkers")
	for tick in 40:
		s.step(dt)
		if z.attack=="cue":break
	check(z.attack=="cue","pounce telegraph")
	s.update_visibility()
	await snap("78_cue")
	for tick in 60:
		s.step(dt)
		if z.attack=="leap":break
	check(z.attack=="leap","launch after cue")
	m.p+=Vector2.DOWN*1.8
	for tick in 20:s.step(dt)
	check(m.grabber<0 and z.stun>0.,"sidestep dodges committed jump")
	m.p=base
	z.stun=0.
	z.cool=0.
	z.p=base+Vector2.RIGHT*2.35
	z.face=Vector2.LEFT
	z.next=0.
	g.inventory=true
	for tick in 60:
		s.step(dt)
		if m.grabber>=0:break
	check(m.grabber==idx and z.attack=="hold" and not g.inventory,"grab interrupts menu")
	var hp=m.hp
	press(KEY_SPACE)
	check(m.grabber==idx and m.energy==29.,"29 stamina cannot escape")
	g.move_actor(m,Vector2.RIGHT*3.,.5)
	check(m.p==base and m.v==Vector2.ZERO,"grab stops displacement")
	m.energy=0.
	for tick in 59:g.step_game(dt)
	check(m.hp==hp and m.p==base and m.energy>6.,"no early tick and recover while held")
	await snap("79_grab")
	for tick in 61:g.step_game(dt)
	check(m.hp==hp-4 and m.grabber==idx,"exactly two HP per second for two seconds")
	m.energy=30.
	await snap("80_escape")
	press(KEY_SPACE)
	check(m.energy==0. and m.grabber<0 and z.attack=="" and z.stun>0.,"Space escape costs exactly 30")
	for tick in 16:s.step(dt)
	check(z.p.distance_to(m.p)>1.5,"escaped runner is pushed away")
	z.stun=0.
	z.drift=Vector2.ZERO
	z.p=Vector2(5.,-16.)
	m.p=Vector2(8.,-16.)
	s.start_pounce(z,m)
	for tick in 43:s.step(dt)
	check(z.stun>0 and m.grabber<0 and z.p.x<7.,"wall halts leap")
	m.p=base
	z.stun=0.
	z.p=m.p+Vector2.RIGHT*2.
	z.face=Vector2.LEFT
	z.cool=0.
	z.next=0.
	m.v=Vector2.RIGHT*4.
	for tick in 80:
		s.step(dt)
		if m.grabber==idx:break
	check(z.target==g.lead and m.grabber==idx,"reacquire after wall and grab again")
	g.switch_to(1)
	m.energy=30.
	for tick in 27:s.step(dt)
	check(m.grabber<0 and m.energy==0.,"AI teammate spends 30 to escape")
	g.switch_to(0)
	z.stun=0.
	z.p=base+Vector2.RIGHT*2.
	s.start_pounce(z,m)
	for tick in 36:s.step(dt)
	check(m.grabber==idx and z.attack=="hold","pin before squad rescue")
	s.damage(idx,100,Vector2.ZERO)
	check(m.grabber<0 and z.attack=="" and z.hp==0,"runner death frees victim")
	check(g.ui.trimmed.is_empty(),"runner HUD fits")

func gate_checks():
	var m=g.active()
	var level=g.level
	var s=g.swarm
	var z=s.units[0]
	for j in range(1,s.units.size()):
		s.units[j].hp=0
		s.units[j].death=2.
		s.draw(j,s.units[j],0.)
	for j in 4:
		var a=g.squad[j]
		a.p=Vector2(-1.8,-7.4)+[Vector2.ZERO,Vector2(1.7,1.),Vector2(-1.7,1.3),Vector2(0,2.6)][j]
		a.dir=Vector2.UP
		a.draw(level,a==m,.016,false)
	z.p=Vector2(-1.8,-11.2)
	z.face=Vector2.DOWN
	g.note_time=0.
	g.camera_step(1.)
	s.draw(0,z,0.)
	check(g.visible_from(m,z.p) and s.visible_units[0],"visible zombie across Jubilee gate")
	check(g.vision.limits[180]>m.p.distance_to(z.p),"gate fog reaches zombie")
	check(not level.clear(Vector2(-1.8,-9.14),.32) and not level.line(m.p,z.p),"gate still solid")
	for n in 6:s.scan(z,.2)
	check(z.target==g.lead,"zombie sees back across gate")
	await snap("81_gate")
	m.dir=Vector2.DOWN
	g.camera_step(1.)
	check(not s.visible_units[0],"gate does not reveal rear")
	m.dir=Vector2.UP
	var beam=PackedFloat32Array()
	beam.resize(g.vision.N)
	g.vision.trace(level,m.p,beam,m.dir)
	check(beam[180]>m.p.distance_to(z.p),"ally light clears gate")
	for side in [-1.,1.]:
		for lane in range(1,7):
			var x=side*lane*1.8
			check(level.sight_line(Vector2(x,-7.75),Vector2(x,-10.72)) and not level.line(Vector2(x,-7.75),Vector2(x,-10.72)),"physical gate with clear view "+str(x))
	m.p=Vector2(3.7,-5.)
	z.p=Vector2(3.7,-7.4)
	g.camera_step(1.)
	check(not s.visible_units[0] and g.vision.limits[180]<1.,"column hides zombie")
	check(not level.sight_line(Vector2(8,-5.75),Vector2(8,-7.95)),"tall shelves block sight")
	check(level.sight_line(Vector2(-8,-5.75),Vector2(-8,-7.95)),"low chest clears sight")
	check(not level.sight_line(Vector2(8.5,-70),Vector2(10.5,-70)),"platform screen stays opaque")
	check(not level.sight_line(Vector2(6.,-37),Vector2(10.5,-37)),"tall concourse wall stays opaque")

func crowd_checks():
	var panel=g.ui.crowd_panel
	await frame(3)
	press(KEY_F6)
	await frame()
	check(panel.opened and g.get_tree().paused and not g.ui.high_contrast,"F6 opens and pauses on deck")
	await snap("82_panel")
	await click_at(Vector2(1360,401))
	await click_at(Vector2(960,613))
	check(panel.stage==5 and panel.percent==50,"mouse sets stage 5 and 50 percent")
	press(KEY_RIGHT)
	check(panel.percent==51,"adjust by one percent")
	press(KEY_LEFT)
	press(KEY_ESCAPE)
	check(not panel.opened and not g.get_tree().paused and g.density==1,"cancel does not change setup")
	await frame(3)
	await click_at(Vector2(1370,100))
	press(KEY_5)
	await click_at(Vector2(960,614))
	await click_at(Vector2(1270,889))
	check(g.density==5 and g.runner_percent==50 and g.deck,"confirm on deck")
	g.launch()
	var s=g.swarm
	check(s.units.size()==140 and s.units.filter(func(z):return z.runner).size()==70,"spawn 70 plus 70")
	press(KEY_E)
	var m=g.active()
	m.p=Vector2(-1.8,-7.4)
	m.dir=Vector2.UP
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	g.camera_step(1.)
	g.note_time=0.
	await snap("83_hall")
	g.set_physics_process(true)
	press(KEY_F6)
	var start=g.elapsed
	await snap("84_live")
	check(panel.opened and g.elapsed==start,"in-game pause")
	g.set_physics_process(false)
	press(KEY_F6)
	check(not panel.opened and s.units.size()==140,"F6 closes without respawn")
	s.damage(0,100,Vector2.ZERO)
	var kills=g.kills
	var hp=m.hp
	var location=m.p
	m.focus=139
	m.grabber=138
	for stage in [1,2,3,4,5]:
		press(KEY_F6)
		await frame(2)
		press(KEY_1+stage-1)
		var fraction=[0,25,50,75,100][stage-1]
		await click_at(Vector2(572+775*fraction*.01,614))
		press(KEY_ENTER)
		var count=28*stage
		check(not panel.opened and s.units.size()==count and s.mesh.instance_count==count and s.visible_units.size()==count,"model count stage "+str(stage))
		check(s.units.filter(func(z):return z.runner).size()==roundi(count*fraction*.01),"ratio "+str(fraction))
		var clear=true
		for i in count:
			var p=s.units[i].p
			if not g.level.clear(p,.35) or g.near_party(p,4.):clear=false
			for j in i:
				if s.units[j].p.distance_to(p)<1.:clear=false
		check(clear,"valid and spaced stage "+str(stage))
	check(m.focus==null and m.grabber==-1 and m.hp==hp and m.p==location and kills==g.kills,"reset references and preserve run")
	for tick in 30:g.step_game(1./60.)
	press(KEY_TAB)
	press(KEY_F6)
	await frame(3)
	await click_at(Vector2(540,890))
	press(KEY_ENTER)
	check(g.inventory and s.units.size()==28 and s.units.filter(func(z):return z.runner).size()==4,"restore defaults from inventory")
	press(KEY_F7)
	check(g.ui.high_contrast and not panel.opened,"contrast moved to F7")
	check(g.ui.trimmed.is_empty(),"no clipped test labels")

func export_tom_pose(sk:Skeleton3D,tick:int):
	var data={}
	for i in sk.get_bone_count():
		var t=sk.get_bone_global_pose(i)
		var rest=sk.get_bone_global_rest(i)
		var skin=t*rest.affine_inverse()
		var values=[]
		for v in [skin.basis.x,skin.basis.y,skin.basis.z,skin.origin,rest.origin,t.origin]:
			values.append([v.x,v.y,v.z])
		data[sk.get_bone_name(i)]=[values]
	var file=FileAccess.open("res://qa/tom_%03d.json"%tick,FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"",true,true))
	file.close()

# Check the skinned surface as well as the bones. A stray belt weight can pull
# a fingertip out of the hand even when the joint transforms all pass.
func callum_skin_check(body:MeshInstance3D, sk:Skeleton3D, tick:int):
	var transforms=[]
	for i in body.skin.get_bind_count():
		var bone=sk.find_bone(body.skin.get_bind_name(i))
		if bone<0:bone=body.skin.get_bind_bone(i)
		transforms.append(sk.get_bone_global_pose(bone)*body.skin.get_bind_pose(i))
	var arrays=body.mesh.surface_get_arrays(0)
	var p:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var joints=arrays[Mesh.ARRAY_BONES]
	var weights=arrays[Mesh.ARRAY_WEIGHTS]
	var posed=PackedVector3Array()
	posed.resize(p.size())
	var stride=int(joints.size()/p.size())
	for v in p.size():
		var q=Vector3.ZERO
		for j in stride:
			var k=v*stride+j
			if weights[k]>0.:q+=(transforms[joints[k]]*p[v])*weights[k]
		posed[v]=q
	var stretch=0.
	for i in range(0,indices.size(),3):
		for j in 3:
			var a=indices[i+j]
			var b=indices[i+(j+1)%3]
			stretch=maxf(stretch,posed[a].distance_to(posed[b])-p[a].distance_to(p[b]))
	check(stretch<.14,"Callum mesh %d max edge growth %.3f m"%[tick,stretch])

func male_motion_checks(callum:bool):
	var crew_id="crew_callum_reid" if callum else "crew_tom_whitcombe"
	var model="CallumReid" if callum else "TomWhitcombe"
	var who="Callum" if callum else "Tom"
	g.launch_with(g.roster,crew_id)
	check(g.mounted and g.team.size()==4,who+" test starts mounted with four crew")
	check(g.team.filter(func(row):return row.id==crew_id).size()==1,who+" selected once")
	check(g.swarm.mesh.mesh==g.swarm.WALK and not g.swarm.units.is_empty(),"Independent zombie mesh")
	press(KEY_E)
	var m=g.active()
	var r=m.rig
	var sk=r.pose_driver.rig
	check(not g.mounted and m.row.id==crew_id and r.avatar.name==model,who+" dismounts as leader")
	if callum:check(m.hp==110 and m.mode==1 and m.row.weapon_class=="산탄총","Callum shotgun")
	else:check(m.hp==115 and m.capacity==8,who+" HP and backpack")
	check(sk.get_bone_count()==66 and not sk.has_node("JacketMotion") and not sk.has_node("PonytailMotion"),"Shared human skeleton")
	var body=r.avatar.find_child("CallumReid" if callum else "TomWhitcombe_v10",true,false)
	if callum:
		var layer=r.avatar.get_node("CurlLayer")
		var hair=r.avatar.find_child("CR_CurlBase",true,false)
		check(hair!=null and layer.edges.size()==1 and hair.get_active_material(0) is ShaderMaterial,"Callum curl materials")
		check(body.skin!=null and hair.skin!=null and layer.edges[0].skin!=null,"Callum skin bindings")
		check(absf(hair.mesh.get_aabb().end.y*sk.global_basis.y.length()-1.78)<.015,"Callum crown height")
	else:
		check(body!=null and absf(body.mesh.get_aabb().size.y*sk.global_basis.y.length()-1.78)<.004,who+" v10 height")
		check(body.get_blend_shape_count()==16 and body.material_override is ShaderMaterial,who+" garment and 16 correctives")
		check(body!=null and body.mesh.get_surface_count()==1,who+" shares a single surface including hair")
	check(r.anim.get_animation_list().size()>=55,who+" base and low actions")
	for key in r.anim.get_animation_list():
		var clip=r.anim.get_animation(key)
		var valid=clip.length>0.
		for track in clip.get_track_count():
			var path=clip.track_get_path(track)
			if path.get_subname_count()>0 and sk.find_bone(path.get_subname(0))<0:valid=false
		check(valid,who+" "+key)
	press(KEY_F2)
	check(g.active()!=m and m.rig.avatar.name==model,who+" remains in squad")
	press(KEY_F1)
	check(g.active()==m,"Return to "+who)
	for i in 30:g.step_game(1./60.)
	check(body.is_visible_in_tree() and m.root.position.distance_to(g.level.world(m.p))<.01,"Visible at dismount point")
	g.camera_step(1.)
	await snap(who+"_game")
	g.ui.hide()
	g.guide.hide()
	g.vision.hide()
	g.markers.set_process(false)
	g.markers.hide()
	for a in g.squad:
		a.tag.hide()
		if a!=m:a.root.hide()
	m.p=Vector2(-8.,24.)
	var dt=1./60.
	for tick in (398 if callum else 253):
		if callum and tick==300:
			check(m.equip(1),"Return to shotgun")
		if callum and tick==329:
			r.fire(true)
			check(r.overlay.current_animation==r.LOW_ACTION,"Kneeling shotgun fire")
		if callum and tick==353:
			m.gun().mags[0]=0
			check(m.start_reload() and r.overlay.current_animation==r.RELOAD[1],"Shotgun reload")
		if callum and tick in [186,232]:
			r.fire(tick==232)
			check(r.overlay.current_animation==r.FIRE[m.mode],"Fire layer "+str(tick))
		if callum and tick==253:
			m.reloading=1.
			r.reload()
			check(r.overlay.current_animation==r.RELOAD[m.mode],"Reload layer")
		if tick==190:
			m.add_gun("pistol",1)
			check(m.equip(0),who+" secondary pose fixture")
		var low=(tick>=100 and tick<155) or (tick>=222 and tick<253) or (tick>=300 and tick<340)
		m.aim=(tick>=155 and tick<253) or (tick>=300 and tick<340)
		m.sprinting=tick>=60 and tick<100
		m.dir=Vector2(.35,.94).normalized() if tick<30 or tick>=155 else Vector2(.9,.43).normalized()
		m.v=m.dir*(3.57 if m.sprinting else 1.07 if low and tick>=125 and tick<155 else 2.38 if tick>=30 and tick<60 else 0.)
		m.p+=m.v*dt
		m.draw(g.level,true,dt,low)
		var point=g.level.world(m.p,.72 if low else .93)
		g.cam.position=point+Vector3(-.28,.66,3.96)
		g.cam.look_at(point)
		await frame(1)
		if not callum and "--tom-samples" in OS.get_cmdline_user_args() and (tick%5==0 or tick in [26,54,84,121,146,185,218]):
			export_tom_pose(sk,tick)
		if tick in [26,54,84,121,146,185,218,250,290,328,386]:
			if callum:
				callum_skin_check(body,sk,tick)
			else:
				var pose=r.avatar.get_node("GarmentPose")
				check(pose.samples>0,who+" pose sampled after skin update "+str(tick))
				var knee_fold=body.get_blend_shape_value(body.find_blend_shape_by_name("KneeFold_L"))
				var reach=body.get_blend_shape_value(body.find_blend_shape_by_name("Reach_R"))
				var cloth=body.get_instance_shader_parameter("fold_left")
				if tick==121:check(knee_fold>.75 and pose.last[0].z>.8,who+" kneeling denim compression")
				if tick==218:check(reach>.9 and knee_fold<.01 and pose.last[0].z<.15,who+" raised shoulder and relaxed knee")
				if rendered:check(cloth is Vector4 and cloth.is_finite(),who+" wrinkle uniform "+str(tick))
			var knee=10.
			var floor_y=10.
			var palms=[]
			for side in ["Left","Right"]:
				knee=minf(knee,sk.get_bone_global_pose(sk.find_bone(side+"LowerLeg")).origin.y)
				for joint in ["Foot","Toes"]:
					var idx=sk.find_bone(side+joint)
					floor_y=minf(floor_y,sk.get_bone_global_pose(idx).origin.y-sk.get_bone_global_rest(idx).origin.y)
				palms.append(sk.get_bone_global_pose(sk.find_bone(side+"Hand")).origin.lerp(sk.get_bone_global_pose(sk.find_bone(side+"MiddleProximal")).origin,.75))
			var gap=palms[0].distance_to(palms[1])
			print(who+" contact %d knee %.4f sole %.4f hands %.4f"%[tick,knee,floor_y,gap])
			check(floor_y>=-.004 and (tick==84 or floor_y<.035),who+" shoe height "+str(tick))
			if tick in [121,250]:
				check(knee>.06 and knee<.105 and absf(floor_y)<.008,who+" knee and support foot "+str(tick))
			if tick in [218,250]:
				check(gap>.078 and gap<.105,who+" palm clearance "+str(tick))
			print(who+" pose ",tick," ",r.anim.current_animation)
			check(sk.get_bone_global_pose(sk.find_bone("Head")).is_finite(),who+" pose "+str(tick))
			if tick==54:check(r.moving and not r.running,who+" walk")
			if tick==84:check(r.running and r.anim.current_animation=="run",who+" sprint")
			if tick==121:check(r.anim.current_animation==r.LOW_READY,who+" crouch")
			if tick==146:check(r.anim.current_animation=="low/forward",who+" crouch walk")
			if tick==185:check(r.anim.current_animation==r.AIM[m.mode],who+" ready transition")
			if rendered:
				await RenderingServer.frame_post_draw
				g.get_viewport().get_texture().get_image().save_png("res://qa/%s_%03d.png"%[who,tick])

func arthur_checks():
	g.team=[g.roster[6],g.roster[16],g.roster[8],g.roster[3]]
	g.launch()
	check(g.mounted,"Start mounted")
	press(KEY_E)
	var m=g.active()
	var r=m.rig
	var sk=r.pose_driver.rig
	var jacket=sk.get_node("JacketMotion")
	check(not g.mounted and m.row.name=="Arthur Bell" and r.avatar.name=="ArthurBell","Arthur Bell dismount")
	check(sk.get_bone_count()==72 and jacket.indices.size()==6,"Human and coat rig")
	var meshes=r.avatar.find_children("*","MeshInstance3D",true,false)
	var lo=INF
	var hi=-INF
	for mesh in meshes:
		if mesh.name not in ["Arthur_Body","Arthur_Tweed"]:continue
		var bounds=mesh.mesh.get_aabb()
		print("Rest ",mesh.name," ",bounds)
		lo=minf(lo,bounds.position.y)
		hi=maxf(hi,bounds.end.y)
	check(absf((hi-lo)*sk.global_basis.y.length()-1.8)<.002,"180 cm in scene")
	check(r.anim.get_animation_list().size()>=55,"48 base and 7 low actions")
	for name in r.anim.get_animation_list():
		var clip=r.anim.get_animation(name)
		var valid=clip.length>0.
		for track in clip.get_track_count():
			var path=clip.track_get_path(track)
			if path.get_subname_count()>0 and sk.find_bone(path.get_subname(0))<0:valid=false
		check(valid,"Arthur "+name)
	press(KEY_F2)
	check(g.active().rig.avatar.name=="ChloeBennett","F2 Chloe")
	press(KEY_F1)
	check(g.active()==m,"F1 Arthur")
	g.ui.hide()
	g.guide.hide()
	g.vision.hide()
	g.markers.set_process(false)
	g.markers.hide()
	for a in g.squad:a.tag.hide()
	m.p=Vector2(-8.,24.)
	var dt=1./60.
	var peak=0.
	var sleeve_test="--sleeves" in OS.get_cmdline_user_args()
	var shoulder_test="--shoulder" in OS.get_cmdline_user_args()
	var inspect_frames=[221,239,241,243,250,254,258,261,290]
	if shoulder_test:
		sleeve_test=true
		g.get_viewport().mesh_lod_threshold=1.0
		check(jacket.shoulders.size()==2,"Two shoulder correctives")
	for tick in 335:
		var low=tick>=104 and tick<176
		if tick==136:
			var prev=m.p
			m.p=g.tank_pos
			g.take_spare(m)
			m.p=prev
			g.choose_gun(0)
		if tick==266:g.choose_gun(1)
		m.aim=tick>=225 and tick<310
		m.sprinting=tick>=50 and tick<104
		m.dir=Vector2.RIGHT.rotated(.35*sin(tick*.06))
		if shoulder_test and tick>=180:m.dir=Vector2(-.57,-.822).normalized()
		m.v=m.dir*(3.57 if m.sprinting else 1.07 if low and tick>=136 else 2.38 if tick>=24 and tick<50 else 0.)
		m.p+=m.v*dt
		m.draw(g.level,true,dt,low)
		if shoulder_test and tick>=180 and tick<266:r.carry.stored[1].hide()
		if sleeve_test and tick==244:r.fire()
		var point=g.level.world(m.p,.91 if not low else .71)
		g.cam.position=point+Vector3(2.25,1.04,2.99)
		if tick>=225:
			point+=Vector3(.16,.43,0)
			g.cam.position=point+Vector3(.31,.15,2.06)
			if tick==259:g.cam.position=point+Vector3(1.67,.30,-1.06)
		if sleeve_test and tick in [221,240,247,250,254,259,290]:
			point=g.level.world(m.p,1.39)+Vector3(.21,0,0)
			g.cam.position=point+Vector3(0,1.52,.06 if tick!=254 else .94)
			if tick==247:g.cam.position=point+Vector3(.05,.22,1.52)
			if tick==259:g.cam.position=point+Vector3(1.14,.74,-1.03)
		if shoulder_test and tick in inspect_frames:
			var h=14.7 if tick in [239,241,250] else 1.21
			point=g.level.world(m.p,.75 if h>2 else 1.38)
			g.cam.position=point+Vector3(.22*h,h,.906*h)
			if tick==258:g.cam.position=point+Vector3(-1.03,.84,.42)
			if tick==261:g.cam.position=point+Vector3(.78,.36,-1.3)
			if tick==254:g.cam.position=point+Vector3(.04,1.7,.19)
			if tick==241:g.get_viewport().mesh_lod_threshold=0.
			if tick==243:g.get_viewport().mesh_lod_threshold=1.
		g.cam.look_at(point)
		await frame(1)
		if shoulder_test and tick==250:check(r.overlay.current_animation=="pistol_shoot","Shoulder action")
		if shoulder_test and tick in inspect_frames:
			var caps=[]
			for ids in jacket.shoulders:caps.append(jacket.coat.get_blend_shape_value(ids.z))
			print("Cap pose ",tick," ",caps)
			if tick==221:check(caps.size()==2 and caps.max()<.15,"Shoulder reset at rest")
			if tick==243 or tick==250:check(caps.size()==2 and caps.min()>.85,"Raised sleeve "+str(tick))
			if tick==250 and jacket.hands.size()==2:
				var saved=[]
				for index in sk.get_bone_count():saved.append(sk.get_bone_pose(index))
				var palms=jacket.hands.map(func(h):return sk.get_bone_global_pose(h))
				jacket.update_caps()
				for k in 2:
					var ids=jacket.shoulders[k]
					var start=sk.get_bone_global_pose(ids.x).origin
					var bend=sk.get_bone_global_pose(ids.y).origin
					var wrist=sk.get_bone_global_pose(jacket.hands[k])
					var extension=start.distance_to(wrist.origin)/(start.distance_to(bend)+bend.distance_to(wrist.origin))
					check(extension>.94 and extension<.99,"Corrected reach %.4f"%extension)
					check(wrist.origin.distance_to(palms[k].origin)<.0002 and wrist.basis.is_equal_approx(palms[k].basis),"Wrist fixed "+str(k))
				for index in sk.get_bone_count():sk.set_bone_pose(index,saved[index])
		if shoulder_test and tick in inspect_frames and rendered:
			await RenderingServer.frame_post_draw
			g.get_viewport().get_texture().get_image().save_png("res://qa/Shoulder_%03d.png"%tick)
		if sleeve_test and not shoulder_test and tick in [221,240,247,250,254,259,290]:
			if tick==250:check(r.overlay.current_animation=="pistol_shoot","shot overlay active")
			if rendered:
				await RenderingServer.frame_post_draw
				g.get_viewport().get_texture().get_image().save_png("res://qa/Sleeve_%03d.png"%tick)
		for value in jacket.angle:peak=maxf(peak,value)
		if tick in [22,43,83,132,166,221,250,259,290]:
			print("Arthur ",tick," ",r.anim.current_animation," ",jacket.angle)
			check(sk.get_bone_global_pose(sk.find_bone("Head")).is_finite(),"pose "+str(tick))
			if tick==83:check(r.running and r.anim.current_animation=="run","run")
			if tick==132:check(r.anim.current_animation==r.KNEEL,"kneel")
			if tick==166:check(r.anim.current_animation=="low/forward","crouch walk")
			if tick==250 or tick==290:
				check(r.anim.current_animation==r.AIM[0 if tick==250 else 1],"pose selection "+str(tick))
				var joint=func(key):return sk.get_bone_global_pose(sk.find_bone(key)).origin
				var lumbar=joint.call("Chest")-joint.call("Spine")
				var thoracic=joint.call("Neck")-joint.call("UpperChest")
				var bend=absf(rad_to_deg(atan2(thoracic.z,thoracic.y)-atan2(lumbar.z,lumbar.y)))
				check(bend<14.,"back curvature %.2f"%bend)
				if tick==250:
					for side in ["Right","Left"]:
						var upper=joint.call(side+"UpperArm")
						var elbow=joint.call(side+"LowerArm")
						var wrist=joint.call(side+"Hand")
						var extension=upper.distance_to(wrist)/(upper.distance_to(elbow)+elbow.distance_to(wrist))
						check(extension>.94,"arm extension "+side+" %.3f"%extension)
			if rendered and not sleeve_test:
				await RenderingServer.frame_post_draw
				g.get_viewport().get_texture().get_image().save_png("res://qa/Arthur_%03d.png"%tick)
	if rendered:check(peak>.02 and peak<=.191,"dynamic hem")
	print("HEM peak ",peak)

func chloe_checks():
	g.team=[g.roster[16],g.roster[1],g.roster[8],g.roster[3]]
	g.launch()
	press(KEY_E)
	var m=g.active()
	var r=m.rig
	var tail=r.tail_motion
	check(not g.mounted and r.avatar.name=="ChloeBennett" and r.anim.has_animation("run") and tail!=null,"Chloe F1 on dismount")
	check(g.squad[1].rig.tail_motion==null and g.squad[1].rig.avatar.name=="FemaleOfficer","other rows unchanged")
	g.ui.hide()
	g.guide.hide()
	g.vision.hide()
	g.markers.set_process(false)
	g.markers.hide()
	for a in g.squad:a.tag.hide()
	m.p=Vector2(-8.,24.)
	m.dir=Vector2.RIGHT
	var movie=rendered and "--record-chloe" in OS.get_cmdline_user_args()
	if movie:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/chloe_take"))
	var max_turn=0.
	var dt=1./60.
	var max_bend=0.
	var stopped=0.
	var initial=m.mass()
	var first=m.guns.duplicate(true)
	var samples=[]
	for tick in 356:
		if tick==160:g.choose_gun(0)
		var fast=tick>=32 and tick<110 or tick>=192 and tick<268
		m.sprinting=fast
		var heading=-.94*(smoothstep(52.,72.,tick)-smoothstep(82.,107.,tick))
		m.dir=Vector2.RIGHT.rotated(heading)
		m.v=m.dir*3.808 if fast else Vector2.ZERO
		m.p+=m.v*dt
		m.draw(g.level,true,dt,false)
		var point=g.level.world(m.p,1.05)
		var view=Vector3(2.3,.76,2.8)
		if tick>=25 and tick<160:view=Vector3(-2.9,.85,2.45)
		if tick>=160 and tick<298:view=Vector3(-.65,.4,3.65)
		if movie and tick>=160 and tick<298:
			view=Vector3(-.64,.37,2.25)
			point.y+=.43
		g.cam.position=point+view
		g.cam.look_at(point)
		await frame(1)
		max_turn=maxf(max_turn,absf(tail.turning))
		if tick==15 or tick==95 or tick==151 or tick==182 or tick==241 or tick==344:
			var held=1 if tick<160 else 0
			for id in 2:
				var prop=r.gear[id].body if r.gear[id].visible else r.carry.stored[id]
				var length_m=prop.mesh.get_aabb().size.y*prop.global_basis.y.length()
				var target=.858 if id==1 else .197
				check(absf(length_m-target)<.001,"%s %s world length %.4f"%[r.gear[id].skin,"hand" if r.gear[id].visible else "carry",length_m])
			check(m.mode==held and r.running==fast and r.gear[held].visible!=fast and r.carry.stored[held].visible==fast and r.carry.stored[1-held].visible and not r.gear[1-held].visible,"carry and restore "+str(tick))
			check(r.anim.current_animation==("run" if fast else r.READY[held]),"animation "+str(tick))
		if rendered and (movie or tick in [15,95,151,182,241,344]):
			await RenderingServer.frame_post_draw
			var img=g.get_viewport().get_texture().get_image()
			if movie:
				img.save_jpg("res://.godot/chloe_take/%04d.jpg"%tick,.96)
			else:img.save_png("res://qa/chloe_%03d.png"%tick)
		if tick==90:print("CARRY ",r.carry.stored[0].global_position," ",r.carry.stored[1].global_position)
		if fast:max_bend=maxf(max_bend,tail.bend[2].x)
		if tick==268:stopped=tail.bend[2].x
		if tick%30==0:samples.append(tail.bend[2])
	print("HAIR ",samples)
	check(max_turn>.20 and absf(tail.turning)<.1,"ponytail reacts to turn and recovers")
	check(max_bend>.15 and stopped>.12 and tail.bend[2].x<.08,"tail lifts, lags stop and settles")
	check(m.guns==first and is_equal_approx(initial,m.mass()),"unchanged inventory and mass")
	m.v=Vector2.UP*3.808
	m.sprinting=true
	for j in 20:m.draw(g.level,true,dt,false)
	m.aim=true
	m.draw(g.level,true,dt,false)
	check(not r.running and r.gear[0].visible and not r.carry.stored[0].visible,"immediate interrupt")
	m.aim=false
	m.v=Vector2.ZERO
	m.draw(g.level,true,dt,false)
	check(not r.running,"blocked movement exits run")
	g.switch_to(1)
	g.switch_to(0)
	check(g.active()==m and m.mode==0 and r.gear[0].visible,"F-key return preserves selected slot")

func low_checks():
	g.team=[g.roster[16],g.roster[1],g.roster[8],g.roster[3]]
	g.launch()
	press(KEY_E)
	var m=g.active()
	var r=m.rig
	var fx=g.markers
	var sk=r.pose_driver.rig
	g.ui.hide()
	g.guide.hide()
	g.vision.hide()
	fx.set_process(false)
	for a in g.squad:a.tag.hide()
	m.p=Vector2(-7.,24.)
	m.dir=Vector2.RIGHT
	var dt=1./60.
	var movie=rendered and "--record-low" in OS.get_cmdline_user_args()
	if movie:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/low_take"))
	for tick in 520:
		var low=tick>=45 and tick<480
		var key=clampi(floori((tick-90)/72.),0,3)
		var moving=tick>=90 and tick<378
		m.aim=tick>=378 and tick<480 or tick>=25 and tick<45
		m.v=[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP][key]*1.07 if moving else Vector2.ZERO
		m.p+=m.v*dt
		if tick==404:r.fire(true)
		m.draw(g.level,true,dt,low)
		var point=g.level.world(m.p,.95-.24*m.crouch)
		var view=Vector3(1.2,.59,3.95).rotated(Vector3.UP,-1.25*(smoothstep(136.,210.,tick)-smoothstep(320.,399.,tick)))
		g.cam.position=point+view
		g.cam.look_at(point+Vector3(.18,0.,0.))
		var mouse=g.cam.unproject_position(g.level.world(m.p+Vector2.RIGHT*(.4 if tick%2==0 else 7.)))
		fx.prepare(mouse)
		await frame(1)
		if tick in [21,42,82,122,192,268,352,401,414,478,515]:
			var expected=["low/forward","low/right","low/back","low/left"][key] if moving else ("low/aim" if m.aim else "low/ready") if low else r.AIM[1] if m.aim else r.READY[1]
			check(r.anim.current_animation==expected,"base "+expected+" at "+str(tick))
			var hip=sk.get_bone_global_pose(sk.find_bone("Hips")).origin
			check((hip.y<.79 if moving else hip.y<.50) if low else hip.y>.80,"hip "+str(hip.y))
			if tick==414:check(r.overlay.current_animation==r.LOW_ACTION,"kneeling action")
			if tick==478:check(r.overlay.current_animation==r.AIM[1],"returns to low aim")
			print("POSE ",tick," ",r.gear[1].global_basis.y.normalized()," ",r.overlay.current_animation)
			if tick in [21,82,401,414]:
				check(absf(r.gear[1].global_basis.y.normalized().z)<.08,"stable prop heading on frame "+str(tick))
			if rendered and not movie:await snap("89_"+str(tick))
		if movie:
			await RenderingServer.frame_post_draw
			g.get_viewport().get_texture().get_image().save_jpg("res://.godot/low_take/%04d.jpg"%tick,.96)
	# Rewind to precisely the same sample. Cursor distance must have no effect.
	for raised in [false,true]:
		m.aim=raised
		for n in 24:
			m.draw(g.level,true,dt,false)
			await frame(1)
		var samples=[]
		for d in [.35,8.]:
			fx.prepare(g.cam.unproject_position(g.level.world(m.p+m.dir*d)))
			if r.overlay.is_playing():r.overlay.seek(.13-dt,false)
			r.anim.seek(.13,true)
			samples.append(sk.get_bone_global_pose(sk.find_bone("RightHand")))
		check(samples[0].is_equal_approx(samples[1]),"same hand pose for near and far cursor "+str(raised))

func run(game):
	g=game
	g.crates.rng.seed=223
	g.wound_rng.seed=268
	g.fault_rng.seed=185
	g.events.rng.seed=37
	g.set_physics_process(false)
	rendered=DisplayServer.get_name()!="headless"
	seed(12345)
	if "--check-tom" in OS.get_cmdline_user_args() or "--check-callum" in OS.get_cmdline_user_args():
		await male_motion_checks("--check-callum" in OS.get_cmdline_user_args())
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--check-arthur" in OS.get_cmdline_user_args():
		await arthur_checks()
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--check-low" in OS.get_cmdline_user_args():
		await low_checks()
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--check-chloe" in OS.get_cmdline_user_args():
		await chloe_checks()
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--crowd" in OS.get_cmdline_user_args():
		await crowd_checks()
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--gate-sight" in OS.get_cmdline_user_args():
		g.team=[g.roster[17],g.roster[1],g.roster[8],g.roster[3]]
		g.launch()
		press(KEY_E)
		await gate_checks()
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--runners" in OS.get_cmdline_user_args():
		g.team=[g.roster[16],g.roster[1],g.roster[8],g.roster[3]]
		g.launch()
		press(KEY_E)
		await runner_checks()
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--rare-drops" in OS.get_cmdline_user_args():
		await rare_checks()
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--bolt-limits" in OS.get_cmdline_user_args():
		bolt_checks()
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--looks" in OS.get_cmdline_user_args():
		g.team=[g.roster[16],g.roster[1],g.roster[8],g.roster[3]]
		g.launch()
		press(KEY_E)
		await appearance_checks()
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--stances" in OS.get_cmdline_user_args():
		g.team=[g.roster[16],g.roster[6],g.roster[3],g.roster[12]]
		g.launch()
		press(KEY_E)
		await stance_checks()
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--stairs" in OS.get_cmdline_user_args():
		g.team=[g.roster[16],g.roster[6],g.roster[3],g.roster[12]]
		g.launch()
		press(KEY_E)
		await travel_checks()
		if "--arthur" in OS.get_cmdline_user_args():
			press(KEY_F2)
			check(g.active().row.name=="Arthur Bell","Arthur control test")
			g.take_spare(g.active())
		await sprint_to_cursor()
		await stair_markers()
		g.inventory=false
		g.note_time=0.
		g.lead=3
		for i in 4:
			var a=g.squad[i]
			a.bleeding=i==0 or i==3
			a.infected=i==1 or i==3
			a.hunger=[85.,50.,25.,0.][i]
			a.water=[50.,21.,0.,12.][i]
			a.post="후방" if i==0 else ""
			a.draw(g.level,i==g.lead,.016,false)
		await snap("71_squad_status")
		g.squad[2].gun().fault=2.
		check(g.ui.fault_speaker(g.squad[2]) and not g.ui.fault_speaker(g.active()),"NPC speech follows affected teammate")
		await snap("73_squad_call")
		g.squad[2].gun().fault=0.
		g.ui.high_contrast=true
		await snap("72_squad_contrast")
		check(g.ui.trimmed.is_empty(),"squad status labels fit in normal and high contrast modes")
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--marker-only" in OS.get_cmdline_user_args():
		g.team=[g.roster[16],g.roster[6],g.roster[3],g.roster[12]]
		g.launch()
		marker_checks()
		await snap("64_start")
		press(KEY_E)
		for i in 20:g.step_game(.016)
		var m=g.active()
		for slot in [0,1]:
			m.equip(slot)
			m.draw(g.level,true,.016,false)
			await frame(5)
			g.markers.refresh(g.cam.unproject_position(g.level.world(m.p+m.dir*4.)))
			check(m.rig.gear[slot].emitter.visible and not m.rig.gear[1-slot].emitter.visible,"module switches with slot "+str(slot))
		await blackout_checks()
		print("RESULT ",checks," checks, errors ",errors)
		g.get_tree().quit(errors.size())
		return
	if "--live-team" in OS.get_cmdline_user_args():
		await traverse()
		return
	await snap("01_team")
	if rendered:
		var initial=g.team
		for j in 5:
			g.team=g.roster.slice(j*4,j*4+4)
			await frame(2)
		g.team=initial
		await frame()
	check(g.roster.size()==20 and g.team.size()==4,"deck")
	check(g.deck and g.squad.is_empty() and g.team.all(func(r):return g.roster.has(r) and g.team.count(r)==1),"wait for confirmation with four unique cards")
	for row in g.roster:
		var person=g.Member.new(row)
		check(person.melee_kind()==("나이프" if person.num==15 else ""),"native melee only "+row.no)
		check(person.stuff.size()==int(row.inventory_slots) and person.slots()+person.worn.size()==[4,4,4,3,4,4,3,4,3,5,3,6,3,6,5,3,4,4,3,3][person.num-1] and person.slots()<=person.capacity and not person.gun().mags.is_empty() and person.gun().mags.min()>0,"equipment "+row.no)
		bag_equipment_check(person)
		check_starting_effects(person)
		person.root.free()
		person.flash.free()
		person.tag.free()
	g.note_time=0.
	var old=g.team.duplicate()
	if rendered:
		var click=InputEventMouseButton.new()
		click.position=g.ui.position+Vector2(730,753)
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=true
		g.get_viewport().push_input(click,true)
		check(g.selected.has(1),"deck mouse")
	else:g.change(1)
	g.change(2)
	g.change(3)
	check(g.selected==[1,2],"only two cards selectable")
	g.launch()
	check(g.deck and g.squad.is_empty(),"cannot lose a pending reroll by confirming")
	await snap("77_selected")
	g.reroll()
	check(g.team[0]==old[0] and g.team[3]==old[3] and not old.has(g.team[1]) and not old.has(g.team[2]) and g.team[1]!=g.team[2],"reroll two")
	var confirmed=g.team.duplicate()
	g.change(0)
	g.reroll()
	check(g.replaced==[1,2] and g.selected.is_empty() and g.team==confirmed,"no second reroll and only new cards marked")
	await snap("77_replaced")
	g.rerolled=false
	g.replaced.clear()
	old=g.team.duplicate()
	g.change(0)
	g.reroll()
	check(not old.has(g.team[0]) and old.slice(1)==g.team.slice(1),"reroll one")
	g.events.begin(g.roster,g.team)
	var pool=g.events.candidates.duplicate()
	check(pool.size()==16 and pool.has(old[0]) and g.team.all(func(r):return not pool.has(r)),"rerolled crew eligible, chosen excluded")
	var unique={}
	for i in 16:
		var row=g.events.reserve(str(i))
		unique[row.id]=true
	check(unique.size()==16 and g.events.reserve("extra").is_empty(),"no duplicate crew contacts")
	g.team=[g.roster[16],g.roster[6],g.roster[3],g.roster[12]]
	g.launch()
	marker_checks()
	check_gear_transfer()
	g.driver=1
	g.load_meter=95
	g.crush()
	check(g.restarted and g.load_meter==50 and g.stall==0,"Arthur")
	g.load_meter=95
	g.crush()
	check(g.stall==10.,"second stall")
	g.stall=0.
	g.step_game(.016)
	await snap("02_street")
	press(KEY_E)
	for i in 15:g.step_game(.016)
	check(not g.mounted and g.squad.size()==4,"dismount")
	squad_controls()
	await snap("03_team")
	await melee_checks()
	await survival_checks()
	if rendered:await audio_check()
	press(KEY_TAB)
	check(g.inventory,"bag input")
	await snap("04_inventory")
	if rendered:check(not g.markers.dots[g.lead].visible and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"inventory restores pointer")
	await check_kit_panel()
	if rendered:await test_panels()
	if rendered:await inventory_check()
	press(KEY_TAB)
	var m=g.active()
	sensory_check()
	await facing_check()
	await watch_check()
	press(KEY_V)
	check(m.auto,"automatic")
	press(KEY_V)
	check(not m.auto,"semi")
	press(KEY_1)
	press(KEY_V)
	check(m.kind()=="pistol" and not m.auto,"no pistol toggle")
	press(KEY_2)
	check(m.kind()=="rifle" and m.gun().mags.size()==3 and m.guns[0].mags.size()==2,"Chloe")
	var z=g.swarm.units[0]
	z.p=m.p+Vector2.UP*3.
	z.face=Vector2.DOWN
	z.goal=z.p
	for tick in 5:g.swarm.scan(z,.2)
	check(z.target==0,"sight")
	g.camera_step(1.)
	g.swarm.draw(0,z,.016)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	check(z.alarm>0 and g.swarm.visible_units[0],"alarm on detection")
	g.note_time=0.
	await snap("16_alert")
	await fault_check(m)
	seed(42)
	var n=m.gun().mags[0]
	g.shoot(m,-1)
	check(m.gun().mags[0]==n-1 and z.hp<100 and g.bonus>0,"hit, inventory and leadership")
	m.start_reload()
	m.tick(3.)
	print("mags ",m.gun().mags)
	check(m.gun().mags==[30,29,30],"reload")
	var hp=m.hp
	var before=g.feedback.emitted
	for i in 8:g.hurt(m)
	check(g.feedback.emitted-before==9,"eight impacts and one voiced response")
	check(m.hp==hp-40,"8 contacts")
	m.stop_bleeding()
	m.cure()
	z.p=m.p+Vector2.UP
	g.shove()
	check(z.stun>0 and m.energy==70,"escape")
	var guard=g.swarm.units[1]
	var guard_backup=guard.duplicate()
	guard.p=Vector2(9,-18)
	guard.state="idle"
	guard.recent=0.
	g.swarm.noise(Vector2(9,-17),9.,true,1)
	check(guard.state=="listen","room alert")
	g.swarm.noise(Vector2(9,-17),9.,true,1)
	check(guard.state=="search","repeated search")
	g.swarm.units[1]=guard_backup
	check(not g.level.line(Vector2(5,-16),Vector2(8,-16)),"wall occlusion")
	check(not g.level.line(Vector2(5,-14),Vector2(8,-14)),"door")
	m.hp=100
	m.engaged=0.
	for unit in g.swarm.units:
		unit.target=-1
		unit.state="idle"
	for person in g.squad:person.focus=null
	check(go(Vector2(0,3)),"descend")
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	await snap("05_steps")
	check(go(Vector2(0,-6)),"hall")
	g.note_time=0.
	for u in g.swarm.units:u.alarm=0.
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	await snap("06_hall")
	m.dir=Vector2.UP
	g.camera_step(1.)
	await snap("28_gates")
	check(go(Vector2(-4.9,-14)),"reach west door")
	g.interact()
	check(g.level.doors[0].open,"open workshop")
	check(go(Vector2(-9,-17)),"parts")
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	g.interact()
	g.work(5.)
	check(not g.secured("parts") and not g.opened.is_empty(),"manual pickup")
	grab_objective("parts")
	check(g.secured("parts"),"parts found")
	g.busy=0
	check(go(Vector2(5,-16)),"office wall")
	m.dir=Vector2.RIGHT
	press(KEY_C)
	for i in 15:
		for a in g.squad:a.draw(g.level,a==m,.016,true)
	g.camera_step(1.)
	await snap("13_cover")
	press(KEY_C)
	check(go(Vector2(1,-14)),"exit office")
	m.dir=Vector2.DOWN
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	await snap("07_dark")
	press(KEY_F)
	m.draw(g.level,true,.016,false)
	check(m.flash.visible and g.squad.all(func(a):return a.flashlight or a.hp<=0),"manual F enables squad in lit area")
	await snap("08_light")
	press(KEY_F)
	m.draw(g.level,true,.016,false)
	check(not m.flash.visible,"torch off")
	press(KEY_F)
	if rendered:
		await frame(50)
		var times=[]
		for t in 180:
			var us=Time.get_ticks_usec()
			g.step_game(1./60.)
			await frame(1)
			times.append(Time.get_ticks_usec()-us)
		times.sort()
		print("PERF ",g.get_viewport().get_visible_rect().size," FPS ",180000000./times.reduce(func(a,b):return a+b,0)," 1pct ",2000000./(times[-1]+times[-2])," draw ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," seen ",g.swarm.sight_tests)
		await snap("09_combat")
	g.busy=0.
	for a in g.squad:
		a.hp=int(a.row.hp)
		a.engaged=0.
	for unit in g.swarm.units:unit.target=-1
	check(go(Vector2(0,-17.8)),"corridor access")
	m.dir=Vector2.UP
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	await snap("33_passage")
	check(go(Vector2(0,-37)),"blue hall")
	g.events.update(g,.01)
	check(not g.events.available(),"cannot contact from middle of hall")
	m.dir=Vector2(-.84,-.54)
	g.note_time=0.
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	await snap("26_blue")
	g.events.update(g,9.)
	g.events.update(g,1.)
	check(g.events.met.is_empty(),"no auto encounter")
	check(go(Vector2(0,-50)),"B2 stairs")
	m.dir=Vector2.UP
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	await snap("10_stairs")
	check_stair_sight(m)
	check(go(Vector2(0,-62)),"platform entry")
	m.dir=Vector2.UP
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	await snap("12_platform")
	check(go(Vector2(6,-67)),"platform access")
	m.dir=Vector2(.84,-.54)
	g.camera_step(1.)
	for a in g.squad:a.draw(g.level,a==m,.016,false)
	await snap("27_train")
	for part in [[-122,"49_hall"],[-151,"50_dark"],[-175,"51_plant"]]:
		check(go(Vector2(0,part[0])),"north route "+part[1])
		m.dir=Vector2.UP
		g.update_lamps()
		g.camera_step(1.)
		for a in g.squad:a.draw(g.level,a==m,.016,false)
		await snap(part[1])
	check(go(Vector2(3,-198)),"end depot")
	m.dir=m.p.direction_to(g.level.stations[5].at+Vector2(0,.48))
	g.update_lamps()
	if g.team_light:press(KEY_F)
	check(not g.in_reach(g.level.stations[5]),"cannot search unseen chest")
	press(KEY_F)
	g.interact()
	g.work(5.)
	grab_objective("fuel")
	check(g.secured("fuel"),"fuel found")
	check(go(Vector2(2.5,15)),"return")
	for tick in 480:
		for i in range(1,4):g.follow(i,g.squad[i],1./60.)
	print("positions ",g.squad.map(func(a):return a.p))
	g.mount_change()
	check(g.mounted and g.completed,"extraction")
	var arthur=g.squad[1]
	var slots=arthur.slots()
	g.take_spare(arthur)
	arthur.gun().mags[0]-=2
	g.return_spare(arthur)
	check(arthur.kind()=="pistol" and arthur.slots()==slots,"return borrowed rifle")
	g.take_spare(arthur)
	check(arthur.gun().mags[0]==28 and not arthur.gun().worn,"spare rounds persist")
	g.return_spare(arthur)
	var idx=m.stuff.find("기념품점 초콜릿")
	g.transfer(0,idx,1)
	arthur.hp-=10
	g.use_supply(arthur,arthur.stuff.find("기념품점 초콜릿"))
	check(not arthur.stuff.has("기념품점 초콜릿") and m.stuff.count("기념품점 초콜릿")==1 and arthur.hp==arthur.row.hp-2,"transfer and consume")
	await tutorial_checks()
	await blackout_checks()
	await contact_checks()
	print("TRIM ",g.ui.trimmed)
	if rendered:check(g.ui.trimmed.is_empty(),"no clipped labels")
	print("RESULT ",checks," checks, errors ",errors)
	if not rendered:
		# The headless suite can finish inside one audio mix interval.
		g.feedback.empty_player.stop()
		for player in g.find_children("*","AudioStreamPlayer3D",true,false):player.stop()
		await g.get_tree().create_timer(.25).timeout
	g.get_tree().quit(0 if errors.is_empty() else 1)
