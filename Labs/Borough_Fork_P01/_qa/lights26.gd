extends "res://tests/run.gd"
func run():
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	await ticks(20)
	var counts={}
	for n in g.find_children("*","Light3D",true,false):
		var label=String(n.get_parent().name)
		if n in g.night_street.street:label="post"
		elif n in g.lights:label="headlight"
		elif label=="Apex":label=n.get_meta("role","apex")
		elif n.has_meta("room_tint"):label="room"
		elif n.get_parent().get_script()==preload("res://scripts/row_frontage.gd"):label="shop" if not n.get_parent().blaze else "fire"
		counts[label]=counts.get(label,0)+1
	print("LIGHTS ",counts)
	for n in g.find_children("*","MultiMeshInstance3D",true,false)+g.find_children("*","MeshInstance3D",true,false):
		var m=n.material_override
		if m is StandardMaterial3D and m.emission_enabled and n.visible:
			print("GLOW ",n.get_path()," ",m.emission)
	var checked={}
	for row in g.get_children():
		if row.get_script()!=preload("res://scripts/row_frontage.gd"):continue
		if row.blaze:print("FIRE ",row.flame.global_position)
		for n in row.panels:
			if not n.name.ends_with("_Detail") or checked.has(n.name):continue
			checked[n.name]=1
			var a=n.mesh.surface_get_arrays(0)
			var rec={}
			for k in a[0].size():
				var uv=a[Mesh.ARRAY_TEX_UV][k]
				var mode=floori(uv.x)
				if mode not in [2,3,4]:continue
				var pos=a[0][k]
				var key=str(mode," ",snappedf(pos.x,.5))
				if not rec.has(key):rec[key]=AABB(pos,Vector3.ZERO)
				rec[key]=rec[key].expand(pos)
			print("MODE ",n.name," ",rec)
	print("bulbs ",g.night_street.bulbs.size()," ",g.night_street.street.size())
	print("end")
	quit()
