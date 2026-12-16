extends RefCounted
# One copy of each RT41 mesh and texture set, shared by all instances.
static var cache:={}
static var intact:Shader

# Restore the original shader once. Per-instance uniforms survive the swap.
static func activate(part):
	if part.has_meta(&"fleet_damage_finish"):
		part.material_override=part.get_meta(&"fleet_damage_finish")
		part.remove_meta(&"fleet_damage_finish")

static func install(root:Node3D,kind:String)->bool:
	if not cache.has(kind):
		var doc=GLTFDocument.new()
		var data=GLTFState.new()
		if doc.append_from_file("res://assets/borough/Fleet42/"+kind+".glb",data)!=OK:
			push_error("Fleet model unavailable "+kind)
			return false
		var source=doc.generate_scene(data)
		var list=[]
		var spec=preload("res://scripts/vehicles.json").data[kind]
		var size=root.get_meta("size")
		var wheels=SurfaceTool.new()
		wheels.begin(Mesh.PRIMITIVE_TRIANGLES)
		var wheel_mat
		for item in source.find_children("*","MeshInstance3D",true,false):
			var frame=item.transform
			var parent=item.get_parent()
			while parent:
				frame=parent.transform*frame
				parent=parent.get_parent()
			var name=String(item.name)
			var mat=item.mesh.surface_get_material(0)
			if name.begins_with("Wheel_"):
				wheels.append_from(item.mesh,0,frame)
				wheel_mat=mat
				continue
			var baked="res://assets/borough/Panel46/"+kind+"_"+name+".res"
			var mesh
			if not "bake45" in OS.get_cmdline_user_args() and ResourceLoader.exists(baked):
				mesh=load(baked)
			else:
				var st=SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.append_from(item.mesh,0,frame)
				mesh=st.commit()
			list.append([name,mesh,finish(mat,name,size,spec,frame.origin,kind)])
		if wheel_mat:
			list.append(["Tyres",wheels.commit(),finish(wheel_mat,"Tyres",size,spec,Vector3.ZERO,kind)])
		source.free()
		if list.size()<4:return false
		if not "bake45" in OS.get_cmdline_user_args():
			for entry in list:
				if entry[0] in ["Shell","Windows","LampGlass"]:
					preload("res://scripts/fleet_debris.gd").prepare(kind,entry)
		if not intact:
			intact=Shader.new()
			intact.code="#define FLEET_INTACT\n"+preload("res://scripts/fleet42.gdshader").code
		for entry in list:
			if entry[0] in ["Shell","Bonnet","Windows","Tyres"]:
				var parked=entry[2].duplicate(false)
				parked.shader=intact
				entry.append(parked)
		cache[kind]=list
	root.set_meta("fleet42",true)
	for entry in cache[kind]:
		var part=MeshInstance3D.new()
		part.name=entry[0]
		part.mesh=entry[1]
		if entry.size()>3:
			part.material_override=entry[3]
			part.set_meta(&"fleet_damage_finish",entry[2])
		else:
			part.material_override=entry[2]
		part.set_meta("impact_surface","glass" if entry[0] in ["LampGlass","Windows"] else "body")
		part.extra_cull_margin=1.65 if entry[0] in ["Shell","Windows","Bonnet","LampGlass"] else .23
		part.visible=entry[0]!="EngineBay"
		if entry[0] in ["LampGlass","Windows"]:part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(part)
	return true

static func finish(mat,name:String,size:Vector3,spec:Dictionary,pivot:Vector3,kind:String):
	var m=ShaderMaterial.new()
	m.shader=preload("res://scripts/fleet42.gdshader")
	m.set_shader_parameter("shape",Vector4(size.x*.5,size.y,size.z*.5,spec.rows))
	m.set_shader_parameter("tall",spec.double_deck)
	m.set_shader_parameter("role",["Shell","Bonnet","EngineBay","Tyres","Windows","LampGlass"].find(name))
	if kind in ["truck","van"] and name in ["Shell","Bonnet"]:
		m.set_shader_parameter("white_coat_scale",.80 if kind=="van" else .50)
		m.set_shader_parameter("white_map_tint",Color(.98,.98,.98))
		if kind=="truck":m.set_shader_parameter("cab_coat_scale",.90)
	m.set_shader_parameter("variant_id",["suv","van","truck","bus"].find(kind))
	m.set_shader_parameter("wheelbase_half",spec.axle_z)
	m.set_shader_parameter("wheel_info",Vector2(spec.visual.hub_x,spec.visual.tyre_radius))
	m.set_shader_parameter("road_film",preload("res://assets/borough/Hatch28/Wren_Film.res"))
	m.set_shader_parameter("hinge",pivot)
	m.set_shader_parameter("tint",mat.albedo_color)
	m.set_shader_parameter("texture_set",mat.albedo_texture!=null)
	m.set_shader_parameter("base_map",mat.albedo_texture)
	m.set_shader_parameter("norm_map",mat.normal_texture)
	m.set_shader_parameter("orm_map",mat.roughness_texture if mat.roughness_texture else mat.metallic_texture)
	return m
