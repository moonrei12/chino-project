extends SceneTree
func _initialize():
	for lib in ["Rows","Apex"]:
		var model=load("res://assets/borough/Borough_"+lib+".glb").instantiate()
		for n in model.find_children("*","MeshInstance3D",true,false):
			var kind=n.name.get_slice("_",1)
			if not kind in ["Slate","Stock","Portland","Iron","Wood"]:continue
			var mesh=n.mesh
			var s=mesh.get("_surfaces")[0]
			var a=mesh.surface_get_arrays(0)
			print(n.name," local ",n.transform==Transform3D.IDENTITY," fmt ",s.format," n ",s.vertex_count," a ",s.get("attribute_data",[]).size()," lod ",s.get("lods",[]).size()," shadow ",mesh.shadow_mesh!=null," y ",snappedf(mesh.get_aabb().position.y,.01)," arrays ",a.map(func(v):return v.size() if v!=null else 0))
		model.free()
	quit()
