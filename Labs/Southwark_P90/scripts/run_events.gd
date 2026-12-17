extends RefCounted

var candidates=[]
var contacts={}
var rng=RandomNumberGenerator.new()
var speaker={}
var message=""

func begin(roster,team):
	visits.clear()
	stage=""
	markets.clear()
	met.clear()
	departures.clear()
	goods_given.clear()
	picked_up.clear()
	zone=""
	close()
	candidates.clear()
	contacts.clear()
	speaker={}
	message=""
	var chosen=team.map(func(r):return r.id)
	for row in roster:
		if row.id not in chosen:candidates.append(row)

# Claim at most one unused, non-squad roster entry for each event in this run.
func reserve(event_id):
	if contacts.has(event_id):return contacts[event_id]
	if candidates.is_empty():return {}
	var row=candidates.pop_at(rng.randi_range(0,candidates.size()-1))
	contacts[event_id]=row.duplicate(true)
	return contacts[event_id]

const MARKETS={
	"ticket":["물병","붕대","에너지 바","커피","단백질 바","나이프"],
	"hall_radio":["항생제","물병","붕대","통조림","커피","에너지 바"],
	"platform":["통조림","항생제","물병","붕대","나이프","단백질 바"]
}
const VALUES={"물병":10,"붕대":12,"에너지 바":8,"커피":6,"단백질 바":10,"나이프":25,"통조림":15,"항생제":26,"배달 도시락":13,"초콜릿":6,"엔진 오일":20,"장갑":7,"손전등":13,"커피 보온병":12}
var markets={}
var met={}
var departures=[]
var reserve_member=null
var zone=""
var opened=false
var seller=0
var give=[]
var take=[]
var response=""
var farewell=""
var picked_up={}
var goods_given={}

func headcount(g):
	var count=1 if reserve_member!=null else 0
	for m in g.squad:
		if m.hp>0 or m.down>0:count+=1
	return count

func vacancy(g):
	for i in 4:
		if g.squad[i].hp<=0 and g.squad[i].down<=0.:return i
	return -1

const WANTS=["물병","붕대","통조림","에너지 바","단백질 바","초콜릿","커피","항생제"]
const DC=11
const Actor=preload("res://scripts/actor.gd")
var visits={}
var stage=""
var timer=0.
var roller=RandomNumberGenerator.new()

func room_for(g):
	var m=g.active()
	for key in g.level.shelters:
		var door=g.level.shelters[key]
		if key=="relief":
			if not g.mounted or vacancy(g)<0 or g.tank_pos.distance_to(door.p)>6.5 or absf(g.tank_speed)>.55:continue
			var id=key
			while picked_up.has(id):id+="_next"
			return id
		if g.mounted or picked_up.has(key):continue
		var point=door.p-Vector2(.28*door.side,0.)
		if visits.has(key) and visits[key].success:
			var person=visits[key].at
			if m.p.distance_to(person)<=2.15 and g.level.line(m.p,person) and g.level.illuminated(m,person):return key
		if m.p.distance_to(door.p)>2.1 or absf(m.p.y-door.p.y)>1.15:continue
		if (m.p.x-door.p.x)*door.side>0. or not g.level.line(m.p,point) or not g.level.illuminated(m,point):continue
		return key
	return ""

func update(g,dt):
	if opened:return
	for key in visits:
		var v=visits[key]
		if v.has("body"):
			v.body.visible=not g.mounted and not picked_up.has(key) and g.visible_from(g.active(),v.at)
	if g.inventory or g.ui.help_open or not g.opened.is_empty() or g.completed or g.lost:return
	var location=room_for(g)
	if location==zone:return
	zone=location
	speaker={}
	if zone=="":return
	speaker=reserve(zone)
	if speaker.is_empty():return
	if not visits.has(zone):
		visits[zone]={door=g.level.shelters["relief" if zone.begins_with("relief") else zone],want=WANTS[rng.randi_range(0,WANTS.size()-1)],tries=0,success=false,roll=0,total=0}
		markets[zone]=MARKETS.get(zone,MARKETS.ticket).duplicate()
	message="문을 열었습니다. 필요한 물건이 있나요?"

func available():
	return zone!="" and not speaker.is_empty() and not picked_up.has(zone)

func trading():
	return opened and stage=="trade" and available() and visits[zone].success

func options(g):
	var best=null
	var has_item=false
	for m in g.squad:
		if m.hp<=0:continue
		if best==null or m.stat("speech")>best.stat("speech"):best=m
		for s in m.stuff:
			var wanted=visits[zone].want
			if wanted in ["붕대","항생제"]:
				if m.doses(s,wanted)>0:has_item=true
			elif s.get_slice(" (",0).contains(wanted):has_item=true
	var speech=floori(best.stat("speech"))
	var skill=clampi(floori(speech/20.),1,5)
	var item=2 if has_item else 0
	return {name=best.row.name,speech=speech,skill=skill,item=item,chance=clampi(11-DC+skill+item,0,10)*10}

func roll(g):
	if not opened or stage!="talk" or not available():return
	var v=visits[zone]
	if v.tries>=2 or v.success:return
	var bonuses=options(g)
	v.tries+=1
	v.roll=roller.randi_range(1,10)
	v.total=v.roll+bonuses.skill+bonuses.item
	v.bonuses=bonuses
	stage="rolling"
	timer=.68

func animate(g,dt):
	if not opened or stage in ["trade","talk"]:return
	var v=visits[zone]
	timer-=dt
	if stage=="rolling" and timer<=0.:
		if v.total<DC:stage="talk"
		else:
			stage="success"
			timer=.85
	elif stage=="success" and timer<=0.:
		v.success=true
		v.door.locked=false
		g.level.set_door(v.door,true)
		g.camera_step(.5)
		v.body=Actor.create_avatar(speaker.id)
		v.body.scale*=Actor.visual_scale(speaker.id)
		g.level.add_child(v.body)
		v.at=v.door.inside
		v.body.position=g.level.world(v.at)
		v.body.rotation.y=-v.door.side*PI*.5
		v.anim=v.body.find_children("*","AnimationPlayer",true,false)[0]
		v.anim.play("walk",.1,1.18)
		stage="exit"
		timer=2.
	elif stage=="exit":
		var t=clampf((1.68-timer)/1.54,0.,1.)
		var end=v.door.p-Vector2(.66*v.door.side,0.)
		end.y+=.89 if g.active().p.y<=end.y else -.89
		v.at=v.door.inside.lerp(end,t)
		v.body.position=g.level.world(v.at)
		if not g.mounted:
			var m=g.active()
			var face=m.p.direction_to(v.at)
			if face!=Vector2.ZERO:
				m.dir=face
				m.draw(g.level,true,dt,g.sneaking)
				# Bring the cone up from the floor to the visitor during the walkout.
				if m.flashlight and timer>0.:
					m.lamp_target=g.level.world(v.at,1.32)
					m.align_lamp()
				g.camera_step(dt)
		if timer<=0.:
			v.anim.play("idle",.15)
			if not g.mounted:
				var to=v.at.direction_to(g.active().p)
				v.body.rotation.y=atan2(to.x,to.y)
			begin_trade(g)
	g.ui.refresh()

func select(i):
	seller=i
	give.clear()
	take.clear()
	response=""

func eligible(m,roll):
	return m.hp>0 and m.num!=8 and m.stat("morale")<=10. and roll<10

func meet(g):
	if opened or g.busy>0. or g.inventory or g.lost or g.completed:return
	update(g,0.)
	if not available():return
	opened=true
	g.fired=false
	g.holding=false
	g.aim=false
	g.ui.help_open=false
	var v=visits[zone]
	if not g.mounted:
		var m=g.active()
		m.dir=m.p.direction_to(v.at if v.success else v.door.p)
		m.v=Vector2.ZERO
		m.draw(g.level,true,.016,g.sneaking)
		g.camera_step(.3)
	if v.success:begin_trade(g)
	else:stage="talk"
	g.ui.refresh()

func begin_trade(g):
	stage="trade"
	farewell=""
	if not met.has(zone):
		met[zone]=true
		# Evaluate the original party once, before promoting anyone from the tank.
		var party=g.squad.duplicate()
		if reserve_member!=null:party.append(reserve_member)
		for m in party:
			if eligible(m,rng.randi_range(0,99)):leave(g,m)
		refill(g)
		if g.active().hp<=0:
			for i in 4:
				if g.squad[i].hp>0:
					if g.mounted:g.lead=i
					else:g.switch_to(i)
					break
		if g.active().hp<=0:
			opened=false
			g.lost=true
			return
		if g.squad[g.driver].hp<=0:g.driver=g.lead
	g.fired=false
	g.holding=false
	g.aim=false
	g.ui.help_open=false
	select(g.lead)
	g.ui.refresh()

func leave(g,m):
	if m.grabber>=0:g.swarm.release_runner(m.grabber)
	farewell+=(" · " if farewell!="" else "")+m.row.name.get_slice(" ",0)
	departures.append({id=m.row.id,gear=m.worn.duplicate(true),items=m.stuff.duplicate(),guns=m.guns.duplicate(true),ammo=m.packs.duplicate()})
	if g.borrower==m:
		g.borrower=null
		g.stowed={}
		g.spare=false
	for id in m.looted:g.replace_objective(id)
	m.looted.clear()
	m.stuff.fill("")
	m.worn.clear()
	m.packs.clear()
	for weapon in m.guns:
		if not weapon.is_empty():weapon.mags=[0]
	m.hp=0
	m.down=0.
	m.departed=true
	m.root.hide()
	if m==reserve_member:
		reserve_member=null
		m.rig.crew=null
		m.root.queue_free()

func refill(g):
	var seat=vacancy(g)
	if seat<0 or reserve_member==null:return
	var old=g.squad[seat]
	var replacement=reserve_member
	reserve_member=null
	replacement.hotkey="F%d"%(seat+1)
	replacement.p=old.p if old.departed else g.active().p
	replacement.dir=g.active().dir
	g.squad[seat]=replacement
	g.team[seat]=replacement.row
	old.rig.crew=null
	old.root.queue_free()
	replacement.root.visible=not g.mounted
	replacement.draw(g.level,replacement==g.active(),.016,g.sneaking)
	for z in g.swarm.units:
		if z.target==seat or z.seen==seat:
			z.target=-1
			z.seen=-1
			z.state="idle" if z.hp>0 else "dead"
			z.wind=-1.

func recruit(g):
	if not trading() or headcount(g)>=5 or reserve_member!=null:return
	reserve_member=g.Member.new(speaker)
	reserve_member.build(g)
	reserve_member.hotkey="대기"
	picked_up[zone]=true
	if visits[zone].has("body"):visits[zone].body.hide()
	refill(g)
	select(g.lead)
	response=speaker.name+" 합류   ·   "+("전차 대기" if reserve_member!=null else "수색 분대 보충")

func close():
	if stage in ["rolling","success","exit"]:return
	stage=""
	opened=false
	give.clear()
	take.clear()

func price(s):
	if s=="" or s.begins_with("#") or s.begins_with("@") or s.contains("열쇠") or s in ["연료통","정비 부품"]:return 0
	var amount=preload("res://scripts/member.gd").medicine_count(s)
	if amount>0:return VALUES.get(s.get_slice(" ",0),10)*amount
	var key=s.get_slice(" (",0).get_slice(" [",0)
	if key.contains("초콜릿"):return VALUES["초콜릿"]
	return VALUES.get(key,10)

func toggle(index,ours):
	var list=give if ours else take
	if list.has(index):list.erase(index)
	else:list.append(index)
	response=""

func quote(g):
	var m=g.squad[seller]
	var stock=markets[zone]
	var payment=0
	var cost=0
	var kg=m.mass()
	for i in give:
		var s=m.stuff[i]
		if price(s)==0 or m.looted.values().has(s):return [0,0,"거래 불가"]
		payment+=price(s)
		kg-=m.item_mass(s)
	for i in take:
		var s=stock[i]
		if price(s)==0:return [0,0,"재고 없음"]
		cost+=price(s)
		kg+=m.item_mass(s)
	var demand=ceili(cost*1.3)
	var why=""
	if not available() or m.hp<=0:why="거래 불가"
	elif take.is_empty():why="받을 물품 선택"
	elif payment<demand:why="가치 %d 부족"%(demand-payment)
	elif m.slots()+take.size()-give.size()>m.capacity:why="가방 공간 부족"
	elif kg>m.limit()*1.25:why="무게 초과"
	return [payment,demand,why]

func barter(g):
	if not trading() or quote(g)[2]!="":return
	var m=g.squad[seller]
	var stock=markets[zone]
	if not goods_given.has(zone):goods_given[zone]=[]
	for i in give:
		goods_given[zone].append(m.stuff[i])
		m.stuff[i]=""
	for i in take:
		m.place(stock[i])
		stock[i]=""
	select(seller)
	response="교환 완료   ·   "+m.row.name+"의 가방에 넣었습니다."
