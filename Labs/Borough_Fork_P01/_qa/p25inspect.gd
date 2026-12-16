extends "res://tests/run.gd"
func run():
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	await ticks(8)
	for idx in [0,3]:
		var node=g.facades.faces[idx].apex
		print("node ",node.name)
		for m in node.find_children("*","MeshInstance3D",true,false):
			if m.mesh and m.mesh.get_aabb().position.y<7.5:print(m.name," ",m.mesh.get_aabb()," ",m.mesh.get_faces().size())
	for p in g.crowd.parked:
		print("vehicle ",p.node.name," ",p.node.global_position," ",p.get("deform",[]).size())
		for m in p.get("deform",[]):
			print(m.name," ",m.mesh.get_aabb(), " ",m.get_active_material(0).shader.resource_path)
		if p.node.global_position.length()>100:break
	quit()