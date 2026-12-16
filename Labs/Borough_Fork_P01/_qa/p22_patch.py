from pathlib import Path
import shutil
bak=Path('_qa/p22_backup')
bak.mkdir(exist_ok=True)
changes={}
def patch(name,*pairs):
    f=Path('scripts')/name
    src=f.read_text(encoding='utf8')
    for a,b in pairs:
        assert src.count(a)==1,(name,a)
        src=src.replace(a,b)
    assert not (bak/name).exists()
    changes[f]=src
patch('torn_wall.gdshader',('render_mode cull_disabled;', '''#ifdef SOLID_RETURN
render_mode cull_back;
#else
render_mode cull_disabled;
#endif'''),('	lining=VERTEX;', '	lining=VERTEX;\n#ifndef SOLID_RETURN'),('	p=(MODEL_MATRIX','''#endif
	p=(MODEL_MATRIX'''),('	if(curve_depth>0.){\n		uv=', '''#ifndef SOLID_RETURN
	if(curve_depth>0.){
		uv='''),('	}else if(abs(wn.x)>.62){','''	}else
#endif
	if(abs(wn.x)>.62){'''))
patch('broken_masonry.gd',('var mat:ShaderMaterial','var mat:ShaderMaterial\nvar straight:ShaderMaterial'),('	piece.mesh=st.commit()\n	piece.material_override=mat','''	# Only the round nose has open strips and a displaced vertex pass.
	if label=="LintelAndCore" and not straight:
		piece.mesh=st.commit()
		piece.material_override=mat
	else:
		piece.mesh=preload("res://scripts/masonry_depth.gd").build(st.commit_to_arrays())
		piece.material_override=straight'''),('	var half=width*.5','''	if idx!=0:
		# All copies reuse the same solid material and double-sided cut variant.
		straight=g.get_meta("solid_return",mat)
		if straight==mat:
			straight=mat.duplicate()
			var shader=Shader.new()
			shader.code="#define SOLID_RETURN\\n"+mat.shader.code
			straight.shader=shader
			g.set_meta("solid_return",straight)
			g.cover.variants[straight.get_instance_id()]=g.cover.variant(mat)
	var half=width*.5'''),('if label=="LintelAndCore" and not straight:', 'if not straight:'))
patch('ruin.gdshader',('render_mode cull_disabled;', '''#ifdef AT_REST
render_mode cull_back;
#else
render_mode cull_disabled;
#endif'''),(' float magnitude=', '#ifndef AT_REST\n float magnitude='),(' VERTEX=p;\n coord=', ' VERTEX=p;\n#endif\n coord='))
patch('shop_debris.gd',('var material:ShaderMaterial','''var material:ShaderMaterial
var settled:ShaderMaterial
var triangle_count=0'''),('	for i in 4:\n		shapes.append(make(i))','''	settled=material.duplicate()
	var shader=Shader.new()
	shader.code="#define AT_REST\\n"+material.shader.code
	settled.shader=shader
	for i in 4:
		shapes.append(make(i))'''),('		instance.extra_cull_margin=2.4','''		# Flat heaps only rise during settlement, and stay inside their XZ bounds.
		if slot==0:instance.extra_cull_margin=2.4
		else:
			var box=instance.mesh.get_aabb()
			box.size.y+=1.4
			instance.custom_aabb=box.grow(.05)'''),('		instance.create_tween().tween_method(func(t):instance.set_instance_shader_parameter("elapsed",t),0.,1.65,1.65)','''		var tween=instance.create_tween()
		tween.tween_method(func(t):instance.set_instance_shader_parameter("elapsed",t),0.,1.65,1.65)
		if slot!=0:tween.tween_callback(at_rest.bind(instance,slot))'''),('	pile.set_meta("depth",depth)','''	pile.set_meta("depth",depth)
	if pile.has_meta("settled"):at_rest(pile,slot)

func at_rest(pile,slot):
	pile.set_meta("settled",true)
	pile.custom_aabb=AABB()
	pile.extra_cull_margin=.05
	# Only the fully extended, straight form is identical to the source mesh.
	var source=shapes[1+slot%3]
	var full=float(pile.get_meta("depth"))>=3.
	pile.mesh=source.get_meta("rest_mesh") if full else source
	pile.material_override=settled if full else material'''),('	var n=(c-a).cross(b-a)','	var n=(c-a).cross(b-a)'),('	st.set_normal(n.normalized())','	triangle_count+=1\n	st.set_normal(n.normalized())'),('	bed()\n','	triangle_count=0\n	bed()\n	var bed_end=triangle_count*3\n'),('	for j in 90:', '	var chips_begin=triangle_count*3\n	for j in 90:'),('	st.index()\n	return st.commit()','''	st.index()
	var arrays=st.commit_to_arrays()
	var moving=ArrayMesh.new()
	moving.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if not wide:
		# Preserve both sides of the open bed and loose chips. The solid blocks
		# between them already have closed skins. No per-hit mesh uploads.
		var faces:PackedInt32Array=arrays[Mesh.ARRAY_INDEX].duplicate()
		for span in [Vector2i(0,bed_end),Vector2i(chips_begin,faces.size())]:
			for i in range(span.x,span.y,3):
				faces.append(faces[i])
				faces.append(faces[i+2])
				faces.append(faces[i+1])
		arrays[Mesh.ARRAY_INDEX]=faces
		moving.set_meta("rest_mesh",preload("res://scripts/masonry_depth.gd").build(arrays))
	return moving'''))
patch('row_frontage.gd',('	debris.material=apex.debris.material','	debris.material=apex.debris.material\n	debris.settled=apex.debris.settled'))
for f,src in changes.items():
    shutil.copyfile(f,bak/f.name)
    f.write_bytes(src.encode('utf8'))
