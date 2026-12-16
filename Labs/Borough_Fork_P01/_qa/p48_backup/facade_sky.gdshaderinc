uniform sampler2D sky_access:filter_linear_mipmap,repeat_disable;

// RGB stores the local bent tangent XY and hemisphere access. Unwrapped
// upper storeys have no contribution below the removable fascia.
float sky_factor(vec2 pixel, float y, float active_face) {
    vec3 sky=textureLod(sky_access,pixel/vec2(1024.,576.),0.).rgb;
    vec2 tilt=sky.rg*2.-1.;
    float light=clamp(.52+.48*sky.b+.31*tilt.y+.075*tilt.x,.5,1.035);
    return mix(1.,light,district_fx.w*active_face*smoothstep(3.6,4.15,y)*(1.-smoothstep(13.5,14.6,y)));
}

// Ray from the pane into a shallow room, intersecting floor, sides and far wall.
// The inner shelf is a separate plane so it moves relative to the back wall.
vec3 window_ray(vec2 pane, vec3 eye, float seed){
    vec2 ray=clamp(vec2(-eye.x,eye.y)/max(abs(eye.z),.16),vec2(-4.),vec2(4.))*vec2(.79,.54);
    vec2 reach=(mix(vec2(-.16,-.12),vec2(1.16,1.12),step(vec2(0.),ray))-pane)
                / (mix(vec2(-1.),vec2(1.),step(vec2(0.),ray))*max(abs(ray),vec2(.0001)));
    float depth=clamp(min(reach.x,reach.y),0.,1.);
    vec2 rear=pane+ray*depth;
    float wall=mix(.54,.95,smoothstep(.78,1.,depth));
    float floor_light=.64+.18*seed+.22*smoothstep(.95,1.10,rear.y);
    vec2 shelf=pane+ray*(.29+.19*seed);
    float rail=(1.-smoothstep(.018,.036,abs(shelf.y-.73)))*step(.57,depth);
    float cabinet=smoothstep(.68,.703,shelf.y)*(1.-smoothstep(.16,.18,abs(shelf.x-(.24+.45*seed))))*step(.51,depth);
    return vec3(rear,(floor_light+.28)*wall*(1.-.56*max(rail,cabinet)));
}

// Filter specular hotspots where the normal footprint varies within a pixel.
float stable_roughness(float base,vec2 xy){
    vec2 a=dFdx(xy),b=dFdy(xy);
    float v=min(.055,.12*(dot(a,a)+dot(b,b)));
    return min(1.,sqrt(base*base+district_fx.w*v));
}
