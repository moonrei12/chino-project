extends "res://tests/run.gd"
func run():
	change_scene_to_file("res://fork.tscn")
	await scene_changed
	g=current_scene
	await ticks(8)
	var models=[]
	var done={}
	for n in g.find_children("*","MeshInstance3D",true,false):
		if n.name in done:continue
		if n.name in ["Showcase_Goods","Showcase_Display","Row0_Trim","Row0_Detail","Hall_Trim","Hall_Detail","Row3_Trim","Row0_Glaze","Hall_Glaze"]:
			done[n.name]=true
			var a=n.mesh.surface_get_arrays(0)
			var rec={}
			for i in a[0].size():
				var v:Vector3=a[0][i]
				if v.y>3.48:continue
				var uv=a[Mesh.ARRAY_TEX_UV][i]
				var k=roundi(uv.x) if uv.x<0. else floori(uv.x)
				if n.name.ends_with("Trim") and k>=19:k=20
				if n.name.begins_with("Show"):k=0
				if not rec.has(k):rec[k]=[0,AABB(v,Vector3.ZERO),0]
				rec[k][0]+=1
				rec[k][1]=rec[k][1].expand(v)
				if v.z<.12 and v.z>-1.65 and v.y<1.93:rec[k][2]+=1
			print(n.name," ",rec)
	for row in [0,1,2,3,4]:
		var f=g.facades.faces[row]
		print("FACE ",row," ",f.apex.name," ",f.bays[0].at," ",f.n," ",f.span)
	for e in g.night_street.bulbs:
		print("STREET ",e[0].multimesh.get_instance_color(0)," ",e[1].albedo_color)
	quit()
