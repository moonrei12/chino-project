extends SceneTree
var pack=PCKPacker.new()
var errors=0
func add(file:String,source:String=""):
	if pack.add_file(file,source if source!="" else file)!=OK:
		print("ADD FAILED ",file)
		errors+=1
func walk(dir:String):
	for n in DirAccess.get_files_at(dir):
		if n.get_extension() not in ["md","md5","uid"]:add(dir.path_join(n))
	for n in DirAccess.get_directories_at(dir):
		walk(dir.path_join(n))
func generated(file:String,path:String,src:String):
	var f=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(src)
	f.close()
	add(file,path)
func _initialize():
	if pack.pck_start("res://_qa/p23cross_release.pck")!=OK:quit(1);return
	for folder in ["scripts","systems","assets","textures",".godot/imported"]:
		walk("res://"+folder)
	for file in ["fork.tscn","main.tscn","common.tres","saved_view.cfg",".godot/uid_cache.bin","tests/p13_drive.gd","tests/p14_clock.gd"]:
		add("res://"+file)
	generated("res://p14_entry.tscn","res://_qa/p14entry.txt",'[gd_scene format=3]\n[node name="Entry" type="Node"]\n')
	generated("res://project.godot","res://_qa/p14cfg.txt",FileAccess.get_file_as_string("res://project.godot").replace('run/main_scene="res://fork.tscn"','run/main_loop_type="P14Main"\nrun/main_scene="res://p14_entry.tscn"'))
	generated("res://_qa/p23_cross.gd","res://_qa/p14main.txt","class_name P14Main\n"+FileAccess.get_file_as_string("res://_qa/p23_cross.gd"))
	generated("res://tests/run.gd","res://_qa/p14out.txt",FileAccess.get_file_as_string("res://tests/run.gd").replace('"res://_qa/"','OS.get_executable_path().get_base_dir()+"/"'))
	generated("res://.godot/global_script_class_cache.cfg","res://_qa/p14cache.txt",'list=[{ "base": &"SceneTree", "class": &"P14Main", "icon": "", "is_abstract": false, "is_tool": false, "language": &"GDScript", "path": "res://_qa/p23_cross.gd" }]')
	add("res://scripts/p23_control.gdshader","res://_qa/p23_backup/fork_road.gdshader")
	if pack.flush()!=OK:errors+=1
	print("PACK errors=",errors)
	quit(errors)
