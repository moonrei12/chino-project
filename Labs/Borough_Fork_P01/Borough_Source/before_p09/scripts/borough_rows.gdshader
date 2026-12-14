shader_type spatial;
render_mode cull_disabled;
uniform sampler2D finish_map:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D orm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D weather:filter_linear_mipmap,repeat_enable;
uniform sampler2D fascia:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D shelf:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform int kind=0;
instance uniform vec3 shop_layout=vec3(0.);
instance uniform vec4 shop_state=vec4(0.);
instance uniform float split_panes=0.;
varying vec3 p;
varying float salt;
void vertex(){
 p=VERTEX;
 salt=fract(dot(MODEL_MATRIX[3].xz,vec2(.34,.23)));
}
void fragment(){
 int section=1+int(clamp(floor((p.x*shop_layout.x+shop_layout.y)*shop_layout.z),0.,max(0.,shop_layout.z-1.)));
 int bit=1<<section;
 if(p.y<3.48 && (int(shop_state.x)&bit)!=0)discard;
 if(!FRONT_FACING) NORMAL=-NORMAL;
 vec2 planar=vec2(p.x+p.z*.69,p.y-p.z*.62);
 vec3 flakes=texture(weather,planar*.54+salt).rgb;
 vec3 scale=texture(weather,vec2(planar.x*.223,p.y*.113+p.z*.13)+salt).rgb;
 float age=clamp(.49*scale.r+.37*flakes.g+.14*scale.g,0.,1.);
 float foot=smoothstep(.03,1.53,p.y);
 vec3 base=COLOR.rgb;
 ROUGHNESS=.64+.18*age;
 if(kind<=2){
    vec2 tile=kind==0 ? planar*.51 : UV;
    vec3 tex=texture(finish_map,tile).rgb;
    vec3 maps=texture(orm,tile).rgb;
    AO=maps.r;
    AO_LIGHT_AFFECT=.53;
    NORMAL_MAP=texture(relief,tile).rgb;
    NORMAL_MAP_DEPTH=kind==0?.31:1.12;
    ROUGHNESS=clamp(maps.g+.16*(age-.5),.42,.96);
    float dirt=clamp(.56+age*.88,.57,1.26);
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
        if(p.y>9. && base.r>.05)base*=.81;
    }else if(kind==1){
        base*=mix(tex,vec3(dot(tex,vec3(.26,.59,.15))),.29)*.74;
        float bay=abs(mod(p.x,2.57)-1.285);
        float win=abs(mod(p.y-3.975,3.19)-1.595);
        float mark=(1.-smoothstep(.6,1.16,bay))*smoothstep(4.,4.39,p.y);
        float runs=(1.-smoothstep(.02,.16,abs(bay-.69)))*smoothstep(.85,1.44,win);
        float ao=mark*(1.-smoothstep(1.18,1.52,win));
        if(p.z>-.03)base*=1.-.42*ao-.35*runs*scale.g;
        base*=1.-.25*(1.-smoothstep(.0,.48,abs(p.y-4.02)));
        float runoff=smoothstep(.38,.75,scale.g+.23*(flakes.b-.51));
        base*=1.-.44*runoff;
    }else{
        base*=tex*vec3(.55,.56,.63);
        vec3 film=texture(weather,p.xz*.33+salt).rgb;
        float tracks=texture(weather,vec2(p.x*.91,p.z*.062)).g;
        base+=vec3(.032,.029,.021)*smoothstep(.41,.73,film.r*.51+tracks*.49);
        base*=.78+.28*film.g;
        ROUGHNESS=.42+.38*film.b;
    }
    base*=dirt*(.73+.27*foot);
 }else{
    float mode=floor(UV.x);
    vec2 uv=vec2(fract(UV.x),UV.y);
    vec3 reflected=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    vec2 sky=vec2(atan(reflected.x,reflected.z),reflected.y);
    float cloud=texture(weather,sky*.57+p.xy*.013).g;
    float sheen=smoothstep(-.62,.43,sky.y+.29*cloud);
    float bars=step(.39,abs(fract(sky.x*6.)-.5));
    vec3 mirror=mix(vec3(.014,.013,.011),vec3(.079,.094,.107),sheen)*(.71+.49*cloud-.31*bars);
    float key=fract(sin(floor(p.x*.39+.5)*31.+floor((p.y-4.)/3.19)*23.2+salt)*217.7);
    ROUGHNESS=.17+.21*age;
    SPECULAR=.32;
    if(mode<1.5){
        vec3 look=transpose(mat3(MODEL_MATRIX))*mat3(INV_VIEW_MATRIX)*VIEW;
        vec2 back=uv-look.xy*vec2(.19,-.12);
        float edge=min(back.x,1.-back.x);
        float recess=smoothstep(.0,.16,min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y)));
        float cloth=(1.-smoothstep(.03,.17,edge+.12*back.y))*(.56+.32*sin(back.x*74.+key))*(.4+.6*key);
        float warm=smoothstep(.82,.995,key)*(p.y<4.? .24:1.);
        EMISSION=mirror*(.26+key*.31)+vec3(.27,.122,.045)*warm*(.84-.31*uv.y);
        base=base*.16+vec3(.143,.119,.094)*cloth*(.35+.64*key);
        EMISSION*=.37+.63*recess;
        base*=.32+.68*recess;
    }else if(mode>5.5){
        vec3 eye=transpose(mat3(MODEL_MATRIX))*mat3(INV_VIEW_MATRIX)*VIEW;
        float variant=mode-6.;
        float dx=fract(floor(p.x/(variant>4.5?1.395:1.996)+.5)*.417+salt);
        vec2 off=vec2(.064+.493*uv.x+.364*dx,.055+.85*uv.y)-eye.xy*vec2(.058,-.076);
        off=clamp(off,vec2(.021),vec2(.979));
        vec2 cell=vec2(mod(variant,2.),floor(variant*.5));
        vec3 goods=texture(shelf,(cell+off)/vec2(2.,3.)).rgb;
        float pool=.70+1.46*pow(max(0.,1.-length((uv-vec2(.5,.23))*vec2(1.1,.93))),2.);
        float rim=smoothstep(.0,.13,min(uv.x,1.-uv.x));
        base=goods*.25;
        float soiling=smoothstep(.51,.82,.54*scale.g+.46*flakes.g);
        float transom=1.-.28*smoothstep(.68,.98,uv.y);
        pool*=transom*(1.-.33*soiling);
        ROUGHNESS=.185+.28*soiling;
        EMISSION=mirror*.48+goods*vec3(1.08,.87,.66)*pool*(.37+.63*rim);
    }else if(mode<3.5){
        EMISSION=base*3.7;
    }else if(mode<4.5){
        float foil=texture(fascia,uv).r;
        base=mix(base*.84,vec3(.81,.58,.247),foil);
        METALLIC=foil*.63;
        EMISSION=vec3(.39,.21,.065)*foil;
        ROUGHNESS=.43;
    }else{
        float drip=smoothstep(.29,.79,.58*scale.g+.42*flakes.b);
        float border=min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y));
        float clear=smoothstep(.0,.093,border+.025*(flakes.g-.5));
        float patina=texture(weather,vec2(p.z*.81,p.x*.147)+salt).g;
        float panel=fract(sin(floor(p.z*.581+.53)*3.2+floor(p.x*1.53)*7.3)*949.);
        float film=clamp(.61*drip+.53*patina-.24+.18*panel,0.,1.);
        base*=vec3(.18,.204,.23)*(.39+.77*film)*(.41+.59*clear);
        EMISSION=mirror*(.62+.18*panel+.41*film)*(.42+.58*clear);
        ROUGHNESS=.25+.37*film;
        SPECULAR=.29;
    }
 }
 if(kind==3 && (shop_state.y+shop_state.z+shop_state.w+split_panes)>0.){
    bool below=p.y<3.48;
    float mode=floor(UV.x);
    bool pane=below?(mode==1. || mode>=6.):((mode==1. && p.y<7.) || (mode==5. && p.y<8.));
    if(pane){
        int cracked=below?int(shop_state.y):int(split_panes);
        int broken=below?int(shop_state.z):int(shop_state.w);
        if(((cracked|broken)&bit)!=0){
            vec2 q=vec2(fract(UV.x)-.48,UV.y-.54);
            float radial=length(q)+.17*(flakes.b-.5);
            float spoke=abs(sin(atan(q.y,q.x)*5.+radial*3.+.77*flakes.r));
            if((broken&bit)!=0 && radial<.36+.19*scale.g+.07*spoke)discard;
            float seam=(1.-smoothstep(.015,.062,spoke))*(1.-smoothstep(.16,.61,radial));
            base=mix(base,vec3(.62,.7,.73),seam);
            EMISSION+=.19*vec3(seam);
        }
    }
 }
 ALBEDO=base;
}