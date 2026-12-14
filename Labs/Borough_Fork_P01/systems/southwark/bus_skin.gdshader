shader_type spatial;
instance uniform float charred=0.;
#include "res://systems/southwark/buckle.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grit : filter_linear_mipmap;
uniform vec2 offset;
uniform float window=0.0;
varying float drop;
void vertex(){drop=UV2.x-VERTEX.y;}
void fragment(){
	vec2 coords=offset+vec2(.99,.243)*UV;
	vec3 c=texture(skin,coords).rgb;
	float d=smoothstep(.06,.91,drop);
	float w=texture(grit,UV*vec2(5.,2.)).r;
	float metal=.28;
	float rough=.43;
	vec3 norm=NORMAL;
	buckle(norm,c,metal,rough,VERTEX,UV,d,window,w);
	NORMAL=norm;
	ALBEDO=c;
	METALLIC=metal;
	ROUGHNESS=rough;

	if(charred>0.){
		float ash=clamp(w,0.,1.);
		float stain=smoothstep(.08,.97,charred)*(.84+.14*ash);
		ALBEDO=mix(ALBEDO,vec3(.016,.012,.01)+vec3(.076,.054,.045)*ash*ash,stain);
		ROUGHNESS=mix(ROUGHNESS,.95,stain);
		METALLIC*=1.-stain*.72;
	}
}
