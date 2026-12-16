extends "res://tests/run.gd"

func run():
	set_meta("recorded_keys",{})
	var ref=[]
	var n=0
	var shapes=0
	var blends=0
	var mismatch=0
	var kinds={}
	for version in 2:
		change_scene_to_file("res://_qa/p52_prior/fork.tscn" if version==0 else "res://fork.tscn")
		await scene_changed
		g=current_scene
		g.mouse_active=false
		await ticks(12)
		g.set_physics_process(false)
		for c in g.coaches:
			var f=c.p.profile
			var motion=f.panel_motion
			var kind=c.p.node.get_meta("crush_type")
			kinds[kind]=true
			if motion:motion.rolls=Vector2(.25,.48)
			var form=f.form
			for j in 64:
				if j==4 or j==39:
					f.dent(Vector3(.65,0.,.5),Vector3.RIGHT,.22)
				if j==7 or j==40:
					f._refresh()
				if j==12:
					f.scar(Vector3(-.54,0.,-f.half.z),.43,false)
				if j==15 and motion:
					motion.push_side(-1.,.56,.32,2.4)
				if j==28:form.body.collision_layer=32
				if j==55:form.body.collision_layer=1
				if j%6==0:f._refresh()
				var pose=Transform3D(Basis(Vector3.UP,.17),Vector3(.87,0.,j*.18-5.))
				var amount=f.press(pose,g.hull_col.shape.size*.5,.18,1./60.)
				var result=[amount,f.depth.duplicate(),f.broken_glass.duplicate(),form.revision,form.cells.duplicate()]
				for col in form.cols:
					result.append(col.position)
					result.append(col.shape.size)
					if version:shapes+=1
				if not f.fleet:
					for part in f.parts:
						for i in f.points.size()*2:
							result.append(part.get_blend_shape_value(i))
							if version:blends+=1
				if not version:ref.append(result)
				else:
					if ref[n]!=result:
						mismatch+=1
						if mismatch<4:print("MISMATCH ",kind," ",j)
					n+=1
		g=null
		current_scene.queue_free()
		await process_frame
		await process_frame
	check("same deformation",n==1152 and mismatch==0 and shapes>0 and blends>0 and kinds.size()==5,[n,mismatch,shapes,blends,kinds])
	print("DONE failures=",failures)
	quit(failures)