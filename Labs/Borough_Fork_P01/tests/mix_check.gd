extends "res://tests/flight_check.gd"
func run():
	set_meta("recorded_keys",{})
	await boot(false)
	var args=OS.get_cmdline_user_args()
	var passby="drive" in args
	var empty="solo" in args
	g.crowd.alive.fill(false)
	place(Vector3(0,0,80))
	if not (empty or passby):actor(0,Vector3(0,0,67))
	g.motors.muted=false
	await ticks(15)
	var rec=AudioEffectRecord.new()
	rec.format=AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0,rec)
	await ticks(5)
	rec.set_recording_active(true)
	if passby:key(KEY_W)
	await ticks(43 if passby else 15)
	fire_click()
	await ticks(12)
	if empty or passby:check("solo cue",g.pop_sound.playing and not g.boom_sound.playing)
	else:check("game mix",g.pop_sound.playing and g.boom_sound.playing and g.pop_sound.stream!=g.coax.sound.stream and g.detonations==1)
	await ticks(205)
	rec.set_recording_active(false)
	var track=rec.get_recording()
	if track:check("capture",track.save_to_wav(out+"recoil/"+("passing.wav" if passby else ("solo.wav" if empty else "game_mix.wav")))==OK,[track.mix_rate,track.get_length()])
	else:check("capture",false)
	if passby or empty:
		AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
		current_scene.queue_free()
		await process_frame
		OS.delay_msec(320)
		await process_frame
		print("DONE failures=",failures)
		quit(failures)
		return
	rec.set_recording_active(true)
	for j in 4:
		g.pop_sound.play()
		g.boom_sound.play()
		await ticks(33)
	await ticks(38)
	rec.set_recording_active(false)
	track=rec.get_recording()
	if track:check("overlap",track.save_to_wav(out+"recoil/repeat.wav")==OK,track.get_length())
	else:check("overlap",false)
	g.motors.muted=true
	await ticks(3)
	check("mute",not g.pop_sound.playing and not g.boom_sound.playing)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(320)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
