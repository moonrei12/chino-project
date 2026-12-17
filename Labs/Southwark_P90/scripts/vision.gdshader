shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D depth_buf : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D distances : repeat_disable, filter_nearest;
uniform vec2 origin;
uniform vec2 heading;
uniform vec2 blackout[4];
uniform bool torch;
uniform int beam_count;
uniform vec4 team_beams[3];
uniform float beam_cos;
uniform float beam_range;
uniform float darkness_amount;
uniform bool outdoor=false;
uniform float ground_y;
uniform float spill_cos;
float beam_weight(float cosine, float d){
	float core=smoothstep(beam_cos-.055,beam_cos+.04,cosine);
	float fringe=.32*smoothstep(spill_cos,beam_cos,cosine)*(1.-smoothstep(3.,beam_range,d));
	return mix(fringe,1.,core)*(1.-smoothstep(beam_range-2.,beam_range,d));
}
void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}
void fragment(){
	float depth=texture(depth_buf,SCREEN_UV).r;
	vec4 v=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
	vec3 world_pos=(INV_VIEW_MATRIX*vec4(v.xyz/v.w,1.)).xyz;
	vec2 delta=world_pos.xz-origin;
	float r=length(delta);
	float a=atan(heading.x*delta.y-heading.y*delta.x,dot(heading,delta));
	float u=(.5+720.*(.5+.5*atan(delta.y,delta.x)/PI))/721.;
	float wall=texture(distances,vec2(u,.125)).r;
	float blocked=smoothstep(wall+.01,wall+.12,r);
	float rear=smoothstep(1.00,PI/3.,abs(a));
	float fog=smoothstep(7.,18.,r)*.96;
	ALBEDO=vec3(.003,.007,.013);
	ALPHA=max(fog,max(blocked,rear*.93))*smoothstep(.58,1.02,r);
	if (outdoor) {
		// Keep daytime surfaces legible. Visibility of enemies is handled separately.
		float edge=smoothstep(.96,1.065,abs(a));
		float shadow=wall<17.99 ? smoothstep(wall+.02,wall+.29,r) : 0.;
		ALBEDO=vec3(.008,.013,.021);
		ALPHA=max(.43*fog,max(.73*shadow,.49*edge))*smoothstep(.53,1.05,r);
	}
	float z=delta.y+origin.y;
	float outage=0.;
	for (int i=0;i<4 && darkness_amount>0.;i++){
		float inside=min(z-blackout[i].x,blackout[i].y-z);
		outage=max(outage,smoothstep(-.85,0.,inside));
	}
	float beam=torch && outage>0. ? beam_weight(cos(a),r) : 0.;
	if (outage>0. && blocked<1. && rear<1.) {
		for (int i=0;i<beam_count;i++){
			vec2 rel=origin+delta-team_beams[i].xy;
			float d=length(rel);
			if(d>=beam_range)continue;
			float c=dot(rel,team_beams[i].zw)/max(.001,d);
			if(c<=spill_cos)continue;
			float col=(.5+720.*(.5+.5*atan(rel.y,rel.x)/PI))/721.;
			float edge=texture(distances,vec2(col,(float(i)+1.5)*.25)).r;
			float lit=beam_weight(c,d);
			beam=max(beam,lit*(1.-smoothstep(edge,edge+.1,d)));
		}
	}
	// Keep the controlled character legible without illuminating a floor disc.
	float self_mask=(1.-smoothstep(.32,.69,r))*smoothstep(.08,.77,world_pos.y-ground_y);
	float darkness=darkness_amount*outage*(1.-beam)*(1.-.53*self_mask);
	ALBEDO=mix(ALBEDO,vec3(.00035,.00065,.0012),darkness);
	ALPHA=max(ALPHA,darkness);
}
