extends RefCounted
const OBJECTIVES={"parts":"정비 부품","fuel":"연료통","key":"의무실 열쇠"}
var rng=RandomNumberGenerator.new()
var settings=JSON.parse_string(FileAccess.get_file_as_string("res://data/loot.json"))
var ammo_types=settings.rounds.keys()
const Rare=preload("res://scripts/rare_loot.gd")
var rare_enabled=true

func _init():
	rng.randomize()

func weighted(weights):
	var total=0
	for key in weights:total+=int(weights[key])
	var ticket=rng.randi_range(1,total)
	for key in weights:
		ticket-=int(weights[key])
		if ticket<=0:return key

func materialize(item):
	if item=="근접 무기":return Melee.HITS.keys()[rng.randi_range(0,Melee.HITS.size()-1)]
	if item=="탄약":
		# Each stack is generated once, independently of the searcher and recipient.
		var kind=ammo_types[rng.randi_range(0,ammo_types.size()-1)]
		var bounds=settings.rounds[kind]
		return {kind=kind,n=rng.randi_range(int(bounds[0]),int(bounds[1]))}
	if item=="의약품":
		var b=settings.bandages
		return "의약품 (붕대 %d)"%rng.randi_range(int(b[0]),int(b[1]))
	return item

const Melee=preload("res://scripts/melee.gd")
var first_search=true

func search(box):
	# Called only when a container's contents are first generated, never on reopening.
	var items=roll(box,first_search)
	Rare.bonus(self,box,items)
	if not first_search:return items
	if items.count(null)==items.size():return items
	first_search=false
	var award=rng.randi_range(1,100)<=int(settings.first_melee_percent)
	if award:
		var candidates=[]
		for i in items.size():
			if items[i]==null:candidates.append(i)
		if candidates.is_empty():
			for i in items.size():
				if not OBJECTIVES.values().has(items[i]) and not Rare.packed(items[i]) and not Rare.throw_grades.has(items[i]):candidates.append(i)
		if not candidates.is_empty():
			var slot=candidates[rng.randi_range(0,candidates.size()-1)]
			items[slot]=Melee.HITS.keys()[rng.randi_range(0,Melee.HITS.size()-1)]
	return items

func roll(box,exclude_melee:bool=false):
	var spec=settings.furniture[box.kind]
	var weights={}
	for i in mini(box.capacity,spec.count_weights.size()):weights[i+1]=spec.count_weights[i]
	var count=weighted(weights)
	var items=[]
	items.resize(box.capacity)
	# Scale the chance of a find, preserving the distribution inside a successful container.
	var rate=settings.ordinary_rate
	if OBJECTIVES.has(box.id):
		if count>1 and rng.randf()>=rate:count=1
	elif rng.randf_range(0.,100.)>=(100.-spec.empty_percent)*rate:return items
	var slots=range(box.capacity)
	var pool=settings.pools[box.theme]
	if exclude_melee and pool.has("근접 무기"):
		pool=pool.duplicate()
		pool.erase("근접 무기")
	var previous=""
	for i in count:
		var slot=slots.pop_at(rng.randi_range(0,slots.size()-1))
		if i==0 and OBJECTIVES.has(box.id):
			items[slot]=OBJECTIVES[box.id]
			continue
		if previous=="" or rng.randi_range(1,100)>spec.repeat_percent:previous=weighted(pool)
		items[slot]=materialize(previous)
	return items

func remaining(box):
	return box.capacity-box.contents.count(null)

func is_key(item):
	return item is String and item==OBJECTIVES.key

func title(item):
	if Rare.packed(item):return item.get_slice(Rare.SEP,0)
	if item is Dictionary:return {"rifle":"소총탄","pistol":"권총탄","shotgun":"산탄"}[item.kind]+" %d발"%item.n
	return item

func weight(item,m):
	if item is Dictionary:return m.unit_mass(item.kind)*item.n
	if is_key(item):return 0.
	return m.item_mass(item)

func reason(g,box,index,m):
	if box!=g.opened or index<0 or index>=box.capacity or box.contents[index]==null:return "빈칸"
	var item=box.contents[index]
	if not g.in_reach(box):return "가구에서 너무 멉니다"
	if m.hp<=0:return "쓰러진 대원입니다"
	if m!=g.active() and not g.can_give(g.active(),m):return "5m 이내, 통로가 열린 대원을 선택하세요"
	if is_key(item):return ""
	if item is String and m.num==19 and m.category(item)=="근접":return "해나는 근접 장비를 사용할 수 없습니다"
	var needs_slot=item is String or (m.matching(item.kind).is_empty() and not m.packs.has(item.kind))
	if needs_slot and m.slots()>=m.capacity:return "가방이 가득 찼습니다"
	if m.mass()+weight(item,m)>m.limit()*1.25:return "무게 한도를 초과합니다"
	return ""

func take(g,box,index,m):
	if reason(g,box,index,m)!="":return false
	var item=box.contents[index]
	if is_key(item):g.has_key=true
	elif item is Dictionary:
		if not m.receive_rounds(item.kind,item.n):return false
	else:
		if not m.place(item):return false
		if box.id in ["parts","fuel"] and item==OBJECTIVES[box.id]:m.looted[box.id]=item
	box.contents[index]=null
	box.used=remaining(box)==0
	if box.display!=null and box.display.has_node(str(index)):box.display.get_node(str(index)).hide()
	return true
