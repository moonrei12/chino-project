extends Control
var crew
var font=SystemFont.new()

func bind(data):
	crew=data
	font.font_names=PackedStringArray(["Malgun Gothic","맑은 고딕","Noto Sans CJK KR"])
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func line(x,y,caption,pt=16,color="eeeae0"):
	draw_string(font,Vector2(x,y),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,Color(color))

func _draw():
	if not crew:return
	if crew.cooldown>.72:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.9,.1,.04,(crew.cooldown-.72)*1.4),false,8.)
	if not crew.show_card:return
	var x=size.x-386.
	var gold="ffbe69"
	draw_rect(Rect2(x,108,356,464),Color("10161ef5"))
	draw_rect(Rect2(x,108,4,464),Color(gold))
	line(x+22,139,"17    /    전차장       ·       생존자 정보",14,gold)
	line(x+22,175,crew.NAME,25)
	line(x+22,202,"26세    ·    박물관 기념품점 직원",15,"c9c9c6")
	line(x+22,236,"체력   %d / 100"%crew.hp,17,gold)
	line(x+231,236,"합계   %d"%crew.total(),16)
	var i=0
	for key in crew.STATS:
		var col=x+22+(i%2)*163
		var y=275+floori(i/2.)*43
		line(col,y,key)
		line(col+99,y,str(crew.STATS[key]),16,gold)
		draw_rect(Rect2(col,y+8,127,3),Color("404953"))
		draw_rect(Rect2(col,y+8,1.27*crew.STATS[key],3),Color(gold))
		i+=1
	line(x+22,448,"탄창    /    장전 중  ·  예비",14,gold)
	for k in 2:
		line(x+22,478+k*31,["권총","소총"][k])
		for j in crew.mags[k].size():
			line(x+122+j*65,478+k*31,"%02d"%crew.mags[k][j],18,gold if j==0 else "cecfcf")
	line(x+22,550,"TAB    닫기",14,"b3bbc1")
