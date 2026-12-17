extends RefCounted

func input(ui,g,e):
	var ev=g.events
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_ESCAPE,KEY_G]:ev.close()
		elif e.keycode>=KEY_F1 and e.keycode<=KEY_F4:
			var i=e.keycode-KEY_F1
			if g.squad[i].hp>0:ev.select(i)
	elif e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		for action in ui.clicks:
			if action[0].has_point(e.position-ui.position):
				action[1].call()
				break
	ui.clicks.clear()
	ui.refresh()

func draw_talk(ui,g):
	var ev=g.events
	var v=ev.visits[ev.zone]
	var stats=v.bonuses if ev.stage!="talk" or v.tries>=2 else ev.options(g)
	var rolling=ev.stage=="rolling"
	var win=ev.stage=="success"
	var exhausted=ev.stage=="talk" and v.tries>=2
	var ready=ev.stage=="talk" and not exhausted
	var tint=ui.AQUA if win else ui.RED if exhausted else ui.GOLD
	ui.shade()
	ui.rect(412,180,1096,720,ui.PANEL)
	ui.rect(412,180,1096,5,tint)
	ui.label(468,222,"문 너머의 목소리",38,ui.WHITE)
	ui.label(1100,232,"설득 기회   %d / 2 남음"%(2-v.tries),25,tint,350,ui.RIGHT,true)
	ui.label(468,303,ev.speaker.name+"   ·   "+ev.speaker.job,25,ui.AQUA,985)
	var text="“누구세요? 여긴 아무나 들일 수 없어요.”"
	if rolling:text="문 너머에서 잠시 대답이 끊겼다."
	elif win:text="“좋아요. 지금 나갈게요.”"
	elif exhausted:text="“더는 할 말이 없어요. 돌아가 주세요.”"
	elif v.tries>0:text="“아직은 믿기 어려워요. 왜 문을 열어야 하죠?”"
	ui.label(468,354,text,29,ui.WHITE,985)
	ui.rect(468,427,984,252,ui.DARK)
	var pts=PackedVector2Array()
	for i in 11:pts.append(Vector2(605,539)+Vector2.UP.rotated(i*TAU/10.+(ev.timer*4. if rolling else 0.))*78.)
	ui.draw_polyline(pts,Color(tint),4.,true)
	var face=str(1+int(ev.timer*22.)%10) if rolling else str(v.roll) if v.tries else "?"
	ui.label(526,499,face,54,tint,158,ui.CENTER,true)
	ui.label(524,625,"D10",22,ui.SOFT,162,ui.CENTER,true)
	ui.label(763,456,"설득 담당    "+stats.name+"   ·   화술 %d"%stats.speech,24,ui.WHITE,512)
	ui.label(1280,456,"+%d"%stats.skill,26,ui.AQUA,128,ui.RIGHT,true)
	ui.label(763,508,"원하는 물품    "+v.want+"   ·   "+("보유" if stats.item else "미보유"),24,ui.WHITE,520)
	ui.label(1280,508,"+%d"%stats.item,26,ui.AQUA if stats.item else ui.ASH,128,ui.RIGHT,true)
	ui.rect(763,563,645,2,ui.ASH,.4)
	var verdict="주사위와 보정 합계  %d 이상 성공"%ev.DC
	if v.tries and not rolling:verdict="%d + %d + %d = %d    ·    "%[v.roll,v.bonuses.skill,v.bonuses.item,v.total]+("설득 성공" if win else "실패  (목표 %d)"%ev.DC)
	ui.label(763,592,verdict,26,tint,470,0,true)
	ui.label(1234,593,"확률  %d%%"%stats.chance,24,ui.WHITE,174,ui.RIGHT,true)
	ui.label(468,703,"요청받은 물품을 분대가 갖고 있으면 보정 +2를 받습니다. 물품은 소모되지 않습니다.",22,ui.SOFT,990)
	ui.btn(468,775,346,76,"돌아가기   Esc",ev.close,false,ev.stage=="talk")
	var action="문을 여는 중" if win else "판정 중" if rolling else "설득 기회 소진" if exhausted else "다시 설득하기" if v.tries else "주사위 굴리기"
	ui.btn(834,775,618,76,action,ev.roll.bind(g),true,ready)

func draw(ui,g):
	var ev=g.events
	if ev.stage=="exit":
		ui.rect(630,812,660,72,ui.DARK,.95)
		ui.label(644,828,ev.speaker.name+" 님이 문을 열고 나옵니다",27,ui.AQUA,632,ui.CENTER,true)
		return
	if ev.stage!="trade":
		draw_talk(ui,g)
		return
	var person=ev.speaker
	var m=g.squad[ev.seller]
	var size=ev.headcount(g)
	ui.shade()
	ui.icon("통신",80,53,52,ui.AQUA)
	ui.label(151,50,"생존자 조우",39,ui.WHITE)
	ui.label(440,66,"분대   %d / 5      수색 정원   4명"%size,24,ui.SOFT)
	ui.label(1100,66,"조우 중 시간 정지",22,ui.GOLD,413,ui.RIGHT)
	ui.btn(1550,48,289,63,"돌아가기   Esc",ev.close)
	ui.rect(80,132,1760,155,ui.PANEL)
	ui.rect(80,132,6,155,ui.AQUA)
	ui.label(113,150,person.name,34,ui.WHITE,440)
	ui.label(113,201,person.job,23,ui.SOFT,437)
	ui.label(113,242,"체력 %d     근력 %d     사기 %d"%[person.hp,person.strength,person.morale],22,ui.AQUA)
	if ev.farewell!="":
		ui.label(590,162,ev.farewell+"   “저는 여기 남겠습니다.”",25,ui.RED,803,0,true)
		ui.label(590,217,"사기가 낮은 대원이 장비와 소지품을 모두 가지고 떠났습니다.",22,ui.SOFT,797)
	else:
		ui.label(590,162,ev.message,25,ui.GOLD,785)
		var waiting="전차 대기   "+ev.reserve_member.row.name if ev.reserve_member!=null else "전차 대기석 비어 있음"
		ui.label(590,217,waiting,23,ui.SOFT,795)
	var joined=not ev.available()
	ui.btn(1440,169,363,80,"합류 완료" if joined else "분대 정원 초과" if size>=5 else "분대에 영입",ev.recruit.bind(g),size<5 and not joined,size<5 and not joined)
	for i in 4:
		var a=g.squad[i]
		var name_text="빈자리" if a.departed else a.row.name+"   ·   사기 %d"%int(a.stat("morale"))
		ui.btn(80+440*i,308,428,57,a.hotkey+"   "+name_text,ev.select.bind(i),i==ev.seller,a.hp>0)
	for side in 2:
		var ours=side==0
		var left=80+890*side
		var source=m.stuff if ours else ev.markets[ev.zone]
		var selection=ev.give if ours else ev.take
		ui.rect(left,390,870,424,ui.PANEL)
		ui.label(left+24,408,"내가 줄 물품" if ours else "받을 물품",28,ui.WHITE)
		ui.label(left+365,414,"가방에서 선택" if ours else "표시 가치의 130% 필요",22,ui.SOFT,479,ui.RIGHT)
		for i in source.size():
			var item=source[i]
			var value=ev.price(item)
			var selected=selection.has(i)
			var x=left+21+(i%2)*419
			var y=466+floori(i/2.)*68
			var allowed=value>0 and not joined and m.hp>0 and not (ours and m.looted.values().has(item))
			var tone=ui.GOLD if selected else ui.WHITE if allowed else ui.ASH
			ui.rect(x,y,406,58,"423725" if selected else ui.BOX if allowed else ui.EMPTY)
			if item=="":continue
			if selected or (allowed and Rect2(x,y,406,58).has_point(ui.get_local_mouse_position())):ui.frame_box(x,y,406,58,ui.GOLD)
			if selected:ui.icon("완료",x+13,y+12,33,tone)
			else:ui.draw_item(item,ui.item_icon(m,item),x+8,y+7,43,tone)
			ui.label(x+55,y+12,ui.item_name(m,item),23,tone,265)
			ui.label(x+315,y+12,str(value) if value else "불가",23,tone,73,ui.RIGHT,true)
			if allowed:ui.clicks.append([Rect2(x,y,406,58),ev.toggle.bind(i,ours)])
	ui.rect(80,835,1760,174,ui.PANEL)
	var quote=ev.quote(g)
	ui.label(110,855,"제시 가치     %d       /       요구 가치     %d"%[quote[0],quote[1]],30,ui.WHITE)
	ui.label(110,917,ev.response if ev.response!="" else "양쪽에서 교환할 물건을 고르세요. 초과한 가치는 돌려받지 못합니다.",23,ui.AQUA,1220)
	ui.label(110,961,"장착 중인 장비, 임무 물자, 탄약은 거래에서 제외됩니다.",21,ui.SOFT)
	ui.btn(1394,878,411,83,"물물교환 확정" if quote[2]=="" else quote[2],ev.barter.bind(g),quote[2]=="",quote[2]=="")
