shader_type spatial;
#include "res://scripts/vehicle_soot.gdshaderinc"
instance uniform int failed_lenses=0;
#include "res://systems/southwark/buckle.gdshaderinc"
instance uniform float foldable=0.0;
varying float drop;
uniform sampler2D enamel : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D packed_orm : filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform vec3 livery : source_color = vec3(1.);
varying vec3 impact_rest;
varying vec3 local_pos;
void vertex(){
	local_pos=VERTEX;
	impact_rest=foldable>.5?CUSTOM0.xyz:VERTEX;
	drop=foldable*(UV2.x-VERTEX.y)*(1.-UV2.y);
}
#include "res://scripts/surface_wear.gdshaderinc"
void fragment(){
	vec3 base=texture(enamel,UV).rgb;
	vec3 orm=texture(packed_orm,UV).rgb;
	float is_paint=smoothstep(.34,.53,base.g)*(1.-smoothstep(.5,.68,orm.b))*smoothstep(.16,.27,orm.b);
	float weather=texture(grime,local_pos.xz*.31+local_pos.y*.23).g;
	float grit=texture(grime,local_pos.xz*.087+local_pos.y*.28).r;
	float dirt=(.7+.68*weather+.15*grit);
	vec3 layer=mix(base,base*livery*1.36,is_paint)*dirt;
	float splash=(1.-smoothstep(.16,.73,local_pos.y))*.65*weather;
	ALBEDO=mix(layer,vec3(.143,.107,.083),splash);
	ROUGHNESS=clamp(orm.g+(weather-.36)*.58+splash,.143,.91);
	METALLIC=orm.b;
	AO=orm.r;
	SPECULAR=.47;
	NORMAL_MAP=texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH=.75;
	CLEARCOAT=is_paint*.43;
	CLEARCOAT_ROUGHNESS=.197;
	if(foldable>.5){
		float d=smoothstep(.045,.42,drop);
		vec3 norm=NORMAL;
		vec3 c=ALBEDO;
		float m=orm.b;
		float r=ROUGHNESS;
		float glazing=smoothstep(.91,1.04,UV2.x)*(1.-smoothstep(.08,.23,base.g))*(1.-smoothstep(.36,.68,orm.g));
		buckle(norm,c,m,r,VERTEX,UV,d,glazing,weather);
		NORMAL=norm;
		ALBEDO=c;
		METALLIC=m;
		ROUGHNESS=r;
		CLEARCOAT*=1.-d;
	}

	if(failed_lenses!=0){
		int side=(impact_rest.x<0.?0:1)+(impact_rest.z<0.?0:2);
		if((failed_lenses&(1<<side))!=0){
			bool bus=(failed_lenses&16)!=0;
			vec3 q=abs(impact_rest)- (bus?vec3(.88,.818,5.30):vec3(.625,.74,2.27));
			vec3 bound=bus?vec3(.229,.12,.069):vec3(.207,.107,.112);
			if(all(lessThan(abs(q),bound))){
				float shards=fract(sin(dot(floor(impact_rest.xy*52.),vec2(7.77,19.6)))*4151.);
				ALBEDO=ALBEDO*.035+vec3(.015,.014,.013)*shards;
				METALLIC=.13;
				ROUGHNESS=.74;
				CLEARCOAT=0.;
			}
		}
	}
	float charred=panel_soot(impact_rest,weather);
	if(charred>0.){
		float ash=clamp(weather*.84+grit*.16,0.,1.);
		float stain=smoothstep(.08,.97,charred)*(.84+.14*ash);
		ALBEDO=mix(ALBEDO,vec3(.016,.012,.01)+vec3(.076,.054,.045)*ash*ash,stain);
		ROUGHNESS=mix(ROUGHNESS,.95,stain);
		METALLIC*=1.-stain*.72;
		CLEARCOAT*=1.-stain;
	}
 if(worn_patch(impact_rest,ALBEDO,ROUGHNESS,METALLIC,NORMAL,mat3(VIEW_MATRIX*MODEL_MATRIX)))discard;
}
