from pathlib import Path
import shutil
bak=Path('_qa/p21_backup')
bak.mkdir(exist_ok=True)
output={}
def change(name,*pairs):
    file=Path('scripts')/name
    src=file.read_text(encoding='utf8')
    for a,b in pairs:
        assert src.count(a)==1,(name,a,src.count(a))
        src=src.replace(a,b)
    assert not (bak/name).exists()
    output[file]=src
change('fork.gd',('var street_daylight=', 'var night_street=preload("res://scripts/borough_night.gd").new()\nvar street_daylight='),
('street_daylight.build(self)','night_street.build(self)\n\tstreet_daylight.build(self)'),
('a,s==14.)','a,s==14.,false,-side)'),
('APPROACH,s==14.)','APPROACH,s==14.,false,-side)'),
('is_signal=false,short=false','is_signal=false,short=false,road_side:float=0.'),
('kit.cyl(plaza,p+Vector3.UP*(h+.09)', 'night_street.post(self,p,point(road_side,0.,deg))\n\t\tkit.cyl(plaza,p+Vector3.UP*(h+.09)'))
change('street_daylight.gd',('121c31','262b30'),('354764','484846'),('161623','211e1c'),('1.06 if night','1.025 if night'),('.47 if night','.43 if night'),('.54 if night','.65 if night'),('9badd2','b2b6b7'),('a2c0ff','c6d3df'),('.235 if night','.248 if night'),('.00068 if night','.00104 if night'),('cac6c2','bbb6aa'),('environment.glow_bloom=.018 if night','environment.glow_intensity=.236 if night else .315\n\tg.night_street.apply(night)\n\tenvironment.glow_bloom=.007 if night'))
change('row_frontage.gd',('lamp.set_meta("window_bits",bits)','lamp.set_meta("window_bits",bits)\n\t\tlamp.set_meta("room_tint",(level*4+k+plan)%4)'),
('plan|=1<<(level*4+k)','plan|=1<<(level*4+k)'),
('lamp.set_meta("room_tint",(level*4+k+plan)%4)','lamp.set_meta("room_tint",(level+k+variant)%4)'),('detail.set_instance_shader_parameter("rooms",float(plan))','detail.set_instance_shader_parameter("rooms",float(plan))\n\tdetail.set_instance_shader_parameter("room_tint",variant%4)'))
change('borough_rows.gdshader',('instance uniform float rooms=0.;','instance uniform float rooms=0.;\ninstance uniform int room_tint=0;\nuniform float night_mix=0.;'),
('room+=warm*vec3(.51,.198,.059)*','''// Same floor, sash and module key as the matching point light.
        int lamp_id=(address/4+address%4+room_tint)%4;
        vec3 bulb=lamp_id==0 ? vec3(.315,.203,.114) : (lamp_id==1 ? vec3(.245,.195,.14) : (lamp_id==2 ? vec3(.15,.164,.158) : vec3(.312,.224,.14)));
        room+=warm*mix(vec3(.51,.198,.059),bulb,night_mix)*'''),
('EMISSION=base*2.85;', 'EMISSION=mix(base*2.85,mix(base,vec3(dot(base,vec3(.213,.715,.072))),.48)*1.94,night_mix);'),
('EMISSION=vec3(.39,.21,.065)*foil;', 'EMISSION=mix(vec3(.39,.21,.065),vec3(.152,.11,.066),night_mix)*foil;'),
('float key=fract(sin(floor(p.x','mirror*=mix(vec3(1.),vec3(.52,.49,.46),night_mix);\n    float key=fract(sin(floor(p.x'))
change('borough_apex.gdshader',('uniform float glow=0.;','uniform float glow=0.;\nuniform float night_mix=0.;'),
('EMISSION=(reflected*','reflected*=mix(vec3(1.),vec3(.40,.368,.32),night_mix);\n    light*=mix(vec3(1.),vec3(.81,1.02,1.42),night_mix);\n    EMISSION=(reflected*'),
('EMISSION=paint*(.12+', 'EMISSION=paint*(1.-.67*night_mix)*(.12+'),
('EMISSION=paint*vec3(1.,.741,.455)*','EMISSION=paint*mix(vec3(1.,.741,.455),vec3(.57,.475,.354),night_mix)*'),
('EMISSION=vec3(.20,.214,.23)*','EMISSION=mix(vec3(.20,.214,.23),vec3(.062,.064,.065),night_mix)*'),
('if(surface_id<4) EMISSION=paint*glow;', '''if(surface_id<4) EMISSION=paint*glow;
 if(surface_id==0 && glow>0. && night_mix>0.){
    int shop=s<=.012 ? 0 : (building.x<0.?1:9)+int(clamp(floor(s/2.7),0.,7.));
    float value=dot(paint,vec3(.213,.715,.072));
    vec3 hue=shop%4==0 ? vec3(1.,.75,.50) : (shop%4==1 ? vec3(1.,.83,.66) : (shop%4==2 ? vec3(1.,.82,.58) : vec3(1.,.67,.41)));
    EMISSION=glow>1. ? mix(paint,vec3(value)*hue,.72)*2.65 : paint*.27;
 }'''))
change('shop_glaze.gdshader',('shader_type spatial;', 'shader_type spatial;\nuniform float night_mix=0.;'),('EMISSION=vec3(.085,.112,.14)*','EMISSION=mix(vec3(.085,.112,.14),vec3(.033,.035,.036),night_mix)*'))
for file,src in output.items():
    shutil.copyfile(file,bak/file.name)
    file.write_bytes(src.encode('utf8'))
