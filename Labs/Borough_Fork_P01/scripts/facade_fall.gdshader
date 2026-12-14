shader_type spatial;
render_mode specular_disabled,cull_disabled,depth_draw_never;
uniform sampler2D field:filter_linear,repeat_enable;
instance uniform float age=0.;
instance uniform vec3 strike;
varying flat vec4 cloud;
void vertex(){
    vec3 v=fract(INSTANCE_CUSTOM.rgb+vec3(.713,.319,.157)*strike.z);
    float a=v.x*2.-1.;
    float k=INSTANCE_CUSTOM.w;
    float t=age;
    vec3 centre;
    vec2 size;
    float weight;
    if(k<.5){
        // Expanding dry powder close to the hit.
        t-=.125*v.z;
        float travel=1.-exp(-max(t,0.)*3.7);
        centre=vec3(strike.x+a*1.76*travel,strike.y+(v.y-.32)*2.2*travel+.18*t,.32+travel*(.56+v.z*1.94));
        size=vec2(1.02,.87)*(.24+travel*(1.56+v.y)+.63*t);
        weight=.285*(1.-smoothstep(.14,1.69,t));
    }else if(k<1.5){
        // Narrow streams detach from several points across the stone cornice.
        float lane=floor(v.x*5.);
        t-=.09+.54*v.y+.23*fract(lane*.717+strike.z*.13);
        float h=4.47+.34*(v.z-.5);
        float drop=(1.4+v.z)*t*t+.62*t;
        centre=vec3((lane-2.)*.66+strike.x*.38+.31*sin(lane+v.z*2.3+t)+.34*a*t,h-drop,.48+.16*v.y+t*(.26+.54*v.z));
        size=vec2(.18+.41*v.z+.49*t,.52+.83*v.y+1.22*t);
        weight=(.165+.176*v.z)*(1.-smoothstep(2.3,4.65,drop));
    }else{
        t-=1.12+.74*v.y;
        centre=vec3(a*(1.7+.6*t)+strike.x*.33,.22+v.z*.44,.46+v.y+t*.63);
        size=vec2(2.12,.94)*(.31+.68*v.z+.68*t);
        weight=.26*(1.-smoothstep(.14,1.36,t));
    }
    weight*=smoothstep(0.,.13,t);
    vec3 pos=(MODEL_MATRIX*vec4(centre,1.)).xyz;
    MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],vec4(pos,1.));
    VERTEX.xy*=max(size,vec2(.0))*step(.002,weight);
    cloud=vec4(v.xy,t,weight);
}
void fragment(){
    vec2 p=(UV-.5)*2.;
    float r=dot(p,p);
    if(r>=1.)discard;
    vec2 q=p*.133+cloud.xy+vec2(.041,-.061)*cloud.z;
    vec3 n=texture(field,q).rgb;
    float f=.49*n.r+.27*n.g+.24*texture(field,q*3.74).b;
    float soft=1.-smoothstep(.015,.94,r+(f-.5)*1.58);
    ALPHA=soft*(1.-smoothstep(.71,1.,r))*cloud.w*clamp(1.88-f*2.47,.05,1.);
    ALBEDO=mix(vec3(.143,.104,.077),vec3(.50,.424,.342),clamp(f-.19*p.y,0.,1.));
    NORMAL=normalize(vec3(p.x,-p.y,.7));
}
void light(){
    DIFFUSE_LIGHT+=LIGHT_COLOR*(ATTENUATION/PI)*(.44+.45*max(dot(NORMAL,LIGHT),0.));
}