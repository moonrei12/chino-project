extends Node
const ALERT=preload("res://assets/response/alert.wav")
var hits=[]
var voices=[]
var pool=[]
var next=0
var wait=0.
var rng=RandomNumberGenerator.new()
var emitted=0
var clicks=0
var empty_player=AudioStreamPlayer.new()

# A dry transient with a softer return tick, mixed separately from world sounds.
func empty_sound():
	var wave=AudioStreamWAV.new()
	wave.mix_rate=44100
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	var bytes=PackedByteArray()
	bytes.resize(4410*2)
	var noise=RandomNumberGenerator.new()
	noise.seed=910
	for i in 4410:
		var sample=0.
		for delay in [0.,.028]:
			var t=i/44100.-delay
			if t<0.:continue
			var ring=.26*sin(TAU*1320.*t)+.17*sin(TAU*2850.*t)+.16*sin(TAU*510.*t)
			sample+=(1. if delay==0. else .42)*(ring*exp(-103.*t)+noise.randf_range(-.5,.5)*exp(-380.*t))
		bytes.encode_s16(i*2,clampi(roundi(sample*30000),-32768,32767))
	wave.data=bytes
	return wave

func click_empty():
	empty_player.pitch_scale=rng.randf_range(.96,1.04)
	empty_player.play()
	clicks+=1

func _ready():
	rng.randomize()
	empty_player.stream=empty_sound()
	empty_player.volume_db=-6.
	add_child(empty_player)
	for n in 4:hits.append(load("res://assets/response/hit%d.wav"%n))
	for n in 5:voices.append(load("res://assets/response/voice%d.wav"%n))
	for n in 14:
		var player=AudioStreamPlayer3D.new()
		player.unit_size=21.
		player.max_distance=55.
		add_child(player)
		pool.append(player)

func play_at(clip,p,db,pitch):
	var player=pool[next]
	next=(next+1)%pool.size()
	player.position=p
	player.stream=clip
	player.volume_db=db
	player.pitch_scale=pitch
	player.play()
	emitted+=1

func spotted(p):
	if wait>0.:return
	wait=.48
	play_at(ALERT,p,-13.,1.)

func hurt(m,p,down):
	play_at(hits[rng.randi_range(0,3)],p,-6.,rng.randf_range(.92,1.09))
	if m.voice_wait>0. and not down:return
	m.voice_wait=.58
	var tone=.91+.05*(m.num%5)
	play_at(voices[4 if down else rng.randi_range(0,3)],p,-5. if down else -8.,tone*rng.randf_range(.97,1.03))
