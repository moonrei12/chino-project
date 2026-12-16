extends "res://scripts/wren_pressure.gd"
# Two nine-bit pressure + broken-pane samples in each exact float.
func refresh(profile):
	var data=[Vector4.ZERO,Vector4.ZERO]
	for row in profile.rows:
		var packed=0
		for side in 2:
			var i=row*2+side
			var sample_bits=roundi(profile.depth[i]*255.)+(256 if profile.broken_glass[i] else 0)
			packed|=sample_bits<<(side*9)
		data[row>>2][row%4]=packed
	_send(&"fold_a",data[0])
	_send(&"fold_b",data[1])

var dynamic_finish=false
func _send(key:StringName,value):
	if not dynamic_finish and (key!=&"panel_state" or value.x!=0. or value.y!=0. or value.w!=0.):
		for part in parts:preload("res://scripts/fleet42.gd").activate(part)
		dynamic_finish=true
	if key==&"print_from":return
	if key==&"print_to":
		value=Vector3.ZERO
		for i in runs.size():
			value[i]=1048576*roundi(drag[i]*15.)+roundi(500.+starts[i]*48.)+1024*roundi(500.+ends[i]*48.)
		key=&"limits"
	super._send(key,value)

func impact(side:float,z:float,shock:float):
	var severity=smoothstep(.75,6.6,shock)
	if severity<=0.:return
	var bus=parts[0].get_parent().get_meta("crush_type")=="bus"
	var front=clampf((z if bus else -z)/limit_z,-1.,1.)
	if latch==0. and fposmod(rolls.x*.67+rolls.y*.43+seed_value,1.)<severity*(.84+.15*front):
		latch=1. if bus else (-side if side!=0. else (1. if seed_value>.5 else -1.))
		rates.x=2.1+severity*3.3
		active=true
	if not tail and rolls.y<severity*clampf(.68-.34*front,.25,.97):
		tail=true
		rates.y=2.4+severity*2.7
		active=true
	if bay and not hood and rolls.x<severity*clampf(.68+.31*front,.19,.96):
		hood=true
		hood_rate=1.7+2.35*severity
		active=true

func push_side(side:float,z:float,depth:float,shock:float):
	super.push_side(side,z,depth,0.)
	impact(side,z,shock)
	if latch==side and depth>.39 and not jammed:
		jammed=true
		active=true

func _hinges(profile,dt:float):
	super._hinges(profile,dt)
	if bay:bay.scale=Vector3.ONE

func step(profile,rel:Transform3D,ext:Vector3,travel:float,dt:float):
	touched=Vector2i(-1,-1)
	if profile.peak>.001 and travel>.00001:_stamp(rel,ext,profile.half)
	var d=profile.depth
	var front=maxf(d[0],d[1])
	var rear=maxf(d[-2],d[-1])
	if bay and not hood and front>.08 and rolls.x<.46:
		hood=true
		hood_rate=3.1
		active=true
	if not tail and front>.32 and rear<.07 and seed_value>.19:
		tail=true
		rates.y=4.8
		active=true
	var twist=d[2]-d[3]+.58*(d[4]-d[5])
	if latch==0. and absf(twist)>.31+.19*seed_value:
		latch=signf(twist)
		rates.x=4.6
		active=true
	if latch!=0. and not jammed and maxf(d[3 if latch>0. else 2],d[5 if latch>0. else 4])>.52:
		jammed=true
		active=true
	if (hood and not bonnet_flat and front>.21) or (tail and not folded and (rear>.17 or maxf(d[-4],d[-3])>.66)):active=true
	side_tick(profile,dt)

func rub(excess:Vector2,slide:float):
	super.rub(excess,slide)
	if touched!=Vector2i(-1,-1):_send(&"print_to",ends)
