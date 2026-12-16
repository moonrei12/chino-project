extends Node

# The street's daylight controller owns the base settings. Apply only deltas.
var g
var mode:=1
var gi_ready:=false
var last_night:=-1
var drift:=Vector2.ZERO
var palettes=[]
var cookie:Texture2D
var trail=[]
var cursor:=0
var last:=Vector3.ZERO
var stamps:=0
var travel:=0.
var next_fade:=INF
const SEGMENTS=28
const PITCH=1.12
const MAX_AGE=32.

func setup(game):
	g=game
	name="DistrictVisuals"
	g.add_child(self)
	palettes=[make_grade(false),make_grade(true),make_grade(true,true)]
	cookie=make_cookie()
	var maps=make_rubber()
	for i in SEGMENTS:
		var d=Decal.new()
		d.size=Vector3(3.89,.045,PITCH+.024)
		d.texture_albedo=maps[0]
		d.texture_orm=maps[1]
		d.normal_fade=.63
		d.cull_mask=g.roadbed.ASPHALT_RECEIVER
		d.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		d.distance_fade_enabled=true
		d.distance_fade_begin=54.
		d.distance_fade_length=12.
		d.hide()
		g.roadbed.add_child(d)
		trail.append(d)
	last=g.tank.global_position
	g.roadbed.surface_changed.connect(clear_patch)
	set_mode(2 if "gi_review" in OS.get_cmdline_user_args() else 1)

func make_grade(night:bool,gi_night:=false):
	var images:Array[Image]=[]
	const SIZE=16
	for z in SIZE:
		var img=Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGB8)
		for y in SIZE:
			for x in SIZE:
				var c=Vector3(x,y,z)/float(SIZE-1)
				var l=c.dot(Vector3(.213,.715,.072))
				var mid=4.*l*(1.-l)
				var cool=Vector3(-.006,.003,.009) if night else Vector3(-.007,.0,.006)
				var warm=Vector3(.014,.003,-.009) if night else Vector3(.013,.005,-.007)
				c+=(cool.lerp(warm,l)+Vector3.ONE*(l-.5)*.022)*mid
				# Preserve shadow detail where SDFGI replaces the ambient sky.
				if gi_night:
					c+=Vector3(.051,.053,.056)*(1.-smoothstep(.065,.34,l))*(.64+.36*smoothstep(0.,.06,l))
				img.set_pixel(x,y,Color(c.x,c.y,c.z))
		images.append(img)
	var lut=ImageTexture3D.new()
	if lut.create(Image.FORMAT_RGB8,SIZE,SIZE,SIZE,false,images)!=OK:push_error("Cannot make street LUT")
	return lut

func make_cookie():
	var img=Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var q=Vector2(x-63.5,y-63.5)/64.
			var r=Vector2(q.x*.78,q.y*1.44).length()
			var beam=(.31+.69*(1.-smoothstep(.26,1.03,r)))*(.95+.04*cos(33.*q.x+1.6*q.y))
			img.set_pixel(x,y,Color(beam,beam,beam,1.))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func make_rubber():
	var img=Image.create_empty(256,64,false,Image.FORMAT_RGBA8)
	var orm=Image.create_empty(256,64,false,Image.FORMAT_RGB8)
	var rng=RandomNumberGenerator.new()
	rng.seed=4702
	for y in 64:
		for x in 256:
			var u=absf((x-127.5)/256.*3.89)-1.43
			var v=fposmod(y*.125+absf(u)*.64,1.)
			var a=(1.-smoothstep(.26,.36,absf(u)))*(.21+.65*smoothstep(.19,.34,v)*(1.-smoothstep(.73,.93,v)))
			a*=rng.randf_range(.28,1.)
			img.set_pixel(x,y,Color(.095,.085,.071,a))
			orm.set_pixel(x,y,Color(.92,.28+.15*v,0.))
	img.generate_mipmaps()
	orm.generate_mipmaps()
	return [ImageTexture.create_from_image(img),ImageTexture.create_from_image(orm)]

# SDFGI caches static geometry. Restrict it to the road plane, paving and
# fixed architecture. Shop fronts, smoke, traffic and tracks remain receivers.
func prepare_gi():
	if gi_ready:return
	gi_ready=true
	g.sun.light_bake_mode=Light3D.BAKE_DYNAMIC
	for obj in g.find_children("*","GeometryInstance3D",true,false):
		if obj.gi_mode!=GeometryInstance3D.GI_MODE_STATIC:continue
		if obj.layers&g.roadbed.PAVING_RECEIVER:continue
		if obj is MultiMeshInstance3D and obj.multimesh==g.roadbed.flat:continue
		if obj is MeshInstance3D and obj.mesh and obj.mesh.get_aabb().position.y>=3.48 and (g.get_node("Apex").is_ancestor_of(obj) or obj.get_parent().get_script()==preload("res://scripts/row_frontage.gd")):continue
		obj.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC

func set_mode(value:int):
	mode=clampi(value,0,2)
	if mode==2:
		prepare_gi()
		g.env.sdfgi_cascades=4
		g.env.sdfgi_min_cell_size=.36
		g.env.sdfgi_bounce_feedback=.37
		g.env.sdfgi_read_sky_light=true
	g.env.sdfgi_enabled=mode==2
	for lamp in g.lights:
		lamp.shadow_enabled=mode==2
		lamp.light_projector=cookie if mode==2 else null
		lamp.light_size=.072 if mode==2 else 0.
		lamp.light_energy=5.25 if mode==2 else 4.
		lamp.light_bake_mode=Light3D.BAKE_DYNAMIC if mode==2 else Light3D.BAKE_STATIC
	if mode==0:
		for d in trail:d.hide()
		next_fade=INF
	last=g.tank.global_position
	apply_time()
	if "escape_review" in OS.get_cmdline_user_args():
		get_window().title="Borough Fork  |  "+["Reference","Standard","GI + PCSS"][mode]+"  |  O  Compare    I  GI    N  Night    V  Marks"
	print("DISTRICT quality ",mode," night ",g.night," GI ",g.env.sdfgi_enabled)

func apply_time():
	last_night=int(g.night)
	g.env.adjustment_enabled=g.night or mode!=0
	g.env.adjustment_color_correction=palettes[2 if mode==2 and g.night else last_night] if mode!=0 else null
	g.street_daylight.sky_material.sky_energy_multiplier=1.78 if mode==2 and g.night else .53
	g.sun.light_angular_distance=.72 if g.night else 1.12
	if mode==2:
		g.sun.light_angular_distance*=1.22
		g.env.sdfgi_energy=1.46 if g.night else 1.02
		g.env.tonemap_exposure=1.09 if g.night else .944
	else:g.env.tonemap_exposure=1.025 if g.night else .949
	publish()

func publish():
	RenderingServer.global_shader_parameter_set("district_fx",Vector4(drift.x,drift.y,0. if g.night else 1.,float(mode!=0)))

func _process(dt):
	if int(g.night)!=last_night:apply_time()
	if mode==0:return
	if not g.night:
		drift+=Vector2(.43,.16)*dt
		publish()
	if stamps>0:
		travel+=dt
		# Reusing or clearing a slot can only cause an extra early check.
		if travel<next_fade:return
		next_fade=INF
		for d in trail:
			if not d.visible:continue
			var age=travel-d.get_meta("born")
			if age>=MAX_AGE:d.hide()
			else:
				next_fade=minf(next_fade,d.get_meta("born")+(MAX_AGE-6.))
				if age>MAX_AGE-6.:d.modulate.a=.71*(MAX_AGE-age)/6.

func _physics_process(_dt):
	if mode==0:return
	var at:Vector3=g.tank.global_position
	var dx=at-last
	dx.y=0.
	if dx.length()>PITCH*2.5 or g.on_foot:
		last=at
		return
	if dx.length()<PITCH:return
	var step=dx.normalized()*PITCH
	var mid=last+step*.5
	last+=step
	mid.y=0.
	if g.roadbed.edge(mid)<.3 or absf(g.roadbed.height_at(mid))>.014:return
	var forward=-g.tank.global_basis.z
	if absf(forward.dot(dx.normalized()))<.62:return
	var d=trail[cursor]
	cursor=(cursor+1)%SEGMENTS
	d.global_transform=Transform3D(Basis(Vector3.UP,atan2(step.x,step.z)),mid)
	d.modulate=Color(1.,1.,1.,.71)
	d.set_meta("born",travel)
	next_fade=minf(next_fade,travel+(MAX_AGE-6.))
	d.show()
	stamps+=1

func clear_patch(at:Vector3):
	for d in trail:
		if d.visible and d.global_position.distance_squared_to(at)<17.:d.hide()

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and not g.view_panel.panel.visible:
		if event.keycode==KEY_I:set_mode(1 if mode==2 else 2)
		elif event.keycode==KEY_O:set_mode(1 if mode==0 else 0)
		else:return
		get_viewport().set_input_as_handled()

func _exit_tree():
	RenderingServer.global_shader_parameter_set("district_fx",Vector4.ZERO)
