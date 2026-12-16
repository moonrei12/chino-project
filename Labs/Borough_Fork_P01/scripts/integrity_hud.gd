extends Control
var state
var player
func bind(h,game=null):
	player=game
	state=h
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
func _process(_dt):
	queue_redraw()
func label(p:Vector2,s:String,n:int,col:Color):
	draw_string_outline(ThemeDB.fallback_font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,n,4,Color(.04,.04,.04,.8))
	draw_string(ThemeDB.fallback_font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,n,col)
func _draw():
	if not state: return
	var person=player and player.officer and player.on_foot
	var crew=player.officer.crew if person else null
	var health=crew.hp if person else state.hp
	var fraction=float(health)/(crew.MAX_HP if person else state.maximum)
	var ink=Color("fff1db")
	var tint=Color("ffa94a") if fraction>.33 else Color("ff594b")
	var at=Vector2(26,size.y-90)
	draw_rect(Rect2(at,Vector2(214,44)),Color(.032,.039,.05,.82))
	label(at+Vector2(10,21),("CHLOE   %03d" if person else "HULL     %03d")%ceili(health),15,ink)
	for i in 10:
		var bar=Rect2(at+Vector2(10+i*19.6,29),Vector2(17,6))
		draw_rect(bar,Color(.28,.28,.29))
		bar.size.x*=clampf(10.*fraction-i,0.,1.)
		draw_rect(bar,tint)
	if state.blink>0. and not person:
		label(at+Vector2(126,21),state.reason,13,tint)
		draw_rect(Rect2(Vector2.ZERO,size),Color(.98,.19,.05,.32*state.blink),false,8.)
	if person and health<=0:
		var center=size*.5-Vector2(155,40)
		draw_rect(Rect2(center,Vector2(310,80)),Color("141820ee"))
		label(center+Vector2(22,33),"OFFICER DOWN",23,tint)
		label(center+Vector2(22,61),"R    RESTART",17,ink)
	elif state.disabled:
		var q=size*.5-Vector2(160,45)
		draw_rect(Rect2(q,Vector2(320,90)),Color(.027,.033,.041,.9))
		draw_rect(Rect2(q,Vector2(4,90)),Color("ff6142"))
		label(q+Vector2(25,36),"VEHICLE DISABLED",24,tint)
		label(q+Vector2(25,66),"R   STANDARD       H   HORDE",16,ink)
