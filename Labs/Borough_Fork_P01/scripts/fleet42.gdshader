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
uniform int variant_id;
uniform float wheelbase_half;
uniform sampler2D road_film:filter_linear_mipmap_anisotropic,repeat_enable;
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
mat2 swing(float a){
	return mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a)));
}
#include "res://scripts/fleet_crumple.gdshaderinc"
void vertex(){
	vec3 p=VERTEX;
	rest=p;
#ifdef FLEET_INTACT
	load_at=0.;
	buckle_strength=0.;
	fold_slope=vec3(0.);
#else
	float row=clamp((p.z/shape.z+1.)*.5*shape.w-.5,0.,shape.w-1.);
	int i=min(int(row),int(shape.w)-2);
	float d=mix(pressure(i,p.x),pressure(i+1,p.x),row-float(i));
	buckle_strength=0.;
	fold_slope=vec3(0.);
	if(role==3){
		// A whole rim shares one hub load. Evaluate the tread at the hub,
		// not at each vertex, to keep the unloaded wheel round.
		float z0=sign(p.z)*wheelbase_half;
		float r=wheel_info.y;
		float side=sign(p.x);
		float hub=wheel_info.x*side;
		float u=clamp((z0/shape.z+1.)*.5*shape.w-.5,0.,shape.w-1.);
		int k=min(int(u),int(shape.w)-2);
		float pad=mix(pressure(k,hub),pressure(k+1,hub),u-float(k));
		float drag=(p.x>0.?side_press.y:side_press.x)*(1.-smoothstep(.15,1.44,abs(z0-(p.x>0.?side_press.w:side_press.z))));
		float squeeze=smoothstep(.08,.87,pad)*(.77+.23*track(vec2(hub,z0)));
		if(tall)squeeze*=.57;
		float wheel=clamp(squeeze+drag*.79,0.,1.);
		if(wheel>.001){
			vec2 offset=vec2(p.z-z0,p.y-r)/r;
			float tyre=smoothstep(.63,.88,length(offset));
			float phase=sin(z0*1.97+side+panel_state.z*17.);
			float pinch=(.34+.28*tyre+.08*phase)*wheel;
			p.y=max(.008,p.y*(1.-pinch)-tyre*wheel*.11*r);
			p.z+=r*wheel*(.11*phase+.15*offset.x*tyre+.066*sin(6.*offset.y+phase));
			p.x+=side*wheel*(.072*tyre-.14*offset.y-.054)-side*.61*drag;
			NORMAL=normalize(vec3(NORMAL.x,NORMAL.y/(1.-pinch),NORMAL.z)+wheel*vec3(0.,side*NORMAL.x*.27,phase*.13));
		}
		d=wheel;
	}
	load_at=d;
	int tag=int(round(UV2.x));
	if(tall && role==0 && tag>=10){
		int idx=tag-10;
		if((seats[idx/24]&(1<<(idx%24)))!=0){
			float z0=3.846-float((idx%24)/2)*.704;
			float level=idx>=48?2.387:.35;
			vec2 pivot=vec2(level+.47,z0);
			p.yz=swing(-1.13-.16*sin(float(idx)))*(p.yz-pivot)+pivot;
			p.y=max(level+.06,p.y-.155);
			p.x-=sign(p.x)*.127;
			NORMAL.yz=swing(-1.18)*NORMAL.yz;
		}
	}
	if(role==1 && panel_state.w>.0){
		float a=panel_state.w;
		mat2 hinge_rot=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		p.yz=hinge_rot*(p.yz-hinge.yz)+hinge.yz;
		NORMAL.yz=hinge_rot*NORMAL.yz;
		TANGENT.yz=hinge_rot*TANGENT.yz;
		BINORMAL.yz=hinge_rot*BINORMAL.yz;
	}
	// UV2 is constant across each pre-cut triangle. Closed vehicles skip the pivots.
	if(tag>=1 && tag<=3 && (role==0 || role==4 || role==5)){
		int part=int(round(UV2.x));
		float leaf=UV2.y;
		int slot=(part-1)*2+(leaf>0.?1:0);
		float lim=slot<4?swing_limits[slot]:centre_limits[slot-4];
		vec2 pivot=vec2(0.);
		float a=0.;
		if(tall && part>0){
			float mid=part==1?4.5015:(part==2?-4.5065:-.125);
			float span=part==3?.636:.398;
			float move_angle=part==1?abs(panel_state.x):(part==2?panel_state.y:max(abs(panel_state.x),panel_state.y)*.67);
			pivot=vec2(1.25,mid+leaf*span);
			a=leaf*min(lim,move_angle);
		}else if(part==1 && panel_state.x*leaf>0.){
			pivot=variant_id==0?vec2(.961,-1.018):(variant_id==1?vec2(1.003,-1.32):vec2(1.13,-3.36));
			pivot.x*=leaf;
			a=leaf*min(lim,abs(panel_state.x));
			if(role==4){
				float sill=variant_id==0?1.109:(variant_id==1?1.236:1.465);
				p.y=max(sill,p.y-abs(a)*(.14+.24*panel_state.z));
			}
		}else if(part==2 && panel_state.y>.001){
			if(variant_id==0){
				mat2 r=swing(min(lim,panel_state.y));
				vec2 top=vec2(1.755,1.815);
				p.yz=r*(p.yz-top)+top;
				NORMAL.yz=r*NORMAL.yz;
				TANGENT.yz=r*TANGENT.yz;
				BINORMAL.yz=r*BINORMAL.yz;
			}else if(variant_id==1){
				pivot=vec2(leaf*.773,2.646);
				a=leaf*min(lim,panel_state.y);
			}else if(variant_id==2){
				p.y=min(2.965,p.y+1.13*min(lim,panel_state.y));
			}
		}
		if((shed&(1<<slot))!=0)p=vec3(0.);
		if(abs(a)>.001){
			mat2 r=swing(a);
			p.xz=r*(p.xz-pivot)+pivot;
			NORMAL.xz=r*NORMAL.xz;
			TANGENT.xz=r*TANGENT.xz;
			BINORMAL.xz=r*BINORMAL.xz;
		}
	}
	if(role!=3 && side_press.x+side_press.y>0.){
		float dx=p.x>0.?side_press.y:side_press.x;
		float gap=abs(p.z-(p.x>0.?side_press.w:side_press.z));
		float sink=dx*(.14+.70*(1.-smoothstep(.18,1.65,gap)))+.086*smoothstep(.20,.53,dx)*(1.-smoothstep(.08,.92,gap));
		float band=smoothstep(.05,.54,p.y)*(1.-.68*smoothstep(1.45,shape.y,p.y));
		if(variant_id==2 && role==0){
			float crush=sink*smoothstep(.48,1.04,abs(rest.x))*smoothstep(.27,.87,rest.y);
			float buckle=sin(rest.y*9.8+rest.z*2.8+panel_state.z*6.)*.13;
			p.y-=crush*(.08+.16*smoothstep(.94,3.1,rest.y));
			band*=1.+buckle;
		}
		if(role==0 && sink>.025){
			float pinch=smoothstep(.03,.49,sink)*smoothstep(.48,.91,abs(rest.x))*band;
			vec3 f=wrinkle(rest.zy,panel_state.z*8.);
			p.x+=sign(rest.x)*pinch*f.x;
			buckle_strength=pinch;
			fold_slope=vec3(0.,f.z,f.y)*pinch;
		}
		p.x-=sign(p.x)*smoothstep(.05,shape.x*.85,abs(p.x))*band*sink*(1.+.095*sin(19.*p.y+4.*p.z));
	}
	if(d>.001 && role!=3){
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
			float lane=track(rest.xz);
			float press=top*smoothstep(.025,.64,d);
			float tension=.73+.43*lane+.22*sin(rest.z*3.2+panel_state.z*13.);
			vec3 crease=wrinkle(rest.xz,panel_state.z*7.13);
			p.y=max(.035,p.y+press*(tension*crease.x-.154*lane));
			if(role==0 || role==1){
				float top_mask=press*smoothstep(.42,.89,abs(NORMAL.y));
				buckle_strength=max(buckle_strength,top_mask);
				fold_slope+=vec3(crease.y,0.,crease.z)*top_mask*tension;
			}
		}
	}
	VERTEX=p;
#endif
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
#ifndef FLEET_INTACT
		int row=int(clamp(floor((rest.z/shape.z+1.)*.5*shape.w),0.,shape.w-1.));
		int mask=rest.x>0.?131072:256;
		if(tall){
			if((panes[rest.y>2.55?1:0]&(1<<pane_id(rest)))!=0)discard;
		}else if((sample_row(row)&mask)!=0||load_at>.23)discard;
#endif
		ALBEDO=mix(vec3(.018,.031,.043),base,.21);
		METALLIC=.38;
		ROUGHNESS=.17;
	}
#ifndef FLEET_INTACT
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
#endif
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
		ROUGHNESS=max(ROUGHNESS,max((variant_id==1?.54:.86)*coat,.46*cab));
	}
	if(role==0 || role==1 || role==4 || role==3){
		vec2 offset=vec2(.51,.83)*panel_state.z;
		vec4 coat=texture(road_film,(rest.xz+rest.y*vec2(.67,-.58))*.337+offset);
		vec4 splash=texture(road_film,vec2(rest.z+.47*rest.x,rest.y-.24*rest.x)*.61-offset.yx);
		float veil=smoothstep(.20,.83,coat.r*.69+coat.g*.20+splash.r*.11);
		float sill=1.-smoothstep(.24,.88,rest.y+.19*(splash.r-.5));
		float radius=(variant_id>=2?.49:.366);
		float arch=1.-smoothstep(.06,.44,abs(length(vec2(abs(rest.z)-wheelbase_half,rest.y-radius))-radius-.07));
		float flank=smoothstep(.60,.91,abs(rest.x)/shape.x);
		float rear=smoothstep(.76,.97,(tall?-rest.z:rest.z)/shape.z);
		float spray=(.36*sill+.35*arch*flank+.14*rear)*(.31+.63*splash.g+.92*splash.a);
		float dirt=clamp((.025+.22*veil+.085*coat.b+spray)*(.73+.38*panel_state.z),0.,.84);
		
		float road_haze=clamp(.70*sill+.31*rear+.32*arch*flank,0.,1.);
		float stain=clamp(.105+.64*splash.g+.51*splash.a,0.,1.);
		dirt=min(.83,dirt+road_haze*stain*.22);
		if(role==4)dirt*=.31;
		vec3 dust=mix(vec3(.214,.19,.152),vec3(.124,.092,.063),min(spray,1.));
		ALBEDO=mix(ALBEDO,dust,dirt*(.26+.15*splash.g+.16*road_haze));
		METALLIC*=1.-dirt*.87;
		ROUGHNESS=mix(ROUGHNESS,.86,dirt);
	}
#ifndef FLEET_INTACT
	if(buckle_strength>.015){
		vec2 q=abs(fold_slope.x)>.001?rest.xz:rest.zy;
		vec4 flakes=texture(road_film,q*1.74+panel_state.z);
		float edge=smoothstep(.21,.83,length(fold_slope));
		float wear=smoothstep(.78,1.14,.63*edge+.61*flakes.r+.32*grain+.11*flakes.a)*buckle_strength;
		float steel=clamp(wear*1.29,0.,1.);
		ALBEDO=mix(ALBEDO*(1.-.24*edge),vec3(.31,.285,.247)*(.69+.38*grain),steel);
		METALLIC=mix(METALLIC,.91,steel);
		ROUGHNESS=mix(ROUGHNESS,.37+.23*flakes.g,steel);
		NORMAL=normalize(NORMAL-mat3(VIEW_MATRIX*MODEL_MATRIX)*clamp(fold_slope,vec3(-.72),vec3(.72))*.88);
	}
#endif
	float ash=panel_soot(rest,grain);
	ALBEDO=mix(ALBEDO,vec3(.013,.01,.008),ash);
	ROUGHNESS=mix(ROUGHNESS,.94,ash);
#ifndef FLEET_INTACT
	if(worn_patch(rest,ALBEDO,ROUGHNESS,METALLIC,NORMAL,mat3(VIEW_MATRIX*MODEL_MATRIX)))discard;
#endif
}
