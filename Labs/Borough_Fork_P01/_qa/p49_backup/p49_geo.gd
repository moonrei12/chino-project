extends SceneTree
func _initialize():
	var scene=preload("res://assets/borough/Borough_Rows.glb").instantiate()
	for m in scene.find_children("*","MeshInstance3D",true,false):
		if not m.name.ends_with("Trim"):continue
		var s=m.mesh._surfaces[0]
		var lods=s.get("lods",[])
		var info=[]
		for j in range(0,lods.size(),2):info.append([lods[j],lods[j+1].size()])
		print(m.name," ",s.keys()," ",info," ",s.vertex_count," ",s.get("index_count")," shadow ",m.mesh.shadow_mesh!=null)
	scene.free()
	quit()
