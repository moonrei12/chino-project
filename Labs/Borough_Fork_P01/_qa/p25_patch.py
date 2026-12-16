from pathlib import Path
import shutil
bak=Path('_qa/p25_backup')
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

edit('scripts/main.gd',[
('var coax=','var surface_hits\nvar coax='),
('func _input(event:InputEvent):','''func _input(event:InputEvent):
	if surface_hits and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		surface_hits.held=false'''),
('if what==NOTIFICATION_APPLICATION_FOCUS_OUT and coax:coax.cancel()', '''if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if coax:coax.cancel()
		if surface_hits:surface_hits.cancel()'''),
('if fork_mode and event.physical_keycode not in [KEY_R,','''if surface_hits and on_foot and event.physical_keycode in [KEY_1,KEY_2]:
			surface_hits.select_mode(event.physical_keycode-KEY_1)
			return
		if fork_mode and event.physical_keycode not in [KEY_F,KEY_R,'''),
('\n\t\tpending_fire=true','''\n		if surface_hits and on_foot:
			surface_hits.press()
			return
		pending_fire=true'''),
('foot.collision_mask=Shared.WORLD','foot.collision_mask=Shared.WORLD | (Shared.TANK if fork_mode else 0)'),
('walker.position.y=.24 if absf','walker.position.y=roadbed.paving_height(foot.position)+roadbed.height_at(foot.position)+.06 if fork_mode else .24 if absf'),
('\n\tcoax.step(self,dt,','\n\tif surface_hits:surface_hits.step(dt)\n\tcoax.step(self,dt,')])
edit('scripts/fork.gd',[('for n in get_children():','''# Finish vehicle overlays before their deformable surfaces are registered.
	kit.flush()
	for n in get_children():'''),('print("BOROUGH READY ','''surface_hits=preload("res://scripts/surface_hits.gd").new()
	add_child(surface_hits)
	surface_hits.setup(self)
	print("BOROUGH READY ''')])
edit('scripts/coax.gd',[('visual_target=origin+dir*end','''visual_target=origin+dir*end
	if g.surface_hits and last_count<capacity:
		visual_target=g.surface_hits.aux_contact(solid,origin,visual_target)''')])
edit('scripts/borough_apex.gd',[('upper.set_meta("catalog"', '''upper.set_meta("upper_owner",get_instance_id())
	upper.set_meta("catalog"''')])
edit('scripts/row_frontage.gd',[('mitre(top,','top.set_meta("upper_owner",get_instance_id())\n\tmitre(top,')])

# Carry original local coordinates through blend shapes, no per-frame resampling.
edit("scripts/crush_profile.gd",[("base[0]=PackedVector3Array(v)", """base[0]=PackedVector3Array(v)
	base[Mesh.ARRAY_CUSTOM0]=base[0].to_byte_array().to_float32_array()"""),("mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,shapes)","mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,shapes,{},Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)")])
for shader,point,guard in [('scripts/borough_rows.gdshader','p','INTACT'),('scripts/borough_apex.gdshader','building','APEX_INTACT'),('systems/southwark/coachwork.gdshader','impact_rest',''),('scripts/shop_glaze.gdshader','p',''),('systems/southwark/bus_skin.gdshader','impact_rest','')]:
    open_guard='#ifndef '+guard+'\n' if guard else ''
    end_guard='\n#endif\n' if guard else ''
    include=open_guard+'#include "res://scripts/surface_wear.gdshaderinc"'+end_guard+'\n'
    orig=(bak/Path(shader).name) if (bak/Path(shader).name).exists() else Path(shader)
    suffix='\n'.join(orig.read_text().rstrip().splitlines()[-3:])
    extra=[]
    if 'bus_skin' in shader:
        extra=[('void vertex(){','varying vec3 impact_rest;\nvoid vertex(){impact_rest=CUSTOM0.xyz;')]
    elif shader.startswith("systems"):
        extra=[('varying vec3 local_pos;', 'varying vec3 impact_rest;\nvarying vec3 local_pos;'),('local_pos=VERTEX;', 'local_pos=VERTEX;\n\timpact_rest=foldable>.5?CUSTOM0.xyz:VERTEX;')]
    effect=' if(worn_patch('+point+',ALBEDO,ROUGHNESS,METALLIC,NORMAL,mat3(VIEW_MATRIX*MODEL_MATRIX)))discard;\n'
    if 'apex' in shader or 'glaze' in shader:
        if 'apex' in shader:effect+='#ifdef APEX_TRANSPARENT\n'
        effect+=' if(chip_a.w>0.) ALPHA=max(ALPHA,smoothstep(.14,.54,ALBEDO.b)*.94);\n'
        if 'apex' in shader:effect+='#endif\n'
    edit(shader,extra+[('void fragment(){',include+'void fragment(){'),(suffix,suffix[:-1]+open_guard+effect+end_guard+'}')])
