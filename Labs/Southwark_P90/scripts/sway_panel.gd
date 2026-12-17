extends RefCounted

const Rare=preload("res://scripts/rare_loot.gd")
const SETTINGS="user://squad_sway.cfg"
const LIMIT=250
const TRACK=Rect2(1304,377,542,46)
const RESET=Rect2(1304,803,255,51)
const DONE=Rect2(1573,803,273,51)
const TAB_NAMES=["전체","권총","소총","샷건","볼트액션"]
const COLORS=["ee967e","d3e2e6","75decb","ffca66"]
var opened=false
var dragging=false
var drag_row=-1
var tab=0
var saved=1.
var changed=false
var persistent=true

func setup(g):
	Rare.reset_rates()
	var args=OS.get_cmdline_user_args()
	for test in ["focus_check","optics_check","--check-route","verify_crew","sightline_check","field_check","tuning_check"]:
		if test in args:persistent=false
	if not persistent:return
	var config=ConfigFile.new()
	if config.load(SETTINGS)!=OK:return
	restore(g,config)

func restore(g,config):
	var percent=config.get_value("aim","sway_percent",100)
	if percent is int:
		saved=clampi(percent,0,LIMIT)*.01
		g.sway_scale=saved
	for kind in Rare.GUN_TYPES:
		for quality in Rare.QUALITY:
			if not config.has_section_key(kind,quality):continue
			var value=config.get_value(kind,quality)
			if value is int:Rare.fault_rates[kind][quality]=clampi(value,0,100)

func settings(g):
	var config=ConfigFile.new()
	config.set_value("aim","sway_percent",roundi(g.sway_scale*100.))
	for kind in Rare.GUN_TYPES:
		for quality in Rare.QUALITY:
			config.set_value(kind,quality,int(Rare.fault_rates[kind][quality]))
	return config

func save(g):
	if not persistent or (not changed and is_equal_approx(saved,g.sway_scale)):return
	if settings(g).save(SETTINGS)==OK:
		saved=g.sway_scale
		changed=false
	else:g.toast("총기 설정 저장 실패  ·  이번 실행에만 적용")

func close(g):
	opened=false
	dragging=false
	save(g)
	g.aim=false
	g.active().aim=false
	g.active().aim_sway=Vector2.ZERO

func jam_track(row):
	return Rect2(1394,590+row*51,365,46)

func tab_rect(i):
	return Rect2(1304+i*110,533,102,42)

func selected_types():
	return Rare.GUN_TYPES if tab==0 else [Rare.GUN_TYPES[tab-1]]

func adjust(g,x):
	if drag_row<0:
		g.sway_scale=clampi(roundi((x-TRACK.position.x)/TRACK.size.x*LIMIT),0,LIMIT)*.01
		return
	var track=jam_track(drag_row)
	var value=clampi(roundi(100.*(x-track.position.x)/track.size.x),0,100)
	for kind in selected_types():Rare.fault_rates[kind][Rare.QUALITY[drag_row]]=value
	changed=true

func press_at(g,p):
	if RESET.has_point(p):
		g.sway_scale=1.
		Rare.reset_rates()
		changed=true
		save(g)
		return
	if DONE.has_point(p):
		close(g)
		return
	for i in TAB_NAMES.size():
		if tab_rect(i).has_point(p):
			tab=i
			return
	for i in range(-1,Rare.QUALITY.size()):
		var area=TRACK if i<0 else jam_track(i)
		if area.grow_individual(12.,0.,12.,0.).has_point(p):
			drag_row=i
			dragging=true
			adjust(g,p.x)
			return

func handle(u,e)->bool:
	var g=u.g
	var key=e is InputEventKey and e.pressed and not e.echo
	var toggle=key and (e.keycode==KEY_K or e.physical_keycode==KEY_K)
	if not opened:
		if not toggle or u.crowd_panel.opened or not g.markers.in_play():return false
		var m=g.active()
		if m.grabber>=0 or m.hp<=0 or g.busy>0. or m.reloading>=0. or m.melee_selected or m.swing_left>0.:
			g.toast("총기를 들고 정조준 가능한 상태에서 열 수 있습니다")
			return true
		g.release_controls()
		opened=true
		g.aim=true
	elif toggle or (key and e.keycode==KEY_ESCAPE):
		close(g)
	elif e is InputEventMouse:
		var p=u.get_global_transform_with_canvas().affine_inverse()*e.position
		if e is InputEventMouseMotion and dragging:adjust(g,p.x)
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:press_at(g,p)
			elif dragging:
				adjust(g,p.x)
				dragging=false
				save(g)
	u.update_pointer()
	u.refresh()
	return true

func slider(u,row,area,f,default_f,tint):
	var y=area.get_center().y
	var x=area.position.x
	var w=area.size.x
	u.meter(x,y-4,w,8,f,tint)
	u.rect(x+w*default_f-1,y-9,2,18,u.WHITE)
	var knob=Vector2(x+w*f,y)
	u.draw_circle(knob,15.,Color(u.DARK))
	u.draw_circle(knob,11.,Color(u.GOLD if dragging and drag_row==row else u.WHITE))

func draw(u):
	var g=u.g
	var m=g.active()
	var percent=roundi(g.sway_scale*100.)
	var skill=clampf(m.stat("aim")+(20. if g.bonus>0. else 0.),0.,100.)
	var tint=u.AQUA if m.focusing else u.GOLD
	u.draw_circle(g.aim_input()-u.position,3.,Color(u.GOLD))
	u.rect(1272,260,606,615,u.DARK,.98)
	u.rect(1272,260,606,4,u.AQUA)
	u.label(1304,280,"총기 테스트",29,u.WHITE,275,0,true)
	u.label(1552,288,"실시간 적용  ·  시간 흐름",20,u.GOLD,294,u.RIGHT)
	u.label(1304,337,"정조준 흔들림",24,u.WHITE,178,0,true)
	if m.weapon_sway()<1.:u.label(1484,340,"기본 볼트액션 −30%",19,u.AQUA,218)
	u.label(1708,329,"%d%%"%percent,30,u.AQUA,138,u.RIGHT,true)
	slider(u,-1,TRACK,float(percent)/LIMIT,100./LIMIT,u.AQUA)
	var status="Shift 집중"
	if m.focusing:status="집중 −%.1f/초"%m.focus_cost()
	elif m.winded:status="회복 중"
	elif m.focus_exhausted:status="Shift 다시 누르기"
	u.label(1304,424,"사격술 %d   근력 %d"%[roundi(skill),roundi(m.stat("strength"))],20,u.SOFT,225)
	u.label(1529,424,status,20,tint,188,u.CENTER,true)
	u.meter(1723,437,74,7,m.energy*.01,tint)
	u.label(1799,424,int(m.energy),20,u.WHITE,47,u.RIGHT)
	u.rect(1304,468,542,2,u.LINE)
	u.label(1304,486,"탄걸림 확률",24,u.WHITE,162,0,true)
	var current=m.gun()
	u.label(1466,490,"장착  %s · %s  %d%%"%[m.GUNS[current.id][0],Rare.condition(current),Rare.fault_percent(current)],20,u.AQUA,380,u.RIGHT)
	for i in TAB_NAMES.size():
		var box=tab_rect(i)
		var hover=box.has_point(u.get_local_mouse_position())
		u.draw_rect(box,Color(u.AQUA if tab==i else u.LINE if hover else u.BOX))
		u.label(box.position.x,538,TAB_NAMES[i],20,u.DARK if tab==i else u.WHITE,box.size.x,u.CENTER,true)
	for row in Rare.QUALITY.size():
		var quality=Rare.QUALITY[row]
		var area=jam_track(row)
		var y=area.get_center().y
		var values=[]
		for kind in selected_types():values.append(int(Rare.fault_rates[kind][quality]))
		var mixed=values.min()!=values.max()
		var color=COLORS[row]
		u.label(1304,y-17,quality,22,color,83,0,true)
		slider(u,row,area,values.min()*.01,Rare.table.fault_percent[quality]*.01,color)
		if mixed:
			u.rect(area.position.x+area.size.x*values.min()*.01,y-4,area.size.x*(values.max()-values.min())*.01,8,color,.6)
		u.label(1774,y-17,"개별" if mixed else "%d%%"%values[0],22,u.WHITE,72,u.RIGHT,true)
	for box in [RESET,DONE]:
		var hover=box.has_point(u.get_local_mouse_position())
		u.draw_rect(box,Color(u.WHITE if hover else u.AQUA if box==DONE else u.BOX))
		u.label(box.position.x,812,"전체 기본값 복원" if box==RESET else "완료     K / Esc",22,u.DARK if hover or box==DONE else u.WHITE,box.size.x,u.CENTER,true)
