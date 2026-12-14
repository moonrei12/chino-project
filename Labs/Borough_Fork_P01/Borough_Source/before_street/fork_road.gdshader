shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tar:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D road_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D road_orm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D slab:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 half_width;
uniform sampler2D weather:filter_linear_mipmap,repeat_enable;
varying vec2 wp;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
vec2 local(vec2 p,float deg){
 float a=radians(deg);
 return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p;
}
float band(float v,float w){return 1.-smoothstep(w,w+max(.02,fwidth(v)*.66),abs(v));}
void fragment(){
 vec2 q=local(wp,38.5), l=local(wp,62.5), r=local(wp,2.5);
 float a=min(half_width.x-abs(q.x),q.y+1.8);
 float b=min(half_width.y-abs(l.x),1.8-l.y);
 float c=min(half_width.z-abs(r.x),1.8-r.y);
 vec3 w=half_width;
 vec2 tip=local(wp,32.5)-vec2((w.y-w.z)/sqrt(3.),-w.y-w.z-8.6);
 float inner=tip.y>.57735027*abs(tip.x)?length(tip)-4.3:max(w.y-l.x,w.z+r.x);
 float edge=min(min(max(w.x+q.x,w.y+l.x),max(w.x-q.x,w.z-r.x)),inner);
 vec2 road=a>=max(b,c)?q:(b>=c?l:r);
 float d=abs(road.y);
 float dist=length(q);
 vec2 uv=wp*.176;
 vec3 rock=texture(tar,uv).rgb;
 float fine=texture(tar,wp*.61).g;
 vec3 noise=texture(weather,wp*.043).rgb;
 vec3 grit=texture(weather,wp*.47).rgb;
 float damp=noise.r+.25*(grit.r-.5)+.11*(grit.b-.5);
 float verge=1.-smoothstep(.0,1.36,abs(edge-.37));
 float wet=smoothstep(.575,.81,damp+.28*verge);
 float wear=smoothstep(.29,.59,grit.b+.39*grit.r);
 float track=abs(road.x)-2.76;
 float smudge=(1.-smoothstep(.035,.195,abs(abs(track)-.81)))*smoothstep(4.,11.,dist);
 vec3 color=rock*vec3(.68,.7,.765)*(.95+.30*(grit.b-.5)-.29*wet-.20*smudge-.23*verge);
 float dry=clamp(rock.g*6.,.12,1.);
 float dash=band(road.x,.058)*band(mod(d,4.)-2.,.76)*smoothstep(10.,11.,dist);
 float crossline=band(mod(road.x+.27,.54)-.27,.104)*max(band(d-12.4,.09),band(d-14.95,.09));
 float white=max(dash,crossline)*smoothstep(.27,.46,edge);
 float red=max(band(edge-.16,.047),band(edge-.34,.047));
 color=mix(color,vec3(.46,.027,.018),red*wear*(.28+.27*dry));
 color=mix(color,vec3(.75,.73,.63),white*wear*(.47+.24*dry));
 vec2 slab_uv=vec2(q.x/.83+mod(floor(q.y/.58),2.)*.5,q.y/.58);
 vec2 gap=abs(fract(slab_uv)-.5);
 float seams=smoothstep(.472,.498,max(gap.x,gap.y));
 vec3 walkway=texture(slab,q*.212).rgb*vec3(.65,.578,.51);
 float paving=texture(weather,(floor(slab_uv)+.5)/43.).r;
 walkway*=.7+.48*paving+.15*noise.g-.46*seams-.27*wet+.23*(grit.b-.5);
 vec3 edging=vec3(.217,.188,.153)*(.68+.48*grit.b-.33*wet);
 walkway=mix(walkway,edging,band(edge+.125,.11));
 walkway*=1.-.59*band(edge+.24,.018);
 color=mix(color,walkway,1.-smoothstep(-.024,.024,edge));
 color*=1.-.52*band(edge-.036,.04);
 vec2 hatch=vec2(road.x-1.65,mod(d+.5,17.)-8.5);
 float box=max(abs(hatch.x)-.31,abs(hatch.y)-.398);
 float rim=1.-smoothstep(-.01,.014,box);
 color=mix(color,vec3(.054,.043,.035)*(.71+grit.b)*(.80+.175*cos(hatch.x*116.)*sin(hatch.y*111.)-.75*band(box+.042,.013)),rim);
 float scar=1.-COLOR.r;
 ALBEDO=mix(color,vec3(.051,.035,.026)*(.6+2.3*fine),scar);
 ROUGHNESS=mix(.823,.198,wet*mix(.6,1.,step(.01,edge)))+.039*texture(road_orm,uv).g;
 NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(texture(road_normal,uv).r-.5,0.,texture(road_normal,uv).g-.5)*(.21-.12*wet));
}