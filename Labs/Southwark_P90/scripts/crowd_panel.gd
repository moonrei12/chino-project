extends RefCounted

const Crowd=preload("res://scripts/walkers.gd")
const TRACK=Rect2(572,587,776,56)
var opened=false
var dragging=false
var stage=1
var percent=Crowd.BASE_PERCENT
var failed=false
var live=""

func toggle(ui):
	var g=ui.g
	opened=not opened
	dragging=false
	failed=false
	ui.clicks.clear()
	if opened:
		stage=g.density
		percent=g.runner_percent
		g.release_controls()
		ui.reset_input()
		live="분대 편성 중"
		if g.swarm!=null:
			var runners=0
			var walkers=0
			for z in g.swarm.units:
				if z.hp<=0:continue
				if z.runner:runners+=1
				else:walkers+=1
			live="현재 생존   %d마리    ·    워커 %d    러너 %d"%[runners+walkers,walkers,runners]
	g.get_tree().paused=opened
	ui.refresh()

func apply(ui):
	var g=ui.g
	if g.swarm!=null and not g.swarm.repopulate(stage,percent):
		failed=true
		return
	g.density=stage
	g.runner_percent=percent
	toggle(ui)
	if not g.deck:g.toast("좀비 %d단계    ·    %d마리    ·    러너 %d%%"%[stage,stage*Crowd.SPAWNS.size(),percent])

func defaults():
	stage=1
	percent=Crowd.BASE_PERCENT
	failed=false

func select_stage(value):
	stage=clampi(value,1,5)

func set_ratio(value):
	percent=clampi(value,0,100)

func slide(x):
	set_ratio(roundi(100.*(x-TRACK.position.x)/TRACK.size.x))

func handle(ui,e):
	if e is InputEventKey and e.pressed:
		if e.keycode==KEY_ESCAPE:toggle(ui)
		elif e.keycode in [KEY_ENTER,KEY_KP_ENTER] and not e.echo:apply(ui)
		elif e.keycode>=KEY_1 and e.keycode<=KEY_5:select_stage(e.keycode-KEY_1+1)
		elif e.keycode==KEY_LEFT:set_ratio(percent-1)
		elif e.keycode==KEY_RIGHT:set_ratio(percent+1)
	elif e is InputEventMouseMotion and dragging:
		slide(e.position.x-ui.position.x)
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		var at=e.position-ui.position
		dragging=e.pressed and TRACK.has_point(at)
		if dragging:slide(at.x)
		elif e.pressed:
			for it in ui.clicks:
				if it[0].has_point(at):
					it[1].call()
					return

func draw(ui):
	var total=stage*Crowd.SPAWNS.size()
	var runners=roundi(total*percent/100.)
	var walkers=total-runners
	var color=ui.GOLD
	var ext=ui.get_viewport_rect().size
	ui.rect(-ui.position.x,-ui.position.y,ext.x,ext.y,"03090e",.83)
	ui.rect(408,104,1104,872,ui.PANEL)
	ui.frame_box(408,104,1104,872,ui.LINE)
	ui.rect(408,104,1104,5,color)
	ui.label(467,144,"좀비 테스트",42,ui.WHITE,480)
	ui.label(470,212,live,22,ui.SOFT,820)
	ui.btn(1242,154,212,60,"닫기    F6",toggle.bind(ui))
	ui.rect(468,266,984,2,ui.LINE)
	ui.label(468,291,"좀비 수량",28)
	ui.label(926,291,"총 %d마리"%total,28,color,526,ui.RIGHT)
	for i in 5:
		var x=468+i*200
		var bounds=Rect2(x,352,184,108)
		var active=stage==i+1
		var hover=bounds.has_point(ui.get_local_mouse_position())
		ui.rect(x,352,184,108,"403626" if active else ui.BOX if hover else ui.EMPTY)
		ui.frame_box(x,352,184,108,color if active else ui.SOFT if hover else ui.LINE,3 if active else 1)
		ui.label(x,364,"%d단계"%(i+1),26,color if active else ui.WHITE,184,ui.CENTER,true)
		ui.label(x,412,"%d마리"%((i+1)*Crowd.SPAWNS.size()),22,ui.SOFT,184,ui.CENTER)
		ui.clicks.append([bounds,select_stage.bind(i+1)])
	ui.label(468,502,"러너 비율",28)
	ui.label(873,503,"←  →   1%%씩 조절     ·     러너 %d%%"%percent,24,color,578,ui.RIGHT,true)
	ui.btn(468,585,80,60,"−",set_ratio.bind(percent-1),false,percent>0)
	ui.btn(1372,585,80,60,"+",set_ratio.bind(percent+1),false,percent<100)
	var knob=TRACK.position.x+TRACK.size.x*percent*.01
	ui.rect(572,609,776,12,ui.AQUA)
	ui.rect(572,609,knob-572,12,ui.RED)
	ui.draw_circle(Vector2(knob,615),18.,Color(ui.DARK))
	ui.draw_circle(Vector2(knob,615),13.,Color(ui.WHITE))
	for i in 2:
		var x=468+500*i
		var tint=ui.RED if i==0 else ui.AQUA
		ui.rect(x,672,484,80,ui.EMPTY)
		ui.rect(x,672,5,80,tint)
		ui.label(x+24,694,"러너   %d%%"%percent if i==0 else "워커   %d%%"%(100-percent),25,tint,250,0,true)
		ui.label(x+259,690,"%d마리"%(runners if i==0 else walkers),29,ui.WHITE,198,ui.RIGHT)
	var hint="분대 확정 후 선택한 수량과 비율로 시작합니다." if ui.g.deck else "일시정지 중  ·  적용하면 처치한 개체를 포함해 좀비 전체를 다시 배치합니다."
	ui.label(470,788,"배치할 공간이 부족합니다. 수량을 줄여 주세요." if failed else hint,22,ui.RED if failed else ui.SOFT,982)
	ui.btn(468,859,227,70,"기본값",defaults)
	ui.btn(917,859,200,70,"취소    Esc",toggle.bind(ui))
	ui.btn(1133,859,319,70,"적용    Enter" if ui.g.deck else "적용 후 재배치    Enter",apply.bind(ui),true)
