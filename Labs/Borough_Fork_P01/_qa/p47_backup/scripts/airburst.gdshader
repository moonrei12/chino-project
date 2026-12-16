shader_type spatial;
render_mode skip_vertex_transform, specular_disabled, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float age;
uniform float seed;
uniform bool impact;
uniform bool billow=false;
uniform vec3 heading;
uniform vec3 body_at;
uniform mat3 body_frame;
uniform float dryness=1.;
uniform float gain;

varying flat float view_z;
varying flat float opacity;
varying flat float kind;
varying flat float salt;
varying flat float tone;
varying flat float phase;
varying flat float roll;
varying flat float haze;
float hash(vec2 q){
	vec3 p=fract(q.xyx*vec3(.1031,.103,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float noise(vec2 p){
	vec2 i=floor(p),u=fract(p);
	u=u*u*(3.-2.*u);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),u.x),u.y);
}
void vertex(){
	float id=float(INSTANCE_ID);
	float a=hash(vec2(id+1.,seed)), b=hash(vec2(seed+8.,id)), c=hash(vec2(id+14.,seed+19.));
	float angle=(id+.55*a)*2.4;
	vec3 radial=vec3(cos(angle),0.,sin(angle));
	vec3 side=vec3(-heading.z,0.,heading.x)*((mod(id,2.)<1.)?-1.:1.);
	vec3 p=MODEL_MATRIX[3].xyz;
	vec3 drift=vec3(.83,.13,-.32);
	float size=0.;
	float dust_gain=1.;
	float t=age;
	vec2 corner=VERTEX.xy;
	salt=a;
	tone=0.;
	roll=(b-.5)*(3.+t);
	if(impact && billow){
		// World-space stems grow along fixed axes. Only after lift does the wind
		// shear the tips apart. Texture orientation stays fixed for each tuft.
		p.y=max(.09,p.y-2.16);
		roll=angle;
		if(id<22.){
			kind=0.;
			t=max(0.,age-.046*b);
			float sweep=1.-exp(-7.5*t);
			phase=t/(1.06+1.06*c);
			p+=radial*((1.6+3.42*b)*sweep+.48*t)+drift*t*.67;
			p.y+=.11+.4*sweep+.34*t;
			size=(.81+1.75*sweep+1.44*t)*(.76+.44*c);
			corner.y*=.55+.23*sweep;
			opacity=(.52+.37*c)*smoothstep(0.,.066,t)*(1.-smoothstep(.13,.98,phase));
		}else if(id<292.){
			kind=1.25;
			float lane=mod(id-22.,10.);
			float row=floor((id-22.)*.1);
			bool wisp=row>=19.;
			float u=wisp?(.12+.86*a):((row+.52+.39*(a-.5))/19.);
			float key=hash(vec2(lane+13.,seed+71.));
			float az=lane*2.39996+seed*1.32+.38*key;
			vec3 ray=vec3(cos(az),0.,sin(az));
			float reach=lane<.5?11.55:(lane<1.5?9.22:3.28+4.77*key);
			float flank=lane<.5?1.56:2.1+2.32*hash(vec2(lane,seed+9.));
			vec3 axis=vec3(0.,reach,0.)+ray*flank;
			t=max(0.,age-.018*b-.065*u-.043*key-(wisp?.09:0.));
			float rise=1.-exp(-6.05*t);
			float scatter=smoothstep(.52,2.78,t);
			float loft=smoothstep(.28,1.79,t);
			float fade=1.52+1.08*u+.84*c;
			phase=t/fade;
			float tip=smoothstep(.54,1.,u);
			float gust=smoothstep(.33,.97,t);
			float spread=(.062+.22*b+.19*(1.-u)+.34*float(wisp))*rise;
			p+=axis*(u*rise)+radial*(spread+scatter*(.52+2.18*b));
			p+=drift*loft*t*(.38+.69*u+.43*c)+ray*(.16*rise+scatter*.38);
			p.y+=.07+(.19+.41*c)*loft*t+(.49-a)*scatter*1.63;
			float widen=(1.-.63*tip)*(.72+.52*b);
			size=.26+rise*(.41+1.34*widen)+gust*(.32+.52*a)+scatter*(1.02+1.42*b);
			if(wisp)size*=.58;
			vec2 d=normalize((mat3(VIEW_MATRIX)*axis).xy+vec2(.0001));
			float thin=(.53+.24*a)*rise;
			corner=mat2(d,vec2(-d.y,d.x))*(corner*vec2(1.57-.58*gust,mix(.27+thin,1.,gust)));
			tone=clamp(.035+.95*smoothstep(.07,.91,u)+.22*(c-.5)+.09*loft,0.,1.);
			opacity=(wisp?.76:.98)*smoothstep(.0,.058,t)*(1.-smoothstep(.24+.11*b,.99,phase));
		}else{
			// Flecks break away from the plume, then drop below its silhouette.
			kind=3.;
			t=max(0.,age-.047*c);
			phase=t/(.75+.94*b);
			vec3 vel=radial*(3.6+5.9*b);
			vel.y=6.1+10.*a;
			float drag=1.+.57*t;
			p+=vel*t/drag;
			p.y-=5.15*t*t;
			vel/=drag*drag;
			vel.y-=10.3*t;
			vec2 d=normalize((mat3(VIEW_MATRIX)*vel).xy+vec2(.0001));
			corner=mat2(d,vec2(-d.y,d.x))*(corner*vec2(.061+.13*a+.31*exp(-8.*t),.048+.098*c));
			size=1.;
			opacity=(1.-smoothstep(.54,.97,phase))*step(.08,p.y);
		}
	}else if(impact && id>=96.){
		// Delayed, rolling crowns. Render the bases first, then the sunlit tops.
		kind=1.25;
		float branch=mod(id-96.,8.);
		float row=floor((id-96.)/8.);
		float u=(row+.6)/10.;
		float bias=hash(vec2(branch+2.,seed));
		float tilt=hash(vec2(seed+49.,branch+3.));
		float az=(branch+.38*bias)*2.39996+seed*1.717;
		vec3 outward=vec3(cos(az),0.,sin(az));
		float tower=branch<.5?1.:0.;
		float reach=mix(4.45+3.85*bias,11.,tower);
		t=max(0.,t-.085-.16*u-.067*b);
		phase=t/(2.21+.48*u+.64*a);
		float rise=1.-exp(-3.65*t);
		float bloom=1.-exp(-2.45*t);
		float fade=smoothstep(.77,2.33,t);
		float taper=smoothstep(.7,1.,u);
		float lobe=.5+.5*sin(row*2.81+branch*4.62+t*2.9);
		float radial_extent=mix(1.35+3.56*tilt,1.82,tower);
		p.y=max(.08,p.y-2.03);
		p+=outward*(radial_extent*u*rise+.46*fade);
		p+=radial*(.14+.41*bloom+.34*fade)*(.45+a*.64)*(1.-.42*tower);
		p+=drift*t*(.29+.71*u)+outward*(lobe-.5)*bloom*.7;
		p.y+=u*reach*rise+(.48+.47*u)*t+.36*bloom*lobe;
		size=(.56+(.83+1.28*c+.62*lobe)*bloom+.58*t)*(1.-.19*taper-.04*tower*taper);
		corner.y*=1.1;
		tone=clamp(.04+.75*u+.18*b+.12*fade+.1*tower,.05,1.);
		roll=(b-.5)*(1.+t*1.65);
		opacity=.95*smoothstep(.0,.19,t)*(1.-smoothstep(.34,1.,phase));
	}else if(id>=96.){
		// Launch dust stays at the firing pose. Bend the flanks around the hull,
		// then let four uneven groups of wisps peel away from the rear.
		kind=0.;
		vec3 right=body_frame[0];
		vec3 rear=body_frame[2];
		float flank=mod(id,2.)<1.?-1.:1.;
		bool tail=id>=118. && id<134.;
		bool deck=id>=134.;
		vec3 flow;
		float stretch;
		if(tail){
			float plume=mod(id-118.,4.);
			float layer=floor((id-118.)*.25);
			float gust=hash(vec2(seed+15.,plume+2.));
			float x=(plume-1.5)*.86+(a-.5)*.67;
			float skew=.36*sin(seed*3.21+1.4)+.32*x+.45*(b-.5);
			flow=normalize(rear+right*skew);
			t=max(0.,t-.057-.028*layer-.05*gust);
			phase=t/(1.48+.6*b+.17*gust);
			float surge=1.-exp(-(3.15+1.47*gust)*t);
			float curl=sin(t*3.3+plume*2.27+seed);
			p=body_at+rear*(2.72+.42*c)+right*x;
			p+=flow*((.59+.9*layer+1.42*gust)*surge+.6*t);
			p+=right*(.58*curl+.34*(a-.5))*surge+drift*t*(.55+.65*b);
			p.y+=.18+surge*(.26+.61*a)+t*(.09+.32*c);
			size=.69+(1.35+1.32*b)*surge+.68*t;
			stretch=.52+.24*a+.15*surge;
			opacity=(.24+.17*gust)*(.76+.39*c)*smoothstep(0.,.14,t)*(1.-smoothstep(.13,1.,phase));
		}else{
			float u=(floor((id-(deck?134.:96.))*.5)+.12+.76*a)/(deck?5.:11.);
			float arc=(u-.5)*2.48;
			float gust=.5+.5*sin(arc*4.6+seed*2.17+flank*1.7);
			flow=normalize(right*flank*cos(arc)+rear*(sin(arc)+.52*(b-.5)));
			t=max(0.,t-(deck?.016:.028)-.057*c-.04*gust);
			phase=t/(deck?.68+.57*a:1.12+.73*c);
			float surge=1.-exp(-(4.2+2.6*b)*t);
			p=body_at+rear*(sin(arc)*2.87)+right*flank*((deck?1.32:1.68)-.39*arc*arc);
			p+=flow*surge*(deck?.51+.77*b:1.21+1.57*gust+1.28*b);
			p+=rear*surge*(.66*(a-.5)+.33*sin(t*3.+arc*4.))+drift*t*(.52+a);
			p.y+=(deck?1.65:.21)+surge*(deck?.15+.49*b:.33+.66*b)+.17*t;
			size=deck?.53+surge*(.83+.83*a)+.28*t:.85+surge*(1.63+1.74*a)+.57*t;
			stretch=.55+.33*c;
			opacity=(deck?.26:.38)*(.68+.54*b)*smoothstep(.0,.092,t)*(1.-smoothstep(.08,1.,phase));
		}
		vec2 axis=normalize((mat3(VIEW_MATRIX)*flow).xy+vec2(.0001));
		corner=mat2(axis,vec2(-axis.y,axis.x))*(corner*vec2(1.23-.17*phase,stretch));
		opacity*=mix(.48,1.,dryness);
		dust_gain=.30*(deck ? 1. : .50); // 30% of prior hull haze, preserving the lower/rear reduction.
	}else if(!impact){
		// Separate roadside dust, the pale plume and the momentary light.
		// Keep the whole trail at its emission point as the player moves.
		if(id<40.){
			kind=0.;
			float w=sin(angle+seed);
			float lift=1.-exp(-5.7*t);
			float progress=1.-exp(-(6.8+4.*a)*t);
			vec3 sweep=radial*(.36+.69*b)+heading*(.1+.25*a);
			p+=sweep*progress*5.7+drift*t;
			p.y=.22+lift*(.24+.48*a)+.27*t;
			phase=t/(1.1+.92*b);
			size=(1.05+lift*(2.4+1.52*c)+.34*t);
			vec2 ray=normalize((mat3(VIEW_MATRIX)*sweep).xy+vec2(.0001));
			corner=mat2(ray,vec2(-ray.y,ray.x))*(corner*vec2(1.06,.56+.24*a));
			opacity=(.23+.14*c+.07*w)*smoothstep(.0,.074,t)*(1.-smoothstep(.10,1.,phase));
		}else if(id<84.){
			kind=1.;
			// A narrow connected ribbon opens up into larger rolling wisps.
			float u=(id-40.+.42*b)/44.;
			float bloom=1.-exp(-3.7*t);
			float extension=1.-exp(-16.*t);
			float unravel=smoothstep(.14,1.26,t);
			float width=.11+.76*u*u;
			float splay=width*(.18+.98*bloom);
			float along=(.12+4.22*u)*extension+t*(.39+u*.79);
			p+=heading*(along+unravel*(a-.5)*1.28);
			p+=side*((b-.25)*splay+.56*unravel*a);
			p.y+=(c-.5)*splay+.39*t*t*(.35+.67*b);
			p+=drift*t*(.48+a*.66);
			phase=t/(1.28+.69*u+.84*c);
			float release=1.-smoothstep(.07+.31*u,.74+.64*u,t);
			size=.21+(.24+1.04*u)*extension+(.32+1.54*u)*bloom+t*(.65+.78*a);
			opacity=(.34+.30*release)*smoothstep(.0,.069,t)*(1.-smoothstep(.07,1.,phase));
			opacity*=mix(.11,1.,mix(smoothstep(.03,.40,u),1.,release));
			opacity*=.68+.32*b;
		}else{
			kind=2.;
			float u=(id-84.)/12.;
			phase=t/(.057+.036*b);
			float reach=1.-exp(-54.*t);
			p+=heading*(.09+u*reach*3.43)+side*(b-.5)*.34*u;
			p.y+=.32*u*(a-.5);
			size=(.29+u*(.86+.48*b))*(1.+.2*reach);
			opacity=(1.-smoothstep(.12,1.,phase))*(1.-.52*u);
		}
	}else if(id<18.){
		// A low, uneven skirt of road dust under the rising columns.
		kind=0.;
		phase=t/(1.15+.94*a);
		float sweep=1.-exp(-8.3*t);
		p+=radial*sweep*(2.1+3.3*b)+drift*t*.6;
		p.y=.26+sweep*(.18+.56*c)+.21*t;
		size=(1.28+2.75*sqrt(t))*(.87+.57*c);
		corner.y*=.72;
		opacity=(.42+.34*c)*(1.-smoothstep(.14,1.,phase))*smoothstep(0.,.076,t);
	}else if(id<66.){
		// Six overlapping tufts share the same path in each of eight plumes.
		kind=1.;
		float strand=mod(id-18.,8.);
		float u=(floor((id-18.)/8.)+.65)/6.;
		float bias=hash(vec2(strand+2.,seed));
		float tilt=hash(vec2(seed+49.,strand+3.));
		float az=(strand+.38*bias)*2.39996+seed*1.717;
		vec3 outward=vec3(cos(az),0.,sin(az));
		float r=1.24+3.36*tilt;
		float h=3.4+3.3*bias-1.22*tilt;
		vec3 axis=outward*r+vec3(0.,h,0.);
		t=max(0.,t-.028*c-.024*bias);
		phase=t/(1.75+.61*u+.88*b);
		float rise=1.-exp(-t*(5.6+3.5*bias));
		float spread=1.-exp(-2.1*t);
		float loose=smoothstep(.34,1.67,t);
		p.y=max(.17,p.y-1.92);
		p+=axis*u*rise+radial*(.15*rise+.72*loose)*a;
		p+=drift*t*(.49+.63*u)+outward*t*.31;
		p.y+=t*(.29+.39*c)-loose*u*.77;
		size=(.68+rise*(.86+.68*a)+spread*(.53+1.54*b)+t*.62);
		vec2 screen_axis=normalize((mat3(VIEW_MATRIX)*axis).xy+vec2(.0001));
		corner=mat2(screen_axis,vec2(-screen_axis.y,screen_axis.x))*(corner*vec2(1.51-.48*spread,.54+.52*spread));
		tone=clamp(.045+.79*u+.13*a+.16*loose,0.,1.);
		opacity=(.94-.21*loose)*smoothstep(.0,.043,t)*(1.-smoothstep(.14,1.,phase));
	}else{
		// Small dark specks, stretched early, tumbling as they fall.
		kind=3.;
		phase=t/(.77+.79*b);
		vec3 velocity=radial*(3.4+9.1*a);
		velocity.y=3.+9.*c;
		p.y=max(.14,p.y-1.92);
		float drag=1.+.83*t;
		p+=velocity*t/drag;
		p.y-=5.8*t*t;
		velocity/=drag*drag;
		velocity.y-=11.6*t;
		vec2 axis=normalize((mat3(VIEW_MATRIX)*velocity).xy+vec2(.0001));
		float turn=(a-.5)*t*16.;
		axis=mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*axis;
		corner=mat2(axis,vec2(-axis.y,axis.x))*(corner*vec2(.1+.14*a+.6*exp(-7.*t),.045+.082*b));
		size=1.;
		opacity=(1.-smoothstep(.53,1.,phase))*step(.09,p.y);
	}
	vec3 v=(VIEW_MATRIX*vec4(p,1.)).xyz;
	view_z=v.z;
	// Keep initial grit, then let even slow wisps soften before they expand.
	haze=0.;
	if(impact && billow && kind<1.5){
		haze=smoothstep(.53,1.82,age+.26*phase);
	}
	if(kind==1.25)opacity*=smoothstep(1.5,5.5,-v.z);
	if(opacity<=(haze>0.?.003:.014))size=0.;
	opacity*=dust_gain; // Preserve the original particle lifetime and silhouette.
	// Feed the displaced vertex to the clustered light and shadow passes too.
	VERTEX=v+vec3(corner*size,0.);
	NORMAL=vec3(0.,0.,1.);
}
void fragment(){
	vec2 p=(UV-.5)*2.;
	float r2=dot(p,p);
	if(r2>=1.)discard;
	// Soften the intersection of dust billboards with the street and scenery.
	float soft=1.;
	if(kind<1.5){
		float raw=textureLod(depth_tex,SCREEN_UV,0.).r;
		vec4 scene=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,raw,1.);
		soft=smoothstep(.0,kind<.5?.56:.38,view_z-scene.z/scene.w);
		if(soft<.01)discard;
	}
	vec3 color;
	vec3 glow=vec3(0.);
	float alpha;
	float bump=0.;
	if(kind>2.5){
		color=vec3(.058,.048,.038)*(.45+salt);
		glow=vec3(.34,.21,.1)*gain*exp(-age*21.);
		alpha=1.-smoothstep(.05,1.,r2);
	}else{
		float s=sin(roll),c=cos(roll);
		vec2 q=mat2(vec2(c,s),vec2(-s,c))*p*2.2+vec2(37.*salt,phase);
		float low=noise(q);
		float f=low;
		if(haze<1.){
			f=.52*low+.26*noise(q*2.13-phase)+.14*noise(q*4.33)+.08*noise(q*9.5);
		}
		bump=f-.5;
		float density=1.-sqrt(r2)+.96*(f-.54);
		alpha=smoothstep(.09,.72,density)*(1.-smoothstep(.64,1.,r2));
		if(!impact){
			float curl=smoothstep(.04,.68,density+.06*(f-.5));
			if(kind>1.5){
				color=vec3(0.);
				glow=mix(vec3(2.7,1.56,.78),vec3(6.1,5.45,4.66),curl)*gain;
				alpha*=smoothstep(.04,.47,density);
			}else if(kind>.5){
				float roll_light=clamp(.76+.53*f-.25*p.y+.21*salt,.36,1.43);
				vec3 smoke=mix(vec3(.72,.715,.684),vec3(.30,.308,.319),smoothstep(.035,.57,phase));
				color=smoke*roll_light;
				glow=vec3(.72,.61,.52)*exp(-phase*42.)*gain;
				alpha*=.42+.92*f;
			}else{
				color=vec3(.435,.356,.269)*(.52+.87*f-.22*p.y+.16*salt);
				alpha*=.44+.86*f;
			}
		}else if(billow && kind>1.12){
			// Advect fine noise through a stationary, uneven contour.
			float loose=smoothstep(.2,.94,phase);
			float grit=.5;
			float fiber=.5;
			if(haze<1.){
				grit=noise(q*8.21+vec2(salt,-age*.5));
				fiber=noise(q*18.92+vec2(0.,-age));
			}
			float edge=1.-length(p)+.94*bump+.23*(grit-.5)+.08*(fiber-.5);
			vec3 shade=mix(vec3(.022,.019,.016),vec3(.62,.585,.492),tone*tone);
			color=shade*clamp(.82-.43*p.y+.18*p.x+1.04*bump+.31*(grit-.5),.26,1.54);
			alpha=smoothstep(.045+.16*loose,.39+.27*loose,edge)*(1.-smoothstep(.53,1.,r2));
			alpha*=1.-loose*(.36+.58*(1.-grit));
		}else if(kind>1.12){
			// Soft self-shading and lobed contours replace the early grainy spray.
			float edge=1.-length(p)+.76*(f-.51);
			float cap=smoothstep(.12,.98,tone);
			float light=clamp(.77-.51*p.y+.14*p.x+.78*(f-.5),.21,1.38);
			vec3 shadow=vec3(.025,.023,.021);
			vec3 sun=vec3(.59,.572,.49);
			color=mix(shadow,sun,cap*cap)*light;
			alpha=smoothstep(.075,.44+.14*phase,edge)*(1.-smoothstep(.56,1.,r2));
		}else{
			float grit=haze<1.?noise(q*17.+vec2(0.,age*.77)):.5;
			float light=clamp(.22+1.22*f-.37*p.y+.34*(grit-.5),.25,1.56);
			vec3 earth=mix(vec3(.013,.012,.011),vec3(.30,.28,.245),smoothstep(.38,1.,tone));
			color=(kind<.5?vec3(.18,.155,.127):earth)*light;
			glow=vec3(.64,.37,.16)*exp(-age*18.)*gain;
			alpha=smoothstep(.04,.63,density+.16*(grit-.5))*(1.-smoothstep(.58,1.,r2));
			alpha*=.77+.35*f;
		}
		if(haze>0.){
			// Feather density, lighting and normals together. High-frequency noise
			// in any one of them makes a visibly stippled silhouette at low alpha.
			float veil=exp2(-5.4*r2)*(1.-smoothstep(.54,1.,r2));
			float modulation=1.+.23*(low-.5);
			float aerial=kind<.5?.27:mix(.44,.19,smoothstep(.3,.91,phase));
			alpha=mix(alpha,veil*aerial*modulation,haze);
			float height=smoothstep(.05,.93,tone);
			vec3 mist=mix(vec3(.109,.098,.086),vec3(.51,.493,.452),height);
			color=mix(color,mist*(.93-.09*p.y+.08*(low-.5)),haze);
			bump*=1.-haze;
		}
	}
	if(impact && billow && kind<1.5){
		// A short warm core gives way to earth shadow and pale sunlit curls.
		float heat=exp(-age*12.)*(1.-smoothstep(.13,.93,r2));
		glow+=vec3(1.97,.66,.12)*heat*gain*(kind<.5?.38:1.);
		color*=mix(vec3(.73,.64,.55),vec3(1.09,1.03,.98),smoothstep(.11,.79,tone));
	}
	NORMAL=normalize(vec3(p.x+.45*bump,-p.y-.51*bump,sqrt(max(.035,1.-r2))));
	if(haze>0.)NORMAL=normalize(mix(NORMAL,vec3(0.,0.,1.),.84*haze));
	ALBEDO=color;
	EMISSION=glow;
	ALPHA=clamp(alpha*opacity*soft,0.,1.);
}

// A wrapped diffuse response keeps backlit dust readable. ATTENUATION
// contains Godot's actual shadow lookup and distance attenuation.
void light(){
	float side=clamp(.5+.5*dot(NORMAL,LIGHT),0.,1.);
	float rim=pow(max(0.,dot(-VIEW,LIGHT)),4.)*.16;
	DIFFUSE_LIGHT+=LIGHT_COLOR*(ATTENUATION/PI)*(.16+.41*side+rim);
}
