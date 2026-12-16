extends "res://tests/run.gd"
var original=0
var unique=0
var corners=0
var mismatch=0
var wrong_edges=0
func validate(mesh:ArrayMesh):
	var display=mesh.surface_get_arrays(0)
	var proxy=mesh.shadow_mesh.surface_get_arrays(0)
	var points:PackedVector3Array=display[Mesh.ARRAY_VERTEX]
	var verts:PackedVector3Array=proxy[Mesh.ARRAY_VERTEX]
	var a:PackedInt32Array=display[Mesh.ARRAY_INDEX]
	var b:PackedInt32Array=proxy[Mesh.ARRAY_INDEX]
	check("compatible",a.size()==b.size() and verts.size()<points.size(),[points.size(),verts.size(),b.size()])
	original+=points.size()
	unique+=verts.size()
	corners+=a.size()
	for i in a.size():
		if points[a[i]]!=verts[b[i]]:mismatch+=1
	var edges={}
	for i in range(0,b.size(),3):
		for j in 3:
			var x=b[i+j]
			var y=b[i+(j+1)%3]
			var key=Vector2i(mini(x,y),maxi(x,y))
			edges[key]=edges.get(key,0)+signi(x-y)
	for v in edges.values():
		if v!=0:wrong_edges+=1

func run():
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	g.mouse_active=false
	set_meta("recorded_keys",{})
	var apex=g.get_node("Apex")
	var manager=apex.debris
	for idx in [1,2]:
		for n in apex.ready_lining[idx].find_children("*","MeshInstance3D",true,false):
			if n.mesh is ArrayMesh and n.mesh.shadow_mesh:validate(n.mesh)
	print("WALL src unique refs mismatch bad ",[original,unique,corners,mismatch,wrong_edges])
	check("walls closed",wrong_edges==0)
	check("exact shadows",mismatch==0)
	var limit=0.
	for mesh in manager.shapes:
		var uv=mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		for p in uv:limit=maxf(limit,p.x)
	check("settling time",limit<=1.0 and .37*limit+.71<1.09,limit)
	var face=apex.facade_ids[2]
	var slot=g.facades.faces[face].bays[3].slot
	g.facades.open(face,3,.75)
	var sample=manager.piles[slot]
	var src=manager.shapes[1+slot%3]
	check("starts moving",sample.mesh==src and sample.custom_aabb.size.y>src.get_aabb().size.y)
	g.facades.open(apex.facade_ids[0],0,3.)
	await ticks(135)
	check("partial",sample.mesh==src and sample.custom_aabb==AABB() and sample.get_instance_shader_parameter("elapsed")>=1.09 and sample.material_override==manager.material)
	check("curved",manager.piles[0].mesh==manager.shapes[0] and manager.piles[0].get_instance_shader_parameter("rounded"))
	g.facades.open(face,3,3.)
	check("same instance",manager.piles[slot]==sample and sample.mesh==src and sample.material_override==manager.material and sample.get_instance_shader_parameter("breach_depth")==3.)
	check("seed",absf(sample.get_instance_shader_parameter("seed_offset")-slot*.317)<.001)
	await ticks(5)
	current_scene.queue_free()
	await process_frame
	await process_frame
	print("DONE failures=",failures)
	quit(failures)
