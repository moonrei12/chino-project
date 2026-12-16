extends SceneTree
func _initialize():
	var path="res://assets/borough/Panel47/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	for kind in ["suv","van","truck","bus"]:
		for part in ["Shell","Windows","LampGlass"]:
			var name=kind+"_"+part+".res"
			var mesh=load("res://assets/borough/Panel46/"+name)
			var data=Resource.new()
			var parts=preload("res://scripts/fleet_debris.gd").panels(mesh)
			data.set_meta("indices",mesh.surface_get_array_index_len(0))
			data.set_meta("leaves",parts)
			if ResourceSaver.save(data,path+name,ResourceSaver.FLAG_COMPRESS)!=OK:
				quit(1)
				return
			print(name," ",6-parts.count(null))
	quit()
