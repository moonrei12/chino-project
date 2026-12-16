extends SceneTree
# Re-run after editing shell topology or the vehicle profile.
const BASE="res://assets/borough/Hatch28/"
func _initialize():call_deferred("cook")
func cook():
	var model=load(BASE+"Wren.glb").instantiate()
	root.add_child(model)
	var parts=[]
	for part in model.find_children("*","MeshInstance3D",true,false):
		var a=part.mesh.surface_get_arrays(0)
		print("CAGE ",part.name," ",part.get_aabb()," ",part.transform," tris ",a[12].size()/3," tangent ",a[2]!=null)
		parts.append(part)
	model.set_meta("size",Vector3(1.91,1.54,4.57))
	model.set_meta("crush_type","saloon")
	model.set_meta("wren",true)
	var start=Time.get_ticks_usec()
	var profile=preload("res://scripts/crush_profile.gd").new(model,parts)
	var total=0
	for part in profile.parts:
		var mesh=part.mesh
		var a=mesh.surface_get_arrays(0)
		var count=a[12].size()/3
		print("COOK ",part.name," tris ",count," verts ",a[0].size()," shapes ",mesh.get_blend_shape_count())
		if part.transform!=Transform3D.IDENTITY or mesh.get_blend_shape_count()!=16 or a[2]==null:
			quit(3)
			return
		total+=count
		var result=ResourceSaver.save(mesh,BASE+str(part.name)+".res",ResourceSaver.FLAG_COMPRESS)
		if result!=OK:
			quit(2)
			return
	print("TRIS ",total," elapsed ms ",(Time.get_ticks_usec()-start)*.001)
	model.queue_free()
	quit(0 if total>20000 and total<=30000 and parts.size()==2 else 1)
