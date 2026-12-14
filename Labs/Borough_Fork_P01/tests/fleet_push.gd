extends "res://tests/damage_check.gd"
func run():
	set_meta("recorded_keys",{})
	var f=FileAccess.open(out+"fleet_push.csv",FileAccess.WRITE)
	f.store_line("model,mass_kg,impact_mps,pushed_m,launch_mps,events,max_overlap_frames,peak_frag_m")
	for n in [41,42,40,43,44]:
		var last=0.
		for v in [3.,6.,10.]:
			await boot(n)
			var c=g.coaches[0]
			var p=c.p
			place(p.origin+Vector3.BACK*(p.width+2.995),0.,v)
			key(KEY_W)
			var overlap=0
			var event=false
			for i in 245:
				await ticks(1)
				if c.events>0 and not event:
					event=true
					key(KEY_W,false)
					key(KEY_SPACE)
				if not g._clear(g.tank,g.hull_col,g.tank.transform): overlap+=1
			key(KEY_SPACE,false)
			key(KEY_W,false)
			var record=[p.node.get_meta("crush_type"),p.mass_kg,c.impact_speed,c.slides,c.launch_speed,c.events,overlap,p.scatter]
			print("BUMP ",record)
			f.store_csv_line(PackedStringArray(record))
			check("displacement",event and c.events==1 and absf(c.impact_speed-v)<.05 and c.slides>last and overlap==0 and not p.hit and g.wrecks.is_empty() and c.velocity<.01)
			last=c.slides
	f.close()
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(340)
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
