from pathlib import Path
import shutil
bak=Path('_qa/p28_backup')
bak.mkdir(exist_ok=True)
def edit(name, changes):
    file=Path(name)
    original=bak/file.name
    if not original.exists():shutil.copyfile(file,original)
    s=original.read_text(encoding='utf8')
    for key,val in changes:
        assert s.count(key)==1,(name,key,s.count(key))
        s=s.replace(key,val)
    file.write_bytes(s.encode('utf8'))


edit("scripts/crush_profile.gd",[
("var skin:Dictionary","var skin:Dictionary\nvar wren:=false"),
('	skin=spec.visual','''	wren=root.has_meta("wren")
	skin=spec.visual.duplicate() if wren else spec.visual
	if wren:skin.hub_x=.836'''),
('		var frame=root.global_transform.affine_inverse()*n.global_transform\n		var key', '''		if wren and n.mesh.get_blend_shape_count()==2*points.size():
			parts.append(n)
			continue
		var frame=root.global_transform.affine_inverse()*n.global_transform
		var key'''),
('(.088 if heavy else .069)','(.218 if wren else (.088 if heavy else .069))'),
('	if form: form.refresh(self)\n\n# A blocked','''	if wren:
		var loss=0
		for i in broken_glass.size():
			if broken_glass[i]:loss|=1<<i
		for n in parts:
			if n.name=="Wren_Glass":n.set_instance_shader_parameter("lost_panes",loss)
	if form: form.refresh(self)

# A blocked''')])
for suffix in ['Color','Normal','ORM']:
    path='assets/borough/Hatch28/Wren_'+suffix+'.png.import'
    edits=[('mipmaps/generate=false','mipmaps/generate=true'),('compress/mode=0','compress/mode=2'),('compress/high_quality=false','compress/high_quality=true')]
    if suffix=='Normal':edits.append(('compress/normal_map=0','compress/normal_map=1'))
    if not (bak/Path(path).name).exists():edit(path,edits)
edit("systems/southwark/props.gd",[('	else:\n		fleet.place(b,model,skin,PI if bus else 0.)','''	elif kind=="estate":
		preload("res://scripts/wren.gd").install(b)
	else:
		fleet.place(b,model,skin,PI if bus else 0.)''')])
edit("scripts/fixture_damage.gd",[('"GAME_saloon","GAME_cab"','"GAME_saloon","GAME_cab","Wren_Body"'),('			if (i&1)==0:at.x=-at.x','''			if part.name=="Wren_Body":at=Vector3(.612,.615,2.228) if i<2 else Vector3(.674,.91,2.220)
			if (i&1)==0:at.x=-at.x''')])
edit("scripts/fork.gd",[('		street._vehicle(point(v[0],-v[1],v[2]),deg_to_rad(v[2])+v[4],v[3])','''		if v[3]=="estate" and "wren_review" in OS.get_cmdline_user_args():
			street._vehicle(point(0,10.35),deg_to_rad(APPROACH)+PI,"estate")
		else:street._vehicle(point(v[0],-v[1],v[2]),deg_to_rad(v[2])+v[4],v[3])''')])

edit("tests/impact_marks.gd",[('		check("auto_mark",parts.any(func(hit):return hit.material==20))','''		var paint_parts=s.surfaces.get(examples[1].obj.get_instance_id(),[])
		check("auto_mark",examples[1].type=="body" and paint_parts.any(func(hit):return hit.material==20))''')])
edit("scripts/surface_hits.gd",[('if pane and result and obj.has_meta("impact_surface"):','if pane and result and obj.has_meta("impact_surface") and not p.node.has_meta("wren"):')])