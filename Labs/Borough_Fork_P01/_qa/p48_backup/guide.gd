extends Node2D

const INK=Color(.03,.035,.04,.78)
const GOLD=Color("ffbc59")
const RED=Color("ff6951")
const PALE=Color("fff2cc")
var cam:Camera3D
var visual_tip:Node3D
var visual_port:Node3D
var start:Vector3
var point:Vector3
var near:Vector3
var tone:Color
var mark:Vector3
var age=2.
var radius=0.
var outer=0.
var wrecks=0
var count=0
var show_radii=false
var blocked=false
var reason=""
var valid=false
var fx_gain=1.
var trail:Array[Dictionary]=[]

func clear_fx():
	trail.clear()
	age=2.

func update_view(camera:Camera3D,tip:Vector3,aim:Dictionary,dt:float,show_path:bool):
	cam=camera
	age+=dt
	for t in trail:
		t.life-=dt
	while trail and trail[0].life<=0.: trail.pop_front()
	visible=show_path
	if not visible: return
	start=tip
	point=aim.point
	near=aim.near
	blocked=aim.blocked
	reason=""
	if blocked:
		var hit=aim.wall.collider
		var tag=hit.get_meta("model","") if hit.has_meta("model") else ""
		if tag=="":tag="FACADE" if hit.has_meta("wall_id") else "STRUCTURE"
		reason="BLOCKED  /  "+str(tag).to_upper()
	valid=aim.id>=0 or aim.get("vehicle")!=null or (not aim.wall.is_empty() and not aim.wall.collider.has_meta("map_edge"))
	tone=RED if aim.id>=0 else (GOLD if valid else PALE)
	queue_redraw()

func ping(p:Vector3,n:int,r:float,edge:float,broken:int):
	outer=edge
	wrecks=broken
	mark=p
	age=0.
	count=n
	radius=r

func streak(a:Vector3,b:Vector3):
	trail.append({"a":a,"b":b,"life":.072})

func _ring(t:float,r:float,fringe:bool):
	var pts=PackedVector2Array()
	var center=Vector3(mark.x,.12,mark.z)
	for i in 73:
		var a=i*TAU/72.
		var p=center+Vector3(cos(a),0,sin(a))*r*(1.-pow(1.-t,3.))
		if cam.is_position_behind(p): return
		pts.append(cam.unproject_position(p))
	if fringe:
		for i in range(0,72,2):
			draw_line(pts[i],pts[i+1],Color(1.,.79,.54,.49*(1.-t)),1.6,true)
		return
	draw_polyline(pts,Color(1.,.55,.17,.20*(1.-t)),10.,true)
	draw_polyline(pts,Color(1.,.86,.51,.72*(1.-t)),2.,true)

# Project the same interpolated pose as the visible mesh on every render frame.
func _process(_dt:float):
	if visible and cam!=null:queue_redraw()

func path_pixels()->PackedVector2Array:
	var pose:Transform3D=visual_tip.get_global_transform_interpolated()
	var axis:Vector3=-pose.basis.z.normalized()
	var a:=cam.unproject_position(pose.origin)
	var span:=start.distance_to(point)
	var finish:=pose.origin+axis*span
	var clipped:=cam.is_position_behind(finish)
	if clipped:
		# Clip the 3D segment before projecting. Never flip the line at the camera plane.
		var view:=cam.get_camera_transform().affine_inverse()
		var z:float=(view*pose.origin).z
		var dz:float=(view.basis*axis).z
		if dz>0.:span=clampf((-cam.near-z)/dz,0.,span)
		finish=pose.origin+axis*span
	var b:=cam.unproject_position(finish)
	var d:=a.direction_to(b)
	var tick:=cam.unproject_position(pose.origin+axis*minf(span,start.distance_to(near)))
	# The dashes, divider and solid section all use one projected line.
	var c:=a+d*clampf((tick-a).dot(d),0.,a.distance_to(b))
	return PackedVector2Array([a,c,b,Vector2(float(clipped),0.)])

func _draw():
	if cam==null: return
	var path:=path_pixels()
	var a:=path[0]
	var c:=path[1]
	var b:=path[2]
	var d=a.direction_to(b)
	var side=d.orthogonal()
	# Short dashed section and crossbar mark the near exclusion area.
	if not blocked:
		if a.distance_squared_to(c)>1.:
			draw_dashed_line(a,c,INK,3.,6.)
			draw_dashed_line(a,c,Color(1.,.8,.5,.76),1.5,6.)
			draw_line(c-side*7.,c+side*7.,INK,4.,true)
			draw_line(c-side*7.,c+side*7.,GOLD,2.,true)
		var length=minf(c.distance_to(b),3200.)-(13. if valid else 0.)
		if length>0.:
			draw_line(c,c+d*length,INK,3.6,true)
			draw_line(c,c+d*length,Color(1.,.79,.4,.88),1.6,true)
		if valid and path[3].x==0.:
			draw_arc(b,10.,0.,TAU,40,INK,4.8,true)
			draw_arc(b,10.,0.,TAU,40,tone,2.1,true)
			draw_circle(b,3.,INK)
			draw_circle(b,1.8,Color.WHITE)
			for i in 4:
				var v=Vector2.RIGHT.rotated(i*PI*.5)
				draw_line(b+v*6.,b+v*16.,INK,4.2,true)
				draw_line(b+v*6.,b+v*16.,tone,2.,true)
	else:
		for i in [-1,1]:
			var v=Vector2(i,1)*8.
			draw_line(b-v,b+v,INK,5.,true)
			draw_line(b-v,b+v,RED,2.5,true)
		var label=b+Vector2(16.,-10.)
		draw_string(ThemeDB.fallback_font,label+Vector2(1.,1.),reason,HORIZONTAL_ALIGNMENT_LEFT,-1,15,INK)
		draw_string(ThemeDB.fallback_font,label,reason,HORIZONTAL_ALIGNMENT_LEFT,-1,15,RED)
	for s in trail:
		var anchor:Vector3=s.a
		if cam.is_position_behind(anchor):continue
		var tail:Vector3=s.b
		var cropped:=cam.is_position_behind(tail)
		if cropped:
			var view:=cam.get_camera_transform().affine_inverse()
			var z0:float=(view*anchor).z
			var z1:float=(view*tail).z
			tail=anchor.lerp(tail,clampf((-cam.near-z0)/maxf(.0001,z1-z0),0.,1.))
		var x=cam.unproject_position(anchor)
		var y=cam.unproject_position(tail)
		if cropped:y=x+x.direction_to(y)*(get_viewport_rect().size.length()*2.)
		draw_line(x,y,Color(1.,.56,.11,s.life*6.*fx_gain),8.,true)
		draw_line(x,y,Color(1.,.97,.79,s.life*16.*fx_gain),3.,true)
	if age<.82 and not cam.is_position_behind(mark):
		var m=cam.unproject_position(mark)
		var t=age/.82
		if show_radii:
			_ring(t,radius,false)
			_ring(t,outer,true)
		if count>0 or wrecks>0:
			var label=("HE   /   %d"%count if count else "")+("   WRECK  +%d"%wrecks if wrecks else "")
			var pos=m+Vector2(20,-26-30*t)
			var font=ThemeDB.fallback_font
			draw_string_outline(font,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,17,4,INK)
			draw_string(font,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,17,PALE)
