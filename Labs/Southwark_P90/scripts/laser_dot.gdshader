shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float intensity=1.;
uniform vec3 incident=vec3(0.,-1.,0.);
varying vec3 center;
varying float diameter;

float grain(vec3 p){
    p=fract(p*vec3(.1099,.1271,.1435));
    p+=dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}
void vertex(){
    // Only a scissor rectangle. The illuminated pixels come from the scene surface.
    center=MODEL_MATRIX[3].xyz;
    diameter=length(MODEL_MATRIX[0].xyz);
    VERTEX.xy*=1.85;
}
void fragment(){
    float depth=texture(scene_depth,SCREEN_UV).r;
    vec4 view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
    vec3 surface=(INV_VIEW_MATRIX*vec4(view.xyz/view.w,1.)).xyz;
    vec3 delta=surface-center;
    float along=dot(delta,incident);
    vec3 lateral=delta-incident*along;
    // A shallow ray paints an ellipse. Limit the footprint at grazing angles.
    float r2=(dot(lateral,lateral)+.32*along*along)*4./(diameter*diameter);
    float pixel=clamp(length(dFdx(surface))/diameter,.015,.085);
    float hot=exp(-r2/(.006+pixel*pixel));
    float red=exp(-r2/.039);
    float dust=grain(floor(surface*170.));
    float halo=exp(-r2*6.4)*(.12+.23*dust);
    float strength=2.4*hot+red*1.28+halo;
    ALBEDO=vec3(.94,.001,.001);
    EMISSION=vec3(3.1,.003,.002)+vec3(4.2,1.9,1.26)*hot;
    ALPHA=clamp(strength,0.,1.)*sqrt(intensity)*(1.-smoothstep(.53,1.,r2));
}
