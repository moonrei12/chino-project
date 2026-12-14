shader_type spatial;
render_mode cull_disabled;
uniform sampler2D finish_map:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D orm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D weather:filter_linear_mipmap,repeat_enable;
uniform sampler2D fascia:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D shelf:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform int kind=0;
varying vec3 p;
varying float salt;
void vertex(){
 p=VERTEX;
 salt=fract(dot(MODEL_MATRIX[3].xz,vec2(.34,.23)));
}
void fragment(){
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
        base*=.84;
        if(p.y>9. && base.r>.05)base*=.81;
    }else if(kind==1){
        base*=tex*.78;
        float runoff=smoothstep(.38,.75,scale.g+.23*(flakes.b-.51));
        base*=1.-.44*runoff;
    }else{
        base*=tex*vec3(.55,.56,.63);
        base+=vec3(.052,.038,.018)*smoothstep(.45,.78,age);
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
        float edge=min(uv.x,1.-uv.x);
        float cloth=(1.-smoothstep(.08,.23,edge+.08*uv.y))*(.55+.38*sin(uv.x*67.));
        float warm=smoothstep(.82,.995,key)*(p.y<4.? .24:1.);
        EMISSION=mirror*(.26+key*.31)+vec3(.27,.122,.045)*warm*(.84-.31*uv.y);
        base=base*.27+vec3(.23,.19,.145)*cloth*(.26+.74*key);
    }else if(mode>5.5){
        vec3 eye=transpose(mat3(MODEL_MATRIX))*mat3(INV_VIEW_MATRIX)*VIEW;
        float variant=mode-6.;
        float dx=fract(floor((p.x+.997)/1.996)*.447+salt);
        vec2 off=vec2(.033+.37*uv.x+.54*dx,.075+.866*uv.y)-eye.xy*.046;
        vec2 cell=vec2(mod(variant,2.),floor(variant*.5));
        vec3 goods=texture(shelf,(cell+off)/vec2(2.,3.)).rgb;
        float pool=.28+.93*pow(max(0.,1.-length((uv-vec2(.5,.23))*vec2(1.1,.93))),2.);
        float rim=smoothstep(.0,.13,min(uv.x,1.-uv.x));
        base=goods*.36;
        EMISSION=mirror*.42+goods*vec3(1.23,.84,.49)*pool*(.56+.44*rim);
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
        base*=.22+.19*drip;
        EMISSION=mirror*(.92+.65*drip);
        ROUGHNESS=.28+.23*drip;
    }
 }
 ALBEDO=base;
}