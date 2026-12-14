shader_type spatial;
render_mode cull_disabled;
uniform sampler2D stone:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bump_map:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D orm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D weather:filter_linear_mipmap,repeat_enable;
uniform bool tiled=false;
uniform int surface_id=0;
uniform float rough=.67;
uniform float metal=0.;
uniform float glow=0.;
uniform float relief=.65;
uniform int breached=0;
varying vec3 building;
void vertex(){building=VERTEX;}
void fragment(){
 float y=building.y;
 float s=abs(building.x)*.5-building.z*.8660254;
 if (breached!=0 && y<3.48){
    int bay=s<=.012 ? 0 : (building.x<0.?1:9)+int(clamp(floor(s/2.7),0.,7.));
    if ((breached & (1 << bay))!=0) discard;
 }
 if(!FRONT_FACING) NORMAL=-NORMAL;
 vec3 paint=COLOR.rgb;
 vec2 coord=vec2(building.x-.34*building.z,y+building.z*.15);
 vec3 mottled=texture(weather,coord*.191).rgb;
 vec3 grain=texture(weather,coord*.55+building.xz*.074).rgb;
 float drip=mottled.g*.73+grain.g*.27;
 float grime=(.57-mottled.r)*.47+(.56-grain.b)*.48+(.52-drip)*.46;
 float roofline=1.-smoothstep(.0,.56,abs(y-8.09));
 float sill=1.-smoothstep(.0,.26,abs(y-4.4));
 float base=1.-smoothstep(.0,.94,y);
 METALLIC=metal;
 ROUGHNESS=clamp(rough+grain.b*.105-.05,.08,1.);
 float dirt=1.-.34*base-.12*sill-.28*roofline;
 float damp=smoothstep(.49,.87,drip+(.5-mottled.r)*.5);
 if(tiled){
    vec3 maps=texture(orm,UV).rgb;
    vec3 diffuse=texture(stone,UV).rgb;
    float grey=dot(diffuse,vec3(.25,.57,.18));
    paint*=mix(diffuse,vec3(grey),.12);
    ROUGHNESS=clamp(maps.g-.14*damp+.065*(grain.b-.5),.22,1.);
    AO=maps.r;
    AO_LIGHT_AFFECT=.6;
    NORMAL_MAP=texture(bump_map,UV).rgb;
    NORMAL_MAP_DEPTH=relief;
    if(surface_id==1){
        paint*=vec3(.8,.765,.73)*(1.-.21*damp);
        dirt*=clamp(.88+grime*1.05,.38,1.23);
    }else if(surface_id==2){
        paint*=vec3(.68,.665,.64);
        dirt*=clamp(.88+grime*.85,.45,1.24);
    }else{
        paint*=vec3(.67,.67,.73);
        dirt=clamp(.82+grime*.98,.38,1.3);
        ROUGHNESS=mix(.63,.27,damp);
    }
 }else if(surface_id==4){
    // Window recess, dark interior and reflected overcast sky.
    vec3 dir=reflect(-VIEW,NORMAL);
    vec3 rw=mat3(INV_VIEW_MATRIX)*dir;
    vec3 sky=texture(weather,rw.xz*.44+building.xy*.032).rgb;
    float gloss=smoothstep(-.64,.28,rw.y+sky.r*.39+grain.b*.11);
    paint*=vec3(.3,.32,.34);
    EMISSION=vec3(.085,.104,.129)*gloss*(.42+sky.r*.64)+vec3(.019,.012,.006)*grain.r;
    ROUGHNESS=.17+.18*drip;
    SPECULAR=.32;
 }else{
    dirt*=clamp(.91+grime*.56,.54,1.11);
 }
 if(surface_id!=4) EMISSION=paint*glow;
 ALBEDO=paint*dirt;
}