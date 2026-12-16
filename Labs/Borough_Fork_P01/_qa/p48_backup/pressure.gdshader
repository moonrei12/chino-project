shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;
uniform float age;
uniform float sky;
uniform bool impact=true;
varying vec2 from_center;

void vertex(){
	vec4 center=PROJECTION_MATRIX*MODELVIEW_MATRIX[3];
	vec4 clip=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	from_center=clip.xy/max(.01,clip.w)-center.xy/max(.01,center.w);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float t=age/(impact?.38:.235);
	float front=.06+.89*(1.-pow(max(0.,1.-t),2.2));
	float d=length(p)-front;
	float band=exp(-d*d*(impact?178.:75.));
	float weight=band*(1.-smoothstep(.06,1.,t))*(1.-smoothstep(.93,1.,length(p)));
	if(weight<.008)discard;
	vec2 v=normalize(vec2(from_center.x,-from_center.y)+vec2(.0001));
	vec2 offset=v*vec2(3.5,3.5)/VIEWPORT_SIZE;
	vec3 scene=textureLod(scene_color,SCREEN_UV+offset*band,0.).rgb;
	ALBEDO=scene+vec3(.067,.052,.036)*sky*(impact?.21:.12);
	ALPHA=(impact?.77:.48)*weight;
}