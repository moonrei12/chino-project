shader_type spatial;
#ifdef CLOSED_ROW_TRIM
render_mode cull_back;
#else
render_mode cull_disabled;
#endif
uniform sampler2D finish_map:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
// Linear RGBA8: tangent normal XY, AO and roughness.
uniform sampler2D surface_data:filter_linear_mipmap_anisotropic,repeat_enable;
#ifdef ROW_SHELL
uniform sampler2D slate_finish_map:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D slate_surface_data:filter_linear_mipmap_anisotropic,repeat_enable;
varying flat float roof_id;
#endif
uniform sampler2D weather:filter_linear_mipmap,repeat_enable;
uniform sampler2D fascia:filter_linear_mipmap_anisotropic,repeat_disable;
instance uniform vec3 shop_power=vec3(0.);
instance uniform float bevel=0.;
#ifdef ROW_KIND
const int kind=ROW_KIND;
#else
uniform int kind=0;
#endif
instance uniform vec4 shop_layout=vec4(0.);
instance uniform vec4 shop_state=vec4(0.);
instance uniform float split_panes=0.;
instance uniform float rooms=0.;
instance uniform int room_tint=0;
uniform float night_mix=0.;
#include "res://scripts/district.gdshaderinc"
#include "res://scripts/facade_sky.gdshaderinc"
instance uniform int sky_chart=-1;
varying vec3 p;
varying flat float salt;
// Building diffuse contrast in linear light. Keep each material's RGB ratios.
const float FACADE_CONTRAST = 0.85;
vec3 facade_diffuse(vec3 albedo) {
    float y = dot(albedo, vec3(.2126,.7152,.0722));
    float target = mix(.14, y, FACADE_CONTRAST);
    return albedo * (target / max(y, .001));
}
void vertex(){
 p=VERTEX;
 #ifdef ROW_SHELL
 roof_id=UV2.x;
 #endif
 if(bevel!=0.){
   VERTEX.x-=bevel*max(0.,-p.z-3.)*clamp((5.185+sign(bevel)*p.x)/10.37,0.,1.);
 }
 // Round pots keep their circular section even on narrowed street modules.
 if(kind==0 && UV.x<-.5){
   vec2 off=vec2(UV.x+1.,-UV.y);
   float sx=length(MODEL_MATRIX[0].xyz);
   float radius=min(1.,sx*1.09);
   float shift=bevel*max(0.,-p.z+off.y-3.);
   VERTEX.x=p.x-off.x+off.x*radius/sx-shift*clamp((5.185+sign(bevel)*(p.x-off.x))/10.37,0.,1.);
   VERTEX.z+=off.y*(radius-1.);
   NORMAL=normalize(NORMAL*vec3(sx,radius,1.));
 }
 salt=fract(dot(MODEL_MATRIX[3].xz,vec2(.34,.23)));
}
#ifndef INTACT
#include "res://scripts/surface_wear.gdshaderinc"
#endif

void fragment(){
 #ifdef ROW_SHELL
 bool is_slate=roof_id>.5;
 #else
 bool is_slate=kind==2;
 #endif
 vec2 filter_normal=vec2(.5);
 int section=1+int(clamp(floor((p.x*shop_layout.x+shop_layout.y)*shop_layout.z),0.,max(0.,shop_layout.z-1.)));
 int bit=1<<section;
 if(kind==3 && p.y>4. && floor(UV.x)==1.){
    float sash_centre=(floor(p.x/2.57)+.5)*2.57;
    bit=1<<(1+int(clamp(floor((sash_centre*shop_layout.x+shop_layout.y)*shop_layout.z),0.,max(0.,shop_layout.z-1.))));
 }
 #ifndef INTACT
 if(p.y<3.48 && (int(shop_state.x)&bit)!=0)discard;
 if(kind==0 && shop_layout.w>0. && p.y<2.68 && UV.x<1.){
    int damage=int(shop_layout.w);
    float inner=abs(fract((p.x*shop_layout.x+shop_layout.y)*shop_layout.z)-.5);
    #ifdef MARKET_METAL
    if((damage&bit)!=0 && abs(p.x)>3.14 && abs(p.x)<4.56 && p.y<1.45 && p.z>-.34 && p.z<1.32)discard;
    #endif
    #ifdef MARKET_METAL
    vec2 shelf_yz=p.yz+vec2(.41,1.2);
    #else
    vec2 shelf_yz=p.yz;
    #endif
    if((damage&bit)!=0 && inner<.45 && shelf_yz.x>.59 && shelf_yz.x<2.206 && shelf_yz.y<.102 && shelf_yz.y>-1.65){
        if(shelf_yz.y>-.955 || (damage&(bit<<11))!=0)discard;
    }
 }
 #endif
 if(!FRONT_FACING) NORMAL=-NORMAL;
 vec2 planar=vec2(p.x+p.z*.69,p.y-p.z*.62);
 vec3 flakes=texture(weather,planar*.54+salt).rgb;
 vec3 scale=texture(weather,vec2(planar.x*.223,p.y*.113+p.z*.13)+salt).rgb;
 // Use non-directional grime on masonry.
 flakes.g=.79*flakes.r+.21*flakes.b;
 scale.g=.72*scale.r+.28*scale.b;
 float age=clamp(.49*scale.r+.37*flakes.g+.14*scale.g,0.,1.);
 float foot=smoothstep(.03,1.53,p.y);
 vec3 base=COLOR.rgb;
 vec3 wn=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
 float up=clamp(wn.y,0.,1.);
 float skylight=.81+.66*up+.45*wn.y+.16*wn.x;
 float rain=smoothstep(.33,.73,.45*scale.g+.37*flakes.r+.18*flakes.b);
 float recess_ao=smoothstep(-.19,.105,p.z);
 ROUGHNESS=.64+.18*age;
 #ifdef MARKET_METAL
 if(kind==0 && UV.x>79.){
    // Market Hall. UV tags on the trim identify the substrate and rolled edges.
    bool brass=UV.x>99.;
    float rim=step(4.,mod(UV.x,20.));
    vec2 plane=abs(wn.y)>.68 ? p.xz : vec2(p.x+.78*p.z,p.y-.19*p.z);
    vec3 oxide=texture(weather,plane*.84+.08*scale.rb).rgb;
    vec3 fleck=texture(weather,plane*2.63).rgb;
    float patina=smoothstep(.28,.81,.46*oxide.r+.29*scale.r+.25*fleck.b+.064*(1.-up));
    float grain=.62*fleck.b+.38*oxide.b;
    float scuff=smoothstep(.42,.78,.52*oxide.r+.48*fleck.r);
    float worn=clamp(.85*rim*scuff+.72*smoothstep(.77,.911,grain*.61+.39*oxide.r),0.,1.);
    if(brass){
        vec3 alloy=mix(vec3(.46,.365,.234),vec3(.166,.128,.083),patina);
        base=mix(alloy,vec3(.551,.455,.313),rim*(.49+.45*scuff));
        base=mix(base,vec3(.066,.091,.078),.60*smoothstep(.73,.98,patina)*(1.-rim));
        METALLIC=clamp(.92-.35*patina+.14*rim,.44,.97);
        ROUGHNESS=clamp(.294+.27*patina+.081*(grain-.5)-.1*rim,.235,.62);
    }else{
        vec3 enamel=mix(vec3(.013,.044,.037),vec3(.045,.104,.081),.77*patina+.17*grain);
        vec3 bronze=mix(vec3(.283,.196,.112),vec3(.083,.116,.091),patina);
        base=mix(enamel,bronze,worn);
        METALLIC=mix(.042,.84,worn);
        ROUGHNESS=clamp(.34+.19*patina+.101*(grain-.5)-.107*rim-.065*up,.23,.59);
    }
    SPECULAR=.44;
    AO=.92+.08*grain;
    base*=.81+.33*grain;
    NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(fleck.b-.5,oxide.b-.5,flakes.b-.5)*.064);
 }else
 #endif
 if(kind<=2){
    vec2 tile=kind==0 ? vec2(p.x+.49*p.z,p.y-.78*p.z)*.53 : UV;
    #ifdef ROW_SHELL
    vec2 dx=dFdx(tile),dy=dFdy(tile);
    vec3 tex;
    vec4 surface_sample;
    if(is_slate){
        tex=textureGrad(slate_finish_map,tile,dx,dy).rgb;
        surface_sample=textureGrad(slate_surface_data,tile,dx,dy);
    }else{
        tex=textureGrad(finish_map,tile,dx,dy).rgb;
        surface_sample=textureGrad(surface_data,tile,dx,dy);
    }
    #else
    vec3 tex=texture(finish_map,tile).rgb;
    vec4 surface_sample=texture(surface_data,tile);
    #endif
    vec2 maps=surface_sample.ba;
    float vis=1.;
    // sky_factor is exactly one outside the baked storeys. Explicit LOD makes this branch derivative-safe.
    if(!is_slate && sky_chart>=0 && abs(p.z)<.72 && p.y>3.6 && p.y<14.6 && district_fx.w>0.){
        vec2 atlas=vec2(float(sky_chart%4),float(sky_chart/4))*192.+vec2(96.+16.*p.x,16.*(p.y-3.));
        vis=sky_factor(atlas,p.y,1.);
    }
    AO=maps.r*vis;
    base*=.66+.34*vis;
    AO_LIGHT_AFFECT=.53;
    filter_normal=surface_sample.rg;
    NORMAL_MAP=vec3(surface_sample.rg,1.);
    NORMAL_MAP_DEPTH=kind==0?.31:1.12;
    ROUGHNESS=clamp(maps.g+.16*(age-.5),.42,.96);
    float dirt=clamp(.728+age*.544,.71,1.17);
    if(kind==0){
        base*=mix(vec3(1.),tex*1.45,.43);
        base*=.77;
        float polished=step(.23,COLOR.r)*step(COLOR.b*2.1,COLOR.r)*step(.14,COLOR.g);
        METALLIC=.51*polished;
        ROUGHNESS=mix(ROUGHNESS,.29+age*.28,polished);
        if(p.y<4.2 && max(COLOR.r,COLOR.b)<.12){
            float wear=smoothstep(.57,.84,scale.g*.42+flakes.b*.58);
            base=mix(base,vec3(.102,.074,.046),wear*.39);
            ROUGHNESS=.32+.36*age;
        }
        if(p.y<3.48 && p.z<.22){
            float deep=smoothstep(.12,1.97,-p.z);
            base*=.78-.57*deep;
            if((int(shop_power.y)&bit)!=0)base*=mix(vec3(.85,.52,.31),vec3(.11,.086,.078),smoothstep(1.16,3.14,p.y+.5*flakes.b));
        }
        if(UV.x<-.5){
            NORMAL_MAP_DEPTH=.075;
            float soot=smoothstep(.15,.88,.52*flakes.b+.23*flakes.r+.25*scale.r);
            base*=mix(vec3(1.46,1.21,1.08),vec3(.65,.59,.55),soot*.78)*(1.16+.58*wn.x+.32*wn.z+.48*up);
            ROUGHNESS=.72+.21*rain;
        }else if(UV.x>19.){
            // Historic joinery, Portland stone and fired brick are separate finishes.
            METALLIC=0.;
            vec2 local=vec2(p.x+.47*p.z+.256*p.y,p.y-.88*p.z-.24*p.x);
            vec3 pat=texture(weather,local*vec2(1.09,.47)+salt).rgb;
            float streak=smoothstep(.35,.77,.65*pat.r+.35*scale.b);
            float grain=smoothstep(.26,.82,.54*pat.r+.46*flakes.b);
            float catchment=clamp(.17+.63*up+.44*streak,0.,1.);
            if(UV.x<39.){
                float peel=smoothstep(.645,.81,.57*pat.r+.43*flakes.g);
                base=mix(base*vec3(1.02,1.04,1.05),vec3(.128,.075,.041),.65*peel);
                base*=.87+.19*grain;
                ROUGHNESS=clamp(.53+.18*grain+.20*peel-.26*rain,.24,.86);
                SPECULAR=.39;
                NORMAL_MAP_DEPTH=.18;
            }else if(UV.x<59.){
                float film=catchment*smoothstep(.26,.72,rain*.48+grain*.52);
                float dirtline=(1.-smoothstep(.01,.11,abs(p.z-.018)))*.22;
                base*=mix(vec3(.76,.71,.66),vec3(1.21,1.22,1.19),grain)*(1.-dirtline-.2*film);
                ROUGHNESS=clamp(.86+.18*(maps.g-.5)-.54*film-.13*streak,.26,.94);
                SPECULAR=.26+.27*film;
                NORMAL_MAP_DEPTH=.61;
            }else{
                base*=.69+.49*grain;
                ROUGHNESS=.87-.25*rain;
                NORMAL_MAP_DEPTH=.48;
            }
            base*=max(.32,skylight)*(.60+.52*recess_ao);
            AO*=.54+.46*recess_ao;
        }else if(p.y>9. && base.r>.05)base*=.81;
    }else if(!is_slate){
        base*=mix(tex,vec3(dot(tex,vec3(.26,.59,.15))),.29)*.74;
        // Real sash and lintel geometry already supplies the contact shadows.
        // Never repeat a window shadow onto the unpierced brick attic.
        if(abs(p.z)<.01 && p.y>4.)base*=1.12;
        base*=1.-.25*(1.-smoothstep(.0,.48,abs(p.y-4.02)));
        float runoff=smoothstep(.38,.75,scale.g+.23*(flakes.b-.51));
        base*=.942-.22*runoff;
        float wet=smoothstep(.32,.74,.51*rain+.49*runoff);
        ROUGHNESS=clamp(.85+.17*(maps.g-.53)-.29*wet,.46,.96);
        SPECULAR=.22+.14*wet;
    }else{
        base*=tex*vec3(.55,.56,.63);
        vec3 film=texture(weather,p.xz*.33+salt).rgb;
        float tracks=texture(weather,vec2(p.x*.36+p.z*.057,p.z*.21)).r;
        base+=vec3(.032,.029,.021)*smoothstep(.41,.73,film.r*.51+tracks*.49);
        base*=.85+.14*film.b;
        float coping=1.-smoothstep(.23,1.14,min(abs(p.z+.19),abs(abs(p.x)-4.98)));
        float run=smoothstep(.22,.82,film.r*.59+tracks*.41);
        base*=1.-coping*.38-.27*run;
        // Mineral slate has a broad highlight, even in grazing backlight.
        ROUGHNESS=.56+.29*film.b-.115*run;
        SPECULAR=.27+.07*run;
    }
    base*=dirt*(.73+.27*foot);
 }else{
    float mode=floor(UV.x);
    vec2 uv=vec2(fract(UV.x),UV.y);
    vec3 reflected=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    vec2 sky=vec2(atan(reflected.x,reflected.z),reflected.y);
    float cloud=texture(weather,sky*.57+p.xy*.013).r;
    float sheen=smoothstep(-.62,.43,sky.y+.29*cloud);
    float bars=smoothstep(.31,.48,abs(fract(sky.x*6.+.23*cloud)-.5));
    vec3 mirror=mix(vec3(.014,.013,.011),vec3(.079,.094,.107),sheen)*(.71+.49*cloud-.09*bars);
    mirror*=mix(vec3(1.),vec3(.52,.49,.46),night_mix);
    float key=fract(sin(floor(p.x/2.57)*31.+floor((p.y-4.)/3.19)*23.2+salt)*217.7);
    ROUGHNESS=.17+.21*age;
    SPECULAR=.32;
    if(mode<1.5){
        // The seed is constant across a whole window. Pane reflections move with the view.
        vec3 eye=normalize(transpose(mat3(MODEL_MATRIX))*mat3(INV_VIEW_MATRIX)*VIEW);
        vec3 room_hit=window_ray(uv,eye,key);
        vec2 back=mix(uv-eye.xy*vec2(.157,-.116),room_hit.xy,district_fx.w*.27);
        vec2 grid=uv*vec2(3.,4.);
        vec2 cell=floor(grid);
        float pane=fract(sin(dot(cell,vec2(13.43,19.13))+key*31.)*861.);
        float edge=min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y));
        float recess=smoothstep(.0,.13,edge);
        float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
        float open=.055+.28*key+.045*sin(back.y*4.7+key*3.);
        float cloth=1.-smoothstep(open,open+.023,min(back.x+.065*key,1.-back.x));
        float fabric_x=back.x+.009*sin(back.y*4.2+key*7.)+.012*sin(back.x*19.+key*11.+back.y);
        float fold=.47+.177*sin(fabric_x*(76.+16.*key)+key*9.)+.089*cos(fabric_x*155.+key);
        float blind=step(.415,key)*step(key,.64)*(1.-smoothstep(.25+.34*key,.26+.34*key,back.y));
        float slat=.28+.038*sin(back.y*107.);
        vec2 lamp=(back-vec2(.38+.25*key,.69))*vec2(1.35,1.);
        float pool=1./(1.+12.*dot(lamp,lamp));
        int address=int(clamp(floor((p.y-4.)/3.19),0.,2.))*4+int(clamp(floor(p.x/2.57)+2.,0.,3.));
        float warm=(p.y>4. && (int(rooms)&(1<<address))!=0 && (int(shop_state.w)&bit)==0)?1.:0.;
        float textile=cloth*(.3+.7*fold)+blind*slat;
        vec3 room=mix(vec3(.004,.005,.007),vec3(.067,.055,.044),textile);
        float silhouette=smoothstep(.746,.753,mix(back.y,room_hit.y,district_fx.w*.53)+.026*key)*(1.-smoothstep(.21,.215,abs(back.x-.34)));
        float vase=(1.-smoothstep(.038,.045,abs(back.x-.39)))*smoothstep(.657,.671,back.y)*(1.-smoothstep(.76,.79,back.y));
        // Same floor, sash and module key as the matching point light.
        int lamp_id=(address/4+address%4+room_tint)%4;
        vec3 bulb=lamp_id==0 ? vec3(.315,.203,.114) : (lamp_id==1 ? vec3(.245,.195,.14) : (lamp_id==2 ? vec3(.15,.164,.158) : vec3(.312,.224,.14)));
        room+=warm*mix(vec3(.51,.198,.059),bulb,night_mix)*(.59+.72*textile)*pool;
        room*=1.-step(.46,key)*max(silhouette,vase)*.82*(1.-.68*cloth);
        room*=mix(1.,room_hit.z,district_fx.w*(1.-.77*cloth));
        float smear=smoothstep(.24,.77,scale.r*.37+.63*flakes.b);
        // The local probe and SSR carry reflections. Only dirt and indoor light are emissive.
        float dirt=smoothstep(.48,.78,.47*flakes.g+.53*scale.r);
        base=vec3(.026,.032,.037)+.026*dirt;
        EMISSION=(room+vec3(.009,.012,.015)*smear)*(.42+.58*recess);
        ROUGHNESS=.085+.112*dirt+.078*pane+.1*(1.-recess);
        SPECULAR=.43+.16*pane+.14*fresnel;
    }else if(mode<3.5){
        if((int(shop_power.x)&bit)!=0){EMISSION=mix(base*2.85,mix(base,vec3(dot(base,vec3(.213,.715,.072))),.48)*1.94,night_mix);}else{base=vec3(.295,.278,.234);ROUGHNESS=.32;}
    }else if(mode<4.5){
        float foil=texture(fascia,uv).r;
        if(mode==4. && p.y>5.4){
            base=mix(vec3(.021,.057,.046),vec3(.41,.333,.214),foil);
            METALLIC=.05+.76*foil;
            ROUGHNESS=.427+.103*(age-.5)-.093*foil;
        }else{
        base=mix(base*.84,vec3(.81,.58,.247),foil);
        METALLIC=foil*.63;
        EMISSION=mix(vec3(.39,.21,.065),vec3(.152,.11,.066),night_mix)*foil*(1.-shop_power.z);
        ROUGHNESS=.43;
        }
    }else{
        float drip=smoothstep(.29,.79,.58*scale.g+.42*flakes.b);
        float border=min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y));
        float clear=smoothstep(.0,.093,border+.025*(flakes.g-.5));
        float patina=texture(weather,vec2(p.z*.39,p.x*.29)+salt).r;
        float panel=fract(sin(floor(p.z*.581+.53)*3.2+floor(p.x*1.53)*7.3)*949.);
        float film=clamp(.61*drip+.53*patina-.24+.18*panel,0.,1.);
        base*=vec3(.18,.204,.23)*(.39+.77*film)*(.41+.59*clear);
        EMISSION=mirror*(.62+.18*panel+.41*film)*(.42+.58*clear);
        ROUGHNESS=.25+.37*film;
        SPECULAR=.29;
        if(p.z<-.4 && p.y>9.){
            base=vec3(.035,.042,.047)*(.36+.96*film);
            EMISSION=mirror*.28*(.17+.79*clear);
            METALLIC=.24;
            SPECULAR=.68;
            ROUGHNESS=.108+.216*film+.12*(1.-clear);
        }
    }
 }
 #ifndef INTACT
 if(kind==3 && p.y>=3.48 && (shop_state.w+split_panes)>0.){
    
    float mode=floor(UV.x);
    bool pane=((mode==1. && p.y<7.) || (mode==5. && p.y<8.));
    if(pane){
        int cracked=int(split_panes);
        int broken=int(shop_state.w);
        // Five ground bays correspond to four sashes. A central impact reaches its nearest sash.
        if(mode==1. && abs(p.x-1.285)<.78){
            int centre=1<<(1+int(floor(shop_layout.y*shop_layout.z)));
            if((broken&centre)!=0)broken|=bit;
            if((cracked&centre)!=0)cracked|=bit;
        }
        if(((cracked|broken)&bit)!=0){
            vec2 q=vec2(fract(UV.x)-.48,UV.y-.54);
             // Keep the same broken silhouette when zooming or switching cover.
            vec2 edge_grain=textureLod(weather,planar*.54+salt,0.).rb;
            vec2 edge_scale=textureLod(weather,vec2(planar.x*.223,p.y*.113+p.z*.13)+salt,0.).rb;
            float radial=length(q)+.17*(edge_grain.y-.5);
            float spoke=abs(sin(atan(q.y,q.x)*5.+radial*3.+.77*edge_grain.x));
            if((broken&bit)!=0 && radial<.36+.19*dot(edge_scale,vec2(.72,.28))+.07*spoke)discard;
            float seam=(1.-smoothstep(.015,.062,spoke))*(1.-smoothstep(.16,.61,radial));
            base=mix(base,vec3(.62,.7,.73),seam);
            EMISSION+=.19*vec3(seam);
        }
    }
 }
 #endif
 // Stock brick, slate, window joinery and stone trim. Exclude shop goods and metal.
 bool facade=kind==1 || kind==2 || (kind==0 && UV.x>19. && UV.x<79.);
 if(kind<=2)ROUGHNESS=stable_roughness(ROUGHNESS,filter_normal);
 if(facade)base*=street_sky((MODEL_MATRIX*vec4(p,1.)).xyz,scale.r);
 ALBEDO=facade ? facade_diffuse(base) : base;
#ifndef INTACT
 if(worn_patch(p,ALBEDO,ROUGHNESS,METALLIC,NORMAL,mat3(VIEW_MATRIX*MODEL_MATRIX)))discard;

#endif
}
