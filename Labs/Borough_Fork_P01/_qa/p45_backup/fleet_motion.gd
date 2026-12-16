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

func _send(key:StringName,value):
	if key==&"print_from":return
	if key==&"print_to":
		value=Vector3.ZERO
		for i in runs.size():
			value[i]=1048576*roundi(drag[i]*15.)+roundi(500.+starts[i]*48.)+1024*roundi(500.+ends[i]*48.)
		key=&"limits"
	super._send(key,value)

func _hinges(profile,dt:float):
	if not bay:
		active=false
		return
	# Only the bonnet has a separate hinge on the two light models.
	tail=false
	latch=0.
	rates=Vector2.ZERO
	super._hinges(profile,dt)
	bay.scale=Vector3.ONE

func step(profile,rel:Transform3D,ext:Vector3,travel:float,dt:float):
	touched=Vector2i(-1,-1)
	if profile.peak>.001 and travel>.00001:_stamp(rel,ext,profile.half)
	if bay and not hood and maxf(profile.depth[0],profile.depth[1])>.08 and rolls.x<.46:
		hood=true
		hood_rate=3.1
	if hood and not bonnet_flat:active=true
	side_tick(profile,dt)

func rub(excess:Vector2,slide:float):
	super.rub(excess,slide)
	if touched!=Vector2i(-1,-1):_send(&"print_to",ends)
