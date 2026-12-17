extends RefCounted
const Melee=preload("res://scripts/melee.gd")
const Gear=preload("res://scripts/gear.gd")
const Rare=preload("res://scripts/rare_loot.gd")
var swing_left=0.
var swing_pending=false
var swing_item=""
var melee_selected=false

func melee_kind():
	return "" if num==19 else Melee.kind(worn.get("근접",""))

const Rig=preload("res://scripts/actor.gd")
const GUNS={
 "pistol":["권총",13,.32,1.4,30.],
 "rifle":["소총",30,.14,2.1,45.],
 "shotgun":["샷건",6,.87,2.6,45.],
 "bolt_action":["볼트액션",5,1.25,2.3,45.]
}
var row
var num:int
var hp:int
var capacity:int
var worn={}
var post=""
var station=Vector2.ZERO
var watch_dir=Vector2.UP
var glance_wait=0.
var glance_offset=0.
var glance_index=0
var turn_rate=0.
var settle=0.
var voice_wait=0.
const GEAR=["근접","몸통","머리","손","가방","도구","통신","소품","발","허리"]
const CATEGORIES={"근접":["나이프","쇠파이프","야구방망이","빠루"],"몸통":["조끼","앞치마"],"머리":["헬멧","베레모","안경"],"손":["장갑","회중시계"],"가방":["eqp_backpack","eqp_delivery_bag","eqp_gym_bag","구급 가방","약 가방","핸드백"],"도구":["멀티툴","철사 절단기","손전등","카메라","청진기","나침반","탄띠","공구 벨트"],"통신":["무전기","스마트폰"],"소품":["아이 사진","낡은 성경"]}

static func category(item):
	match Gear.id(item):
		"eqp_pocket_watch","eqp_keepsake":return "소품"
		"eqp_boots":return "발"
		"eqp_overalls":return "몸통"
		"eqp_headlamp":return "머리"
		"eqp_binoculars":return "도구"
		"eqp_hip_bag","eqp_delivery_bag","eqp_gym_bag","eqp_backpack":return "가방"
		"eqp_toolbelt","eqp_medpouch","eqp_holster":return "허리"
	for key in CATEGORIES:
		for word in CATEGORIES[key]:
			if item.contains(word):return key
	return ""

static func unpack(row_data):
	var equipped={}
	var items=[]
	for s in row_data.items.split("|"):
		var key=category(s)
		if key!="" and not equipped.has(key) and (key=="가방" or s.contains("[eqp_") or (int(row_data.no)!=19 and Melee.kind(s)!="")):
			equipped[key]=s
			continue
		var name_part=s.get_slice(" (",0)
		var suffix=name_part.get_slice(" ",name_part.get_slice_count(" ")-1)
		if suffix.is_valid_int() and int(suffix)>0:
			var one=s.replace(name_part,name_part.trim_suffix(" "+suffix))
			for n in int(suffix):items.append(one)
		else:items.append(s)
	return [equipped,items]

# Medical bags keep their sealed contents in the original roster string until opened.
const PACKED_BAGS=["구급 가방","약 가방","핸드백"]
const MEDICINES=["붕대","항생제","진통제","지혈대","진정제"]

static func bag_bonus(item):
	var slots=Gear.value(item,"slots")
	if slots>0:return slots
	if item.begins_with("핸드백"):return 1
	return 2 if category(item)=="가방" else 0

func bag_size(item):
	return int(row.inventory_base)+bag_bonus(item)

static func contents(item):
	if not item.contains(" (") or item.get_slice(" (",0) not in PACKED_BAGS:return []
	var stacks=[]
	for pair in item.get_slice(" (",1).get_slice(")",0).split(", "):
		var kind=pair.get_slice(" ",0)
		var qty=pair.get_slice(" ",1)
		if kind not in MEDICINES or not qty.is_valid_int() or int(qty)<1:return []
		stacks.append(kind if int(qty)==1 else pair)
	return stacks

func open_bag(index=-1):
	if hp<=0 or index< -1 or index>=stuff.size():return "지금은 열 수 없습니다"
	var item=worn.get("가방","") if index==-1 else stuff[index]
	var stacks=contents(item)
	if stacks.is_empty():return "꺼낼 물품이 없습니다"
	var missing=stacks.size()-stuff.count("")
	if missing>0:return "빈칸이 %d칸 더 필요합니다  ·  내용물은 그대로 보관됩니다"%missing
	var name_only=item.get_slice(" (",0)
	if index==-1:worn["가방"]=name_only
	else:stuff[index]=name_only
	for stack in stacks:place(stack)
	return name_only+" 개봉   ·   "+"   /   ".join(stacks)

static func medicine_count(item):
	var kind=item.get_slice(" ",0)
	if kind not in MEDICINES:return 0
	if item==kind:return 1
	var qty=item.get_slice(" ",1)
	return int(qty) if qty.is_valid_int() else 0

func change_gear(key,index=-1):
	if hp<=0 or not GEAR.has(key) or (key=="근접" and swing_left>0.):return false
	var incoming=""
	if index>=0:
		if index>=stuff.size():return false
		incoming=stuff[index]
		if category(incoming)!=key or (num==19 and key=="근접"):return false
	var out=worn.get(key,"")
	if incoming==out:return false
	var size_after=bag_size(incoming) if key=="가방" else capacity
	var next_items=stuff.duplicate()
	if index>=0:next_items[index]=out
	else:
		var free=next_items.find("")
		if free<0:return false
		next_items[free]=out
	if size_after<capacity:
		if capacity-next_items.count("")>size_after:return false
		next_items=next_items.filter(func(s):return s!="")
	while next_items.size()<size_after:next_items.append("")
	stuff=next_items
	capacity=size_after
	if incoming=="":worn.erase(key)
	else:worn[key]=incoming
	if key=="근접" and melee_kind()=="":melee_selected=false
	return true

var stuff=[]
var packs={}
var crouch=0.
const FAULT_PERCENT=7
const FAULT_DURATION=2.
var guns=[{},{}]
var mode=0
var auto=false
var root=Node3D.new()
var rig=Rig.new()
var flash=SpotLight3D.new()
var lamp_target=Vector3.ZERO
var tag=Label3D.new()
var p=Vector2.ZERO
var dir=Vector2.UP
var v=Vector2.ZERO
var gait_velocity=Vector2.ZERO
var cooldown=0.
var reloading=-1.
var engaged=0.
var step=0.
var energy=100.
var grabber=-1
var sprinting=false:
	set(value):
		sprinting=value
		if not value:full_sprint=false
var full_sprint=false
const RUN_DRAIN=12.*.80
const SPRINT_DRAIN=12.*1.20
var winded=false
var hunger=60.
var hotkey=""
var departed=false
var morale_loss=0.

const STATS=["aim","driving","mechanic","scavenge","medic","strength","speech","morale"]
const DAY_SECONDS=1200.
const FOOD_PER_DAY=50.
var starvation=0.
const WATER_PER_DAY=100.
const DRY_LIMIT=DAY_SECONDS*.5
var water=60.
var dehydration=0.
const BLEED_INTERVAL=20.
var bleeding=false
var infected=false
var bleed_elapsed=0.
var recovery=0.

func gear_value(key):
	var total=0
	for item in worn.values():total+=Gear.value(item,key)
	return total

func run_day():
	var scene=root.get_parent()
	return floori(scene.elapsed/DAY_SECONDS) if scene!=null else 0

func morale_aura():
	var best=Gear.value(worn.get("머리",""),"aura") if hp>0 and not departed else 0
	var scene=root.get_parent()
	if scene!=null:
		for ally in scene.squad:
			if ally.hp>0 and not ally.departed:
				best=maxi(best,Gear.value(ally.worn.get("머리",""),"aura"))
	return best

func gear_stat(key):
	var extra=gear_value(key)
	if key=="morale":
		extra+=morale_aura()
		var token=worn.get("소품","")
		if token.begins_with("아이 사진"):
			extra+=maxi(0,Gear.value(token,"family_first_day")-run_day())-Gear.value(token,"morale")
	if num==1 and key in ["aim","mechanic"] and Gear.id(worn.get("머리",""))!="eqp_reading_glasses":
		extra-=Gear.value("돋보기 안경","penalty")
	return extra

func gear_info(item):
	return Gear.description(item,run_day(),num)

func move_factor():
	return 1.+.01*(Gear.value(worn.get("몸통",""),"move")+Gear.value(worn.get("발",""),"move"))

func footstep_factor():
	return 1.+.01*Gear.value(worn.get("발",""),"noise")

func treatment_speed():
	return 1.+.01*gear_value("treatment")

func reload_speed():
	return 1.+.01*(gear_value("reload")+gear_value("shell_reload" if kind()=="shotgun" else "mag_reload"))

func absorb_impact(damage:int):
	return Gear.absorb(worn,damage)

func armor():
	return Gear.durability(worn.get("몸통",""))+Gear.durability(worn.get("머리",""))

func stat(key):
	var base=maxf(0.,row[key]-morale_loss) if key=="morale" else row[key]
	var value=clampf(base+gear_stat(key),0.,100.)*(.8 if infected else 1.)
	if key=="strength" and hunger<=0.:value=maxf(0.,value-5.)
	return value

func conditions():
	if bleeding:return "출혈·감염" if infected else "출혈"
	return "감염" if infected else ""

# Independent rolls in [0, 99]. Repeated injuries never stack or postpone a blood loss tick.
func apply_exposure(bleed_roll,infection_roll):
	var bleed_hit=bleed_roll<10
	var infection_hit=infection_roll<7
	if not bleed_hit and not infection_hit:return
	if bleed_hit:bleeding=true
	if infection_hit:infected=true
	recovery=0.

func stop_bleeding():
	bleeding=false
	bleed_elapsed=0.

func cure():
	infected=false
	recovery=0.

func eat(amount):
	if amount<=0.:return
	hunger=minf(100.,hunger+amount)
	starvation=0.

func drink(amount):
	if amount<=0.:return
	water=minf(100.,water+amount)
	dehydration=0.

func tick_survival(dt):
	if hp<=0:return
	var wet_time=water*DAY_SECONDS/WATER_PER_DAY
	water=maxf(0.,water-dt*WATER_PER_DAY/DAY_SECONDS)
	if water<.000001:
		water=0.
		dehydration+=maxf(0.,dt-wet_time)
	var fed_time=hunger*DAY_SECONDS/FOOD_PER_DAY
	hunger=maxf(0.,hunger-dt*FOOD_PER_DAY/DAY_SECONDS)
	if hunger<.000001:hunger=0.
	if infected:
		if bleeding:recovery=0.
		else:
			recovery+=minf(dt,fed_time)
			if recovery>=DAY_SECONDS-.000001:cure()
			elif hunger<=0.:recovery=0.
	if hunger<=0.:
		starvation+=maxf(0.,dt-fed_time)
	if dehydration>=DRY_LIMIT-.000001 or starvation>=DAY_SECONDS-.000001:
		hp=0
		return
	if bleeding:
		bleed_elapsed+=dt
		var loss=floori((bleed_elapsed+.000001)/BLEED_INTERVAL)
		if loss>0:
			bleed_elapsed=maxf(0.,bleed_elapsed-loss*BLEED_INTERVAL)
			hp=maxi(0,hp-loss)
			blink=.32

func status_text():
	var text=conditions()
	if hunger<=0.:text+=("·" if text!="" else "")+"굶주림"
	if water<=0.:text+=("·" if text!="" else "")+"갈증"
	return text

func walk_factor():
	return .7 if water<=0. else 1.

func run_speed(requested=INF):
	return minf(requested,4.6*(.75 if num==7 else 1.))*(.5 if water<=0. else 1.)

var shield=0.
var blink=0.
var down=0.
var daily=false
var flashlight=false
var aim=false
var fired=0
var bandages:int:
	get:return supply_count("붕대")
var antibiotics:int:
	get:return supply_count("항생제")

func doses(s,kind):
	if s.get_slice(" (",0) in PACKED_BAGS:return 0
	if s.get_slice(" ",0)==kind:return medicine_count(s)
	if not s.contains(kind+" "):return 0
	return int(s.get_slice(kind+" ",1).get_slice(",",0).get_slice(")",0))

func supply_count(kind):
	var count=0
	for s in stuff:count+=doses(s,kind)
	return count

func spend_supply(kind,index=-1):
	for i in stuff.size():
		if index>=0 and index!=i:continue
		var s=stuff[i]
		var n=doses(s,kind)
		if n<1:continue
		if medicine_count(s)>0:stuff[i]="" if n==1 else kind if n==2 else kind+" "+str(n-1)
		elif n==1 and s.ends_with("("+kind+" 1)"):stuff[i]=""
		else:stuff[i]=s.replace(kind+" "+str(n),kind+" "+str(n-1))
		return true
	return false

var use_count=0
var danger=INF
var escape=Vector2.ZERO
var retreat_dir=Vector2.ZERO
var stride=0.
var spread=0.
var aim_sway=Vector2.ZERO
var focusing=false
var focus_amount=0.
var focus_exhausted=false

func focus_cost()->float:
	return lerpf(16.,6.,stat("strength")*.01)

func focus_scale(skill:float)->float:
	return lerpf(1.,lerpf(.55,.14,clampf(skill*.01,0.,1.)),focus_amount)

func stop_focus():
	focusing=false
	focus_amount=0.
	focus_exhausted=false

func update_exertion(shift:bool,dt:float):
	var ready=aim and not melee_selected and not sprinting and reloading<0. and swing_left<=0. and hp>0 and grabber<0 and gun().fault<=0.
	if not shift or not aim:focus_exhausted=false
	focusing=ready and shift and not focus_exhausted and not winded and energy>0.
	if focusing:
		energy=maxf(0.,energy-dt*focus_cost())
		if energy<=0.:
			focus_exhausted=true
			winded=true
			focusing=false
	else:
		var drain=SPRINT_DRAIN if full_sprint else RUN_DRAIN
		energy=clampf(energy+dt*(-drain if sprinting and v.length_squared()>.01 else 7.),0.,100.)
	focus_amount=move_toward(focus_amount,1. if focusing else 0.,dt*4.) if ready else 0.

# Deflection per unit of projected target distance, sampled once per physics step.
# Independent frequencies keep breathing and fine hand tremor continuous.
static func sway_sample(t:float,skill:float,low:float,speed:float)->Vector2:
	var inexperience=1.-clampf(skill*.01,0.,1.)
	var amplitude=.006+.072*pow(inexperience,1.45)
	var breath=Vector2(.59*sin(3.14*t)+.27*cos(5.53*t),.55*sin(2.41*t+.74)+.26*sin(6.17*t))
	var tremor=Vector2(.10*sin(15.7*t)+.05*cos(24.3*t),.12*cos(12.6*t)+.055*sin(26.8*t))
	return (breath+tremor).limit_length()*amplitude*lerpf(1.,.66,low)*(1.+.35*smoothstep(.1,1.5,speed))

func weapon_sway()->float:
	return .70 if kind()=="bolt_action" and gun().get("starter",false) else 1.

func update_sway(time:float,bonus:float,base_scale:float=1.):
	aim_sway=Vector2.ZERO
	if not aim or melee_selected or sprinting or reloading>=0 or hp<=0 or grabber>=0:return
	var skill=stat("aim")+bonus
	aim_sway=sway_sample(time+num*1.71,skill,crouch,v.length())*base_scale*weapon_sway()*focus_scale(skill)

func update_spread(dt):
	var speed=v.length()
	var backward=clampf(-v.normalized().dot(dir),0.,1.)
	var target=clampf((speed-.12)/1.45,0.,1.)*(.115+.095*backward)
	spread=move_toward(spread,target,dt*(1.9 if target>spread else .78))

var focus=null
var check=0.
var rescue=null
var rescue_time=0.
var noise=0.
var looted={}
var start_kg=0.
func _init(r):
	row=r.duplicate(true)
	num=int(row.no)
	hp=int(row.hp)
	var layout=unpack(row)
	worn=layout[0]
	capacity=bag_size(worn.get("가방",""))
	stuff=layout[1]
	while stuff.size()<capacity:stuff.append("")
	var kind="pistol"
	if row.weapon_class=="산탄총":kind="shotgun"
	elif row.weapon_class=="소총":kind="bolt_action" if num in [9,16,19] else "rifle"
	var rounds=int(row.ammo.get_slice(" ",1).get_slice("발",0))
	if num==17:
		add_gun("pistol",26,true)
		rounds=90
	add_gun(kind,rounds,true)
	if num==4:use_count=2
	start_kg=mass()

func add_gun(kind,rounds,starter=false):
	var slot=0 if kind=="pistol" else 1
	var cap=int(GUNS[kind][1])
	if kind=="pistol":cap={1:6,4:17,8:15,11:15,12:16,15:15,20:6}.get(num,13)
	if kind=="shotgun" and num in [5,10]:cap=2
	if guns[slot].is_empty():
		guns[slot]={id=kind,cap=cap,mags=[],worn=starter,fault=0.,starter=starter,condition="고물" if starter else "일반"}
		mode=slot
	while rounds>0:
		guns[slot].mags.append(mini(rounds,cap))
		rounds-=cap

func gun():
	return guns[mode]

func kind():
	return gun().id

func equip(k):
	if guns[k].is_empty():return false
	melee_selected=false
	if mode!=k:reloading=-1.
	mode=k
	rig.equip(mode)
	return true

func start_reload():
	if melee_selected or swing_left>0.:return false
	if gun().fault>0. or reloading>=0 or gun().mags.max()<=gun().mags[0]:return false
	reloading=GUNS[kind()][3]/reload_speed()
	rig.reload()
	return true

func tick(dt):
	for item in guns:
		if not item.is_empty() and item.fault>0.:item.fault=maxf(0.,item.fault-dt)
	cooldown=maxf(0.,cooldown-dt)
	engaged=maxf(0.,engaged-dt)
	blink=maxf(0.,blink-dt)
	shield=maxf(0.,shield-dt)
	noise=maxf(0.,noise-dt)
	voice_wait=maxf(0.,voice_wait-dt)
	if reloading>=0:
		reloading-=dt
		if reloading<=0:
			var m=gun().mags
			var j=m.find(m.max())
			var old=m[0]
			m[0]=m[j]
			m[j]=old
			reloading=-1.

func slots():
	return capacity-stuff.count("")

func place(item):
	var i=stuff.find("")
	if i<0:return false
	stuff[i]=item
	return true

func remove_item(item):
	var i=stuff.find(item)
	if i>=0:stuff[i]=""

func locked(i):
	if i<0 or i>=stuff.size():return true
	var s=stuff[i]
	return s.begins_with("@")

func ammo_kind(id):
	return "rifle" if id=="bolt_action" else id

func matching(kind):
	for a in guns:
		if not a.is_empty() and ammo_kind(a.id)==kind:return a
	return {}

func rounds(kind):
	var n=int(packs.get(kind,0))
	var a=matching(kind)
	if not a.is_empty():
		for mag in a.mags:n+=mag
	return n

func unit_mass(kind):
	return .013 if kind=="pistol" else .045 if kind=="shotgun" else .017

func receive_rounds(kind,n):
	var a=matching(kind)
	if a.is_empty():
		if not packs.has(kind):
			if not place("#"+kind):return false
			packs[kind]=0
		packs[kind]+=n
	else:
		for j in range(1,a.mags.size()):
			var count=mini(n,a.cap-a.mags[j])
			a.mags[j]+=count
			n-=count
		while n>0:
			a.mags.append(mini(a.cap,n))
			n-=a.cap
	return true

func debit_rounds(kind,n):
	var from_pack=mini(n,packs.get(kind,0))
	if from_pack>0:
		packs[kind]-=from_pack
		n-=from_pack
		if packs[kind]==0:
			packs.erase(kind)
			remove_item("#"+kind)
	if n==0:return
	var mags=matching(kind).mags
	for j in range(mags.size()-1,-1,-1):
		var count=mini(n,mags[j])
		mags[j]-=count
		n-=count
		if j>0 and mags[j]==0:mags.remove_at(j)
		if n==0:break

func limit():
	return 12.+stat("strength")*.25

func item_mass(s):
	if s=="" or s.begins_with("@"):return 0.
	if Rare.packed(s):return gun_mass(Rare.unpack(s))
	if s.begins_with("#"):return packs.get(s.substr(1),0)*unit_mass(s.substr(1))
	if s in ["연료통","정비 부품"]:return 8. if s=="연료통" else 5.
	if s.contains("연료 통") or s.contains("경유"):return 4.
	if s.get_slice(" (",0) in PACKED_BAGS:
		var kg={"구급 가방":.7,"약 가방":.8,"핸드백":.4}[s.get_slice(" (",0)]
		for stack in contents(s):kg+=item_mass(stack)
		return kg
	if medicine_count(s)>0:return .1*medicine_count(s)
	var entry=Gear.catalog.get(Gear.id(s))
	if entry!=null and entry.has("weight_kg"):return entry.weight_kg
	if s.contains("가방") or s.contains("배낭") or s.contains("조끼"):return 1.5
	if s.contains("부품") or s.contains("키트"):return 1.
	return .5

func gun_mass(a):
	var kg=1. if a.id in ["pistol","utility"] else 3.5
	for n in a.mags:kg+=n*unit_mass(ammo_kind(a.id))
	return kg

func mass():
	var kg=0.
	for a in guns:
		if a.is_empty():continue
		kg+=gun_mass(a)
	for s in stuff:kg+=item_mass(s)
	for s in worn.values():kg+=item_mass(s)
	return kg

func accepts(s):
	return slots()<capacity and mass()+item_mass(s)<=limit()*1.25

func build(scene):
	scene.add_child(root)
	rig.setup(root,self)
	root.add_child(flash)
	flash.light_color=Color("fff6dc")
	flash.light_energy=16.
	flash.spot_range=14.
	# The soft fringe lights surfaces, while perception stays inside the central cone.
	flash.spot_angle=scene.level.SPILL_DEGREES
	flash.spot_attenuation=1.2
	flash.spot_angle_attenuation=2.4
	flash.shadow_enabled=true
	var haze=MeshInstance3D.new()
	haze.mesh=QuadMesh.new()
	haze.material_override=ShaderMaterial.new()
	haze.material_override.shader=preload("res://scripts/lamp_haze.gdshader")
	haze.extra_cull_margin=2.
	haze.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.add_child(haze)
	flash.hide()
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y=2.34
	tag.font_size=34
	tag.outline_size=9
	tag.pixel_size=.009
	tag.no_depth_test=true
	root.add_child(tag)
	root.hide()

func align_lamp():
	if not flash.is_inside_tree() or rig.mode<0:return
	var lens=rig.gear[rig.mode].lens
	flash.global_position=rig.carry.lamp.global_position if rig.running else lens.global_position
	var d=lamp_target-flash.global_position
	if d.x*d.x+d.z*d.z>.0001:flash.look_at(lamp_target)

func draw(level,leader,dt,sneaking):
	if departed:return
	root.position=level.world(p)
	crouch=move_toward(crouch,1. if sneaking and hp>0 else 0.,dt*5.)
	tag.position.y=2.34-.36*crouch
	flash.visible=flashlight and hp>0
	lamp_target=level.world(p+dir*4.6,.18)
	tag.modulate=Color("ff8875") if hp<=0 else Color("ffce70") if leader else Color("afd8e1")
	tag.text=("▼ " if leader else "")+hotkey+"  "+row.name.get_slice(" ",0)+(("  %ds"%ceili(down) if down>0 else "  사망") if hp<=0 else "")
	if not leader and hp>0 and post!="":tag.text+="  ·  "+post
	rig.avatar.rotation.z=1.32 if hp<=0 else .17 if grabber>=0 else 0.
	rig.avatar.position.y=.15 if hp<=0 else -.08 if grabber>=0 else 0.
	rig.controlled=leader
	# Filter follower footwork only. Collision, aim and shot spread still use actual motion.
	if leader or hp<=0 or grabber>=0:gait_velocity=v
	else:gait_velocity=gait_velocity.lerp(v,1.-exp(-dt*12.))
	var speed=gait_velocity.length()
	var walking=speed>(.10 if leader else (.15 if rig.moving else .46))
	var axis=Vector2(dir.rotated(PI/2).dot(gait_velocity),-dir.dot(gait_velocity)).normalized() if walking else Vector2.ZERO
	var chasing=speed>(2.55 if rig.running else 3.12) and not aim and dir.dot(gait_velocity.normalized())>(.45 if rig.running else .75)
	rig.update(dt,axis,sprinting if leader else chasing,sneaking and hp>0)
	rig.gear[mode].lens.visible=flash.visible and not rig.running
	if flash.visible:align_lamp()
