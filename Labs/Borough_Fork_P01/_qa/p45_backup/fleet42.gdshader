shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/surface_wear.gdshaderinc"
#include "res://scripts/vehicle_soot.gdshaderinc"
instance uniform int failed_lenses=0;
instance uniform vec4 fold_a=vec4(0.);
instance uniform vec4 fold_b=vec4(0.);
instance uniform vec4 side_press=vec4(0.);
instance uniform vec4 panel_state=vec4(0.);
instance uniform vec4 print_a=vec4(0.);
instance uniform vec4 print_b=vec4(0.);
instance uniform vec4 print_c=vec4(0.);
instance uniform vec3 limits=vec3(0.);
uniform sampler2D base_map:source_color,filter_linear_mipmap_anisotropic,hint_default_white;
uniform sampler2D norm_map:hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map:filter_linear_mipmap_anisotropic,hint_default_white;
uniform vec4 shape;
uniform vec4 tint:source_color;
uniform bool texture_set;
uniform bool tall;
uniform float white_coat_scale=1.0;
uniform float cab_coat_scale=1.0;
uniform vec4 white_map_tint:source_color=vec4(1.);
uniform int role;
uniform vec3 hinge;
varying vec3 rest;
varying float load_at;
int sample_row(int i){
	return int(i<4 ? fold_a[i] : fold_b[i-4]);
}
float pressure(int row,float x){
	int n=sample_row(row);
	return mix(float(n&255),float((n>>9)&255),smoothstep(-.75,.75,x))/255.;
}
float strip(vec2 p,vec4 r,float bits){
	if(r.w<.01)return 0.;
	float x=abs(dot(p,r.xy)-r.z);
	float z=dot(p,vec2(-r.y,r.x));
	float edge=max((mod(bits,1024.)-500.)/48.-z,z-(mod(floor(bits/1024.),1024.)-500.)/48.);
	return r.w*(1.-smoothstep(.19,.49,x))*(1.-smoothstep(-.16,.07,edge));
}
float track(vec2 p){
	return max(strip(p,print_a,limits.x),max(strip(p,print_b,limits.y),strip(p,print_c,limits.z)));
}
void vertex(){
	vec3 p=VERTEX;
	rest=p;
	float row=clamp((p.z/shape.z+1.)*.5*shape.w-.5,0.,shape.w-1.);
	int i=min(int(row),int(shape.w)-2);
	float d=mix(pressure(i,p.x),pressure(i+1,p.x),row-float(i));
	load_at=d;
	if(role==1 && panel_state.w>.0){
		float a=panel_state.w;
		mat2 hinge_rot=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		p.yz=hinge_rot*(p.yz-hinge.yz)+hinge.yz;
		NORMAL.yz=hinge_rot*NORMAL.yz;
		TANGENT.yz=hinge_rot*TANGENT.yz;
	}
	if(side_press.x+side_press.y>0.){
		float dx=p.x>0.?side_press.y:side_press.x;
		float gap=abs(p.z-(p.x>0.?side_press.w:side_press.z));
		float sink=dx*(.14+.70*(1.-smoothstep(.18,1.65,gap)))+.086*smoothstep(.20,.53,dx)*(1.-smoothstep(.08,.92,gap));
		float band=smoothstep(.05,.54,p.y)*(1.-.68*smoothstep(1.45,shape.y,p.y));
		p.x-=sign(p.x)*smoothstep(.05,shape.x*.85,abs(p.x))*band*sink*(1.+.095*sin(19.*p.y+4.*p.z));
	}
	if(d>.001){
		float sink=smoothstep(.015,.96,d);
		float nose=smoothstep(.63,.98,abs(p.z)/shape.z);
		p.z-=sign(p.z)*nose*sink*(tall?.49:.22);
		if(tall){
			p.x-=sign(p.x)*smoothstep(.08,shape.x,abs(p.x))*sink*.34;
			p.y*=1.-.16*sink;
		}else{
			float roof=smoothstep(0.,.6,d);
			float rail=smoothstep(.32,1.,d);
			float top=smoothstep(.31,1.05,p.y);
			p.y*=1.-mix(.49*rail,.55*roof+.19*rail,top);
			if(role!=3){
				float crease=.055*sin(8.*p.x-3.*p.z)*sin(14.*p.z+3.*p.y);
				p.y=max(.035,p.y+top*roof*(crease-.124*track(rest.xz)));
			}
		}
	}
	VERTEX=p;
}
void fragment(){
	vec3 orm=texture(orm_map,UV).rgb;
	vec3 base=texture(base_map,UV).rgb*tint.rgb;
	float grain=fract(52.982*fract(dot(floor(rest.xz*92.+rest.y*17.),vec2(.06711,.005837))));
	ALBEDO=base;
	METALLIC=texture_set?orm.b:.13;
	ROUGHNESS=texture_set?max(.18,orm.g):.27;
	AO=orm.r;
	if(texture_set)NORMAL_MAP=texture(norm_map,UV).rgb;
	if(role==4){
		int row=int(clamp(floor((rest.z/shape.z+1.)*.5*shape.w),0.,shape.w-1.));
		int mask=rest.x>0.?131072:256;
		if((sample_row(row)&mask)!=0||load_at>.23)discard;
		ALBEDO=mix(vec3(.018,.031,.043),base,.21);
		METALLIC=.38;
		ROUGHNESS=.17;
	}
	if(role==5){
		int k=(rest.x>0.?1:0)+(rest.z>0.?2:0);
		if((failed_lenses&(1<<k))!=0||load_at>.17)discard;
		ALBEDO=base*.21;
		ROUGHNESS=.13;
		METALLIC=.48;
	}
	if(load_at>.04 && role<=2){
		float rubber=track(rest.xz)*smoothstep(.04,.35,load_at)*smoothstep(.44,1.,rest.y);
		float drag=max(max(floor(limits.x/1048576.),floor(limits.y/1048576.)),floor(limits.z/1048576.))/15.;
		float tread=smoothstep(.35,.55,fract(rest.z*6.+grain*.09));
		float scuff=rubber*(.25+.30*drag+.43*tread);
		ALBEDO=mix(base,vec3(.031,.024,.018),scuff);
		float exposed=smoothstep(.69,.94,scuff*grain);
		ALBEDO=mix(ALBEDO,vec3(.31,.29,.26),exposed);
		METALLIC=mix(METALLIC,.86,exposed);
		ROUGHNESS=mix(ROUGHNESS,.69,scuff);
	}
	// Paint masks use the original colour, independent of light or time of day.
	if(white_coat_scale<1. && (role==0 || role==1)){
		float lightest=max(base.r,max(base.g,base.b));
		float darkest=min(base.r,min(base.g,base.b));
		float coat=smoothstep(.28,.52,darkest)*(1.-smoothstep(.12,.32,lightest-darkest));
		float cab=0.;
		if(cab_coat_scale<1. && rest.z<-.68){
			cab=smoothstep(.08,.26,base.r-max(base.g,base.b))*smoothstep(.006,.05,base.g-base.b);
		}
		float gain=mix(mix(1.,white_coat_scale,coat),cab_coat_scale,cab);
		ALBEDO*=mix(vec3(1.),white_map_tint.rgb,coat);
		// Dielectric F0 is proportional to the square of the specular control.
		SPECULAR=.5*sqrt(gain);
		ROUGHNESS=max(ROUGHNESS,max(.86*coat,.65*cab));
	}
	float ash=panel_soot(rest,grain);
	ALBEDO=mix(ALBEDO,vec3(.013,.01,.008),ash);
	ROUGHNESS=mix(ROUGHNESS,.94,ash);
	if(worn_patch(rest,ALBEDO,ROUGHNESS,METALLIC,NORMAL,mat3(VIEW_MATRIX*MODEL_MATRIX)))discard;
}
