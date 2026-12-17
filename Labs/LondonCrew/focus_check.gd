extends "res://squad/verify.gd"

var ok=true
func expect(value,what):
	print("PASS " if value else "FAIL ",what)
	ok=ok and value

func mouse(ui,xy,button=0,down=false):
	var e
	if button:
		e=InputEventMouseButton.new()
		e.button_index=button
		e.pressed=down
	else:
		e=InputEventMouseMotion.new()
		e.button_mask=MOUSE_BUTTON_MASK_LEFT
	e.position=ui.get_global_transform_with_canvas()*xy
	e.device=61
	get_viewport().push_input(e,true)

func run(g):
	var tree=get_tree()
	tree.set_meta("recorded_keys",{})
	var s=g.infantry
	await wait_ticks(20)
	press(g,KEY_E)
	await wait_ticks(36)
	s.swarm.present=false
	s.swarm.hide()
	var m=s.active()
	var ui=s.ui
	var panel=ui.sway_panel
	var right=MOUSE_BUTTON_RIGHT
	var left=MOUSE_BUTTON_LEFT
	var center=Vector2(760,340)
	var start=m.energy
	mouse(ui,center,right,true)
	await wait_ticks(8)
	expect(s.aim and not m.focusing and m.energy==start,"RMB regular ADS")
	tree.set_meta("recorded_keys",{KEY_SHIFT:true})
	var began=s.elapsed
	await wait_ticks(30)
	expect(m.focusing and m.focus_amount==1. and not m.sprinting and absf(start-m.energy-m.focus_cost()*(s.elapsed-began))<.01,"focus drain and aim overrides sprint")
	await shot("focus_hud")
	var normal=m.sway_sample(s.elapsed+m.num*1.71,m.stat("aim"),m.crouch,m.v.length())
	expect(m.aim_sway.is_equal_approx(normal*m.focus_scale(m.stat("aim"))),"actual aim drift scaled")
	print("FOCUS ",m.stat("strength")," cost ",m.focus_cost()," skill ",m.stat("aim")," residual ",m.focus_scale(m.stat("aim")))
	var initial=m.row.duplicate()
	m.row.strength=25
	m.row.aim=30
	var cost=m.focus_cost()
	m.update_sway(3.,0.)
	var low=m.aim_sway.length()
	m.row.strength=80
	m.row.aim=80
	m.update_sway(3.,0.)
	print("STATS ",cost," > ",m.focus_cost()," / sway ",low," > ",m.aim_sway.length())
	expect(cost>m.focus_cost() and low>m.aim_sway.length(),"strength / shooting")
	m.row.merge(initial,true)
	var original=m.gun()
	for blend in [0.,1.]:
		m.focus_amount=blend
		for mult in [.25,1.,2.5]:
			m.guns[m.mode]={id="rifle",starter=true}
			m.update_sway(2.,0.,mult)
			var baseline=m.aim_sway
			m.guns[m.mode]={id="bolt_action",starter=true}
			m.update_sway(2.,0.,mult)
			expect(baseline.length()>0. and m.aim_sway.is_equal_approx(baseline*.70),"issued bolt x0.70 focus="+str(blend)+" slider="+str(mult))
			m.gun().starter=false
			m.update_sway(2.,0.,mult)
			expect(baseline.is_equal_approx(m.aim_sway),"loot unchanged")
	m.guns[m.mode]=original
	m.energy=.1
	await wait_ticks(4)
	expect(not m.focusing and m.focus_exhausted,"exhaustion")
	m.energy=20.
	await wait_ticks(4)
	expect(not m.focusing and not m.winded,"no repeat on hold")
	tree.set_meta("recorded_keys",{})
	await wait_ticks(2)
	tree.set_meta("recorded_keys",{KEY_SHIFT:true})
	await wait_ticks(18)
	expect(m.focusing,"rearm")
	mouse(ui,center,right,false)
	expect(not m.focusing and m.focus_amount==0.,"ADS release")
	tree.set_meta("recorded_keys",{})
	press(g,KEY_K)
	await wait_ticks(12)
	expect(panel.opened and s.aim and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"open")
	var rounds=m.fired
	mouse(ui,panel.TRACK.position+Vector2(0,20),left,true)
	await wait_ticks(4)
	expect(panel.dragging and m.aim_sway==Vector2.ZERO,"zero sway")
	mouse(ui,panel.TRACK.position+Vector2(panel.TRACK.size.x*.64,20))
	await wait_ticks(8)
	expect(is_equal_approx(s.sway_scale,1.60) and m.aim_sway.length()>0. and s.aim_pixel(s.aim_input())!=s.aim_input(),"drag live 160%")
	await shot("focus_panel")
	mouse(ui,panel.TRACK.end+Vector2(20,0),left,false)
	expect(not panel.dragging and s.sway_scale==2.5,"release outside clamp")
	mouse(ui,panel.RESET.get_center(),left,true)
	mouse(ui,panel.RESET.get_center(),left,false)
	tree.set_meta("recorded_keys",{KEY_SHIFT:true,KEY_W:true})
	await wait_ticks(18)
	expect(m.focusing and is_zero_approx(m.v.length()) and s.sway_scale==1. and rounds==m.fired,"preview shift / reset / no movement or shots")
	press(g,KEY_ESCAPE)
	expect(not panel.opened and not s.aim and not m.focusing,"escape")
	await wait_ticks(4)
	expect(m.sprinting,"sprint restored")
	mouse(ui,center,right,true)
	await wait_ticks(18)
	expect(m.focusing and m.spread>0. and not m.sprinting,"walking keeps spread")
	press(g,KEY_F2)
	expect(not m.focusing and not s.aim and s.lead==1,"leader change")
	print("FOCUS RESULT ",ok)
	tree.quit(0 if ok else 1)
