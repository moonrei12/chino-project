shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tar:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
// Linear XY normal and roughness. Rebuild with tools/p53_asphalt.gd after source edits.
uniform sampler2D road_surface:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D slab:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 half_width;
uniform sampler2D escape_layer:filter_linear_mipmap,repeat_disable;
uniform bool escape_enabled=false;
uniform vec2 escape_center;
uniform float escape_yaw;
varying vec2 escape_uv;
uniform sampler2D weather:filter_linear_mipmap,repeat_enable;
uniform sampler2D fracture:filter_linear_mipmap,repeat_enable;
#include "res://scripts/district.gdshaderinc"
varying float wp_y;
varying vec2 wp;
void vertex(){ wp_y=(MODEL_MATRIX*vec4(VERTEX,1.)).y; wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
 float co=cos(escape_yaw),si=sin(escape_yaw);
 escape_uv=(mat2(vec2(co,si),vec2(-si,co))*(wp-escape_center)+vec2(10.,4.))/24.;
}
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
 vec3 noise=texture(weather,wp*.043).rgb;
 vec3 grit=texture(weather,wp*.47).rgb;
 float damp=noise.r+.25*(grit.r-.5)+.11*(grit.b-.5);
 float verge=1.-smoothstep(.0,1.36,abs(edge-.37));
 // Runoff settles at the channel and in worn wheel ruts. Leave the aggregate visible on raised areas.
 vec3 patch=texture(weather,wp*.138+noise.rb*.032).rgb;
 float channel=1.-smoothstep(.19,.81,abs(edge-.51));
 float water=damp*.51+.32*patch.r+.17*noise.b+.14*channel+.044*verge;
 float wet=smoothstep(.393,.747,water);
 float pool=smoothstep(.65,.747,water+.021*(grit.r-.5))*smoothstep(.065,.25,edge);
 // The original 48 mm transition still evaluates both finishes.
 // Gradients and fwidth-based lines must be computed before divergent branches.
 vec2 dx=dFdx(wp),dz=dFdy(wp);
 vec3 color=vec3(0.);
 vec3 rock=vec3(0.);
 float dash=band(road.x,.058)*band(mod(d,4.)-2.,.76)*smoothstep(10.,11.,dist);
 float crossline=band(mod(road.x+.27,.54)-.27,.104)*max(band(d-12.4,.09),band(d-14.95,.09));
 float white=max(dash,crossline)*smoothstep(.27,.46,edge);
 float red=max(band(edge-.16,.047),band(edge-.34,.047));
 if(edge>-.024){
    rock=textureGrad(tar,uv,dx*.176,dz*.176).rgb;
    float fine=textureGrad(tar,wp*.61,dx*.61,dz*.61).g;
    float wear=smoothstep(.29,.59,grit.b+.39*grit.r);
    float track=abs(road.x)-2.76;
    float wheel=abs(abs(track+.067*sin(d*.34))-.81);
    // Abrasion is intermittent. No continuous painted stripes along the lane.
    float trace=smoothstep(.42,.73,patch.r*.44+noise.b*.27+grit.r*.29);
    float smudge=(1.-smoothstep(.0,.245,wheel))*smoothstep(4.,11.,dist)*trace*.46;
    float arc=abs(length(vec2(q.x-10.4,q.y-6.7))-7.52);
    float brake=(1.-smoothstep(.044,.145,abs(arc-.77)))*smoothstep(-8.,-1.,q.y)*(1.-smoothstep(4.9,6.7,q.y))*smoothstep(.1,1.2,edge)*(1.-smoothstep(8.,9.5,q.x));
    smudge+=brake*(.54+.62*grit.r)*(.44+.67*trace);
    color=rock*vec3(.60,.637,.713)*max(.16,1.09+.40*(grit.b-.5)-.26*wet-.18*smudge-.174*verge-.24*pool+.26*(fine-.42));
    float dry=clamp(rock.g*6.,.12,1.);
    color=mix(color,vec3(.46,.027,.018),red*wear*(.28+.27*dry));
    color=mix(color,vec3(.75,.73,.63),white*wear*(.47+.24*dry));
 }
 vec2 slab_uv=vec2(road.x/.83+mod(floor(road.y/.58),2.)*.5,road.y/.58);
 vec2 slab_dx=dFdx(slab_uv)*.2125,slab_dy=dFdy(slab_uv)*.2125;
 float edging_gap=band(mod(road.y,.846)-.423,.009);
 float curb=band(edge+.125,.11);
 float curb_joint=band(edge+.24,.018);
 if(edge<.024){
    vec2 gap=abs(fract(slab_uv)-.5);
    float seams=smoothstep(.474,.503,max(gap.x,gap.y)+.013*(grit.r-.5));
    // Albedo already contains a four by four grid. Sample only the stone inside each tile.
    vec2 slab_id=floor(slab_uv);
    vec2 pick=mod(slab_id+2.*slab_id.yx,4.);
    vec2 slab_tex=(pick+.075+.85*fract(slab_uv))*.25;
    vec3 walkway=textureGrad(slab,slab_tex,slab_dx,slab_dy).rgb*vec3(.65,.578,.51);
    float paving=fract(sin(dot(floor(slab_uv),vec2(14.292,7.257)))*207.43);
    walkway*=mix(vec3(.87,.884,.91),vec3(1.04,1.,.956),paving);
    walkway*=.947+.066*paving+.15*noise.r-.32*seams-.22*wet+.23*(grit.b-.5);
    vec3 edging=vec3(.217,.188,.153)*(.68+.48*grit.b-.33*wet);
    float tactile=(1.-smoothstep(.64,.68,abs(d-13.63)))*(1.-smoothstep(.53,.56,abs(edge+.86)));
    vec2 stud=fract(vec2(edge,d)*14.)-.5;
    float dome=1.-smoothstep(.16,.27,length(stud));
    walkway=mix(walkway,vec3(.365,.196,.104)*(.72+.34*grit.r-.24*seams+.31*dome-.14*wet),tactile*.79);
    edging*=1.-.44*edging_gap;
    walkway=mix(walkway,edging,curb);
    walkway*=1.-.59*curb_joint;
    color=mix(color,walkway,1.-smoothstep(-.024,.024,edge));
 }
 color*=1.-.52*band(edge-.036,.04);
 vec2 hatch=vec2(road.x-1.65,mod(d+.5,17.)-8.5);
 float box=max(abs(hatch.x)-.31,abs(hatch.y)-.398);
 float rim=1.-smoothstep(-.01,.014,box);
 color=mix(color,vec3(.054,.043,.035)*(.71+grit.b)*(.80+.175*cos(hatch.x*116.)*sin(hatch.y*111.)-.75*band(box+.042,.013)),rim);
 #ifndef FLAT_TERRAIN
 float scar=1.-COLOR.r;
 #endif
 vec3 surface_sample=texture(road_surface,uv).rgb;
 float wet_rough=mix(.79,.435,wet*mix(.64,1.,step(.01,edge)))+.065*surface_sample.b;
 wet_rough=mix(wet_rough,.221+.09*grit.b,pool);
 wet_rough=mix(wet_rough,.45-.22*wet,rim);
 vec2 micro=(surface_sample.rg-.5)*(.24-.13*wet)*(1.-.89*pool);
 float broken=0.;
 float shadow=1.;
 float spec=.28+.08*wet+.047*pool;
 // A single local projection for old fixed deposits. RGBA is linear data,
 // independent tyre rubber, rain film, dried/fresh transfer and edge grime.
 vec2 location=escape_uv;
 vec2 du=dFdx(location),dv=dFdy(location);
 if(escape_enabled && all(lessThan(abs(location-.5),vec2(.5)))){
    vec4 mark=textureGrad(escape_layer,location,du,dv);
    #ifndef FLAT_TERRAIN
    mark*=1.-smoothstep(.003,.09,scar);
    if(COLOR.g<.5) mark=vec4(0.);
    #endif
    float road_only=smoothstep(.02,.21,edge);
    float rubber=mark.r*road_only;
    float water=mark.g*road_only;
    float transfer=mark.b;
    float fresh=smoothstep(.74,.995,transfer);
    float grit_mask=mark.a;
    color*=mix(vec3(1.),vec3(.48,.394,.316),grit_mask);
    color*=1.-.76*rubber;
    color*=mix(vec3(1.),vec3(.52,.56,.61),water);
    vec3 pigment=mix(vec3(.057,.012,.008),vec3(.135,.008,.004),fresh);
    color=mix(color,pigment*(.48+.68*grit.r+.23*noise.b),min(1.,transfer*1.16)*.94);
    float coat=max(water,transfer*fresh);
    wet_rough=mix(wet_rough,.86,max(rubber,grit_mask)*.8);
    wet_rough=mix(wet_rough,.64,transfer);
    wet_rough=mix(wet_rough,.137+.105*grit.b,coat);
    spec=mix(spec,.47,coat);
    micro*=1.+grit_mask*.31-.83*coat;
    shadow*=1.-.12*grit_mask;
 }
 #ifndef FLAT_TERRAIN
 if(scar>.001){
    // All frequencies use the same world projection across adjacent edited tiles.
    vec2 cr=wp+wp_y*vec2(.31,-.54);
    vec4 crack=textureGrad(fracture,cr*.266,dx*.266,dz*.266);
    vec4 stone=textureGrad(fracture,cr*.544+vec2(.31,.57),dx*.544,dz*.544);
    vec4 sand=textureGrad(fracture,cr*1.53,dx*1.53,dz*1.53);
    float cuts=clamp(crack.g*1.36+.29*stone.g,0.,1.);
    float depth=smoothstep(.018,.30,-wp_y);
    float lip=smoothstep(-.048,.065,wp_y);
    float breakup=scar+.26*(grit.g-.5)+.39*(crack.r-.52)+.19*(sand.r-.5);
    // Interpolated wear ends on triangle edges. All material channels must
    // converge to the intact road before this branch terminates.
    float coverage=smoothstep(.025,.255,scar*(.82+.36*stone.r));
    vec3 intact=color;
    float exposed=smoothstep(.51,.84,breakup);
    float soot=smoothstep(.03,.81,scar);
    float grit_val=clamp(.92*stone.r+.51*sand.r+.25*crack.r-.34,.025,1.);
    float grain_val=.23+.75*grit_val+1.73*grit_val*grit_val;
    vec3 sub=mix(vec3(.075,.071,.064),vec3(.037,.034,.031),depth);
    sub*=grain_val*(.78+.41*grit.r+.28*(noise.g-.5));
    vec3 asphalt=mix(rock*vec3(.49,.50,.525),vec3(.065,.063,.061),.15)*(.43+1.11*stone.r);
    color=mix(color,asphalt,smoothstep(.12,.83,breakup));
    color=mix(color,sub,exposed*(1.-lip*.85));
    color*=1.-cuts*.91*soot*(1.-depth*.92);
    shadow=1.-.36*depth-.29*cuts*soot-.17*soot*(1.-grit_val);
    color=mix(intact,color,coverage);
    shadow=mix(1.,shadow,coverage);
    broken=coverage*smoothstep(.04,.52,scar);
    if(COLOR.g<.5){
       // Angular fragments. The exposed sides are lighter than the asphalt skin.
       bool cap=COLOR.g<.12;
       color=(cap?vec3(.042,.042,.046):vec3(.103,.095,.082))*(.53+COLOR.b*.91)*(.20+1.18*sand.r+.43*stone.r);
       shadow=cap?.94:.74;
       broken=1.;
    }
    spec=mix(spec,.075,broken);
    micro=mix(micro,(stone.ba-.5)*1.39+(sand.ba-.5)*.94+(crack.ba-.5)*.48,broken);
 }
 #endif
 ALBEDO=color*street_sky(vec3(wp.x,wp_y,wp.y),.64*noise.r+.36*patch.b);
 AO=clamp(shadow,.2,1.);
 AO_LIGHT_AFFECT=.54;
 SPECULAR=spec;
 ROUGHNESS=mix(wet_rough,.975,broken);
 NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(micro.x,0.,micro.y));
}
