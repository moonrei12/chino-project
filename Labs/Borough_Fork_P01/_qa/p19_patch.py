from pathlib import Path
import shutil
root=Path(__file__).resolve().parents[1]
def edit(name,changes):
    path=root/'scripts'/name
    backup=root/'_qa/p19_backup'/name
    if not backup.exists():shutil.copyfile(path,backup)
    data=backup.read_text(encoding='utf-8')
    for old,new,count in changes:
        assert data.count(old)==count,(name,old,data.count(old))
        data=data.replace(old,new)
    path.write_bytes(data.encode('utf-8'))
edit('rubble_physics.gd',[
('var pool=[]','var pool=[]\nvar resting',1),
('var roadbed','var roadbed\n\tvar rest_source:Array',1),
('mesh.mesh=st.commit()','if g.fork_mode:piece.rest_source=st.commit_to_arrays()\n\tmesh.mesh=st.commit()',1),
('for i in g.common.rubble_limit: create(g,i)','''for i in g.common.rubble_limit: create(g,i)
	if g.fork_mode:
		resting=preload("res://scripts/resting_masonry.gd").new()
		g.add_child(resting)
		resting.setup(pool)''',1),
('var b=pool[cursor]','var b=pool[cursor]\n\t\tif resting:resting.release(b)',2)])
edit('borough_apex.gd',[
('intact_nodes.get_or_add(type,[]).append(obj)','''# Shader damage tests use local VERTEX.y. Keep roof and trim
			# outside both cut bands on the fast path after a breach.
			var box=obj.mesh.get_aabb()
			if box.position.y<=H or (type=="Glass" and box.position.y<=7.48 and box.end.y>=4.69):
				intact_nodes.get_or_add(type,[]).append(obj)''',1),
('for m in materials.values():m.set_shader_parameter("breached",mask)','''for m in materials.values():m.set_shader_parameter("breached",mask)
	for m in clean_materials.values():m.set_shader_parameter("breached",mask)''',1),
('bay.art.get_node("Dust").restart()','g.facades.restart_dust(bay.art)',1)])
edit('row_frontage.gd',[
('if (mask!=0 or upper_broken!=0 or upper_cracks!=0) and panel.has_meta("damage_finish"):', '''var cuts_upper=(upper_broken|upper_cracks)!=0 and panel.name.ends_with("_Detail")
		if panel.has_meta("damage_finish") and (cuts_upper or (mask!=0 and panel.mesh.get_aabb().position.y<=H)):''',1),
('bay.art.get_node("Dust").restart()','g.facades.restart_dust(bay.art)',1)])
edit('frontage.gd',[
('bay.art.get_node("Dust").restart()','restart_dust(bay.art)',1),
('func lining(at:', '''func restart_dust(art:Node3D):
	# Duplicated bays do not inherit signal connections. Arm each on first use.
	var dust:CPUParticles3D=art.get_node("Dust")
	if not dust.finished.is_connected(dust.hide):dust.finished.connect(dust.hide)
	dust.show()
	dust.restart()

func lining(at:''',1)])
