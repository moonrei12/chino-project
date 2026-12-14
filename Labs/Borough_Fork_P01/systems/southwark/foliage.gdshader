shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaves:source_color,filter_linear_mipmap,repeat_disable;
uniform float wind=.065;
varying float tone;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float gust=sin(.89*p.x+.41*p.z+TIME*1.84)+sin(.67*p.z+TIME*2.4)*.52;
	VERTEX.x+=wind*gust*pow(1.-UV.y,1.7);
	tone=clamp(.56+(p.y-4.0)*.16,.48,1.08);
}
void fragment(){
	vec4 leaf=texture(leaves,UV);
	ALPHA=leaf.a;
	ALPHA_SCISSOR_THRESHOLD=.47;
	ALBEDO=leaf.rgb*vec3(.49,.545,.45)*tone;
	vec3 facing=FRONT_FACING?NORMAL:-NORMAL;
	NORMAL=normalize(mix(facing,mat3(VIEW_MATRIX)*vec3(0.,1.,0.),.62));
	ROUGHNESS=.82;
	SPECULAR=.20;
	BACKLIGHT=ALBEDO*.21;
}
