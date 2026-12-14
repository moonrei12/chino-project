extends SceneTree
const Crowd=preload("res://scripts/crowd.gd")
func _initialize():
	var a=Crowd.new()
	var b=Crowd.new()
	root.add_child(a)
	root.add_child(b)
	a.setup()
	b.setup()
	var rng=RandomNumberGenerator.new()
	rng.seed=63
	var rects=[]
	for k in 48:
		if k%5==0:rects.clear()
		for n in 3:
			rects.append(Rect2(rng.randf_range(-54.,48.),rng.randf_range(-106.,99.),rng.randf_range(.1,9.),rng.randf_range(.1,13.)))
		if k==2:rects.append(Rect2(-51.,-101.,102.,202.))
		a.set_blocks(rects)
		b.neighbors.clear()
		b.set_blocks(rects)
		var target=Vector3(rng.randf_range(-48.,48.),0,rng.randf_range(-96.,96.))
		a._field(target)
		b._field(target)
		if a.blocked!=b.blocked or a.neighbors!=b.neighbors or a.field!=b.field:
			print("MISMATCH ",k)
			quit(1)
			return
	print("MATCH 48 layouts x 5000 cells; masks, neighbor order, flow distances")
	quit(0)
