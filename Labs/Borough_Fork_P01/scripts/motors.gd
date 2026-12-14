extends Node
var motor:=AudioStreamPlayer.new()
var road:=AudioStreamPlayer.new()
var strain:=AudioStreamPlayer.new()
var links=[AudioStreamPlayer.new(),AudioStreamPlayer.new()]
var buckle=[AudioStreamPlayer.new(),AudioStreamPlayer.new()]
var rub=[AudioStreamPlayer.new(),AudioStreamPlayer.new()]
var revs:=0.0
var muted:=false

# The texture has 16 links in one UV tile. Count crossings in both directions,
# including wraparound. Single impacts and squeaks never free-run while idle.
const LINKS_PER_TILE:=16
var last_uv:=Vector2.ZERO
var events:=Vector2i.ZERO
var next_squeak:=Vector2i(5,14)
var rub_pause:=0.
var variations:=RandomNumberGenerator.new()

func _layer(player:AudioStreamPlayer,key:String,side:int,count:int,voices:int):
	var samples:=AudioStreamRandomizer.new()
	samples.random_pitch=1.047
	samples.random_volume_offset_db=1.7
	for i in count:
		samples.add_stream(i,load("res://assets/motion/%s_%d_%d.wav"%[key,side,i]))
	player.max_polyphony=voices
	player.stream=samples
	player.volume_db=-80.
	add_child(player)

func _ready():
	variations.seed=6928
	for side in 2:
		_layer(links[side],"bov_step",side,5,9)
		_layer(rub[side],"bov_rub",side,4,1)
	var channels=[motor,road,strain]+buckle
	var names=["bov_idle","bov_roll","bov_pull","fold_car","fold_bus"]
	for i in channels.size():
		var player=channels[i]
		add_child(player)
		var clip:AudioStreamWAV=load("res://assets/motion/"+names[i]+".wav").duplicate()
		player.stream=clip
		player.volume_db=-80.0
		if i<3:
			clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
			clip.loop_end=roundi(clip.get_length()*clip.mix_rate)
			player.play()

func fold(bus:bool,speed:float):
	if muted: return
	var p=buckle[int(bus)]
	p.pitch_scale=.85+.17*clampf(absf(speed)/10,0,1)
	p.volume_linear=.48
	p.play()

func update(speed:float,turn:float,effort:float,away:bool,dt:float,motion:Vector2,uv:Vector2,load_ratio:float):
	rub_pause=maxf(0.,rub_pause-dt)
	var road_speed=clampf((speed+absf(turn)*1.42)/10.0,0,1)
	var target=clampf(road_speed*.70+effort*.32+absf(turn)*.33,0.,1.)
	revs=lerpf(revs,target,1.-exp(-dt*(3.7 if target>revs else 2.4)))
	motor.pitch_scale=1.+revs*.64-load_ratio*.064
	road.pitch_scale=.72+road_speed*.71
	strain.pitch_scale=.81+revs*.57
	var gain=0.0 if muted else (.24 if away else 1.0)
	var k=1-exp(-dt*9)
	motor.volume_linear=lerpf(motor.volume_linear,gain*(.212-.142*revs),k)
	road.volume_linear=lerpf(road.volume_linear,gain*.084*sqrt(road_speed),k)
	var torque=clampf(effort*(1-.58*road_speed)+absf(turn)*1.15,0,1)
	strain.volume_linear=lerpf(strain.volume_linear,gain*(.166*torque+.087*load_ratio+.286*revs),k)
	for side in 2:
		var v:=absf(motion[side])/dt
		var normalized:=minf(1.,v/10.)
		var current:=uv[side]*LINKS_PER_TILE
		var previous:=last_uv[side]*LINKS_PER_TILE
		var crossed:=absi(floori(current)-floori(previous))
		if crossed>LINKS_PER_TILE/2:crossed=LINKS_PER_TILE-crossed
		events[side]+=crossed
		var channel:AudioStreamPlayer=links[side]
		var scrape:AudioStreamPlayer=rub[side]
		var scrub:=minf(1.,absf(turn)*2.1+load_ratio*.65)
		channel.pitch_scale=lerpf(channel.pitch_scale,.85+.25*normalized,1.-exp(-dt*24.))
		scrape.pitch_scale=.91+.14*normalized+.034*side
		if muted or v<.002:
			if muted:buckle[side].stop()
			var fade:=0. if muted else exp(-dt*75.)
			for layer:AudioStreamPlayer in [channel,scrape]:
				layer.volume_linear*=fade
				if layer.volume_linear<.0005 and layer.playing:layer.stop()
			continue
		var weight:float=gain*smoothstep(.002,.41,v)
		channel.volume_linear=weight*(.092-.041*normalized+.024*load_ratio)
		scrape.volume_linear=weight*(.104+.077*scrub-.025*normalized)
		for j in crossed:
			channel.play()
			next_squeak[side]-=1
			if next_squeak[side]<=0 and rub_pause<=0. and not scrape.playing:
				rub_pause=variations.randf_range(.35,.72)*(1.-.37*scrub)
				scrape.play()
				next_squeak[side]=maxi(5,roundi(variations.randf_range(15.,32.)*(1.-.54*scrub+.55*normalized)))
	last_uv=uv

func _exit_tree():
	for p in get_children():
		p.stop()
		p.stream=null
