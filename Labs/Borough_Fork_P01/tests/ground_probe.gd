extends "res://tests/damage_check.gd"
func low(n):
	var low_y=100.
	for m in n.find_children("*","VisualInstance3D",true,false):
		if m is MeshInstance3D or m is MultiMeshInstance3D:
			var box=m.get_aabb()
			for j in 8: low_y=minf(low_y,(m.global_transform*box.get_endpoint(j)).y)
	return low_y

func run():
	set_meta("recorded_keys",{})
	await boot(4)
	var b=g.concrete.blocks[0]
	var prop=g.props.filter(func(p):return p.node.get_meta("catalog","")=="Temporary_barrier")[0]
	print("Start bottoms ",low(b.node)," ",low(prop.node)," predicted ",g._predict().point)
	g.life.prop(g,prop,prop.max_hp,Vector3.FORWARD,5.)
	key(KEY_W)
	var low_block=100.
	for i in 180:
		await ticks(1)
		if not b.broken: low_block=minf(low_block,low(b.node))
	print("Lowest intact F4 ",low_block," after break ",b.broken," rubble ",g.concrete.pieces.generation," temporary ",low(prop.node))
	key(KEY_W,false)
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(320)
	await process_frame
	quit()
