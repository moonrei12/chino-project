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
    // Preserve average print coverage once individual lines are subpixel.
    float distant=smoothstep(.012,.095,fwidth(UV.y));
    float density=mix(ink,.167,distant);
    float crease=1.-smoothstep(.01,.09,abs(p.x+.17*p.y));
    float edge=1.-smoothstep(.36,.50,max(abs(p.x),abs(p.y)));
    float fibre=.48+.078*edge-.056*crease+.036*sin(UV.y*15.+UV.x*5.);
    ALBEDO=COLOR.rgb*fibre*(1.-density);
    SPECULAR=.105;
    ROUGHNESS=.97;
}
