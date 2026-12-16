from pathlib import Path
import shutil
backup=Path('_qa/p23_backup')
backup.mkdir(exist_ok=True)
def edit(name, changes):
    file=Path('scripts')/name
    original=backup/name
    if not original.exists():shutil.copyfile(file,original)
    s=original.read_text(encoding='utf8')
    for key,val in changes:
        assert s.count(key)==1,key
        s=s.replace(key,val)
    file.write_bytes(s.encode('utf8'))
edit('fork.gd',[('street_daylight.build(self)','street_daylight.build(self)\n\tpreload("res://scripts/escape_marks.gd").new().setup(self)')])
edit('borough_apex.gd',[('var facade_ids=[]','signal bay_removed(slot:int)\nvar facade_ids=[]'),('mask|=1<<slot','mask|=1<<slot\n\t\tbay_removed.emit(slot)')])
edit('fork_road.gdshader',[('uniform vec3 half_width;', '''uniform vec3 half_width;
uniform sampler2D escape_layer:filter_linear_mipmap,repeat_disable;
uniform bool escape_enabled=false;
uniform vec2 escape_center;
uniform float escape_yaw;
varying vec2 escape_uv;'''),('wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }','''wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
 float co=cos(escape_yaw),si=sin(escape_yaw);
 escape_uv=(mat2(vec2(co,si),vec2(-si,co))*(wp-escape_center)+vec2(10.,4.))/24.;
}'''),(' float spec=.28+.08*wet+.047*pool;', ' float spec=.28+.08*wet+.047*pool;\n'+Path('_qa/p23_layer.txt').read_text().rstrip())])
