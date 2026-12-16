extends SceneTree
func _initialize():
	var root_node=load("res://assets/borough/Borough_Rows.glb").instantiate()
	for n in root_node.find_children("*","MeshInstance3D",true,false):
		if n.name in ["Row0_Slate","Row0_Stock","Row1_Stock"]:
			var mesh=n.mesh
			for m in [mesh,mesh.shadow_mesh]:
				var s=m.get("_surfaces")[0]
				var seq=s.get("lods",[])
				var info=[]
				for j in range(0,seq.size(),2):
					info.append([seq[j],seq[j+1].size()])
				print(n.name," fmt ",s.format," lod ",info," bounds ",s.aabb," index count ",s.index_count," uv ",s.get("uv_scale"))
	root_node.free()
	quit()
