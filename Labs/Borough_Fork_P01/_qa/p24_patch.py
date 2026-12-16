from pathlib import Path
import shutil
bak=Path('_qa/p24_backup')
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
common='#include "res://scripts/district.gdshaderinc"\n'
facade=common+'#include "res://scripts/facade_sky.gdshaderinc"\n'
edit('project.godot',[('[display]','''[shader_globals]
district_fx={
"type": "vec4",
"value": Vector4(0, 0, 0, 0)
}

[display]''')])
edit('scripts/borough_rows.gd',[('mat.set_shader_parameter("surface_data",','mat.set_shader_parameter("sky_access",preload("res://assets/borough/SkyAccess.res"))\n\t\tmat.set_shader_parameter("surface_data",'),('mesh.material_override=intact.get(key,finishes[key])','''mesh.material_override=intact.get(key,finishes[key])
		if id.begins_with("Row") and pair[0] in ["Stock","Trim"]:
			mesh.set_instance_shader_parameter("sky_chart",int(id.right(1)))''')])
edit('scripts/borough_apex.gd',[('m.shader=finish_shaders[id]','m.shader=finish_shaders[id]\n\tm.set_shader_parameter("sky_access",preload("res://assets/borough/SkyAccess.res"))')])
edit('scripts/borough_apex.gdshader',[
('varying vec3 building;',facade+'varying vec3 building;'),
('    AO=maps.r;', '''    float corner=clamp(atan(building.x,max(.001,building.z)),-1.04719755,1.04719755);
    float unroll=corner*2.12+dot(building.xz,vec2(cos(corner),-sin(corner)));
    float forward=dot(building.xz,vec2(sin(corner),cos(corner)))-2.12;
    vec2 atlas=vec2(384.+16.*unroll,384.+16.*(y-3.));
    float vis=sky_factor(atlas,y,float(surface_id!=3 && abs(forward)<.72 && abs(unroll)<23.85));
    AO=maps.r*vis;
    paint*=.66+.34*vis;'''),
('vec2 rear=w+vec2(local_view.x*.27,local_view.y*.24);','''vec2 rear=w+vec2(local_view.x*.27,local_view.y*.24);
        float a=clamp(atan(building.x,max(.001,building.z)),-1.04719755,1.04719755);
        vec3 eye=vec3(dot(local_view.xz,vec2(cos(a),-sin(a))),local_view.y,dot(local_view.xz,vec2(sin(a),cos(a))));
        vec3 room_hit=window_ray(w,eye,seed);
        rear=mix(rear,room_hit.xy,district_fx.w*.69);'''),
('dark*=.42+.58*bevel;', '''light*=mix(1.,room_hit.z,district_fx.w);
        dark*=.42+.58*bevel;'''),
(' ALBEDO=mix(diffuse_finish', ''' if(facade){
    diffuse_finish*=street_sky((MODEL_MATRIX*vec4(building,1.)).xyz,mottled.r);
    if(tiled)ROUGHNESS=stable_roughness(ROUGHNESS,NORMAL_MAP.xy);
 }
 ALBEDO=mix(diffuse_finish''')])
edit('scripts/borough_rows.gdshader',[
('varying vec3 p;',facade+'instance uniform int sky_chart=-1;\nvarying vec3 p;'),
('    AO=maps.r;', '''    float vis=1.;
    if(kind<2 && sky_chart>=0){
        vec2 atlas=vec2(float(sky_chart%4),float(sky_chart/4))*192.+vec2(96.+16.*p.x,16.*(p.y-3.));
        vis=sky_factor(atlas,p.y,float(abs(p.z)<.72));
    }
    AO=maps.r*vis;
    base*=.66+.34*vis;'''),
('vec2 back=uv-eye.xy*vec2(.157,-.116);','''vec3 room_hit=window_ray(uv,eye,key);
        vec2 back=mix(uv-eye.xy*vec2(.157,-.116),room_hit.xy,district_fx.w*.27);'''),
('float silhouette=smoothstep(.746,.753,back.y','float silhouette=smoothstep(.746,.753,mix(back.y,room_hit.y,district_fx.w*.53)'),
('        float smear=smoothstep','        room*=mix(1.,room_hit.z,district_fx.w*(1.-.77*cloth));\n        float smear=smoothstep'),
(' ALBEDO=facade ?', ''' if(kind<=2)ROUGHNESS=stable_roughness(ROUGHNESS,NORMAL_MAP.xy);
 if(facade)base*=street_sky((MODEL_MATRIX*vec4(p,1.)).xyz,scale.r);
 ALBEDO=facade ?''')])
for name in ["borough_apex","borough_rows"]:
    file=Path("scripts")/(name+".gdshader")
    s=file.read_text().replace("void fragment(){","void fragment(){\n vec2 filter_normal=vec2(.5);").replace("NORMAL_MAP=vec3(surface_sample.rg,1.);","filter_normal=surface_sample.rg;\n    NORMAL_MAP=vec3(surface_sample.rg,1.);").replace("stable_roughness(ROUGHNESS,NORMAL_MAP.xy)","stable_roughness(ROUGHNESS,filter_normal)")
    file.write_bytes(s.encode())
edit('scripts/fork_road.gdshader',[('varying float wp_y;',common+'varying float wp_y;'),(' ALBEDO=color;',' ALBEDO=color*street_sky(vec3(wp.x,wp_y,wp.y),.64*noise.r+.36*patch.b);')])
for name in ['after_smoke','rear_vapour','cloud']:
    edit('scripts/'+name+'.gdshader',[('void vertex(){','''uniform sampler2D district_depth:hint_depth_texture,filter_nearest,repeat_disable;
global uniform vec4 district_fx;
void vertex(){'''),('void light(){','void light(){'),('\n}\nvoid light(){','''
	if(district_fx.w>.5){
		float raw=textureLod(district_depth,SCREEN_UV,0.).r;
		vec4 scene=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,raw,1.);
		ALPHA*=smoothstep(0.,.33,VERTEX.z-scene.z/max(scene.w,.00001));
	}
}
void light(){''')])
edit('scripts/fork.gd',[('street_daylight.build(self)','street_daylight.build(self)'),('if "street_review" in','preload("res://scripts/district_visuals.gd").new().setup(self)\n\tif "street_review" in')])
edit('scripts/roadbed.gd',[('var visible_tile:=MeshInstance3D.new()','var visible_tile:=MeshInstance3D.new()\n\t\tif fork_layout:visible_tile.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC'),('var events:=0','signal surface_changed(center:Vector3)\nvar events:=0'),('last_ms=(Time.get_ticks_usec()-start)*.001','if last_blocks>0:surface_changed.emit(p)\n\tlast_ms=(Time.get_ticks_usec()-start)*.001')])
