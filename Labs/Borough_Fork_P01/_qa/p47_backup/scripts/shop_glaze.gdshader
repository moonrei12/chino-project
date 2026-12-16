shader_type spatial;
uniform float night_mix=0.;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D weather:filter_linear,repeat_enable;
instance uniform vec4 shop_layout;
instance uniform vec4 shop_state;
instance uniform float split_panes;
instance uniform vec3 shop_power;
varying vec3 p;
void vertex(){p=VERTEX;}
#include "res://scripts/surface_wear.gdshaderinc"
void fragment(){
 int bit=1<<(1+int(clamp(floor((p.x*shop_layout.x+shop_layout.y)*shop_layout.z),0.,shop_layout.z-1.)));
 if((int(shop_state.x)&bit)!=0)discard;
 vec3 streak=texture(weather,p.xy*vec2(1.63,.37)).rgb;
 float dirt=smoothstep(.48,.89,streak.r*.53+streak.g*.47);
 float rim=1.-smoothstep(.0,.09,min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)));
 vec3 look=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
 float sky=smoothstep(.06,.45,look.y+.14*(streak.b-.5));
 float crossbar=smoothstep(.4,.45,abs(fract(atan(look.z,look.x)*4.1)-.5));
 float seam=0.;
 if(((int(shop_state.y)|int(shop_state.z))&bit)!=0){
    vec2 q=UV-vec2(.46+.13*sin(p.x*2.),.54);
    float theta=atan(q.y,q.x);
    float spokes=abs(sin(theta*6.+1.2*sin(3.*theta)+.25*streak.r));
    float r=length(q)+.057*streak.g+.11*sin(theta*8.);
    bool broken=(int(shop_state.z)&bit)!=0;
    if(broken && r<.487+.076*spokes)discard;
    seam=(1.-smoothstep(.02,.087,spokes))*.7;
    if(broken)seam+=1.-smoothstep(.0,.013,r-.487-.076*spokes);
 }
 ALBEDO=vec3(.044,.067,.071);
 EMISSION=mix(vec3(.085,.112,.14),vec3(.033,.035,.036),night_mix)*(.5+.58*sky-.31*crossbar)+vec3(.24)*seam;
 ALPHA=clamp(.13+.14*sky+.23*dirt+.11*rim+.58*seam,.08,.87);
 ROUGHNESS=.175+.32*dirt;
 SPECULAR=.27;
 if(worn_patch(p,ALBEDO,ROUGHNESS,METALLIC,NORMAL,mat3(VIEW_MATRIX*MODEL_MATRIX)))discard;
 if(chip_a.w>0.) ALPHA=max(ALPHA,smoothstep(.14,.54,ALBEDO.b)*.94);
}