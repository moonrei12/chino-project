extends RefCounted
# Library meshes share geometry and finishes across the street. No visual mesh generates a collider.
const LIB=preload("res://assets/borough/Borough_Rows.glb")
const SHADER=preload("res://scripts/borough_rows.gdshader")
const TrimIndex=preload("res://scripts/trim_index.gd")
const SHEETS=preload("res://assets/borough/RowSheets.res")
var joined={}
var sealed={}
var parts={}
var finishes={}
var intact={}

func build(game):
	var lib=LIB.instantiate()
	var records=SHEETS.get_meta("records")
	for node in lib.find_children("*","MeshInstance3D",true,false):
		var id=String(node.name).get_slice("_",0)
		var type=String(node.name).get_slice("_",1)
		parts.get_or_add(id,[]).append([type,node.mesh])
		if type=="Trim" and records.has(String(node.name)):
			var optimized=TrimIndex.build(node.mesh,records[String(node.name)])
			if optimized:sealed[id]=optimized
	lib.free()
	for id in parts:
		if not id.begins_with("Row"):continue
		var pair={}
		for entry in parts[id]:pair[entry[0]]=entry[1]
		if not pair.has_all(["Stock","Slate"]):continue
		var merged=preload("res://scripts/row_shell.gd").merge_rows(pair.Stock,pair.Slate)
		if merged:joined[id]=merged
	# Share compiled variants across the street. Damage and camera cuts remain dynamic.
	var types=["Trim","Stock","Slate","Detail","HallTrim"]
	if joined:types.append("Shell")
	for type in types:
		var mat=ShaderMaterial.new()
		var finish=Shader.new()
		var flags="#define MARKET_METAL\n" if type=="HallTrim" else ""
		var index=0 if type=="HallTrim" else types.find(type)
		if type=="Shell":
			flags="#define ROW_SHELL\n"
			index=1
		finish.code=flags+("#define ROW_KIND %d\n" % index)+SHADER.code
		mat.shader=finish
		# Opaque roofs and masonry hide costly shop fragments in the normal prepass.
		# Keep transparent Glaze on its original priority, including camera cuts.
		mat.render_priority={"Slate":-12,"Shell":-10,"Stock":-10,"Trim":-8,"HallTrim":-8,"Detail":-6}[type]
		var opaque=Shader.new()
		opaque.code="#define INTACT\n"+finish.code
		var base="res://assets/borough/"+(type if type in ["Stock","Slate"] else "Portland")
		mat.set_shader_parameter("finish_map",load(base+".png"))
		mat.set_shader_parameter("sky_access",preload("res://assets/borough/SkyAccess.res"))
		mat.set_shader_parameter("surface_data",load(base+"_surface.res"))
		mat.set_shader_parameter("weather",preload("res://assets/borough/Variation.png"))
		mat.set_shader_parameter("fascia",preload("res://assets/borough/Fascia.png"))

		if type=="Shell":
			for slot in ["finish_map","surface_data"]:
				mat.set_shader_parameter(slot,finishes.Stock.get_shader_parameter(slot))
				mat.set_shader_parameter("slate_"+slot,finishes.Slate.get_shader_parameter(slot))
		var clipped=game.cover.variant(mat)
		finishes[type]=mat
		var clean=mat.duplicate()
		clean.shader=opaque
		# A zero damage mask produces the same aperture. Prime a single
		# clipped program on load so the first pass behind a breach is warm.
		game.cover.variants[clean.get_instance_id()]=clipped
		intact[type]=clean

	# Only intact row trim uses face culling. Thin sheets have both windings.
	# The original two-sided damage and aperture shaders remain authoritative.
	if not sealed.is_empty():
		var shell=intact.Trim.duplicate(false)
		var shader=Shader.new()
		shader.code="#define CLOSED_ROW_TRIM\n"+intact.Trim.shader.code
		shell.shader=shader
		game.cover.variants[shell.get_instance_id()]=game.cover.variants[intact.Trim.get_instance_id()]
		intact["ClosedTrim"]=shell

	var glass=ShaderMaterial.new()
	glass.shader=preload("res://scripts/shop_glaze.gdshader")
	glass.set_shader_parameter("weather",preload("res://assets/borough/Variation.png"))
	game.cover.variant(glass)
	finishes["Glaze"]=glass

func place(root:Node3D,id:String,x:float=0.,z:float=0.,width:float=10.37):
	for pair in parts[id]:
		if joined.has(id) and pair[0]=="Slate":continue
		var mesh=MeshInstance3D.new()
		mesh.name=id+"_"+pair[0]
		mesh.mesh=pair[1]
		var key="HallTrim" if id=="Hall" and pair[0]=="Trim" else pair[0]
		if joined.has(id) and key=="Stock":
			key="Shell"
			mesh.mesh=joined[id]
		if key=="Trim" and sealed.has(id):
			mesh.mesh=sealed[id]
			mesh.material_override=intact.ClosedTrim
		else:
			mesh.material_override=intact.get(key,finishes[key])
		if id.begins_with("Row") and pair[0] in ["Stock","Trim"]:
			mesh.set_instance_shader_parameter("sky_chart",int(id.right(1)))
		if intact.has(key):mesh.set_meta("damage_finish",finishes[key])
		if pair[0]=="Glaze":mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.scale.x=width/10.37
		mesh.position=Vector3(x,0,z)
		root.add_child(mesh)
	if id=="Hall":
		for dx in [-2.79,0.,2.79]:
			var lamp=OmniLight3D.new()
			lamp.position=Vector3(dx,3.081,.16)
			lamp.light_color=Color("ffbc70")
			lamp.light_energy=1.36
			lamp.omni_range=4.24
			lamp.distance_fade_enabled=true
			lamp.distance_fade_begin=40.
			lamp.distance_fade_length=9.
			lamp.shadow_enabled=false
			root.add_child(lamp)
