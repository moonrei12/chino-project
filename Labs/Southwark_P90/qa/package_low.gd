extends SceneTree

func _initialize():
	var doc=GLTFDocument.new()
	var data=GLTFState.new()
	var source=ProjectSettings.globalize_path("res://.godot/low_source/crew.glb")
	if doc.append_from_file(source,data)!=OK:
		quit(1)
		return
	var model=doc.generate_scene(data,60.)
	var player=model.find_children("*","AnimationPlayer",true,false)[0]
	var lib=AnimationLibrary.new()
	for name in player.get_animation_list():
		var key=name.trim_prefix("low_")
		var a=player.get_animation(name)
		print(name," ",a.length," ",a.track_get_path(0))
		if key=="alternate":continue
		a.loop_mode=Animation.LOOP_NONE if key=="action" else Animation.LOOP_LINEAR
		for i in range(a.get_track_count()-1,-1,-1):
			var path=a.track_get_path(i)
			if path.get_subname_count()==0:
				a.remove_track(i)
				continue
			var bone=String(path.get_subname(0))
			a.track_set_path(i,NodePath("CM_Skeleton_Human/Skeleton3D:"+bone))
			if a.track_get_type(i)==Animation.TYPE_POSITION_3D and bone=="Hips" and key in ["ready","aim"]:
				for j in a.track_get_key_count(i):
					a.track_set_key_value(i,j,a.track_get_key_value(i,j)+Vector3.UP*.027)
		lib.add_animation(key,a)
	if lib.get_animation_list().size()!=7:
		quit(2)
		return
	var err=ResourceSaver.save(lib,"res://assets/people/low_walk.res",ResourceSaver.FLAG_COMPRESS)
	model.free()
	quit(err)
