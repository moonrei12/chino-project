shader_type spatial;
render_mode cull_disabled;
uniform sampler2D stone:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
// Linear RGBA8: tangent normal XY, AO and roughness. Godot reconstructs Z.
uniform sampler2D surface_data:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D weather:filter_linear_mipmap,repeat_enable;
instance uniform int weather_zone=0;
instance uniform ivec2 failed_bulbs=ivec2(0);
instance uniform int dim_displays=0;
instance uniform ivec2 stock_loss=ivec2(0);
instance uniform int dark_rooms=0;
uniform sampler2D roof_age:filter_linear_mipmap_anisotropic,repeat_disable;
#ifdef APEX_SURFACE
const int surface_id=APEX_SURFACE;
const bool tiled=surface_id>=1 && surface_id<=3;
#else
uniform bool tiled=false;
uniform int surface_id=0;
#endif
uniform float rough=.67;
uniform float metal=0.;
uniform float glow=0.;
uniform float night_mix=0.;
uniform float relief=.65;
uniform int breached=0;
uniform int upper_broken=0;
uniform int upper_cracks=0;
uniform int cracked=0;
uniform int missing_glass=0;
#include "res://scripts/district.gdshaderinc"
#include "res://scripts/facade_sky.gdshaderinc"
varying vec3 building;
// Building diffuse contrast in linear light. Keep each material's RGB ratios.
const float FACADE_CONTRAST = 0.85;
vec3 facade_diffuse(vec3 albedo) {
    float y = dot(albedo, vec3(.2126,.7152,.0722));
    float target = mix(.14, y, FACADE_CONTRAST);
    return albedo * (target / max(y, .001));
}
void vertex(){building=VERTEX;}
#ifndef APEX_INTACT
#include "res://scripts/surface_wear.gdshaderinc"
#endif

void fragment(){
 vec2 filter_normal=vec2(.5);
 float y=building.y;
 float s=abs(building.x)*.5-building.z*.8660254;
 float spider=0.;
 #ifndef APEX_INTACT
 if ((stock_loss.x|stock_loss.y)!=0 && y>.749 && y<2.98){
    int shelf=s<=.012 ? 0 : (building.x<0.?1:9)+int(clamp(floor(s/2.7),0.,7.));
    int shelf_bit=1<<shelf;
    if((stock_loss.x&shelf_bit)!=0){
        float inset=2.12-(s<=.012 ? length(building.xz) : abs(building.x)*.8660254+building.z*.5);
        bool cleared=(stock_loss.y&shelf_bit)!=0;
        if(surface_id==0 && glow>0. && glow<1.)discard;
        if(surface_id==7 && inset<1.18 && (cleared || y<1.294 && inset<.54))discard;
        if(cleared && surface_id==6 && inset>.49 && inset<.56)discard;
    }
 }
 if ((breached|cracked|missing_glass)!=0 && y<3.48){
    int bay=s<=.012 ? 0 : (building.x<0.?1:9)+int(clamp(floor(s/2.7),0.,7.));
    int bit=1<<bay;
    if ((breached & bit)!=0) discard;
    if(bay!=0 && (surface_id==4 || surface_id==5)){
        vec2 q=vec2(mod(s,2.7)-1.39,y-1.62);
        float phi=atan(q.y,q.x);
        float radial=length(q);
        // Fracture masks use the original texels at every camera distance.
        float rough_edge=textureLod(weather,building.xy*1.8+building.zz*.71,0.).b;
        if((missing_glass & bit)!=0 && y>.72+.41*rough_edge && y<3.16-.29*rough_edge)discard;
        if((cracked & bit)!=0){
            float sp=abs(sin(phi*6.5+.13*sin(30.*radial)+rough_edge*.35));
            float ring=abs(sin(17.*radial+1.3*sin(phi*5.)+rough_edge*.9));
            spider=max(1.-smoothstep(.018,.092,sp),.67*(1.-smoothstep(.035,.146,ring)))*(1.-smoothstep(.32,1.24,radial));
        }
    }
 }
 // Upper panes only. The surround, sash bars, curtains and dormers stay intact.
 if(surface_id==4 && (upper_broken|upper_cracks)!=0 && y>4.69 && y<7.48){
    int slot=s<=.012 ? 0 : (building.x<0.?1:9)+int(clamp(floor(s/2.7),0.,7.));
    int flag=1<<slot;
    if (((upper_broken|upper_cracks)&flag)!=0){
        float variation=fract(sin(floor(UV.x)*12.773+float(slot))*4721.7);
        float columns=slot==0 ? (abs(building.x)<.7 ? 3. : 2.) : (building.x<0. && slot>=6 ? 2. : 3.);
        vec2 grid=vec2(fract(UV.x)*columns,UV.y*4.);
        vec2 drift=fract(floor(grid)*mat2(vec2(.274,.739),vec2(.687,.439))+variation);
        vec2 cell=fract(grid)-.5-(drift-.5)*.54;
        float noise=textureLod(weather,vec2(s*2.31,y*2.17),0.).r;
        float phase=variation*5.4+dot(floor(grid),vec2(5.31,3.74));
        float angle=atan(cell.y,cell.x+.0001);
        float r=length(cell);
        float damage=1.-smoothstep(.48,.95,abs(y-5.72));
        float edge=.52+.053*sin(3.*angle+phase)+.30*(noise-.5);
        float hole=(.17+.95*damage)*edge*(.77+.7*drift.y);
        bool broken=(upper_broken&flag)!=0;
        if(broken && r<hole && y<6.84+.24*variation)discard;
        float streaks=abs(sin(angle*4.5+phase+.54*sin(r*11.)+noise*.7));
        float branch=1.-smoothstep(.018,.137,streaks);
        float rim=broken ? 1.-smoothstep(.0,.043,abs(r-hole)) : 0.;
        spider=max(branch*.72,rim)*damage*(broken ? .91 : .53);
    }
 }
 #endif
 #ifdef APEX_TRANSPARENT
 ALPHA=.16+.10*pow(1.-abs(dot(NORMAL,VIEW)),2.)+.80*spider;
 #endif
 if(!FRONT_FACING) NORMAL=-NORMAL;
 vec3 paint=COLOR.rgb;
 // Keep weathering isotropic on horizontal surfaces as well as walls.
 vec3 face=mat3(INV_VIEW_MATRIX)*NORMAL;
 vec2 coord=abs(face.y)>.68 ? building.xz : vec2(building.x-.76*building.z,y+building.z*.15);
 vec3 mottled=texture(weather,coord*.191).rgb;
 vec3 grain=texture(weather,coord*.55+building.xz*.074).rgb;
 mottled.g=.62*mottled.r+.38*mottled.b;
 grain.g=.55*grain.r+.45*grain.b;
 float drip=mottled.g*.73+grain.g*.27;
 float grime=.023+(.57-mottled.r)*.27+(.56-grain.b)*.35+(.52-drip)*.22;
 float roofline=1.-smoothstep(.0,.56,abs(y-8.09));
 float sill=1.-smoothstep(.0,.26,abs(y-4.4));
 float base=1.-smoothstep(.0,.94,y);
 METALLIC=metal;
 ROUGHNESS=clamp(rough+grain.b*.105-.05,.08,1.);
 float dirt=1.-.34*base-.12*sill-.28*roofline;
 vec3 streak=texture(weather,coord*.317+.093*(mottled.rb-.5)).rgb;
 streak.g=streak.r*.61+streak.b*.39;
 float rain=smoothstep(.49,.79,.61*streak.g+.22*grain.r+.17*mottled.b);
 float ledges=(1.-smoothstep(.01,.72,abs(y-4.73)))+(1.-smoothstep(.03,.87,abs(y-7.72)));
 if(surface_id==1){
    dirt*=1.-.22*rain-.23*ledges*(.23+rain);
    paint*=mix(vec3(1.),vec3(.92,.84,.71),rain*.62);
 }else if(surface_id==2){
    dirt*=1.-.39*rain-.16*ledges;
    paint*=mix(vec3(.90,.91,.96),vec3(1.16,1.,.87),smoothstep(.31,.69,streak.r));
 }else if(surface_id==3){
    dirt*=1.-.24*rain;
    paint*=mix(vec3(.85,.9,.98),vec3(1.1,1.01,.98),mottled.r);
 }
 float damp=smoothstep(.49,.87,drip+(.5-mottled.r)*.5);
 if(tiled){
    vec4 surface_sample=texture(surface_data,UV);
    vec2 maps=surface_sample.ba;
    vec3 diffuse=texture(stone,UV).rgb;
    float grey=dot(diffuse,vec3(.25,.57,.18));
    paint*=mix(diffuse,vec3(grey),.12);
    ROUGHNESS=clamp(maps.g-.14*damp+.065*(grain.b-.5),.22,1.);
    float corner=clamp(atan(building.x,max(.001,building.z)),-1.04719755,1.04719755);
    float unroll=corner*2.12+dot(building.xz,vec2(cos(corner),-sin(corner)));
    float forward=dot(building.xz,vec2(sin(corner),cos(corner)))-2.12;
    vec2 atlas=vec2(384.+16.*unroll,384.+16.*(y-3.));
    float vis=sky_factor(atlas,y,float(surface_id!=3 && abs(forward)<.72 && abs(unroll)<23.85));
    AO=maps.r*vis;
    paint*=.66+.34*vis;
    AO_LIGHT_AFFECT=.6;
    filter_normal=surface_sample.rg;
    NORMAL_MAP=vec3(surface_sample.rg,1.);
    NORMAL_MAP_DEPTH=relief;
    if(surface_id==1){
        vec3 wn=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
        float top=clamp(wn.y,0.,1.);
        float film=smoothstep(.31,.77,.39*grain.b+.31*mottled.r+.3*streak.g)*(.46+.54*top);
        ROUGHNESS=clamp(maps.g+.06-.49*film-.14*damp,.28,.94);
        SPECULAR=.24+.29*film;
        paint*=vec3(.8,.765,.73)*(1.-.21*damp)*(.91+.22*top+.15*wn.y);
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
    // Window-local coordinates carry one stable seed through split curved panes.
    vec3 rw=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    float key=floor(UV.x);
    float seed=fract(sin(key*27.41)*4587.72);
    vec2 w=vec2(fract(UV.x),UV.y);
    vec2 proj=vec2(atan(rw.x,rw.z)*.71,rw.y*.84);
    vec3 cloud=texture(weather,proj*.55+building.xy*.019).rgb;
    float horizon=smoothstep(-.82,.13,rw.y+.27*cloud.r-.13);
    float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    vec3 reflected=mix(vec3(.018,.016,.017),vec3(.125,.148,.184),horizon)*(.52+.6*cloud.b);
    vec2 shop=vec2(proj.x*3.8,rw.y*4.1)+vec2(seed*.21,0.);
    vec2 sash=abs(fract(shop)-.5);
    reflected*=1.-.38*smoothstep(.33,.49,max(sash.x,sash.y));
    float dark=.27+.62*seed;
    vec3 light=vec3(.0);
    if(key>=2. && y>4.35){
        vec3 local_view=transpose(mat3(MODEL_MATRIX))*mat3(INV_VIEW_MATRIX)*VIEW;
        vec2 rear=w+vec2(local_view.x*.27,local_view.y*.24);
        float a=clamp(atan(building.x,max(.001,building.z)),-1.04719755,1.04719755);
        vec3 eye=vec3(dot(local_view.xz,vec2(cos(a),-sin(a))),local_view.y,dot(local_view.xz,vec2(sin(a),cos(a))));
        vec3 room_hit=window_ray(w,eye,seed);
        rear=mix(rear,room_hit.xy,district_fx.w*.69);
        float bevel=smoothstep(.0,.13,min(min(w.x,1.-w.x),min(w.y,1.-w.y)));
        float room=smoothstep(.03,.22,min(rear.x,1.-rear.x))*(1.-smoothstep(.8,1.05,rear.y));
        float warm=smoothstep(.74,.98,seed);
        light=vec3(.145,.076,.028)*warm*room*(.52+.48*grain.r);
        light+=vec3(.045,.039,.028)*warm*exp(-42.*length(rear-vec2(.61,.47)));
        light*=mix(1.,room_hit.z,district_fx.w);
        int room_id=s<=.012 ? 0 : (building.x<0.?1:9)+int(clamp(floor(s/2.7),0.,7.));
        if((dark_rooms&(1<<room_id))!=0)light=vec3(0.);
        dark*=.42+.58*bevel;
        paint*=.18+.25*room;
    }else{
        paint*=.41;
        dark=.57;
    }
    reflected*=mix(vec3(1.),vec3(.40,.368,.32),night_mix);
    light*=mix(vec3(1.),vec3(.81,1.02,1.42),night_mix);
    EMISSION=(reflected*(.34+.77*dark+.52*fresnel)+light)*(.75+.35*grain.r);
    ROUGHNESS=.165+.24*drip;
    SPECULAR=.28;
 }else if(surface_id==6){
    // Worn lacquered brass. Rounded pulls catch narrow strips of sky.
    vec3 refl=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    float light_band=smoothstep(.42,.93,cos(refl.y*10.+refl.x*3.+.4));
    float age=smoothstep(.41,.86,mottled.g*.45+grain.r*.55);
    paint=mix(paint,vec3(.116,.088,.049),age*.52);
    ROUGHNESS=clamp(.21+age*.19+grain.b*.093,.19,.56);
    METALLIC=.78;
    EMISSION=paint*(1.-.67*night_mix)*(.12+.39*light_band+.22*max(refl.y,0.))*(1.-age*.5);
    dirt=1.-.19*rain;
 }else if(surface_id==7){
    // Shared shelf atlas. Warm pooled pendant illumination behind the glass.
    vec3 ink=texture(stone,UV).rgb;
    float pool=1.-smoothstep(.1,1.57,abs(y-1.71));
    float light=.65+.35*cos(4.654*s+1.25);
    float depth=abs(s)<=.012 ? length(building.xz) : abs(building.x)*.8660254+building.z*.5;
    float fade=.46+.54*smoothstep(.99,1.99,depth);
    float edge=abs(s)<=.012 ? 1. : .58+.42*smoothstep(.07,.34,1.35-abs(mod(s,2.7)-1.35));
    paint*=mix(ink,vec3(dot(ink,vec3(.22,.69,.09))),.146)*(.86+.21*grain.g)*fade*edge;
    dirt=1.-.13*base;
    ROUGHNESS=.46+.26*mottled.g;
    EMISSION=paint*mix(vec3(1.,.741,.455),vec3(.57,.475,.354),night_mix)*(.18+pool*(.29+.53*light));
 }else if(surface_id==5){
    vec3 rw=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    vec2 mirror=vec2(atan(rw.x,rw.z),rw.y);
    float sky=smoothstep(-.72,.17,rw.y+grain.r*.045);
    vec2 panes=abs(fract(mirror*vec2(6.,5.))-.5);
    float pane=1.-smoothstep(.4,.48,max(panes.x,panes.y));
    paint*=.18+.17*sky;
    EMISSION=mix(vec3(.20,.214,.23),vec3(.062,.064,.065),night_mix)*(.15+.85*sky)*(.47+.53*pane);

    ROUGHNESS=.15+.13*drip;
    SPECULAR=.42;
 }else{
    dirt*=clamp(.91+grime*.56,.54,1.11);
 }
 // Building-space runoff, talus and mortar stains. Retain the original tile relief.
 if(weather_zone==1 && surface_id==3){
    vec4 age=texture(roof_age,(vec2(building.x,-building.z)+vec2(13.,2.5))/vec2(26.,21.));
    float dust=age.b*(.76+.54*grain.r);
    float line=age.g*(.15+.38*grain.r);
    dirt*=1.-.62*age.r;
    paint*=mix(vec3(.94,.99,1.),vec3(.77,.76,.59),age.r);
    paint+=vec3(.065,.064,.058)*line+vec3(.065,.054,.037)*dust;
    dirt*=1.-.61*age.a;
    ROUGHNESS=clamp(ROUGHNESS+.19+.22*dust+.12*line,.48,.96);
    SPECULAR=.31;
 }else if(weather_zone==2){
    vec2 side_uv=abs(face.y)>.68 ? building.xz : vec2(building.x*.92+building.z*.77,y);
    vec3 ash=texture(weather,side_uv*vec2(1.48,.98)).rgb;
    float runoff=smoothstep(.18,.88,ash.r*.5+.25*grain.r+.25*ash.b);
    float stain=clamp(.245*runoff+.19*grain.b+.29*mottled.g,.0,.68);
    dirt*=1.-stain;
    float carbon=smoothstep(11.56,12.77,y+.32*(grain.r-.52));
    paint=mix(paint,vec3(dot(paint,vec3(.28,.54,.18))),.20+.26*carbon);
    paint*=1.-.32*carbon;
    if(surface_id==0 && y>12.03) paint*=vec3(1.53,1.19,1.07);
    ROUGHNESS=.67+.29*stain;
    SPECULAR=.24;
 }else if(weather_zone==1 && surface_id==4){
    float film=smoothstep(.29,.73,mottled.g*.48+.52*grain.b);
    EMISSION*=.43+.24*film;
    paint*=.63+.15*film;
    ROUGHNESS=.53+.26*film;
    SPECULAR=.21;
 }else if(weather_zone==3 && surface_id==3){
    paint*=.66+.37*grain.r;
    ROUGHNESS=max(.51,ROUGHNESS);
 }
 if((weather_zone==1 || weather_zone==3) && surface_id==0 && metal>.4){
    // Oxidised lead coping, not mirror-polished trim.
    ROUGHNESS=.59+.19*grain.r;
    METALLIC=.26;
    SPECULAR=.29;
 }
 if(surface_id<4) EMISSION=paint*glow;
 if(surface_id==0 && glow>0. && night_mix>0.){
    int shop=s<=.012 ? 0 : (building.x<0.?1:9)+int(clamp(floor(s/2.7),0.,7.));
    float value=dot(paint,vec3(.213,.715,.072));
    vec3 hue=shop%4==0 ? vec3(1.,.75,.50) : (shop%4==1 ? vec3(1.,.83,.66) : (shop%4==2 ? vec3(1.,.82,.58) : vec3(1.,.67,.41)));
    EMISSION=glow>1. ? mix(paint,vec3(value)*hue,.72)*2.65 : paint*.27;
 }
 bool facade=(surface_id>=1 && surface_id<=3) || (surface_id==0 && metal<.1 && glow<.001);
 vec3 diffuse_finish=paint*dirt;
 if(facade)diffuse_finish=facade_diffuse(diffuse_finish);
 if(facade){
    diffuse_finish*=street_sky((MODEL_MATRIX*vec4(building,1.)).xyz,mottled.r);
    if(tiled)ROUGHNESS=stable_roughness(ROUGHNESS,filter_normal);
 }
 ALBEDO=mix(diffuse_finish,vec3(.77,.8,.81),spider);
 // The local bulb number is baked into the lamp mesh's unused colour alpha.
 if(surface_id==0 && glow>1.){
    int lamp_number=int(round(COLOR.a*255.));
    int bank=lamp_number<24 ? failed_bulbs.x : failed_bulbs.y;
    if((bank&(1<<(lamp_number%24)))!=0){
        ALBEDO=vec3(.31,.298,.262);
        ROUGHNESS=.31;
        EMISSION=vec3(0.);
    }
 }
 if(dim_displays!=0 && (surface_id==7 || (surface_id==0 && glow>0. && glow<1.))){
    int shop_id=s<=.012 ? 0 : (building.x<0.?1:9)+int(clamp(floor(s/2.7),0.,7.));
    if((dim_displays&(1<<shop_id))!=0)EMISSION*=.045;
 }
 EMISSION+=vec3(.29,.31,.32)*spider;
#ifndef APEX_INTACT
 if(worn_patch(building,ALBEDO,ROUGHNESS,METALLIC,NORMAL,mat3(VIEW_MATRIX*MODEL_MATRIX)))discard;
#ifdef APEX_TRANSPARENT
 if(chip_a.w>0.) ALPHA=max(ALPHA,smoothstep(.14,.54,ALBEDO.b)*.94);
#endif

#endif
}
