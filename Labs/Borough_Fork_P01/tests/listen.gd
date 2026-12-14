extends "res://tests/run.gd"
var master=AudioEffectCapture.new()
var chain=AudioEffectCapture.new()
var pcm=PackedByteArray()
var meter

func drain(track,record):
	var n=track.get_frames_available()
	if n<=0: return Vector3.ZERO
	var data=track.get_buffer(n)
	var sum=0.
	var peak=0.
	var pos=pcm.size()
	if record: pcm.resize(pos+n*4)
	for v in data:
		sum+=v.length_squared()
		peak=maxf(peak,maxf(absf(v.x),absf(v.y)))
		if record:
			pcm.encode_s16(pos,int(clampf(v.x,-1,1)*32767))
			pcm.encode_s16(pos+2,int(clampf(v.y,-1,1)*32767))
			pos+=4
	return Vector3(sum,n,peak)

func segment(label,n,expect):
	var all=Vector3.ZERO
	var clank=Vector3.ZERO
	var peak_load=0.
	var pitch_split=0.
	for i in n:
		await physics_frame
		var a=drain(master,true)
		var b=drain(chain,false)
		var m=g.motors
		pitch_split=maxf(pitch_split,absf(m.links[0].pitch_scale-m.links[1].pitch_scale))
		peak_load=maxf(peak_load,g.burden.strength)
		meter.store_csv_line(PackedStringArray([label,i,g.speed,g.measured,g.burden.strength,g.tank_mesh.position.y,m.links[0].pitch_scale,m.links[1].pitch_scale,m.links[0].volume_linear,m.links[1].volume_linear]))
		if i<30: continue
		all.x+=a.x
		all.y+=a.y
		all.z=maxf(all.z,a.z)
		clank+=b
	var rms=sqrt(clank.x/maxf(1,clank.y*2))
	check(label,all.y>0 and all.z<.999 and (rms>.002 if expect else rms<.0005),[rms,all.z,all.y,pitch_split,peak_load])
	if label=="steer": check("split",pitch_split>.02)
	if label=="drive": check("loaded",peak_load>.5 and g.crush_count==1)
	if label=="mute": check("silent",all.z<.004)

func run():
	set_meta("recorded_keys",{})
	set_meta("breakthrough",false)
	set_meta("lab_course",17)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	g=current_scene
	meter=FileAccess.open("res://_qa/sound.csv",FileAccess.WRITE)
	meter.store_line("phase,tick,command,measured,load,body_y,left_pitch,right_pitch,left_gain,right_gain")
	AudioServer.add_bus()
	var bus=AudioServer.bus_count-1
	AudioServer.set_bus_name(bus,"links")
	master.buffer_length=1.
	chain.buffer_length=1.
	AudioServer.add_bus_effect(0,master)
	AudioServer.add_bus_effect(bus,chain)
	for link in g.motors.links: link.bus="links"
	await segment("idle",65,false)
	key(KEY_W)
	await segment("drive",305,true)
	key(KEY_A)
	await segment("steer",55,true)
	key(KEY_A,false)
	key(KEY_W,false)
	key(KEY_SPACE)
	await segment("brake",145,true)
	key(KEY_SPACE,false)
	await segment("still",66,false)
	key(KEY_D)
	await segment("pivot",68,true)
	await tap(KEY_M)
	await segment("mute",72,false)
	key(KEY_D,false)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	for link in g.motors.links: link.bus="Master"
	AudioServer.remove_bus(bus)
	meter.close()
	var wav=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.stereo=true
	wav.mix_rate=roundi(AudioServer.get_mix_rate())
	wav.data=pcm
	check("audio file",wav.save_to_wav("res://_qa/drive_mix.wav")==OK,pcm.size())
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(300)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
