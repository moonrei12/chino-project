shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment(){
	vec2 q=abs(UV-.5)*2.;
	float ao=1.-smoothstep(.5,.99,pow(pow(q.x,4.)+pow(q.y,4.),.25));
	ALBEDO=vec3(.002,.002,.003);
	ALPHA=ao*.79;
}
