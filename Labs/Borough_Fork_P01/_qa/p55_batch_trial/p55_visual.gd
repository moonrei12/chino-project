extends "res://tests/run.gd"

func run():
	set_meta("recorded_keys",{})
	var tag=OS.get_cmdline_user_args()[0]
	var prior="before" in tag
	change_scene_to_file("res://_qa/p55_prior/fork.tscn" if prior else "res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	g.view_panel.path=g.view_panel.PROFILE
	g.view_panel._load_settings()
	g.view_panel.apply(g.view_panel.saved.duplicate())
	if not headless:
		await ticks(105)
		await snap(tag+"_day")
		g._set_night(true)
		await ticks(58)
		await snap(tag+"_night")
	if not prior:
		check("shell_count",g.streets.joined.size()==6)
		for id in g.streets.joined:
			var m=g.streets.joined[id]
			var pair={}
			for p in g.streets.parts[id]:pair[p[0]]=p[1]
			for sh in [false,true]:
				var joined=m.shadow_mesh if sh else m
				var a=joined.surface_get_arrays(0)
				var start=0
				var first=0
				var good=true
				for key in ["Stock","Slate"]:
					var mesh=pair[key].shadow_mesh if sh else pair[key]
					var b=mesh.surface_get_arrays(0)
					for field in Mesh.ARRAY_INDEX:
						if b[field]==null:continue
						var n=4 if field==Mesh.ARRAY_TANGENT else 1
						if field in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT]:
							var error=0.
							for i in b[field].size():
								var d=a[field][start*n+i]-b[field][i]
								error=maxf(error,d.length() if n==1 else absf(d))
							print("error ",id," ",key," ",field," ",error)
							if error<0.00025:continue
						if a[field].slice(start*n,start*n+b[field].size())!=b[field]:
							print("CHANGED field ",field," ",id," ",key)
							good=false
					for j in b[Mesh.ARRAY_INDEX]:
						if a[Mesh.ARRAY_INDEX][first]!=j+start:good=false
						first+=1
					if not sh:
						for j in b[0].size():
							if a[Mesh.ARRAY_TEX_UV2][j+start].x!=(1. if key=="Slate" else 0.):good=false
					start+=b[0].size()
				check(id+str(sh),good and start==a[0].size() and first==a[Mesh.ARRAY_INDEX].size())
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
