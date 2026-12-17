extends SceneTree

var session_pack=""

func _initialize():
	var folder=get_script().resource_path.get_base_dir()
	# Godot reopens ZIP entries by offset. A later build must not replace a live pack.
	session_pack=ProjectSettings.globalize_path("user://london_%d.zip"%OS.get_process_id())
	var copied=DirAccess.copy_absolute(folder.path_join("tuning.zip"),session_pack)
	if copied!=OK or not ProjectSettings.load_resource_pack(session_pack,false):
		push_error("Could not prepare London session pack: "+error_string(copied))
		quit(1)
		return
	var ids=JSON.parse_string(FileAccess.get_file_as_string("res://squad/uids.json"))
	for text in ids:
		var uid=ResourceUID.text_to_id(text)
		if not ResourceUID.has_id(uid):ResourceUID.add_id(uid,ids[text])
	set_meta("crew_dir",folder)
	if change_scene_to_file("res://squad/london.tscn")!=OK:quit(2)

func _finalize():
	if not session_pack.is_empty() and FileAccess.file_exists(session_pack):
		DirAccess.remove_absolute(session_pack)
