extends RefCounted

# Inventory and trading pass item strings by value. Keep durability with the
# individual item so dropping, swapping or transferring it never repairs it.
const DURABILITY=" (내구 "
static var effects=JSON.parse_string(FileAccess.get_file_as_string("res://data/gear_effects.json"))
static var catalog={}
static var aliases={"장갑":"eqp_gloves_work","아이 사진":"eqp_keepsake"}

static func _static_init():
	var table=JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	for entry in table.items:
		if not entry.id.begins_with("eqp_"):continue
		catalog[entry.id]=entry
		aliases[entry.name]=entry.id

static func id(s:String)->String:
	if s.contains("[eqp_"):return s.get_slice("[",1).get_slice("]",0)
	return aliases.get(s.get_slice(" (",0),"")

static func value(s:String,key:String)->int:
	if s.is_empty():return 0
	var effect=effects.get(id(s))
	return int(effect.get(key,0)) if effect!=null else 0

static func durability(s:String)->int:
	var limit=value(s,"armor")
	if not s.contains(DURABILITY):return limit
	return clampi(int(s.get_slice(DURABILITY,1)),0,limit)

static func absorb(worn:Dictionary,damage:int)->int:
	for slot in ["몸통","머리"]:
		if damage<=0:break
		var item=worn.get(slot,"")
		var current=durability(item)
		if current<=0:continue
		var taken=mini(current,damage)
		worn[slot]=item.get_slice(DURABILITY,0)+DURABILITY+str(current-taken)+")"
		damage-=taken
	return damage

static func description(s:String,day:int,number:int)->String:
	var code=id(s)
	if code=="eqp_reading_glasses" and number!=1:return "매기 전용 효과"
	if s.begins_with("아이 사진"):return "사기 +%d"%maxi(0,value(s,"family_first_day")-day)
	var limit=value(s,"armor")
	if limit>0:
		return "방어 %d/%d"%[durability(s),limit]+(" · 이동 −5%" if code=="eqp_vest" else "")
	if effects.has(code):return effects[code].get("label","")
	return ""
