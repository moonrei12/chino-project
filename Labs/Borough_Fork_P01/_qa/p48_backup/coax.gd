extends RefCounted
# Arcade auxiliary action. Shares the turret heading and solid cover with the guide.
const INTERVAL:=.105
const REACH:=43.
var held:=false
var pending:=false
var elapsed:=0.
var shots:=0
var kills:=0
var last_count:=0
var capacity:=0
var dice:=RandomNumberGenerator.new()
var sound:=AudioStreamPlayer.new()
var visual_target:=Vector3.INF
var trails=preload('res://scripts/trace_ribbon.gd').new()
var visual_port:=Marker3D.new()

func setup(g):
	# Authored local anchor on the right-hand painted opening in this GLB.
	visual_port.name="PortFX"
	g.tip_node.get_parent().get_node("Mantlet").add_child(visual_port)
	visual_port.position=Vector3(.475,.048,-.216)
	g.guide.visual_port=visual_port
	dice.randomize()
	g.add_child(trails)
	var accents=AudioStreamRandomizer.new()
	accents.random_pitch=1.036
	accents.random_volume_offset_db=1.1
	for i in 4:accents.add_stream(i,load("res://assets/motion/aux_accent_%d.wav"%i))
	sound.stream=accents
	sound.volume_db=-7.8
	sound.max_polyphony=5
	g.add_child(sound)

func cancel():
	held=false
	pending=false

func step(g,dt:float,enabled:bool):
	elapsed=maxf(0.,elapsed-dt)
	if g.motors.muted and sound.playing:sound.stop()
	if not enabled:
		cancel()
		return
	if elapsed>0. or not (pending or held):return
	pending=false
	elapsed=INTERVAL
	var dir:Vector3=-g.tip_node.global_basis.z
	dir=dir.slide(Vector3.UP).normalized()
	var origin:Vector3=g.tank.global_position+Vector3.UP*1.28+dir*1.48
	var solid=g.flights.trace(g,origin,dir,REACH,0.,false)
	var end:float=solid.range
	var light_hit={}
	if g.fixture_damage:
		light_hit=g.fixture_damage.aux_target(origin,dir,end)
		if light_hit:end=origin.distance_to(light_hit.point)
	if end<.02:return
	shots+=1
	last_count=0
	capacity=dice.randi_range(2,3)
	var order=[]
	if g.crowd.enabled:
		for src in [g.crowd,g.wave]:
			if not src:continue
			var many:bool=src==g.wave
			var points=src.pos
			for i in points.size():
				var q:Vector3=points[i]-origin
				var d:=q.dot(dir)
				if d<0. or d>=end or absf(q.x*dir.z-q.z*dir.x)>.32:continue
				if (src.down[i]>0. if many else not src.alive[i]):continue
				var k:=order.size()
				while k>0 and order[k-1].d>d:k-=1
				if k>=capacity:continue
				order.insert(k,{"src":src,"index":i,"d":d})
				if order.size()>capacity:order.pop_back()
	for entry in order:
		var src=entry.src
		var i:int=entry.index
		src.harm.hurt(i,src.harm.hp[i],dir)
		g.flights.collapse(src,i,dir,.95,false)
		last_count+=1
		kills+=1
		if last_count==capacity:end=entry.d
	visual_target=origin+dir*end
	if g.surface_hits and last_count<capacity:
		if light_hit:
			g.surface_hits.apply(light_hit,g.surface_hits.Mode.AUX)
			visual_target=light_hit.point
		else:visual_target=g.surface_hits.aux_contact(solid,origin,visual_target)
		if g.fixture_damage:
			g.fixture_damage.aux_splash(origin,visual_target,not light_hit.is_empty() or not solid.wall.is_empty() or solid.vehicle!=null)
	if not g.motors.muted:
		sound.pitch_scale=.99+.012*(shots%3)
		sound.play()

func present():
	if visual_target.is_finite():
		trails.emit(visual_port,visual_target)
		visual_target=Vector3.INF
