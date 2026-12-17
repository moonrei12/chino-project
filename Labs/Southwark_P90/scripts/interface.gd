extends Control
var g
var crowd_panel=preload("res://scripts/crowd_panel.gd").new()
var sway_panel=preload("res://scripts/sway_panel.gd").new()
var encounter_screen=preload("res://scripts/event_screen.gd").new()
var font=SystemFont.new()
var clicks=[]
var item_idx=-1
var equipment=true

func show_panel(on):
	equipment=on
	reset_input()
	refresh()

var bold=SystemFont.new()
var symbols=preload("res://scripts/symbols.gd").new()
var help_open=false
var stealth_offer=[]
var high_contrast=false
var trimmed={}
var speech_style=StyleBoxFlat.new()
const PANEL="151f27"
const BOX="23313b"
const LINE="425460"
const EMPTY="111a21"
const SOFT="bdcbd1"
const ACCENT="ffca66"
const SKY="95caff"
const DARK="0b1217"
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
func icon(key,x,y,size,c):
	symbols.paint(self,key,x,y,size,c)
func frame_box(x,y,w,h,c,t=2.):
	draw_rect(Rect2(x,y,w,h),Color(SOFT if high_contrast and c==LINE else c),false,t)
func meter(x,y,w,h,f,c):
	rect(x,y,w,h,LINE)
	rect(x,y,w*clampf(f,0.,1.),h,c)
func shade():
	var ext=get_viewport_rect().size
	rect(-position.x,-position.y,ext.x,ext.y,DARK,1. if high_contrast else .97)
func label(x,y,t,s=23,c=WHITE,w=-1,align=HORIZONTAL_ALIGNMENT_LEFT,heavy=false):
	var face=bold if heavy or s>=27 else font
	var txt=str(t)
	var tone=Color(c)
	if high_contrast:
		if tone==Color(ASH) or tone==Color(SOFT):tone=Color.WHITE
		if s<25:s+=2
	if w>0 and face.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,s).x>w:
		while s>21 and face.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,s).x>w:s-=1
		if face.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,s).x>w:
			trimmed[txt]=w
			while txt.length()>0 and face.get_string_size(txt+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,s).x>w:txt=txt.left(-1)
			txt+="…"
	draw_string(face,Vector2(roundf(x),roundf(y+s)),txt,align,w,s,tone)
func btn(x,y,w,h,t,action,sel=false,on=true):
	var r=Rect2(x,y,w,h)
	var hover=r.has_point(get_local_mouse_position()) and on
	var fg=DARK if sel and on else WHITE if on else "afbdc4"
	rect(x,y,w,h,("ffe1a3" if hover else GOLD) if sel and on else "374e5c" if hover else BOX if on else EMPTY)
	if not sel or not on:frame_box(x,y,w,h,GOLD if hover else LINE if on else "354650",1.5)
	label(x+6,y+h*.5-16,t,23,fg,w-12,CENTER,true)
	if on:clicks.append([r,action])
func badge(x,y,t,w=58):
	rect(x,y,w,36,"e2ebef")
	label(x,y+2,t,22,DARK,w,CENTER,true)
func member_rect(i):
	return Rect2(64+i*451,118,439,88)
func gear_rect(i):
	return Rect2(88+(i%2)*347,311+floori(i/2.)*60,335,56)
func slot_step():
	return 68 if g.squad[g.viewed].capacity>10 else 84
func slot_rect(i):
	var step=slot_step()
	return Rect2(838+(i%2)*501,325+floori(i/2.)*step,490,step-7)
func switch_contrast():
	high_contrast=not high_contrast
	g.toast("고대비 켬" if high_contrast else "기본 대비")
	refresh()
func close_bag():
	g.inventory=false
	close_panel()
var art=preload("res://scripts/item_art.gd").new()
func draw_item(item,fallback,x,y,size,tint):
	var texture=art.lookup(item)
	if item is String and item in ["쇠파이프","야구방망이","빠루"]:icon(item,x,y,size,tint)
	elif texture:draw_texture_rect(texture,Rect2(x,y,size,size),false)
	else:icon(fallback,x,y,size,tint)

func item_icon(m,s):
	if m.Rare.packed(s):return "총기"
	if m.Rare.throw_grades.has(s):return "투척"
	if s.begins_with("#"):return "탄약"
	var key=m.category(s)
	if key!="":return key
	if s.contains("지도"):return "지도"
	if s.contains("열쇠"):return "열쇠"
	if s.contains("붕대") or s.contains("약") or s.contains("항생제"):return "의료"
	if s.contains("물병") or s.contains("커피") or s.contains("연료") or s.contains("오일"):return "병"
	if g.can_use(s):return "식품"
	return "보급"
func item_name(m,s):
	if s=="장갑":return "정비 장갑"
	if s.begins_with("#"):return TYPES[s.substr(1)]+"   × "+str(m.packs.get(s.substr(1),0))
	if m.medicine_count(s)>1:return s.get_slice(" ",0)+"   × "+str(m.medicine_count(s))
	return s.get_slice(" [eqp_",0).get_slice(" (",0)
func item_type(m,s):
	if m.Rare.packed(s):
		var a=m.Rare.unpack(s)
		if a.id=="utility":return a.grade+" · 신호용 · 거래 가능"
		return "%s · 탄걸림 %d%% · %d발"%[m.Rare.condition(a),m.Rare.fault_percent(a),a.mags.reduce(func(x,y):return x+y,0)]
	if m.Rare.throw_grades.has(s):return m.Rare.throw_grades[s]+" · 투척품 · 거래 가능"
	if s.begins_with("#"):return "탄약"
	var weapon=m.Melee.kind(s)
	if weapon!="":return "근접  ·  %d타   %.1fm"%[m.Melee.HITS[weapon],m.Melee.reach(weapon)]
	if m.category(s)=="가방":
		return "가방  +%d칸"%m.bag_bonus(s)+("   ·   개봉 가능" if not m.contents(s).is_empty() else "")
	if m.medicine_count(s)>0:return "의약품"
	if m.category(s)!="":
		var effect=m.gear_info(s)
		return effect if effect!="" else m.category(s)+" 장비"
	if s.contains("붕대"):return "붕대 %d개"%m.doses(s,"붕대")
	if s.contains("항생제"):return "항생제 %d개"%m.doses(s,"항생제")
	if g.nutrition(s)>0:return "포만도 +%d"%g.nutrition(s)
	if g.hydration(s)>0:return "수분 +%d"%g.hydration(s)
	if g.can_use(s):return "소모품"
	if m.looted.values().has(s):return "회수 물자"
	return "소지품"
func sort_inventory(m):
	if drag>=0:return
	var list=m.stuff.filter(func(s):return s!="")
	list.sort_custom(func(a,b):return item_type(m,a)+a<item_type(m,b)+b)
	while list.size()<m.capacity:list.append("")
	m.stuff=list
	reset_input()
	g.toast("종류별 정리 완료")
func reason(a,b,s=""):
	if a.hp<=0 or b.hp<=0:return "행동 불가"
	if not g.mounted:
		if a.p.distance_to(b.p)>5.:return "5m 초과"
		if not g.level.line(a.p,b.p):return "벽에 가림"
	if ammo!="":
		if a.reloading>=0 or b.reloading>=0:return "재장전 중"
		if b.matching(ammo).is_empty() and not b.packs.has(ammo) and b.slots()>=b.capacity:return "빈칸 없음"
		if g.ammo_limit(a,b,ammo)<1:return "수량 확인"
	else:
		if b.num==19 and b.category(s)=="근접":return "장비 제한"
		if b.slots()>=b.capacity:return "빈칸 없음"
		if not b.accepts(s):return "무게 초과"
	return ""

func wear(key,i=-1):
	var m=g.squad[g.viewed]
	if m.change_gear(key,i):
		g.toast(key+" 장비를 "+("해제했습니다" if i<0 else "장착했습니다"))
	else:g.toast("착용 조건과 가방의 빈 칸을 확인하세요")
	reset_input()
	refresh()

var tab_id=-1
const GOLD="ffca66"
const WHITE="eff4f5"
const ASH="b7c9d3"
const AQUA="72dbc4"
const MUTED="172934"
const INK="0a1116"
const RED="ee8377"
const LABELS=["사격","운전","정비","수색","의료","근력","화술","사기"]
func setup(game):
	g=game
	sway_panel.setup(game)
	process_mode=Node.PROCESS_MODE_ALWAYS
	speech_style.bg_color=Color("fff4df")
	speech_style.set_corner_radius_all(12)
	speech_style.set_border_width_all(2)
	speech_style.border_color=Color(INK)
	speech_style.shadow_color=Color(0,0,0,.44)
	speech_style.shadow_size=5
	speech_style.shadow_offset=Vector2(0,3)
	font.font_names=PackedStringArray(["Malgun Gothic","Noto Sans CJK KR"])
	bold.font_names=font.font_names
	bold.font_weight=700
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh()

func refresh():
	queue_redraw()
func close_panel():
	reset_input()
	clicks.clear()
	refresh()
func show_deck():
	refresh()
func bag():
	help_open=false
	if tab_id!=g.viewed:
		tab_id=g.viewed
		reset_input()
		item_idx=-1
	refresh()

var search_shelf=-1
var search_value=""
var drag=-1
var drag_from=Vector2.ZERO
var ammo=""
var recipient=-1
var amount=1
var sliding=false
var digits=""
const TYPES={"rifle":"소총탄","pistol":"권총탄","shotgun":"산탄"}
const TRACK=Rect2(597,575,726,54)

func reset_input():
	search_shelf=-1
	search_value=""
	drag=-1
	ammo=""
	recipient=-1
	sliding=false
	item_idx=-1

func over_slot(m,p):
	for i in m.capacity:
		if slot_rect(i).has_point(p):return i
	return -1

func handle_bag(e,p):
	if e is InputEventMouseMotion:
		if sliding:set_slider(p.x)
		return
	if not e is InputEventMouseButton:return
	if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
		reset_input()
		return
	if e.button_index!=MOUSE_BUTTON_LEFT:return
	var m=g.squad[g.viewed]
	if not e.pressed:
		sliding=false
		if drag>=0 and drag<m.stuff.size():
			var src=drag
			drag=-1
			if drag_from.distance_to(p)<6.:
				select_item(src)
				return
			for j in 4:
				if j!=g.viewed and member_rect(j).has_point(p):
					var denial=reason(m,g.squad[j],m.stuff[src])
					if denial!="":g.toast(g.squad[j].row.name+"   ·   "+denial)
					else:g.transfer(g.viewed,src,j)
					item_idx=-1
					return
			if equipment:
				for i in m.GEAR.size():
					if gear_rect(i).has_point(p):
						wear(m.GEAR[i],src)
						return
			g.move_slot(m,src,over_slot(m,p))
			item_idx=-1
		return
	if ammo!="":
		if recipient>=0 and TRACK.has_point(p):
			sliding=true
			set_slider(p.x)
			return
	else:
		var src=over_slot(m,p)
		if src>=0:
			if m.locked(src) or m.stuff[src]=="":return
			if m.stuff[src].begins_with("#"):
				open_ammo(m.stuff[src].substr(1))
				return
			drag=src
			drag_from=p
			return
	for it in clicks:
		if it[0].has_point(p):
			it[1].call()
			clicks.clear()
			return

func open_ammo(kind):
	reset_input()
	ammo=kind
func max_give():
	if recipient<0:return 0
	return g.ammo_limit(g.squad[g.viewed],g.squad[recipient],ammo)
func choose_recipient(i):
	recipient=i
	digits=""
	amount=maxi(1,floori(max_give()*.5))
func set_slider(x):
	digits=""
	var ratio=clampf((x-TRACK.position.x)/TRACK.size.x,0.,1.)
	amount=1+roundi(ratio*maxi(0,max_give()-1))
func adjust(n):
	digits=""
	amount=clampi(amount+n,1,maxi(1,max_give()))
func choose_half():
	digits=""
	amount=maxi(1,floori(max_give()*.5))
func confirm_ammo():
	if g.give_ammo(g.viewed,recipient,ammo,amount):reset_input()

func restart_test():
	g.release_controls()
	get_tree().paused=false
	var err=get_tree().reload_current_scene()
	if err!=OK:
		g.toast("재시작 실패  ·  "+error_string(err))
		push_error("Restart failed: "+error_string(err))

func _input(e):
	if e is InputEventKey and not e.echo:
		if e.pressed and (e.keycode==KEY_F5 or e.physical_keycode==KEY_F5):
			get_viewport().set_input_as_handled()
			restart_test.call_deferred()
			return
		if e.keycode==KEY_SHIFT or e.physical_keycode==KEY_SHIFT:
			g.shift_input(e.pressed,Time.get_ticks_msec())
	if sway_panel.handle(self,e):
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F6:
		get_viewport().set_input_as_handled()
		crowd_panel.toggle(self)
		return
	if crowd_panel.opened:
		get_viewport().set_input_as_handled()
		crowd_panel.handle(self,e)
		return
	if g.events.opened:
		get_viewport().set_input_as_handled()
		encounter_screen.input(self,g,e)
		return
	if not g.opened.is_empty():
		handle_search(e)
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_F7:
			switch_contrast()
			get_viewport().set_input_as_handled()
			return
		if not g.inventory and not g.deck and (e.keycode==KEY_H or (help_open and e.keycode==KEY_ESCAPE)):
			help_open=not help_open
			if help_open:g.release_controls()
			get_viewport().set_input_as_handled()
			return
		if g.inventory and ammo=="" and e.keycode==KEY_ESCAPE and (item_idx>=0 or drag>=0):
			reset_input()
			get_viewport().set_input_as_handled()
			return
		if g.inventory and ammo=="" and drag<0 and e.keycode>=KEY_F1 and e.keycode<=KEY_F4:
			select_tab(e.keycode-KEY_F1)
			get_viewport().set_input_as_handled()
			return
		if g.inventory and ammo=="" and drag<0 and e.keycode>=KEY_1 and e.keycode<=KEY_4:
			select_tab(e.keycode-KEY_1)
			get_viewport().set_input_as_handled()
			return
		if g.inventory and ammo=="" and drag<0 and e.keycode in [KEY_LEFT,KEY_RIGHT]:
			select_tab(posmod(g.viewed+(1 if e.keycode==KEY_RIGHT else -1),4))
			get_viewport().set_input_as_handled()
			return
	if not(g.deck or g.inventory):return
	if g.inventory and (e is InputEventMouseButton or e is InputEventMouseMotion):
		get_viewport().set_input_as_handled()
		handle_bag(e,e.position-position)
		return
	if g.inventory and e is InputEventKey and e.pressed and ammo!="":
		ammo_key(e)
		return
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		for it in clicks:
			if it[0].has_point(e.position-position):
				it[1].call()
				return

func ammo_key(e):
	if recipient>=0 and (e.keycode==KEY_BACKSPACE or e.keycode>=KEY_0 and e.keycode<=KEY_9):
		get_viewport().set_input_as_handled()
		digits=digits.left(-1) if e.keycode==KEY_BACKSPACE else (digits+str(e.keycode-KEY_0)).right(4)
		amount=clampi(digits.to_int(),1,maxi(1,max_give()))
	elif e.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		reset_input()
	elif e.keycode==KEY_ENTER and recipient>=0:
		get_viewport().set_input_as_handled()
		confirm_ammo()

func rect(x,y,w,h,c,alpha=1.):
	var tone=Color(c)
	if high_contrast and (tone==Color(DARK) or tone==Color(PANEL) or tone==Color(EMPTY)):tone=Color.BLACK
	draw_rect(Rect2(x,y,w,h),Color(tone,alpha))

func _process(_dt):
	if sway_panel.opened and (not g.aim or not g.markers.in_play() or g.active().grabber>=0):
		sway_panel.close(g)
	if crowd_panel.opened or g.events.opened or g.deck or g.inventory or not g.opened.is_empty():queue_redraw()
	var area=get_viewport_rect().size
	position=(area-Vector2(1920,1080))*.5
	update_pointer()

func update_pointer():
	var mode=Input.MOUSE_MODE_HIDDEN if g.markers.in_play() and g.aim and not sway_panel.opened else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode!=mode:Input.mouse_mode=mode

func _exit_tree():
	if Input.mouse_mode==Input.MOUSE_MODE_HIDDEN:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func update_stealth_offer():
	if not stealth_offer.is_empty():
		for a in g.squad:a.tag.offset=Vector2.ZERO
	stealth_offer=[]
	if g.events.opened or g.deck or g.squad.size()!=4 or g.mounted or g.inventory or not g.opened.is_empty() or g.lost or g.completed or help_open or g.holding:return
	stealth_offer=g.pair()
	if stealth_offer.is_empty():return
	# Keep the squad labels beside the actors when the marker overlaps their names.
	for a in g.squad:
		if not a.tag.visible:continue
		var name_at=g.cam.unproject_position(a.tag.global_position)
		for id in stealth_offer:
			var delta=name_at-g.cam.unproject_position(g.level.world(g.swarm.units[id].p,1.4))
			if absf(delta.x)<165 and delta.y>-118 and delta.y<46:
				a.tag.offset.x=230 if delta.x>0 else -230
				break

func draw_stealth_offer():
	var points=[]
	for id in stealth_offer:
		var p=g.cam.unproject_position(g.level.world(g.swarm.units[id].p,1.4))-position
		points.append(p)
		draw_arc(p,24,0,TAU,36,Color(DARK),6.,true)
		draw_arc(p,24,0,TAU,36,Color(GOLD),3.,true)
	var tip=points[0]+Vector2(0,-29)
	var paired=points.size()==2
	var w=240 if paired else 188
	var x=roundf(tip.x-w*.5)
	var y=roundf(tip.y-65)
	rect(x-2,y-2,w+4,56,DARK)
	rect(x,y,w,52,GOLD)
	draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-11,-14),tip+Vector2(11,-14)]),Color(GOLD))
	# Mouse with left button filled.
	var body=Rect2(x+14,y+9,23,34)
	draw_rect(body,Color(DARK),false,2.)
	rect(x+14,y+9,12,15,DARK)
	rect(x+14,y+23,23,2,DARK)
	label(x+45,y+10,"좌클릭",21,DARK,65,CENTER,true)
	rect(x+115,y+11,2,30,DARK,.4)
	label(x+121,y+6,"동시 암살" if paired else "암살",26,DARK,w-126,CENTER,true)

func countdown(seconds):
	var t=maxi(0,ceili(seconds))
	return "%02d:%02d"%[t/60,t%60]

const INFECTION="d6a2ff"
const BLEED="ff6868"

func condition_icon(infection,x,y,size,on):
	var tint=Color((INFECTION if infection else BLEED) if on else ASH)
	draw_set_transform(Vector2(x,y),0.,Vector2.ONE*size/32.)
	if infection:
		var center=Vector2(16,16)
		for i in 8:
			var ray=Vector2.RIGHT.rotated(i*PI/4.)
			draw_line(center+ray*8.,center+ray*13.,tint,2.5,true)
			draw_circle(center+ray*13.,2.,tint,true,-1.,true)
		draw_circle(center,10.,tint,true,-1.,true)
		for spot in [Vector2(12,13),Vector2(20,15),Vector2(15,21)]:draw_circle(spot,2.,Color(DARK))
	else:
		var drop=PackedVector2Array([Vector2(16,1),Vector2(25,14),Vector2(27,19),Vector2(26,24),Vector2(23,28),Vector2(19,30),Vector2(13,30),Vector2(9,28),Vector2(6,24),Vector2(5,19),Vector2(7,14)])
		draw_colored_polygon(drop,tint)
		draw_polyline(PackedVector2Array([Vector2(10,17),Vector2(10,21),Vector2(12,24),Vector2(15,25)]),Color(DARK),2.6,true)
	draw_set_transform(Vector2.ZERO)

func draw_afflictions(m,x,y):
	if m.bleeding:condition_icon(false,x,y,34,true)
	if m.infected:condition_icon(true,x+(43 if m.bleeding else 0),y,34,true)

# Fixed columns keep the same condition aligned across all four team members.
const LOW_SUPPLY=25.
func squad_vitals(m,x,y):
	if m.hp<=0 or m.departed:return
	if m.bleeding:condition_icon(false,x,y,26,true)
	if m.infected:condition_icon(true,x+28,y,26,true)
	for id in 2:
		var value=m.hunger if id==0 else m.water
		var tint=GOLD if id==0 else SKY
		var left=x+56+id*28
		vital_icon(id,left,y,26,value,tint)
		if value<=LOW_SUPPLY:
			var dot=Vector2(left+22,y+22)
			draw_circle(dot,6.,Color(DARK),true,-1.,true)
			draw_circle(dot,4.5,Color(BLEED if value<=0. else GOLD),true,-1.,true)

func vital_rows(m):
	var food="근력 −5  ·  사망 "+countdown(m.DAY_SECONDS-m.starvation) if m.hunger<=0. else "%d / 100"%ceili(m.hunger)
	var water="사망 "+countdown(m.DRY_LIMIT-m.dehydration) if m.water<=0. else "%d / 100"%ceili(m.water)
	var illness="없음"
	if m.infected:
		illness="감염  ·  회복 중단" if m.bleeding or m.hunger<=0. else "감염  ·  회복 "+countdown(m.DAY_SECONDS-m.recovery)
	var bleed="−1 HP  ·  "+countdown(m.BLEED_INTERVAL-m.bleed_elapsed) if m.bleeding else "없음"
	return [["포만도" if m.hunger>0 else "굶주림",food,m.hunger,GOLD],["수분" if m.water>0 else "갈증",water,m.water,SKY],["질병",illness,-1.,INFECTION if m.infected else AQUA],["출혈",bleed,-1.,BLEED if m.bleeding else AQUA]]

# Stomach and droplet silhouettes in a 32-unit box. Cache each whole fill level.
const VITAL_OUTLINES=[
	[10,1,15,1,15,6,16,8,19,6,23,5,27,7,29,10,30,15,29,20,27,24,24,27,20,28,15,27,11,25,8,25,7,27,7,31,2,31,2,26,4,22,8,20,12,20,14,18,14,15,12,12,10,9,10,1],
	[16,1,21,9,26,16,27,20,26,24,24,27,20,30,16,31,12,30,8,27,6,24,5,20,6,16,11,9,16,1]
]
var fills=[{},{}]
func vital_icon(id,x,y,size,value,tint):
	var n=ceili(value)
	if not fills[id].has(n):
		var outline=PackedVector2Array()
		var path=VITAL_OUTLINES[id]
		for i in range(0,path.size(),2):outline.append(Vector2(path[i],path[i+1]))
		var top=31.-.30*n
		var clip=PackedVector2Array([Vector2(0,top),Vector2(32,top),Vector2(32,33),Vector2(0,33)])
		fills[id][n]=[outline,Geometry2D.intersect_polygons(outline,clip) if n>0 else []]
	var shape=fills[id][n]
	draw_set_transform(Vector2(x,y),0.,Vector2.ONE*size/32.)
	draw_colored_polygon(shape[0],Color(LINE))
	for fill in shape[1]:draw_colored_polygon(fill,Color(tint))
	draw_polyline(shape[0],Color(tint),1.9,true)
	draw_set_transform(Vector2.ZERO)

func draw_vitals(m):
	var alert=m.infected or m.bleeding
	var height=(110 if g.mounted else 160)+(44 if alert else 0)
	var y=(895 if g.mounted else 1050)-height
	rect(28,y,490,height,DARK,.95)
	rect(28,y,4,height,RED if alert or m.hunger<=0 or m.water<=0 else AQUA)
	if not g.mounted:
		label(49,y+10,m.hotkey+"  "+m.row.name,24,WHITE,285,0,true)
		if g.aim and m.reloading<0. and m.gun().fault<=0.:
			var status="집중 중" if m.focusing else "기력 회복 중" if m.winded else "Shift 다시 누르기" if m.focus_exhausted else "Shift 집중"
			label(318,y+12,status,21,AQUA if m.focusing else GOLD,179,RIGHT,true)
		else:
			label(314,y+12,("은신" if g.sneaking else "전력질주" if m.sprinting and m.full_sprint else "달리기" if m.sprinting else "걷기" if m.v.length_squared()>.01 else "정지")+"   /   F "+("켜짐" if m.flashlight else "꺼짐"),20,GOLD,183,RIGHT)
		y+=50
	var values=[m.hp,int(m.energy),ceili(m.hunger),ceili(m.water)]
	for j in 4:
		var x=49+(j%2)*235
		var top=y+16+(j>>1)*45
		var v=values[j]
		var c=[AQUA,GOLD,GOLD,SKY][j]
		if j<2:icon("체력" if j==0 else "기력",x,top,30,c)
		else:vital_icon(j-2,x,top,30,v,c if v>0 else RED)
		if j>=2 and v<=0:
			var warning="굶주림 "+countdown(m.DAY_SECONDS-m.starvation) if j==2 else "갈증 "+countdown(m.DRY_LIMIT-m.dehydration)
			label(x+40,top-2,warning,21,RED,169,0,true)
		else:
			meter(x+40,top+10,115,10,float(v)/m.row.hp if j==0 else v*.01,c)
			label(x+158,top-4,str(v),23,WHITE,53,RIGHT,true)
	if m.infected:
		condition_icon(true,49,y+105,28,true)
		label(88,y+101,"감염  "+("회복 중단" if m.bleeding or m.hunger<=0 else countdown(m.DAY_SECONDS-m.recovery)),21,INFECTION,175,0,true)
	if m.bleeding:
		condition_icon(false,284,y+105,28,true)
		label(322,y+101,"출혈  "+countdown(m.BLEED_INTERVAL-m.bleed_elapsed),21,BLEED,175,0,true)

func draw_health_strip(m):
	var rows=vital_rows(m)
	for j in 4:
		var row=rows[j]
		var x=838+j*250
		var shade_color=RED if row[2]==0. else row[3]
		rect(x,917,240,79,BOX)
		rect(x,917,4,79,shade_color)
		if j<2:vital_icon(j,x+13,921,30,row[2],shade_color)
		else:condition_icon(j==2,x+13,921,30,m.infected if j==2 else m.bleeding)
		label(x+53,922,row[0],21,shade_color,180,0,true)
		var value=row[1]
		if j==0 and m.hunger<=0.:value="사망 "+countdown(m.DAY_SECONDS-m.starvation)
		if m.hp<=0:value="다운" if m.down>0. else "사망"
		label(x+14,954,value,22,WHITE,218,0,true)

func _draw():
	clicks.clear()
	if crowd_panel.opened:
		crowd_panel.draw(self)
		return
	update_stealth_offer()
	if g.deck:
		draw_deck()
		return
	if g.squad.size()!=4:return
	if g.events.opened:
		encounter_screen.draw(self,g)
		return
	if not g.opened.is_empty() and not g.lost:
		draw_search()
		return
	if g.inventory and not g.lost:
		draw_bag()
		return
	var alpha=1. if high_contrast else .91
	if g.comparing and not help_open:
		rect(40,40,423,90,DARK,.92)
		rect(40,40,5,90,GOLD)
		label(64,50,"BOROUGH   /   SE1",21,GOLD,380)
		label(64,80,"모델 원본 크기" if g.original_size else "게임 적용 크기",28,WHITE,380)
		rect(386,967,1148,67,DARK,.94)
		label(392,982,"T  크기 비교      F1–F4  대원 선택      WASD  이동 시작      휠  확대·축소      F5  재시작",25,WHITE,1136,CENTER,true)
		return
	if not g.mounted:draw_alerts()
	rect(28,26,512,151,DARK,alpha)
	rect(28,26,5,151,GOLD)
	icon("위치",50,43,28,GOLD)
	label(89,40,g.level.floor_name(g.tank_pos if g.mounted else g.active().p),22,GOLD,300)
	label(382,41,"%02d:%02d"%[int(g.elapsed/60.),int(g.elapsed)%60],22,SOFT,135,RIGHT)
	var goal="전차에서 하차" if g.mounted else "북쪽 계단으로 진입"
	if not g.mounted and g.active().p.y<7:goal="서쪽 정비실 수색" if not g.secured("parts") else "B2 승강장으로 이동" if g.active().p.y> -54 else "북쪽 환승 통로로 이동" if g.active().p.y> -121 else "전력 통로를 지나 북쪽으로" if g.active().p.y> -174 else "북쪽 끝 직원 창고 수색"
	if g.secured("fuel") and g.secured("parts"):goal="전차로 복귀해 적재"
	if g.completed:goal="보급 완료"
	if g.london:goal="전차 주행   ·   E 하차" if g.mounted else "분대 이동   ·   갈림길 경계"
	label(53,74,goal,29,WHITE,467)
	if g.london:label(55,126,"F5  재시작     휠  줌",21,SOFT,302)
	for j in (0 if g.london else 2):
		var done=g.secured(["parts","fuel"][j])
		var x=55+150*j
		frame_box(x,135,18,18,AQUA if done else ASH)
		if done:icon("완료",x-3,129,26,AQUA)
		label(x+30,126,["정비 부품","연료통"][j],21,AQUA if done else SOFT)
	label(355,126,"처치 %d"%g.kills,21,SOFT,158,RIGHT)
	if g.has_key:icon("열쇠",366,126,30,GOLD)
	if g.events.available() and not g.completed and not g.lost:
		var visit=g.events.visits[g.events.zone]
		var prompt="합류 제의 / 거래" if visit.success else "응답 없음" if visit.tries>=2 else "문 너머로 대화"
		rect(28,191,512,56,DARK,.96)
		label(50,202,("G" if g.mounted or not g.near().is_empty() else "E / G")+"    "+prompt+"   ·   "+g.events.speaker.name,23,AQUA,463,0,true)
	elif not g.mounted:
		for key in g.level.shelters:
			if key=="relief" or g.events.picked_up.has(key):continue
			var d=g.level.shelters[key]
			var front=d.p-Vector2(.28*d.side,0.)
			if g.events.visits.has(key) and g.events.visits[key].success:front=g.events.visits[key].at
			if front.distance_to(g.active().p)<7. and g.visible_from(g.active(),front):
				var at=g.cam.unproject_position(g.level.world(front,2.45))-position
				rect(at.x-86,at.y,172,43,DARK,.96)
				label(at.x-84,at.y+5,"생존자",22,AQUA,168,CENTER,true)
	if not g.mounted and (g.lights_auto or g.team_light):
		var available=0
		var lit=0
		for a in g.squad:
			if a.hp<=0 or a.departed:continue
			available+=1
			if a.flash.is_visible_in_tree():lit+=1
		rect(28,255,354,53,DARK,.96)
		label(48,264,"분대 손전등  %d/%d"%[lit,available],22,GOLD if lit else SOFT,202,0,true)
		label(252,264,"F  끄기" if g.team_light else "F  켜기",22,WHITE,108,RIGHT)
	rect(1364,26,528,222,DARK,alpha)
	for i in 4:
		var m=g.squad[i]
		var y=36+i*51
		var current=i==(g.driver if g.mounted else g.lead)
		var colour=RED if m.hp<m.row.hp*.35 or m.blink>0 else AQUA
		if m.blink>0:rect(1367,y,522,48,RED,m.blink)
		if current:rect(1364,y,5,44,GOLD)
		var task=m.post if i!=g.lead else "수색" if g.busy>0 else ""
		if g.mounted:task="운전" if current else ""
		var fault=m.hp>0 and m.gun().fault>0.
		if fault:task="고장"
		if m.grabber>=0:task="잡힘"
		if m.hp<=0:task="이탈" if m.departed else "%ds"%ceili(m.down) if m.down>0 else "사망"
		label(1377,y+6,m.hotkey,21,GOLD if current else ASH,36,0,true)
		label(1416,y+6,m.row.name.get_slice(" ",0),23,GOLD if current else WHITE,90,0,true)
		label(1508,y+7,task,20,RED if m.grabber>=0 or fault or m.hp<=0 else SOFT,48)
		squad_vitals(m,1592,y+10)
		meter(1712,y+20,94,9,float(m.hp)/m.row.hp,colour)
		label(1811,y+5,str(m.hp),24,WHITE,61,RIGHT,true)
		if m.post!="" and not current and not g.mounted and m.hp>0:
			var origin=g.level.world(m.p,1.)
			var facing=(g.cam.unproject_position(origin+Vector3(m.dir.x,0,m.dir.y))-g.cam.unproject_position(origin)).normalized()
			var center=Vector2(1573,y+24)
			draw_arc(center,13.,0,TAU,24,Color(LINE),2.,true)
			draw_arc(center,13.,facing.angle()-PI/3.,facing.angle()+PI/3.,16,Color(AQUA),4.,true)
			draw_line(center,center+facing*11.,Color(AQUA),2.)
	if g.events.reserve_member!=null:
		var waiting=g.events.reserve_member
		rect(1458,306,434,50,DARK,alpha)
		label(1470,315,"전차 대기   "+waiting.row.name,22,AQUA,255)
		vital_icon(0,1710,316,28,waiting.hunger,GOLD)
		label(1743,316,ceili(waiting.hunger),20,RED if waiting.hunger<=0. else GOLD)
		vital_icon(1,1799,316,28,waiting.water,SKY)
		label(1832,316,ceili(waiting.water),20,RED if waiting.water<=0. else SKY)
	if g.bonus>0:
		rect(1512,252,380,49,DARK,alpha)
		label(1512,261,"현장 지휘  +20     %.1f초"%g.bonus,22,GOLD,380,CENTER)
	if g.note_time>0:
		rect(562,160,796,52,DARK,alpha)
		label(577,171,g.note,22,GOLD,766,CENTER)
	draw_vitals(g.squad[g.driver] if g.mounted else g.active())
	var hint=""
	if g.mounted:
		rect(28,908,660,142,DARK,alpha)
		label(55,924,"운전   "+g.squad[g.driver].row.name,26,GOLD,550,0,true)
		label(55,968,"연료 %d%%      내구 %d%%      과부하 %d"%[int(g.fuel),g.integrity,int(g.load_meter)],24,WHITE)
		meter(55,1022,600,8,g.load_meter*.01,RED if g.load_meter>75 else GOLD)
		hint="E    하차" if absf(g.tank_speed)<.55 else "Space    제동"
	else:
		var m=g.active()
		var a=m.gun()
		var action=g.near()
		if not action.is_empty():
			hint="E    "+action.title
			if action.has("contents"):hint+="   ·   "+("수색" if action.contents==null else "비어 있음" if action.used else "다시 열기")
		if g.busy>0:hint=g.context.title+"    %.1f초      E  취소"%g.busy
		var melee=m.melee_kind()
		if m.melee_selected and melee!="":
			rect(1480,890,412,160,DARK,alpha)
			draw_item(melee,"근접",1500,906,46,AQUA)
			label(1558,910,"3   "+melee,26,WHITE,196,0,true)
			label(1745,912,"근접",22,AQUA,118,RIGHT)
			var remaining=m.swing_left
			label(1503,964,"좌클릭   공격" if remaining<=0. else "회복 중   %.1f초"%remaining,25,GOLD,218)
			label(1726,966,"%.1f m"%m.Melee.reach(melee),23,SOFT,140,RIGHT)
			meter(1503,1020,362,8,1.-remaining/m.Melee.period(melee),AQUA)
		else:
			if melee!="":
				rect(1480,826,412,58,DARK,alpha)
				draw_item(melee,"근접",1498,836,36,AQUA)
				label(1548,837,"3   "+melee,23,WHITE,201,0,true)
				label(1740,838,"%.1f초"%m.swing_left if m.swing_left>0. else "Q  즉시",21,GOLD if m.swing_left>0. else AQUA,126,RIGHT)
				if m.swing_left>0.:meter(1498,877,374,4,1.-m.swing_left/m.Melee.period(melee),GOLD)
			rect(1480,890,412,160,DARK,alpha)
			label(1503,903,a.get("title",m.GUNS[a.id][0])+" · "+m.Rare.condition(a),22,WHITE,225,0,true)
			label(1685,907,"V  연발" if m.auto and a.id=="rifle" else "V  단발" if a.id=="rifle" else "단발",22,GOLD,182,RIGHT)
			var reserve=m.rounds(m.ammo_kind(a.id))-a.mags[0]
			var low=a.mags[0]<=a.cap*.25
			if a.fault>0.:
				label(1503,955,"총기 고장     %.1f초"%a.fault,31,RED,362,0,true)
			elif m.reloading<0:
				label(1500,940,"%02d"%a.mags[0],57,RED if low else WHITE,119)
				label(1600,967,"/  %02d"%reserve,31,SOFT,151)
				label(1745,970,"R 장전" if reserve>0 else "예비 없음",21,GOLD if low else ASH,123,RIGHT)
			else:label(1503,955,"장전 중     %.1f초"%m.reloading,31,GOLD)
			if a.fault>0.:meter(1503,1020,362,8,1.-a.fault/m.FAULT_DURATION,RED)
			else:meter(1503,1020,362,8,float(a.mags[0])/a.cap if m.reloading<0 else 1.-m.reloading/m.GUNS[a.id][3],RED if low else GOLD)
		if not stealth_offer.is_empty():draw_stealth_offer()
		if g.aim and g.markers.in_play():
			# Keep the intended position readable even when a wall intercepts the dot.
			var at=g.markers.cursor_screen-position
			for side in [-1.,1.]:
				var p=at+Vector2(11.*side,0)
				draw_line(p,p+Vector2(5.*side,0),Color(DARK),4.,true)
				draw_line(p,p+Vector2(5.*side,0),Color(WHITE,.86),2.,true)
	if not g.mounted and g.active().grabber>=0:
		draw_grab(g.active())
	elif hint!="":
		rect(650,805,620,62,DARK,alpha)
		label(660,817,hint,25,GOLD,600,CENTER,true)
	if not g.mounted and not help_open and not g.lost:draw_fault_calls()
	rect(632,986,656 if g.mounted else 834,64,DARK,alpha)
	badge(650,1000,"Tab",68)
	label(731,1000,"장비",23)
	badge(819,1000,"H",54)
	label(887,1000,"조작법",23)
	badge(987,1000,"F6",54)
	label(1054,1000,"좀비 %d단계"%g.density,22,GOLD,130)
	label(1184,1003,"%d fps"%Engine.get_frames_per_second(),19,ASH,86,RIGHT)
	if not g.mounted:
		badge(1290,1000,"K",48)
		label(1350,1000,"총기 설정",22,AQUA,106)
	if sway_panel.opened:sway_panel.draw(self)
	if help_open:draw_help()
	if g.lost or g.completed:
		shade()
		label(0,430,"분대 전멸" if g.lost else "보급품 적재 완료",54,RED if g.lost else AQUA,1920,CENTER)
		label(0,530,"좀비 처치 %d    ·    적재 %d칸"%[g.kills,g.cargo.size()],26,WHITE,1920,CENTER)
		label(0,620,"F5    새 분대 편성",28,GOLD,1920,CENTER)
func draw_grab(m):
	var ready=m.energy>=g.SHOVE_COST
	var tint=AQUA if ready else GOLD
	rect(664,757,592,145,DARK,.97)
	rect(664,757,5,145,RED)
	label(696,772,"러너에게 붙잡힘",27,RED,296,0,true)
	label(989,775,"체력  −2 / 초",23,WHITE,234,RIGHT)
	badge(696,831,"Space",105)
	label(818,831,"밀쳐내기" if ready else "스태미나 회복 중",24,tint,236,0,true)
	label(1056,831,"%d / %d"%[mini(int(g.SHOVE_COST),int(m.energy)),int(g.SHOVE_COST)],23,tint,166,RIGHT,true)
	meter(696,878,527,7,minf(1.,m.energy/g.SHOVE_COST),tint)

func draw_help():
	rect(542,243,836,564,DARK,.98)
	frame_box(542,243,836,564,LINE)
	label(581,271,"조작법",32)
	label(900,277,"실시간 진행 중    ·    H 닫기",23,GOLD,438,RIGHT)
	var lines=["WASD|화면 기준 8방향 이동  ·  전차 주행","Shift  /  Shift 두 번|달리기(조준 시 집중)  /  전력질주","E  /  G|하차 · 문 · 수색 · 구조 · 탑승  /  문 앞 대화","우클릭 유지  /  좌클릭|포인터 조준  /  공격 또는 표시된 암살","1 · 2 · 3  /  V  /  R|권총 · 주무기 · 근접  /  모드  /  장전","F1–F4  /  C  /  F|대원 전환 / 앉기 / 분대 손전등","Q  /  Space|빠른 근접 공격  /  밀치기 또는 제동","Tab  /  F7  /  K|장비  /  고대비  /  총기 설정","F5  /  F6  /  F11|재시작  /  좀비 테스트  /  전체 화면"]
	for i in lines.size():
		var y=343+i*49
		label(585,y,lines[i].get_slice("|",0),23,AQUA,290)
		label(898,y,lines[i].get_slice("|",1),23,WHITE,446)

func draw_deck():
	shade()
	icon("위치",78,68,31,GOLD)
	label(119,65,"SOUTHWARK     /     DAY 01     /     UNDERGROUND",23,GOLD)
	label(75,111,"수색 분대 편성",53)
	btn(1216,70,344,58,"좀비 테스트   ·   %d단계    F6"%g.density,crowd_panel.toggle.bind(self))
	label(80,198,"지하철 역사에서 정비 부품과 연료통을 회수해 전차로 복귀하세요.",25,SOFT)
	btn(1579,70,259,58,"고대비  "+("켬" if high_contrast else "끔")+"   F7",switch_contrast,high_contrast)
	for i in 4:
		var x=80+i*444
		var r=g.team[i]
		var selected=g.selected.has(i)
		var fresh=g.replaced.has(i)
		var available=not g.rerolled and (selected or g.selected.size()<2)
		var bounds=Rect2(x,280,426,550)
		var hover=bounds.has_point(get_local_mouse_position()) and available
		rect(x,280,426,550,"3c3427" if selected else BOX if hover else PANEL)
		rect(x,280,426,5,GOLD if selected else AQUA if hover or fresh else LINE)
		if selected:frame_box(x,280,426,550,GOLD)
		label(x+27,300,"%02d    /    "%(i+1)+r.seat+"    ·    %d세"%int(r.age),23,GOLD,325,0,true)
		if selected:icon("완료",x+350,299,34,GOLD)
		label(x+25,346,r.name,34,WHITE,379)
		label(x+27,403,r.job,22,SOFT,377)
		rect(x+27,453,372,2,LINE)
		for j in 3:
			var value=[r.hp,r.aim,r.scavenge][j]
			var xx=x+27+129*j
			label(xx,470,["체력","사격","수색"][j],21,ASH)
			label(xx+50,465,str(int(value)),25,WHITE,62,RIGHT,true)
			meter(xx,510,108,6,value/(130. if j==0 else 100.),AQUA)
		icon("탄약",x+26,544,30,SOFT)
		label(x+70,541,"소총 90발   /   권총 26발" if int(r.no)==17 else r.weapon_class+"   ·   "+r.ammo,22,WHITE,331)
		icon("가방",x+26,589,30,SOFT)
		label(x+70,586,"%d / %d칸       근력 %d"%[g.Member.unpack(r)[1].size(),r.inventory_slots,r.strength],22,WHITE)
		label(x+26,638,r.trait+"    /    "+r.weakness,22,GOLD,378)
		if g.rerolled:
			label(x+25,748,"새로 합류" if fresh else "기존 대원",25,AQUA if fresh else SOFT,376,HORIZONTAL_ALIGNMENT_CENTER,true)
		else:
			btn(x+25,731,376,68,"선택 취소" if selected else "교체 대상 선택" if available else "선택 한도 도달",g.change.bind(i),selected,available)
		if available:clicks.append([bounds,g.change.bind(i)])
	var pending=not g.selected.is_empty()
	label(80,887,"대원 %d명을 교체했습니다. 분대를 확정하면 전차에서 시작합니다."%g.replaced.size() if g.rerolled else "교체할 대원을 골랐습니다. 다시 뽑거나 카드를 눌러 선택을 취소하세요." if pending else "20명 중 4명을 무작위로 뽑았습니다. 이대로 시작하거나 1~2명을 교체하세요.",25,WHITE,971)
	label(80,940,"이번 분대는 다시 뽑기를 마쳤습니다." if g.rerolled else "다시 뽑기는 한 번만 가능합니다. 선택한 대원만 다른 16명 중에서 교체됩니다.",22,ASH,993)
	if not g.rerolled:btn(1090,882,344,89,"다시 뽑기     %d / 2"%g.selected.size(),g.reroll,pending,pending)
	btn(1455,882,382,89,"분대 확정   →",g.launch,not pending,not pending)

func unpack_worn(m):
	if m!=g.squad[g.viewed]:return
	g.toast(m.open_bag())
	reset_input()
	refresh()

func draw_kit(m):
	var mouse=get_local_mouse_position()
	for i in m.GEAR.size():
		var key=m.GEAR[i]
		var r=gear_rect(i)
		var x=r.position.x
		var y=r.position.y
		var s=m.worn.get(key,"")
		var can_drop=drag>=0 and m.category(m.stuff[drag])==key
		var over=r.has_point(mouse) and ammo==""
		rect(x,y,335,56,"354959" if over or can_drop else BOX if s!="" else EMPTY)
		if high_contrast:frame_box(x,y,335,56,"60717d",1.5)
		if can_drop or over:frame_box(x,y,335,56,GOLD)
		draw_item(s,key,x+7,y+5,46,AQUA if s!="" else "8da3af")
		if s=="":
			label(x+60,y+15,key,23,SOFT)
			label(x+155,y+16,"사용 불가" if key=="근접" and m.num==19 else "비어 있음",21,ASH,164,RIGHT)
		elif key=="가방":
			var sealed=not m.contents(s).is_empty()
			label(x+60,y+1,"가방   +%d칸"%m.bag_bonus(s),20,AQUA,126)
			label(x+60,y+24,item_name(m,s),22,WHITE,127 if sealed else 194,0,true)
			if sealed:
				btn(x+185,y+6,68,44,"열기",unpack_worn.bind(m),true,m.hp>0)
			btn(x+260,y+6,68,44,"해제",wear.bind(key),false,m.hp>0)
			if m.hp>0:clicks.append([r,unpack_worn.bind(m) if sealed else wear.bind(key)])
		else:
			var effect=m.gear_info(s)
			label(x+60,y,key+"  ·  "+(effect if effect!="" else "착용"),19,AQUA,268)
			label(x+60,y+23,item_name(m,s),22,WHITE,212 if over else 264,0,true)
			if over:label(x+267,y+23,"해제",20,GOLD,57,RIGHT)
			clicks.append([r,wear.bind(key)])

func draw_bag():
	shade()
	var m=g.squad[g.viewed]
	var mouse=get_local_mouse_position()
	icon("가방",64,40,48,GOLD)
	label(130,29,"분대 장비",42)
	label(373,48,"F1 – F4   대원 전환",22,ASH)
	var danger=not g.mounted and g.swarm.units.any(func(z):return z.hp>0 and z.target>=0 and z.state=="chase")
	icon("경고",874,46,35,RED if danger else GOLD)
	label(920,46,"추격 중  ·  시간이 흐릅니다" if danger else "실시간 진행 중",23,RED if danger else GOLD,368,0,true)
	btn(1298,34,248,59,"고대비  "+("켬" if high_contrast else "끔")+"   F7",switch_contrast,high_contrast)
	btn(1562,34,294,59,"닫기     Tab / Esc",close_bag)
	for j in 4:
		var b=g.squad[j]
		var r=member_rect(j)
		var x=r.position.x
		var y=r.position.y
		var active=j==g.viewed
		var over=r.has_point(mouse) and ammo==""
		var trading=drag>=0 and not active
		var denial=reason(m,b,m.stuff[drag]) if trading else ""
		var colour=GOLD if active else RED if denial!="" else AQUA if trading else SOFT
		rect(x,y,439,88,"374853" if over else "34312a" if active else PANEL)
		if high_contrast:frame_box(x,y,439,88,"60717d",1.5)
		if active or trading or over:frame_box(x,y,439,88,colour,2.)
		if active:rect(x,y,6,88,GOLD)
		label(x+21,y+9,b.hotkey,22,colour)
		label(x+65,y+5,b.row.name,26,colour if active else WHITE,270,0,true)
		label(x+320,y+10,"%d/%d칸"%[b.slots(),b.capacity],21,SOFT,101,RIGHT)
		if trading:
			label(x+65,y+46,denial if denial!="" else "여기에 놓아 전달",22,colour)
		else:
			var status="이탈" if b.departed else "사망" if b.hp<=0 and b.down<=0. else "다운" if b.hp<=0 else "운전" if g.mounted and g.driver==j else "조작 중" if not g.mounted and g.lead==j else b.post if b.post!="" else "대원"
			label(x+21,y+46,status,21,RED if b.hp<=0 or b.blink>0 else SOFT,111)
			if b.hp>0 and (b.bleeding or b.infected):draw_afflictions(b,x+123,y+44)
			elif b.hp>0:label(x+125,y+45,"굶주림" if b.hunger<=0. else "갈증" if b.water<=0. else "양호",20,RED if b.status_text()!="" else AQUA,96)
			meter(x+222,y+58,85,9,float(b.hp)/b.row.hp,RED if b.hp<b.row.hp*.35 or b.blink>0 else AQUA)
			label(x+314,y+44,"%d HP"%b.hp,22,WHITE,105,RIGHT,true)
		clicks.append([r,select_tab.bind(j)])
	rect(64,230,729,774,PANEL)
	btn(88,249,335,50,"착용 장비",show_panel.bind(true),equipment)
	btn(435,249,335,50,"능력치",show_panel.bind(false),not equipment)
	if equipment:draw_kit(m)
	else:
		label(90,312,m.row.job+"    /    "+m.row.seat,25,GOLD,675)
		for i in 8:
			var x=90+(i%2)*347
			var y=363+floori(i/2.)*55
			var value=m.stat(m.STATS[i])
			var impaired=value<m.row[m.STATS[i]]
			label(x,y,LABELS[i],23,WHITE)
			meter(x+87,y+14,120,9,value/100.,RED if impaired else AQUA)
			var delta=m.gear_stat(m.STATS[i])
			if delta!=0:label(x+208,y,"%+d"%delta,20,AQUA if delta>0 else RED,50,RIGHT,true)
			label(x+265,y,str(value).trim_suffix(".0"),24,RED if impaired else GOLD,57,RIGHT,true)
	rect(88,611,681,2,LINE)
	label(88,624,"보유 무기",25,WHITE,-1,0,true)
	label(285,625,"3  "+m.melee_kind()+"   ·   %d타   %.1fm"%[m.Melee.HITS[m.melee_kind()],m.Melee.reach(m.melee_kind())] if m.melee_kind()!="" else "근접 무기 미착용",22,AQUA if m.melee_kind()!="" else SOFT,480,RIGHT)
	var row=0
	for a in m.guns:
		if a.is_empty():continue
		var kind=m.ammo_kind(a.id)
		var y=671+row*65
		var eq=m.gun()==a
		btn(88,y,233,55,("사용 중   " if eq and not a.has("title") else "")+a.get("title",m.GUNS[a.id][0]),m.equip.bind(m.guns.find(a)),eq,m.hp>0)
		label(345,y+1,"%d  /  %d발"%[a.mags[0],m.rounds(kind)-a.mags[0]],22,WHITE,180,0,true)
		var status="고장 중" if a.fault>0. else "%s · 고장 %d%%"%[m.Rare.condition(a),m.Rare.fault_percent(a)]
		if a.id=="bolt_action":status+=" · %d관통"%g.hit_limit(a)
		label(345,y+27,status,17 if a.id=="bolt_action" else 19,RED if a.fault>0. else GOLD if a.worn else AQUA,181)
		btn(537,y,232,55,"탄약 나누기",open_ammo.bind(kind),false,m.rounds(kind)>0 and m.hp>0)
		if m.rounds(kind)>0 and m.hp>0:clicks.append([Rect2(327,y,208,55),open_ammo.bind(kind)])
		row+=1
	var can_reach=g.mounted or m.p.distance_to(g.tank_pos)<5.
	if g.spare and can_reach and (m.guns[1].is_empty() or m.guns[1].id!="rifle"):
		btn(88,810,681,51,"전차 예비 소총 수령" if m.guns[1].is_empty() else "장총을 맡기고 예비 소총 수령",g.take_spare.bind(m),false,m.hp>0)
	elif g.borrower==m and can_reach:
		btn(88,810,681,51,"예비 소총 반납",g.return_spare.bind(m))
	else:label(88,812,"전차 적재 %d / 20칸      정비 %d%%      연료 %d%%"%[g.cargo.size(),g.integrity,g.fuel],22,SOFT,675)
	var warnings=[]
	if m.infected:warnings.append("감염  능력치 −20%")
	if m.hunger<=0.:warnings.append("근력 −5")
	if m.water<=0.:warnings.append("걷기 70%  달리기 50%")
	label(88,872,"특성  "+m.row.trait+"     /     약점  "+m.row.weakness if warnings.is_empty() else "   ·   ".join(warnings),22,SOFT if warnings.is_empty() else RED,683)
	btn(88,920,335,61,"운전 담당 지정" if g.mounted else "직접 조작",take_control,false,m.hp>0)
	btn(435,920,335,61,("지혈" if m.bleeding else "붕대 사용")+"   × %d"%m.bandages,g.bandage.bind(g.viewed),m.bleeding and m.bandages>0,m.hp>0 and (m.bleeding or m.hp<m.row.hp) and m.bandages>0)
	draw_pack(m,mouse)
	draw_health_strip(m)
	if g.note_time>0 and not g.note.begins_with("북쪽 계단") and not g.note.begins_with("E  하차"):label(65,1017,g.note,23,GOLD,1760,CENTER,true)
	if drag>=0 and drag_from.distance_to(mouse)>=6.:
		var p=Vector2(clampf(mouse.x+16,6,1535),clampf(mouse.y+14,4,1010))
		rect(p.x,p.y,375,58,GOLD)
		draw_item(m.stuff[drag],item_icon(m,m.stuff[drag]),p.x+10,p.y+11,35,DARK)
		label(p.x+57,p.y+11,item_name(m,m.stuff[drag]),24,DARK,304,0,true)
	if ammo!="":draw_ammo(m)

func draw_pack(m,mouse):
	rect(813,230,1043,774,PANEL)
	label(838,249,"가방",31,WHITE)
	label(944,253,"%d / %d칸"%[m.slots(),m.capacity],26,GOLD if m.slots()==m.capacity else AQUA,163,0,true)
	var over_limit=m.mass()>m.limit()
	label(1105,244,("과적   " if over_limit else "")+"%.1f / %.1f kg"%[m.mass(),m.limit()],23,RED if over_limit else WHITE,465,RIGHT)
	meter(1135,284,435,8,m.mass()/m.limit(),RED if over_limit else AQUA)
	btn(1604,249,224,53,"종류별 정리",sort_inventory.bind(m),false,m.slots()>1)
	var hover=-1
	for j in m.capacity:
		var r=slot_rect(j)
		var x=r.position.x
		var y=r.position.y
		var s=m.stuff[j]
		var over=r.has_point(mouse) and ammo==""
		if over and s!="":hover=j
		var sel=j==item_idx or j==drag
		var h=r.size.y
		rect(x,y,490,h,"384856" if over else "3c3527" if sel else BOX if s!="" else EMPTY)
		if high_contrast:frame_box(x,y,490,h,"60717d",1.5)
		if over or sel:frame_box(x,y,490,h,GOLD if sel else AQUA,2.)
		if s=="":
			label(x+17,y+21,"%02d      +"%(j+1),22,"90a3ae")
			continue
		var kind=item_icon(m,s)
		var c=AQUA if kind in ["의료","식품","병"] else GOLD if m.looted.values().has(s) else SKY
		var pad=(h-55)*.5
		rect(x+10,y+pad,55,55,"101b23")
		draw_item(s,kind,x+10,y+pad,55,c)
		label(x+79,y+(2 if h<70 else 6),item_name(m,s),24,WHITE,400,0,true)
		label(x+80,y+h-34,item_type(m,s),21,c,248)
		label(x+330,y+h-34,"%.1f kg"%m.item_mass(s),21,SOFT,141,RIGHT)
	var end=325+slot_step()*ceili(m.capacity/2.)
	rect(838,end+5,992,2,LINE)
	var idx=item_idx if item_idx>=0 else hover
	if idx<0 or idx>=m.capacity or m.stuff[idx]=="":
		var equipped=m.worn.get("가방","")
		var packed=m.contents(equipped)
		if equipment and not packed.is_empty():
			label(840,end+22,item_name(m,equipped)+"  ·  내용물",25,WHITE,900,0,true)
			for i in packed.size():
				var x=838+i*315
				draw_item(packed[i],"의료",x,end+68,46,AQUA)
				label(x+56,end+74,item_name(m,packed[i]),23,WHITE,240)
			var missing=packed.size()-m.stuff.count("")
			label(840,end+130,"빈칸 %d칸이 더 필요합니다"%missing if missing>0 else "착용 장비에서 열기를 누르면 물품만 꺼내고 가방은 계속 착용합니다.",21,RED if missing>0 else AQUA,988)
			return
		label(840,end+27,"물품을 선택하면 가능한 행동이 표시됩니다",25,WHITE,988,0,true)
		label(840,end+82,"장비 칸에 끌어 놓으면 착용하고, 위쪽 대원 이름에 놓으면 전달합니다.",22,SOFT,988)
		label(840,end+128,"도보 전달은 5m 안에서 서로 보일 때 가능합니다.",22,SOFT)
		return
	var s=m.stuff[idx]
	var key=m.category(s)
	var packed=m.contents(s)
	label(840,end+18,item_name(m,s),27,WHITE,450 if g.events.reserve_member!=null or not packed.is_empty() else 680)
	var info=item_type(m,s)+"     ·     %.1f kg"%m.item_mass(s)
	var found=m.Rare.unpack(s) if m.Rare.packed(s) else {}
	if not found.is_empty():
		if found.id=="utility":info+="    /    신호 기능 준비 중"
		else:
			info+="    /    %s 계열"%m.GUNS[found.id][0]
			if found.id=="bolt_action":info+="   ·   최대 %d마리"%g.hit_limit(found)
	elif m.Rare.throw_grades.has(s):info+="    /    투척 기능 준비 중"
	elif m.Melee.kind(s)!="":info+="    /    3 선택 후 좌클릭    ·    %.2f초 간격"%m.Melee.period(m.Melee.kind(s))
	elif not packed.is_empty():info+="    /    "+"  ·  ".join(packed)
	elif key!="":
		if m.Gear.id(s)=="eqp_vest":info+="  ·  탄창 재장전 +20%"
		info+=("     /     교체 대상   "+item_name(m,m.worn[key]) if m.worn.has(key) else "     /     빈 장비 칸에 착용")
	elif s.contains("항생제"):info+="     /     감염 치료  ·  보유 약 1개 사용"
	elif s.contains("붕대"):info+="     /     출혈 중단  ·  체력 회복"
	elif g.nutrition(s)>0 or g.hydration(s)>0:info+="     /     체력 +8   기력 +35"
	elif s.contains(" ("):info+="     /     "+s.get_slice(" (",1).trim_suffix(")").get_slice(" [",0)
	elif g.can_use(s):info+="     /     체력 +8   기력 +35"
	elif m.looted.values().has(s):info+="     /     탑승하면 전차에 적재"
	label(840,end+64,info,22,SOFT,978)
	if item_idx<0:
		label(840,end+121,"클릭해 선택    /    드래그로 이동",23,AQUA)
		return
	if not packed.is_empty():btn(1345,end+14,210,51,"가방 열기",use_selected,true,m.hp>0)
	if not found.is_empty() and found.id!="utility":
		btn(1570,end+14,258,51,"장착" if m.guns[0 if found.id=="pistol" else 1].is_empty() else "교체",use_selected,true,m.hp>0)
	elif key!="":btn(1570,end+14,258,51,"교체" if m.worn.has(key) else "장착",wear.bind(key,idx),true,m.hp>0 and not (m.num==19 and key=="근접"))
	elif s.contains("항생제"):btn(1570,end+14,258,51,"감염 치료",use_selected,true,m.hp>0 and m.infected and m.doses(s,"항생제")>0)
	elif s.contains("붕대"):btn(1570,end+14,258,51,"붕대 사용",use_selected,true,m.hp>0 and (m.bleeding or m.hp<m.row.hp) and m.doses(s,"붕대")>0)
	elif g.can_use(s):btn(1570,end+14,258,51,"먹기" if g.nutrition(s)>0 else "마시기" if g.hydration(s)>0 else "사용",use_selected,true,m.hp>0)
	if g.events.reserve_member!=null and (g.nutrition(s)>0 or g.hydration(s)>0):
		var near_tank=g.mounted or m.p.distance_to(g.tank_pos)<=5.
		btn(1306,end+14,248,51,"대기 대원에게 주기" if near_tank else "전차 근처에서 전달",g.feed_reserve.bind(m,idx),false,near_tank and m.hp>0)
	label(840,end+112,"전달",23,WHITE)
	var n=0
	for j in 4:
		if j==g.viewed:continue
		var b=g.squad[j]
		var why=reason(m,b,s)
		btn(922+306*n,end+104,293,55,b.row.name if why=="" else b.row.name.get_slice(" ",0)+"  ·  "+why,send_item.bind(j),false,why=="")
		n+=1
	if end<700:label(842,end+180,"우클릭 또는 Esc로 선택 취소",21,SOFT)

func draw_ammo(m):
	clicks.clear()
	rect(-800,-500,3520,2080,"030b12",.82)
	rect(482,238,956,603,INK)
	rect(482,238,956,5,AQUA)
	label(535,279,TYPES[ammo]+" 나누기",34,WHITE)
	label(535,338,m.row.name+"   /   보유 %d발"%m.rounds(ammo),24,ASH)
	btn(1283,274,103,50,"닫기",reset_input)
	if recipient<0:
		label(535,401,"받을 대원을 선택하세요",22,GOLD)
		var k=0
		for i in 4:
			if i==g.viewed:continue
			var b=g.squad[i]
			var count=g.ammo_limit(m,b,ammo)
			var info="보유 %d발"%b.rounds(ammo)
			if b.matching(ammo).is_empty():info+="   ·   가방 보관"
			if count<1:info=reason(m,b)
			btn(535,455+k*87,849,70,b.row.name+"        "+info,choose_recipient.bind(i),false,count>0)
			k+=1
		label(535,743,"해당 무기가 없는 대원은 탄약을 가방 한 칸에 보관합니다.",22,ASH,846)
		return
	var limit=max_give()
	amount=clampi(amount,1,maxi(1,limit))
	var b=g.squad[recipient]
	label(535,400,b.row.name+"에게 전달",24,GOLD)
	label(1000,405,"숫자 입력  /  슬라이더",22,ASH,382,HORIZONTAL_ALIGNMENT_RIGHT)
	label(535,460,"%d 발"%amount,47,WHITE,850,HORIZONTAL_ALIGNMENT_CENTER)
	label(535,534,"전달 후      "+m.row.name+"  %d발      /      "%(m.rounds(ammo)-amount)+b.row.name+"  %d발"%(b.rounds(ammo)+amount),23,ASH,850,HORIZONTAL_ALIGNMENT_CENTER)
	var length=TRACK.size.x*float(amount-1)/maxi(1,limit-1)
	rect(597,599,726,6,"354954")
	rect(597,599,length,6,AQUA)
	draw_circle(Vector2(597+length,602),11,AQUA)
	btn(535,579,47,47,"−",adjust.bind(-1))
	btn(1338,579,47,47,"+",adjust.bind(1))
	btn(535,648,157,49,"절반",choose_half)
	btn(706,648,157,49,"최대",adjust.bind(limit))
	var weapon=m.matching(ammo)
	var loaded=0 if weapon.is_empty() else weapon.mags[0]
	var detail="예비 탄약부터 전달" if amount<=m.rounds(ammo)-loaded else "장전 중인 탄약도 포함됩니다"
	label(897,659,detail if limit>0 else reason(m,b),22,GOLD,485)
	btn(535,741,320,58,"대원 다시 선택",open_ammo.bind(ammo))
	btn(874,741,510,58,"%d발 전달    ·    Enter"%amount,confirm_ammo,true,limit>0)

func select_tab(i):
	if g.squad[i].departed:return
	g.viewed=i
	bag()
func select_item(i):
	item_idx=-1 if item_idx==i else i
	bag()
func send_item(i):
	g.transfer(g.viewed,item_idx,i)
	item_idx=-1
func use_selected():
	g.use_supply(g.squad[g.viewed],item_idx)
	item_idx=-1
	bag()
func take_control():
	if g.mounted:g.driver=g.viewed
	else:g.switch_to(g.viewed)
	g.inventory=false
	close_panel()
func fault_speaker(m):
	if m.hp<=0 or m.departed or not m.tag.is_visible_in_tree():return false
	for item in m.guns:
		if not item.is_empty() and item.fault>0.:return true
	return false

func draw_fault_calls():
	var used=[]
	for m in g.squad:
		if not fault_speaker(m):continue
		var point=m.tag.global_position
		if g.cam.is_position_behind(point):continue
		var anchor=g.cam.unproject_position(point)-position
		if not Rect2(8,24,1904,1048).has_point(anchor):continue
		var tip=(anchor-Vector2(0,25)).round()
		var box=Rect2(clampf(tip.x-88.,10.,1734.),tip.y-67.,176.,52.)
		for other in used:
			if box.grow(5).intersects(other):
				box.position.x=clampf(other.end.x+7. if tip.x>=other.get_center().x else other.position.x-183.,10.,1734.)
		if box.position.y<8.:continue
		used.append(box)
		var p=box.position
		var base=Vector2(clampf(tip.x,p.x+23.,box.end.x-23.),box.end.y-3.)
		draw_style_box(speech_style,box)
		var tail=PackedVector2Array([base-Vector2(12,0),tip,base+Vector2(12,0)])
		draw_colored_polygon(tail,speech_style.bg_color)
		draw_polyline(tail,Color(INK),2.,true)
		draw_circle(p+Vector2(26,26),14.,Color("b33125"),true,-1.,true)
		label(p.x+13,p.y+10,"!",22,WHITE,26,CENTER,true)
		label(p.x+44,p.y+8,"총기 고장!",24,INK,122,CENTER,true)

func draw_alerts():
	var offscreen=false
	for j in g.swarm.units.size():
		var z=g.swarm.units[j]
		var pouncing=z.attack in ["cue","leap"]
		if z.hp<=0 or (z.alarm<=0 and not pouncing) or z.attack=="hold":continue
		var at=g.level.world(z.p,2.2)
		var point=g.cam.unproject_position(at)-position
		if not g.swarm.visible_units[j] or g.cam.is_position_behind(at) or not Rect2(22,40,1876,1000).has_point(point):
			offscreen=true
			continue
		if z.runner:
			rect(point.x-51,point.y-24,102,38,"411e1e",.96)
			label(point.x-51,point.y-20,"덮치기!" if pouncing else "러너 !",21,GOLD if pouncing else RED,102,CENTER,true)
			continue
		var alpha=clampf(z.alarm*4.,0.,1.)
		draw_circle(point,18.,Color("361917",alpha))
		draw_arc(point,17,0,TAU,28,Color(RED,alpha),2.,true)
		label(point.x-16,point.y-18,"!",27,Color(GOLD,alpha),32,HORIZONTAL_ALIGNMENT_CENTER)
	if offscreen:
		rect(777,86,366,48,"301c20",.93)
		label(777,96,"!    시야 밖에서 분대 발견",20,RED,366,HORIZONTAL_ALIGNMENT_CENTER)

# The world stays visible between the two panels. Time keeps running.
func carrier_rect(i):
	return Rect2(1306+(i%2)*274,219+floori(i/2.)*65,265,55)

func cargo_rect(i):
	return Rect2(1308,462+i*(43 if g.squad[g.viewed].capacity>10 else 46),535,41)

func search_denial(i):
	var m=g.squad[g.viewed]
	var b=g.squad[i]
	if m.hp<=0 or b.hp<=0:return "행동 불가"
	if m!=g.active() and not g.can_give(g.active(),m):return "보낸 이 멀리 있음"
	if b!=g.active() and not g.can_give(g.active(),b):return "거리 / 벽"
	if item_idx<0 or i==g.viewed:return ""
	if search_value.begins_with("#"):
		if g.ammo_limit(m,b,search_value.substr(1))<=0:return "전달 불가"
		return ""
	return reason(m,b,search_value)

func choose_carrier(i):
	var m=g.squad[g.viewed]
	var b=g.squad[i]
	if i==g.viewed:
		reset_input()
		refresh()
		return
	if item_idx<0:
		if b.hp>0 and (b==g.active() or g.can_give(g.active(),b)):
			g.viewed=i
			g.note_time=0.
		else:g.toast("행동할 수 있고 5m 안에 있는 대원을 선택하세요")
		refresh()
		return
	drag=-1
	if m.locked(item_idx) or m.stuff[item_idx]!=search_value or not g.in_reach(g.opened):
		reset_input()
		g.toast("물품이나 수색 위치가 바뀌었습니다")
		return
	var denial=search_denial(i)
	if denial!="":
		g.toast(b.row.name+"   ·   "+denial)
	elif search_value.begins_with("#"):
		open_ammo(search_value.substr(1))
		choose_recipient(i)
		clicks.clear()
	else:
		var slot=item_idx
		reset_input()
		g.transfer(g.viewed,slot,i)
	refresh()

func handle_search(e):
	if e is InputEventMouseMotion:
		if ammo!="" and sliding:set_slider((e.position-position).x)
		return
	if e is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		var p=e.position-position
		if ammo!="":
			handle_bag(e,p)
			return
		if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
			if item_idx>=0 or search_shelf>=0:reset_input()
			else:g.close_search()
			return
		if e.button_index!=MOUSE_BUTTON_LEFT:return
		if not e.pressed:
			var shelf=search_shelf
			search_shelf=-1
			var from_bag=drag>=0
			drag=-1
			if shelf<0 and not from_bag:return
			for i in 4:
				if carrier_rect(i).has_point(p):
					if shelf>=0:grab(shelf,i)
					else:choose_carrier(i)
					return
			if shelf>=0 and Rect2(76,278+81*shelf,536,73).has_point(p):grab(shelf)
			elif from_bag and not cargo_rect(item_idx).has_point(p):reset_input()
			return
		for i in 4:
			if carrier_rect(i).has_point(p):
				choose_carrier(i)
				return
		var m=g.squad[g.viewed]
		for j in m.capacity:
			if not cargo_rect(j).has_point(p):continue
			var same=j==item_idx
			reset_input()
			if not same and m.stuff[j]!="" and not m.locked(j):
				item_idx=j
				search_value=m.stuff[j]
				drag=j
				drag_from=p
				g.note_time=0.
			return
		for j in g.opened.capacity:
			if g.opened.contents[j]!=null and Rect2(76,278+81*j,536,73).has_point(p):
				reset_input()
				search_shelf=j
				drag_from=p
				return
		reset_input()
		for it in clicks:
			if it[0].has_point(p):
				it[1].call()
				break
	if e is InputEventKey and e.pressed and not e.echo:
		get_viewport().set_input_as_handled()
		if ammo!="":
			if e.keycode==KEY_E:reset_input()
			elif recipient<0 and e.keycode>=KEY_F1 and e.keycode<=KEY_F4:
				var dest=e.keycode-KEY_F1
				if g.ammo_limit(g.squad[g.viewed],g.squad[dest],ammo)>0:choose_recipient(dest)
			else:ammo_key(e)
			return
		if search_shelf>=0:
			reset_input()
			return
		match e.keycode:
			KEY_ESCAPE:
				if item_idx>=0:reset_input()
				else:g.close_search()
			KEY_E:g.close_search()
			KEY_TAB,KEY_I:
				g.close_search()
				g.inventory=true
				bag()
			KEY_F7:switch_contrast()
			KEY_F1,KEY_F2,KEY_F3,KEY_F4:choose_carrier(e.keycode-KEY_F1)
			KEY_1,KEY_2,KEY_3,KEY_4:choose_carrier(e.keycode-KEY_1)
			KEY_SPACE:
				reset_input()
				grab(-1)

func grab(index,destination=-1):
	var box=g.opened
	if box.is_empty():return
	var carrier=g.squad[g.viewed if destination<0 else destination]
	var count=0
	var blocked=""
	var description=""
	var key=false
	for j in box.capacity:
		if (index!=-1 and index!=j) or box.contents[j]==null:continue
		var denial=g.crates.reason(g,box,j,carrier)
		if denial!="":
			blocked=denial
			continue
		var item=box.contents[j]
		if g.crates.take(g,box,j,carrier):
			key=key or g.crates.is_key(item)
			description=g.crates.title(item)
			if item is Dictionary:
				description+=" 획득   ·   "+carrier.row.name+" 총 %d발"%carrier.rounds(item.kind)
			count+=1
	if count>0:
		var message=description if count==1 else "%d칸 회수"%count
		if key:message="의무실 열쇠 공유" if count==1 else message+"   ·   의무실 열쇠 공유"
		if blocked!="":message+="   ·   "+blocked
		g.toast((carrier.row.name+"   ·   " if destination>=0 else "")+message)
	elif blocked!="":g.toast(blocked)
	refresh()

func draw_search():
	var b=g.opened
	var m=g.squad[g.viewed]
	var mouse=get_local_mouse_position()
	var danger=g.swarm.units.any(func(z):return z.hp>0 and z.state=="chase")
	var remaining=g.crates.remaining(b)
	var lx=48
	var rx=1280
	var hint=""
	rect(lx,120,592,820,PANEL,.97)
	rect(lx,120,592,5,GOLD)
	icon("보급",76,155,45,GOLD)
	label(139,148,b.title,36,WHITE,302)
	label(451,158,"%d / %d 칸"%[remaining,b.capacity],25,GOLD,156,RIGHT,true)
	label(78,217,"클릭해 담기   ·   대원 이름으로 끌어 바로 전달",22,ASH,524)
	for j in b.capacity:
		var y=278+81*j
		var item=b.contents[j]
		var over=Rect2(76,y,536,73).has_point(mouse) and item!=null
		rect(76,y,536,73,"394b57" if over else EMPTY if item==null else BOX)
		if item==null:
			label(96,y+20,"%02d"%[j+1],21,ASH)
			label(151,y+20,"빈칸",21,"8fa2ae")
			continue
		var kind="탄약" if item is Dictionary else item_icon(m,item)
		var special=item is String and g.crates.OBJECTIVES.values().has(item)
		var tint=GOLD if special else (SKY if kind=="탄약" else AQUA)
		rect(85,y+8,57,57,DARK)
		draw_item(item,kind,85,y+8,57,tint)
		label(157,y+7,g.crates.title(item),25,WHITE,329,0,true)
		var detail="탄약   ·   보유 %d발"%m.rounds(item.kind) if item is Dictionary else "분대 열쇠고리" if g.crates.is_key(item) else "임무 물자" if special else item_type(m,item)
		label(157,y+39,detail,21,tint,296)
		var denial=g.crates.reason(g,b,j,m)
		label(464,y+20,("담기  →" if denial=="" else "확인") if over else "%.1f kg"%g.crates.weight(item,m),22,GOLD if over else SOFT,127,RIGHT)
		if over:
			frame_box(76,y,536,73,GOLD if denial=="" else RED)
			hint=denial

	if remaining==0:label(72,775,"남은 물건이 없습니다",24,SOFT,540,CENTER)
	btn(76,841,536,67,"모두 챙기기     Space",grab.bind(-1),true,remaining>0)
	rect(rx,120,592,820,PANEL,.97)
	rect(rx,120,592,5,AQUA)
	icon("가방",1308,153,44,AQUA)
	var picking=item_idx>=0
	var dragging=search_shelf>=0 or (drag>=0 and mouse.distance_to(drag_from)>6.)
	var sending=picking or dragging
	label(1367,149,"받을 대원 선택" if sending else "분대 가방",31,WHITE,260,0,true)
	label(1627,161,"F1 – F4   전달" if sending else "F1 – F4   전환",22,AQUA if sending else ASH,214,RIGHT)
	for j in 4:
		var a=g.squad[j]
		var cell=carrier_rect(j)
		var x=cell.position.x
		var y=cell.position.y
		var current=j==g.viewed
		var denial=search_denial(j) if picking else g.crates.reason(g,b,search_shelf,a) if search_shelf>=0 else ""
		var close=a.hp>0 and (a==g.active() or g.can_give(g.active(),a))
		var status="%d/%d"%[a.slots(),a.capacity]
		var valid=close and denial==""
		var cancel=current and picking
		if cancel:status="취소"
		elif not close:status="다운" if a.hp<=0 else "거리"
		elif denial!="":
			status="가득 참" if a.slots()>=a.capacity else "불가"
			if cell.has_point(mouse):hint=denial
		var selected=current and search_shelf<0
		var hover=cell.has_point(mouse)
		var color=DARK if selected else WHITE if valid else ASH
		var tint=AQUA if valid and sending else GOLD if valid else RED
		rect(x,y,265,55,GOLD if selected else "294a4e" if valid and sending else "374e5c" if valid and hover else BOX if valid else EMPTY)
		frame_box(x,y,265,55,GOLD if selected else tint if hover or (valid and sending) else LINE,2.)
		label(x+10,y+13,a.hotkey,20,color,36,0,true)
		var name_short=a.row.name if a.row.name.length()<=6 and status!="가득 참" else a.row.name.get_slice(" ",0)
		label(x+50,y+12,name_short,22,color,124,0,true)
		label(x+182,y+13,status,20,DARK if selected else tint if sending else SOFT,72,RIGHT,true)
	label(1308,364,"가방    %d / %d칸"%[m.slots(),m.capacity],25,WHITE,237,0,true)
	label(1540,365,"%.1f / %.1f kg"%[m.mass(),m.limit()],23,GOLD if m.mass()>m.limit() else SOFT,297,RIGHT)
	meter(1308,410,534,6,m.mass()/m.limit(),AQUA)
	var guide="가방 물품 클릭 또는 드래그로 전달"
	if picking:guide=item_name(m,search_value)+"   →   대원 선택    ·    Esc 취소"
	elif dragging:guide="위의 대원 이름에 놓아 전달하세요"
	label(1308,424,guide,21,AQUA if sending else SOFT,535,0,sending)
	for j in m.capacity:
		var area=cargo_rect(j)
		var y=area.position.y
		var s=m.stuff[j]
		var selected=picking and item_idx==j
		var enabled=s!="" and not m.locked(j)
		var hover=enabled and area.has_point(mouse)
		rect(1308,y,535,41,"214744" if selected else "394b57" if hover else EMPTY if s=="" else BOX)
		if s!="":draw_item(s,item_icon(m,s),1317,y+1,39,AQUA)
		else:label(1324,y+4,"%02d"%(j+1),20,ASH)
		label(1370,y+4,item_name(m,s) if s!="" else "빈칸",21,WHITE if s!="" else ASH,354)
		if selected or hover:frame_box(1308,y,535,41,AQUA)
		if enabled:label(1728,y+5,"선택 중" if selected else "나누기" if s.begins_with("#") else "전달",20,AQUA if hover or selected else SOFT,98,RIGHT,selected)
	rect(691,120,538,56,DARK,.94)
	label(692,131,"추격 중   ·   E  닫기" if danger else "수색 중   ·   시간이 흐릅니다",23,RED if danger else GOLD,536,CENTER,true)
	if g.has_key:
		rect(806,186,308,46,DARK,.94)
		icon("열쇠",828,195,28,GOLD)
		label(869,193,"의무실 열쇠 보유",21,GOLD)
	if g.note_time>0 or hint!="":
		rect(483,956,954,52,DARK,.96)
		label(494,966,hint if hint!="" else g.note,23,RED if hint!="" else AQUA,932,CENTER,true)
	btn(760,855,400,63,"닫기     E / Esc",g.close_search)
	label(0,1011,"Tab  분대 장비     ·     F7  고대비     ·     두고 간 물건은 이곳에 남습니다",22,WHITE,1920,CENTER)
	if dragging:
		var t=g.crates.title(b.contents[search_shelf]) if search_shelf>=0 else item_name(m,search_value)
		var at=Vector2(clampf(mouse.x-158,10.,1590.),clampf(mouse.y-66,10.,1012.))
		rect(at.x,at.y,316,51,DARK,.96)
		frame_box(at.x,at.y,316,51,AQUA)
		label(at.x+10,at.y+9,t,22,WHITE,296,CENTER,true)
	if ammo!="":draw_ammo(m)
