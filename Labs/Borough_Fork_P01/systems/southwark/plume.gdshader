shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
instance uniform float fire_opacity=1.;
varying float seed;
void vertex(){
	seed=MODEL_MATRIX[3].x*2.7;
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
float h(vec2 p){return fract(sin(dot(p,vec2(27.17,71.57)))*17419.123);}
float n(vec2 p){vec2 f=fract(p);p=floor(p);f=f*f*(3.-2.*f);return mix(mix(h(p),h(p+vec2(1.,0)),f.x),mix(h(p+vec2(0,1.)),h(p+1.),f.x),f.y);}
void fragment(){
	float y=1.-UV.y;
	vec2 a=vec2(UV.x,UV.y+TIME*.34)+seed;
	float noise=n(a*4.)*.55+n(a*9.+TIME*.17)*.32+n(a*25.)*.13;
	float x=abs(UV.x-.47-.17*y*y+(noise-.48)*.35);
	float mask=1.-smoothstep(.042,.26+.2*y,x);
	float fade=smoothstep(.08,.196,y)*(1.-smoothstep(.43,.98,y));
	float blaze=(1.-smoothstep(.06,.29,y+x*.21-.179*noise))*smoothstep(.14,.78,noise);
	ALBEDO=mix(vec3(.037,.038,.04),vec3(3.3,.67,.057)*(.6+noise),blaze);
	ALPHA=fire_opacity*fade*mask*clamp(noise*1.74-.39,.0,1.)*.89;
}
