extends "res://tests/p13_drive.gd"
# Reproduce the original renderer in this test process only, using the six
# files copied before any production edits. The project on disk stays live.
var originals=[]

func run():
	for file in ["borough_rows.gdshader","borough_apex.gdshader","fork_road.gdshader","borough_rows.gd","borough_apex.gd","fork.gd"]:
		var source=FileAccess.get_file_as_string("res://_qa/p13_backup/"+file)
		if source.is_empty():
			push_error("Missing P13 backup for "+file)
			quit(2)
			return
		var path="res://scripts/"+file
		if file.ends_with(".gdshader"):
			var shader=Shader.new()
			shader.code=source
			shader.take_over_path(path)
			originals.append(shader)
		else:
			var script=GDScript.new()
			script.take_over_path(path)
			script.source_code=source
			if script.reload()!=OK:
				quit(3)
				return
			originals.append(script)
		check("pre-patch "+file,load(path)==originals.back())
	await super.run()
