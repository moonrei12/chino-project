extends RefCounted
# Cosmetic local joint on the imported game asset. No changes to projectile logic.
var joint:Node3D
var rest:Basis
const LOWER_STOP:=-9.
var low_hold:=false
var target:=0.
var angle:=0.
var rate:=0.
var shown:=0.
var readout:=Label.new()
var touches:=0
var pressed:=0.
var last_prop:Node3D
var contact_time:=0.

func bind(pivot:Node3D):
	joint=pivot
	rest=joint.basis
	readout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	readout.add_theme_font_size_override("font_size",17)
	readout.add_theme_color_override("font_color",Color("ffca78"))
	readout.add_theme_constant_override("outline_size",4)
	readout.hide()

func adjust(button:int):
	target=0. if button==MOUSE_BUTTON_MIDDLE else clampf(target+(1.5 if button==MOUSE_BUTTON_WHEEL_UP else -1.5),LOWER_STOP,13.5)
	shown=2.

func reset():
	low_hold=false
	angle=0.
	rate=0.
	target=0.
	shown=0.
	readout.hide()
	contact_time=0.
	last_prop=null
	if joint:joint.basis=rest

func step(g,previous:Vector3,dt:float):
	# Temporary game pose. Preserve the wheel selection across a press and release.
	var held:bool=g._held(KEY_Q) and not (g.view_panel.panel.visible or g.life.disabled)
	if held or low_hold:shown=1.5
	low_hold=held
	var goal:=LOWER_STOP if low_hold else target
	var delta:=goal-angle
	var desired:=clampf(delta*6.,-12.,12.)
	rate=move_toward(rate,desired,dt*58.)
	angle=move_toward(angle,goal,maxf(0.,signf(delta)*rate)*dt)
	if absf(angle-goal)<.015:
		angle=goal
		rate=0.
	joint.basis=rest*Basis(Vector3.RIGHT,deg_to_rad(angle))
	shown=maxf(0.,shown-dt)
	readout.visible=shown>0. and not g.view_panel.panel.visible
	if readout.visible:
		readout.position=g.get_viewport().get_visible_rect().size-Vector2(174.,98.)
		readout.text=("Q   LOW   " if low_hold else "TILT   ")+"%+.1f\u00b0"%angle
	var tip:Vector3=g.tip_node.to_global(g.tip_offset)
	if tip.y>previous.y+.002:contact_time=0.
	if tip.distance_squared_to(previous)<.00000001:return
	contact_time=maxf(0.,contact_time-dt)
	for actor in g.coaches:
		var p=actor.p
		if p.hit or p.profile.all_flat or p.destroyed:continue
		if p.origin.distance_squared_to(tip)>110.:continue
		var local:Transform3D=p.node.global_transform.affine_inverse()
		var a:Vector3=local*joint.global_position
		var b:Vector3=local*tip
		var closest:=INF
		var spot:=Vector3.ZERO
		for cell:AABB in p.profile.form.cells:
			# Keep a short contact patch on a bent panel while the prop slides.
			var surface:=cell.grow(.13)
			if last_prop==p.node and contact_time>0. and tip.y<=previous.y+.0001:surface.size.y+=.095
			var hit=surface.intersects_segment(a,b)
			if hit!=null and a.distance_squared_to(hit)<closest:
				closest=a.distance_squared_to(hit)
				spot=hit
		if closest==INF:continue
		var motion:Vector3=tip-previous
		var away:Vector3=(p.origin-g.tank.position).slide(Vector3.UP).normalized()
		var advance:=maxf(0.,motion.dot(away))
		var descent:=maxf(0.,-motion.y)
		if advance+descent<.00001:continue
		var wall=g.flights.ray(joint.global_position,p.node.to_global(spot))
		if wall and wall.collider!=actor.body:continue
		touches+=1
		last_prop=p.node
		contact_time=.16
		var effort:=clampf((descent+advance*.055)*1.75,.0,.085)
		spot.y=0.
		var cf=p.profile
		var changed:=false
		for k in cf.points.size():
			var offset:Vector3=cf.points[k]-spot
			var factor:=1.-smoothstep(.15,1.55,Vector2(offset.x*.55,offset.z).length())
			var value:=minf(.39,float(cf.depth[k])+factor*effort)
			if value<=cf.depth[k]:continue
			changed=true
			for j in 3:cf.probes[k*3+j]=maxf(cf.probes[k*3+j],value)
			cf.depth[k]=value
			cf.peak=maxf(cf.peak,value)
			pressed=maxf(pressed,value)
		if changed:cf._refresh()
		if advance<=.00001 or actor.pressure:continue
		var carried:Vector3=actor.axis*actor.velocity
		var speed:=minf(advance/dt,g.SPEED)
		var gain:=clampf(3000./actor.mass_kg,.18,1.)
		carried+=away*minf(maxf(0.,speed-carried.dot(away)),dt*16.*gain)
		actor.velocity=carried.length()
		actor.axis=carried.normalized()
