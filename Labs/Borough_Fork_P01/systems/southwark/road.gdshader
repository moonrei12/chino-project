shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tar : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_normal : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D road_orm : filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 pos;
void vertex() { pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; }
float stripe(float v,float width) {
	return 1. - smoothstep(width, width + clamp(fwidth(v)*0.75,0.013,0.069), abs(v));
}
float repeat_bar(float v,float period,float w) {float delta=abs(fract(v/period+.5)-.5)*period;return 1.-smoothstep(w,w+clamp(fwidth(v)*.75,.012,.062),delta);}
float rand2(vec2 p) {return fract(sin(dot(p, vec2(35.72,74.64)))*43758.54);}
float noise(vec2 p) {
	vec2 q=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(rand2(q),rand2(q+vec2(1,0)),f.x),mix(rand2(q+vec2(0,1)),rand2(q+1.),f.x),f.y);
}
// Nearest two angular stone cells. The difference darkens only broken edges.
vec2 aggregate(vec2 p) {
	vec2 tile=floor(p);
	vec2 f=fract(p);
	float near_d=4., far_d=4., tone=0.;
	for (int y=-1;y<=1;y++) {
		for (int x=-1;x<=1;x++) {
			vec2 v=vec2(float(x),float(y));
			vec2 jitter=vec2(rand2(tile+v),rand2(tile+v+4.71));
			vec2 off=v+.14+.72*jitter-f;
			float d=dot(off,off);
			if (d<near_d) { far_d=near_d; near_d=d; tone=jitter.x; }
			else { far_d=min(far_d,d); }
		}
	}
	return vec2(far_d-near_d,tone);
}
void fragment(){
	vec2 q = pos.xz;
	vec2 b = abs(q);
	vec2 d = min(b,abs(b-48.));
	float hw = b.x < 24. ? 9. : 5.5;
	float hd = b.y < 24. ? 7. : 5.5;
	vec2 a = q*.194;
	vec3 rock = texture(tar, a).rgb;
	float fine = texture(tar, q*.55).g;
	float macro=noise(q*.31)+.35*noise(q*.83)+.19*noise(q*2.41);
	float grain=clamp(rock.g*9.,0.,1.);
	vec3 orm = texture(road_orm,a).rgb;
	vec2 bevel = texture(road_normal,a).xy-.5;
	float pools=macro+.117*noise(q*4.0)+.027*noise(q*10.)+fine*.21;
	float wet=smoothstep(.67,.825,pools);
	float pool=smoothstep(.84,.912,pools);
	float ax=step(d.x-hw,d.y-hd);
	float along=mix(q.x,q.y,ax);
	float across=mix(d.y,d.x,ax);
	float curb=mix(hd,hw,ax)-across;
	float cross_dist=mix(d.x-hw,d.y-hd,ax);
	float lane_clear=smoothstep(2.15,2.21,cross_dist);
	float tyre= (.22+.67*noise(q*.56))*(stripe(across-1.01,.135)+stripe(across-2.77,.175)+stripe(across-5.08,.16)+stripe(across-6.63,.13))*lane_clear;
	float centre=stripe(across,.054)*repeat_bar(along,4.8,1.21);
	float lanes=stripe(across-3.8,.059)*repeat_bar(along+1.35,4.4,.84)*step(6.,mix(hd,hw,ax));
	float dots=repeat_bar(across,.6,.092)*(stripe(cross_dist-.96,.097)+stripe(cross_dist-3.25,.097));
	float side= mix(q.y-48.*round(q.y/48.),q.x-48.*round(q.x/48.),ax);
	float rel=mix(q.x-48.*round(q.x/48.),q.y-48.*round(q.y/48.),ax);
	float stop=stripe(cross_dist-3.99,.135)*step(0.,mix(1.,-1.,ax)*side*rel);
	float paint=max(max(centre,lanes)*lane_clear,max(dots,stop))*smoothstep(.18,.35,curb);
	float yellow=0.;
	if (b.x<8.1 && b.y<6.1) {
		yellow=max(max(stripe(b.x-8.,.072),stripe(b.y-6.,.072)),max(repeat_bar(q.x+q.y,3.42,.079),repeat_bar(q.x-q.y,3.42,.079)));
	}
	float red=max(stripe(curb-.23,.055),stripe(curb-.44,.055))*smoothstep(.3,.6,cross_dist);
	float chips=smoothstep(.22,.42,noise(q*4.9)+.56*noise(q*22.)+fine*.67);
	float wear=clamp((grain*.45+.08+fine*.74)*smoothstep(-.065,-.012,pos.y),0.,1.)*(.17+.83*chips);
	vec3 base=mix(rock,texture(tar,.054*q.yx).rgb,.19)*vec3(.84,.925,1.04)*(.74+macro*.25-.135*tyre);
	base*=1.-.26*wet-.14*pool;
	float arc=length((q-vec2(-2.,9.))*vec2(.96,1.));
	float skid=(stripe(arc-6.4,.132)+stripe(arc-8.08,.128))*smoothstep(.12,3.7,q.x)*(1.-smoothstep(6.3,8.1,q.y));
	base=mix(base,vec3(.59,.60,.56),paint*wear*.91);
	base=mix(base,vec3(.78,.45,.042),yellow*wear*.82);
	base=mix(base,vec3(.62,.072,.039),red*wear*.86);
	float charred=smoothstep(.012,.16,-pos.y);
	base=mix(base,vec3(.026,.023,.019)*(.41+grain),charred);
	base*=1.-.54*skid*(.56+.52*noise(q*7.));
	base*=1.-.26*stripe(curb-.04,.10);
	ALBEDO=base;
	ROUGHNESS=mix(mix(orm.g*.81,.257,wet)-.173*pool,.89,charred);
	AO=orm.r;
	METALLIC=orm.b;
	SPECULAR=.43;
	float gain=mix(3.5,.34,wet)+.86*charred;
	vec2 detail=bevel*gain;
	float scar=1.-COLOR.r;
	if (scar>.001) {
		vec2 stone=aggregate(q*6.75+vec2(fine,grain)*.48);
		float split=1.-smoothstep(.016,.085,stone.x);
		float cut=smoothstep(.04,.60,scar+.34*(stone.y-.5));
		float soil=smoothstep(.051,.207,-pos.y);
		vec3 gravel=mix(vec3(.027,.025,.023),vec3(.047,.034,.025),soil);
		gravel*=.32+stone.y*.97+grain*.63+fine*1.31;
		gravel*=1.-split*.74;
		float cavity=mix(1.,.46,smoothstep(.0,.32,-pos.y));
		vec3 lip=vec3(.019,.017,.014)*(.28+stone.y+grain)*smoothstep(.014,.14,pos.y);
		ALBEDO=mix(ALBEDO*(1.-scar*split),gravel*cavity+lip,cut);
		ROUGHNESS=mix(ROUGHNESS,.93,cut);
		AO*=mix(1.,cavity*(1.-split*.45),cut);
		detail*=1.+scar*1.33;
		if (COLOR.g<.5) {
			ALBEDO=vec3(.048,.044,.040)*(.36+COLOR.b+.52*grain);
			ROUGHNESS=.94;
			detail*=.4;
		}
	}
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(detail.x,0.,-detail.y));
}
