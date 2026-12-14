shader_type spatial;
render_mode cull_disabled;
void vertex(){
    VERTEX.y+=.020*cos(6.283*UV.y+.5)+.024*abs(UV.x-.5);
}
void fragment(){
    if(!FRONT_FACING)NORMAL=-NORMAL;
    vec2 p=UV-.5;
    float line=1.-smoothstep(.008,.018,abs(fract(UV.y*17.)-.5)*.055);
    float print_region=step(abs(p.x),.373)*step(abs(p.y),.385);
    float ink=print_region*mix(line*.31,.51,step(.251,p.y))*step(.024,abs(p.x));
    ALBEDO=COLOR.rgb*(1.-ink*(1.-smoothstep(.01,.11,fwidth(UV.y))));
    ROUGHNESS=.94;
}