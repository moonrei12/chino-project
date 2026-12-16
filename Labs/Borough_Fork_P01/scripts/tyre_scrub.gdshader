shader_type spatial;
render_mode blend_mix,depth_draw_never,cull_disabled;
varying vec2 ground;
void vertex(){ground=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
	float grain=fract(52.982*fract(dot(floor(ground*61.),vec2(.06711,.005837))));
	float x=UV.x+.027*(grain-.5);
	float feather=1.-smoothstep(.33,.50,abs(x-.5));
	float rib=smoothstep(.03,.16,abs(fract(4.*x)-.5));
	float drag=mix(.46+.54*rib,.89+.11*rib,COLOR.r);
	ALBEDO=vec3(.009,.008,.007);
	ROUGHNESS=.94;
	SPECULAR=.14;
	ALPHA=COLOR.g*feather*drag*(.66+.34*grain);
}
