extends RefCounted

# The art catalog supplies visuals only. Gameplay quantities and mass stay in the run data.
const EXTRA={
	"붕대":"med_bandage","지혈대":"med_tourniquet","항생제":"med_antibiotic",
	"진정제":"med_sedative","구급상자":"med_firstaid"
}
const ALIAS={
	"버스 구급상자":"med_firstaid","수의사 키트":"med_firstaid","구급 가방":"eqp_medpouch",
	"핸드백":"eqp_hip_bag","약 가방":"eqp_medpouch","의약품":"med_firstaid","정비 부품":"tank_spare_parts",
	"연료 통":"tank_fuel_can","경유 반 통":"tank_fuel_can","장갑":"eqp_gloves_work",
	"손전등":"eqp_handlight","기념품점 초콜릿":"food_snack","단백질 바":"food_bar",
	"배달 도시락":"food_meal","커피 보온병":"food_coffee","위스키 플라스크":"food_alcohol",
	"담배·라이터":"spc_cigarette","예비 점화 플러그 세트":"spc_spark_plugs",
	"초콜릿":"food_snack","산탄총탄":"ammo_shotgun"
}
var textures={}
var names={}
var cache={}

func _init():
	var catalog=JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	for row in catalog.items:
		register(row.id,row.name,row.icon)
	for key in EXTRA:
		register(EXTRA[key],key,"res://assets/icons/items/"+EXTRA[key]+".png")
	names.merge(ALIAS,true)

func register(id,title,path):
	if not ResourceLoader.exists(path,"Texture2D"):
		push_error("Missing item icon "+path)
		return
	textures[id]=load(path)
	names[title]=id

func lookup(item):
	var s="#"+item.kind if item is Dictionary else str(item)
	if cache.has(s):return cache[s]
	var id=s
	if s.begins_with("#"):
		id="ammo_"+s.substr(1)
	elif s.contains("[eqp_"):
		id=s.get_slice("[",1).get_slice("]",0)
	elif not textures.has(s):
		var base=s.get_slice(" (",0).strip_edges()
		if base.get_slice(" ",base.get_slice_count(" ")-1).is_valid_int():
			base=base.left(base.rfind(" "))
		id=names.get(base,"")
	cache[s]=textures.get(id)
	return cache[s]
