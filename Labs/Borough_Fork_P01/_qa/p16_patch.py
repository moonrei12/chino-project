from pathlib import Path
import shutil
backup=Path('_qa/p16_backup')
backup.mkdir(exist_ok=False)
def apply(name,pairs):
 p=Path('scripts/borough_'+name)
 shutil.copy2(p,backup/p.name)
 s=p.read_text(encoding='utf8')
 for a,b in pairs:
  assert s.count(a)==1,(name,a)
  s=s.replace(a,b)
 p.write_bytes(s.encode('utf8'))

apply('apex.gdshader',[
('uniform sampler2D bump_map:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;\nuniform sampler2D orm:', '// Linear RGBA8: tangent normal XY, AO and roughness. Godot reconstructs Z.\nuniform sampler2D surface_data:'),
('vec3 maps=texture(orm,UV).rgb;', 'vec4 surface_sample=texture(surface_data,UV);\n    vec2 maps=surface_sample.ba;'),
('NORMAL_MAP=texture(bump_map,UV).rgb;', 'NORMAL_MAP=vec3(surface_sample.rg,1.);'),
(' if ((breached|cracked|missing_glass)', ' #ifndef APEX_INTACT\n if ((breached|cracked|missing_glass)'),
(' #ifdef APEX_TRANSPARENT',' #endif\n #ifdef APEX_TRANSPARENT')])
apply('rows.gdshader',[
('uniform sampler2D relief:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;\nuniform sampler2D orm:', '// Linear RGBA8: tangent normal XY, AO and roughness.\nuniform sampler2D surface_data:'),
('vec3 maps=texture(orm,tile).rgb;','vec4 surface_sample=texture(surface_data,tile);\n    vec2 maps=surface_sample.ba;'),
('NORMAL_MAP=texture(relief,tile).rgb;', 'NORMAL_MAP=vec3(surface_sample.rg,1.);'),
(' if(kind==0 && UV.x>79.){',' #ifdef MARKET_METAL\n if(kind==0 && UV.x>79.){'),
(' }else if(kind<=2){',' }else\n #endif\n if(kind<=2){')])
apply('rows.gd',[
('var types=["Trim","Stock","Slate","Detail"]','var types=["Trim","Stock","Slate","Detail","HallTrim"]'),
('finish.code=("#define ROW_KIND %d\\n" % types.find(type))+SHADER.code','var flags="#define MARKET_METAL\\n" if type=="HallTrim" else ""\n\t\tvar index=0 if type=="HallTrim" else types.find(type)\n\t\tfinish.code=flags+("#define ROW_KIND %d\\n" % index)+SHADER.code'),
('"Trim":-8,','"Trim":-8,"HallTrim":-8,'),
('mat.set_shader_parameter("relief",load(base+"_cast.png"))\n\t\tmat.set_shader_parameter("orm",load(base+"_packed.png"))','mat.set_shader_parameter("surface_data",load(base+"_surface.res"))'),
('mesh.material_override=intact.get(pair[0],finishes[pair[0]])\n\t\tif intact.has(pair[0]):mesh.set_meta("damage_finish",finishes[pair[0]])','var key="HallTrim" if id=="Hall" and pair[0]=="Trim" else pair[0]\n\t\tmesh.material_override=intact.get(key,finishes[key])\n\t\tif intact.has(key):mesh.set_meta("damage_finish",finishes[key])')])
apply('apex.gd',[
('var finish_shaders={}', '''var finish_shaders={}
var clean_shaders={}
var clean_materials={}
var intact_nodes={}'''),
('obj.material_override=finish(type)','''var dynamic=finish(type)
		if type=="Clear":
			obj.material_override=dynamic
			obj.set_meta("apex_clip",true)
		else:
			obj.material_override=clean_materials[type]
			intact_nodes.get_or_add(type,[]).append(obj)'''),
('\n\t\tobj.set_meta("apex_clip",true)\n\t\tif type=="Clear":obj.cast_shadow','\n\t\tif type=="Clear":obj.cast_shadow'),
('for prop in [["stone",""],["bump_map","_cast"],["orm","_packed"]]:\n\t\t\tm.set_shader_parameter(prop[0],load("res://assets/borough/"+kind+prop[1]+".png"))','''var base="res://assets/borough/"+kind
		m.set_shader_parameter("stone",load(base+".png"))
		m.set_shader_parameter("surface_data",load(base+"_surface.res"))'''),
('''# Use a single material for intact, broken and temporarily occluded views.
	m=g.cover.variant(m)''','''# Keep discard out of the undamaged opaque passes. Cover uses the full
	# variant from the first fade frame and warms it with the original mesh.
	var base_finish=m
	m=g.cover.variant(base_finish)
	if kind!="Clear":
		if not clean_shaders.has(id):
			var shader=Shader.new()
			shader.code="#define APEX_INTACT\\n"+base_finish.shader.code
			clean_shaders[id]=shader
		base_finish.shader=clean_shaders[id]
		clean_materials[kind]=base_finish'''),
('func set_glass(state:int):','''# Promote a finish only once. The permanent flag takes precedence over
# cover's cached original, even when the facade breaks halfway through a fade.
func promote_finish(kind:String):
	for obj in intact_nodes.get(kind,[]):
		obj.material_override=materials[kind]
		obj.set_meta("apex_clip",true)
	intact_nodes.erase(kind)

func set_glass(state:int):'''),
('cracked|=bit\n\tif state==2:', 'cracked|=bit\n\tpromote_finish("Glass")\n\tif state==2:'),
('mask|=1<<slot','for kind in intact_nodes.keys():promote_finish(kind)\n\tmask|=1<<slot'),
('var m:ShaderMaterial=materials["Glass"]','promote_finish("Glass")\n\tvar m:ShaderMaterial=materials["Glass"]')])
