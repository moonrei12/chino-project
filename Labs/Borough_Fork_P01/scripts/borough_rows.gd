extends RefCounted
# Library meshes share geometry and finishes across the street. No visual mesh generates a collider.
const LIB=preload("res://assets/borough/Borough_Rows.glb")
const SHADER=preload("res://scripts/borough_rows.gdshader")
var parts={}
var finishes={}
var intact={}

func build(game):
	var lib=LIB.instantiate()
	for node in lib.find_children("*","MeshInstance3D",true,false):
		var id=String(node.name).get_slice("_",0)
		var type=String(node.name).get_slice("_",1)
		parts.get_or_add(id,[]).append([type,node.mesh])
	lib.free()
	# Intact fronts can use the GPU depth prepass. Share one shader until a wall or window breaks.
	var opaque=Shader.new()
	opaque.code="#define INTACT\n"+SHADER.code
	for type in ["Trim","Stock","Slate","Detail"]:
		var mat=ShaderMaterial.new()
		mat.shader=SHADER
		mat.set_shader_parameter("kind",["Trim","Stock","Slate","Detail"].find(type))
		var base="res://assets/borough/"+(type if type in ["Stock","Slate"] else "Portland")
		mat.set_shader_parameter("finish_map",load(base+".png"))
		mat.set_shader_parameter("relief",load(base+"_cast.png"))
		mat.set_shader_parameter("orm",load(base+"_packed.png"))
		mat.set_shader_parameter("weather",preload("res://assets/borough/Variation.png"))
		mat.set_shader_parameter("fascia",preload("res://assets/borough/Fascia.png"))

		game.cover.variant(mat)
		finishes[type]=mat
		var clean=mat.duplicate()
		clean.shader=opaque
		game.cover.variant(clean)
		intact[type]=clean

	var glass=ShaderMaterial.new()
	glass.shader=preload("res://scripts/shop_glaze.gdshader")
	glass.set_shader_parameter("weather",preload("res://assets/borough/Variation.png"))
	game.cover.variant(glass)
	finishes["Glaze"]=glass

func place(root:Node3D,id:String,x:float=0.,z:float=0.,width:float=10.37):
	for pair in parts[id]:
		var mesh=MeshInstance3D.new()
		mesh.name=id+"_"+pair[0]
		mesh.mesh=pair[1]
		mesh.material_override=intact.get(pair[0],finishes[pair[0]])
		if intact.has(pair[0]):mesh.set_meta("damage_finish",finishes[pair[0]])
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
