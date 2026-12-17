#include "res://scripts/surface_wear.gdshaderinc"

// Keep the native six local impact anchors and the same glass break threshold.
// The surface normal defines the tangent plane even on the sloped windscreen.
void squad_chip(vec3 p, vec3 n, inout vec3 paint, inout float roughness,
		inout float metallic, inout vec3 glow, out float cavity) {
	cavity=0.0;
	if(chip_a.w<.5) return;
	float d2=.25;
	vec4 mark=vec4(0.);
	nearest_chip(p,chip_a,mark,d2);
	nearest_chip(p,chip_b,mark,d2);
	nearest_chip(p,chip_c,mark,d2);
	nearest_chip(p,chip_d,mark,d2);
	nearest_chip(p,chip_e,mark,d2);
	nearest_chip(p,chip_f,mark,d2);
	if(mark.w<20.) return;
	vec3 v=mark.xyz;
	float level=mod(mark.w,10.);
	float fleck=sin(dot(v,vec3(113.,63.,148.)))*sin(dot(v,vec3(-92.,177.,181.)));
	float d=sqrt(d2)*(1.+.11*fleck);
	if(mark.w<30.) {
		float r=d/(.064+.008*level);
		float core=1.-smoothstep(.30,.57,r);
		float lip=smoothstep(.34,.59,r)*(1.-smoothstep(.62,.87,r));
		cavity=1.-smoothstep(.77,1.22,r);
		vec3 bare=vec3(.37,.34,.31)*(.8+.35*fleck);
		paint=mix(paint,mix(paint*.19,bare,lip),cavity);
		paint=mix(paint,vec3(.004,.003,.003),core);
		metallic=mix(metallic,lip*.68,cavity);
		roughness=mix(roughness,.83-.32*lip,cavity);
		glow+=vec3(.12,.103,.08)*lip;
	} else {
		vec3 tangent=normalize(cross(n,abs(n.y)<.93?vec3(0,1,0):vec3(1,0,0)));
		vec2 q=vec2(dot(v,tangent),dot(v,cross(n,tangent)));
		float a=atan(q.y+.00001,q.x+.00001);
		float edge=.22+level*.026+.04*sin(7.*a+level)+.029*cos(13.*a);
		float spoke=abs(sin(6.*a+1.15*sin(a*3.)+.38*sin(d*42.+a*2.)+.14*fleck));
		float lines=1.-smoothstep(.008,.040,spoke*d);
		float rings=1.-smoothstep(.001,.014,abs(d-edge*.55));
		float web=max(max(lines,.79*rings),1.-smoothstep(.025,.067,d))*(1.-smoothstep(.09,edge,d));
		paint=mix(paint,vec3(.72,.83,.88),web);
		glow+=vec3(.22,.31,.36)*web;
	}
}
