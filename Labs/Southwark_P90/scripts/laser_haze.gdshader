shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float intensity=1.;
varying float length_m;

float hash(float a) {
    a=fract(a*.1031);
    a*=a+33.33;
    return fract(a*(a+a));
}
float noise1(float a) {
    float f=fract(a);
    return mix(hash(floor(a)),hash(floor(a)+1.),f*f*(3.-2.*f));
}
void vertex(){
    length_m=length(MODEL_MATRIX[1].xyz);
}
void fragment(){
    // Sample metres from the emitter, so moving the endpoint doesn't stretch the dust.
    float d=(1.-UV.y)*length_m;
    float x=UV.x-.5;
    float px=max(.0001,fwidth(x));
    float seed=MODEL_MATRIX[3].y*.09;
    float bank=noise1(d*1.7-TIME*.23+seed+34.);
    float wisps=noise1(d*7.1+TIME*.57+seed+53.);
    float mote=noise1(d*17.2-TIME*.75+seed+12.);
    float scatter=smoothstep(.34,.88,.43*bank+.37*wisps+.2*mote);
    float dust=smoothstep(.73,.99,mote)*(.18+.82*bank);
    float w=max(.021,.42*px);
    float core=exp(-x*x/(w*w));
    float air=exp(-x*x*30.);
    float power=.035+.32*scatter*scatter+.45*dust+.38*exp(-d*16.);
    ALBEDO=vec3(.95,.002,.001);
    EMISSION=vec3(1.32,.015,.004)*(1.+dust);
    ALPHA=intensity*(core*power+air*(.006+.048*scatter+.11*dust))*(1.-smoothstep(.39,.49,abs(x)))/(1.+.047*d);
}
