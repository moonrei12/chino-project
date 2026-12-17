extends RefCounted
# Carry the instance data inside the inventory string so all existing transfer,
# sorting and barter paths preserve its identity, ammo, condition and origin.
const SEP=" (장비:"
static var table=JSON.parse_string(FileAccess.get_file_as_string("res://data/rare_loot.json"))
static var throw_grades={}
const GUN_TYPES=["pistol","rifle","shotgun","bolt_action"]
const QUALITY=["고물","일반","고급","전설"]
const LEGACY={"손상":"고물","노후":"고물","보통":"일반","양호":"고급","새 제품":"전설"}
static var fault_rates={}

static func reset_rates():
	for kind in GUN_TYPES:fault_rates[kind]=table.fault_percent.duplicate()

static func _static_init():
	reset_rates()
	for grade in table.throwables:
		for item in table.throwables[grade]:throw_grades[item]=grade

static func packed(s):
	return s is String and s.contains(SEP)

static func pack(a):
	return a.title+SEP+JSON.stringify(a)+")"

static func unpack(s):
	var a=JSON.parse_string(s.get_slice(SEP,1).trim_suffix(")"))
	a.cap=int(a.cap)
	for j in a.mags.size():a.mags[j]=int(a.mags[j])
	return a

static func condition(a):
	var state=a.get("condition","고물" if a.get("worn",false) or a.get("starter",false) else "일반")
	return LEGACY.get(state,state) if state in LEGACY or state in QUALITY else "일반"

static func fault_percent(a):
	if not fault_rates.has(a.id):return 0
	return int(fault_rates[a.id][condition(a)])

static func gun(crates,grade):
	var pool=table.guns[grade]
	var title=pool.keys()[crates.rng.randi_range(0,pool.size()-1)]
	var kind=pool[title]
	var state=crates.weighted(table.condition_weights)
	var cap={"pistol":13,"rifle":30,"bolt_action":5,"shotgun":6,"utility":0}[kind]
	if title=="더블배럴 샷건":cap=2
	var qty=crates.rng.randi_range(0,cap) if cap>0 else 0
	return pack({id=kind,title=title,grade=grade,condition=state,cap=cap,mags=[qty],
		worn=state=="고물",fault=0.,starter=false})

static func insert(crates,items,item):
	var slots=[]
	for j in items.size():
		if items[j]==null:slots.append(j)
	if slots.is_empty():
		for j in items.size():
			var prior=items[j]
			if packed(prior) or throw_grades.has(prior) or crates.OBJECTIVES.values().has(prior):continue
			if prior in crates.Melee.HITS:continue
			slots.append(j)
	if not slots.is_empty():items[slots[crates.rng.randi_range(0,slots.size()-1)]]=item

static func bonus(crates,box,items):
	if not table.enabled or not crates.rare_enabled or crates.settings.ordinary_rate<=0:return
	var rates=table.rates.get(box.theme,{})
	if box.theme=="general":rates=rates.get(box.kind,{})
	if rates.is_empty():return
	# Independent per-container chances, expressed as percentages in the table.
	var has_gun=crates.rng.randi_range(1,10000)<=roundi(rates.gun*100.)
	var has_throw=crates.rng.randi_range(1,10000)<=roundi(rates.throwable*100.)
	if has_gun:insert(crates,items,gun(crates,crates.weighted(table.grade_weights)))
	if has_throw:
		var grades=table.grade_weights.duplicate()
		for k in grades.keys():
			if not table.throwables.has(k):grades.erase(k)
		var names=table.throwables[crates.weighted(grades)]
		insert(crates,items,names[crates.rng.randi_range(0,names.size()-1)])

static func equip(m,index,borrower):
	if index<0 or index>=m.stuff.size() or not packed(m.stuff[index]):return "장비를 선택하세요"
	var a=unpack(m.stuff[index])
	if a.id=="utility":return "임시 거래용 장비입니다"
	if m.hp<=0 or m.grabber>=0 or m.swing_left>0.:return "지금은 교체할 수 없습니다"
	var slot=0 if a.id=="pistol" else 1
	if slot==1 and m==borrower:return "전차 예비 소총을 먼저 반납하세요"
	var old=m.guns[slot]
	if not old.is_empty() and old.fault>0.:return "잠시 후 다시 시도하세요"
	var previous=""
	if not old.is_empty():
		var stored=old.duplicate(true)
		stored.title=old.get("title",m.GUNS[old.id][0])
		stored.grade=old.get("grade","지급품")
		previous=pack(stored)
	m.stuff[index]=previous
	m.guns[slot]=a
	m.reloading=-1.
	m.auto=false
	var kind=m.ammo_kind(a.id)
	if m.packs.has(kind):
		var n=m.packs[kind]
		m.debit_rounds(kind,n)
		m.receive_rounds(kind,n)
	m.equip(slot)
	return a.title+" 장착"
