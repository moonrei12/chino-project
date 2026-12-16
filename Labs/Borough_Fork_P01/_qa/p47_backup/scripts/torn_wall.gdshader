shader_type spatial;
#ifdef SOLID_RETURN
render_mode cull_back;
#else
render_mode cull_disabled;
#endif
uniform sampler2D weather:repeat_enable,filter_linear;
uniform sampler2D fracture:repeat_enable,filter_linear_mipmap;
instance uniform float curve_depth=0.;
varying vec3 p;
varying vec3 lining;
varying vec3 wn;
varying float cavity_depth;
void vertex(){
	lining=VERTEX;
#ifndef SOLID_RETURN
	if(curve_depth>0.){
		float theta=VERTEX.z/2.12;
		float depth=VERTEX.x*curve_depth/3.;
		float arc_radius=2.12-min(depth,1.75);
		float c=cos(theta),s=sin(theta);
		VERTEX.x=2.12-arc_radius*c+max(0.,depth-1.75);
		VERTEX.z=arc_radius*s;
		NORMAL.xz=mat2(vec2(c,-s),vec2(s,c))*NORMAL.xz;
	}
#endif
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=NORMAL;
	cavity_depth=VERTEX.x;
}
void fragment(){
	vec2 uv=vec2(p.x*.87-p.z*.50,p.y);
	if(abs(wn.x)>.62)uv.x=.47*p.x+.88*p.z;
	if(abs(wn.y)>.66)uv=p.xz;
#ifndef SOLID_RETURN
	if(curve_depth>0.){
		uv=abs(wn.y)>.66 ? p.xz : vec2(lining.z*max(.18,1.-curve_depth*clamp(lining.x*.3333,0.,1.)/2.12),p.y);
	}else
#endif
	if(abs(wn.x)>.62){
		uv.x=lining.z;
	}
	uv.x+=UV.x;
	vec3 dust=texture(weather,uv*.53).rgb;
	vec4 a=texture(fracture,uv*.45).rgba;
	vec4 b=texture(fracture,uv*1.92).rgba;
	float h=UV.y;
	vec3 base=COLOR.rgb;
	float cavity=1.;
	float rough=.94;
	if(h>1.5 && h<2.5){
		vec2 q=vec2(uv.x,uv.y)*vec2(3.86,10.41)+.035*(b.rb-.5);
		q.x+=mod(floor(q.y),2.)*.5;
		float tint=texture(weather,(floor(q)+.5)*.071).r;
		vec2 edge=abs(fract(q)-.5);
		float mortar=smoothstep(.442,.499,max(edge.x,edge.y));
		base=mix(base*(.34+tint*1.22),vec3(.18,.148,.12),mortar);
		float plaster=smoothstep(.57,.615,.64*dust.r+.19*dust.g+.12*a.r+.18*b.r-.096*a.g);
		base=mix(base,vec3(.255,.194,.139),plaster);
		cavity*=1.-.47*mortar*(1.-plaster);
	}else if(h>2.5){
		rough=.66;
		METALLIC=.24;
	}else if(h>.7){
		base*=vec3(.89,.87,.83);
	}
	float crack=smoothstep(.65,1.,a.g+.12*b.g)*smoothstep(.19,.68,dust.r);
	float dirt=.52+.37*dust.b+.29*dust.g+.35*(b.r-.5)+.35*(a.r-.5);
	float high=smoothstep(2.58,3.52,p.y);
	float low=1.-smoothstep(.05,1.37,p.y);
	ALBEDO=base*mix(1.14,.49,smoothstep(.31,2.75,cavity_depth))*dirt*(1.-.22*low-.24*high)*(1.-.73*crack);
	ROUGHNESS=rough;
	AO=cavity*(1.-.25*high-.23*low-.31*crack);
	AO_LIGHT_AFFECT=.42;
	vec2 n=.55*(a.ba-.5)+.53*(b.ba-.5);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(n.x,n.y,-n.x*.4));
}
