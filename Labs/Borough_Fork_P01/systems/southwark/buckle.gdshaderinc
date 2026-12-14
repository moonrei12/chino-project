// UV2.x is the unbent height. Match geometric normals to permanent folds.
void buckle(inout vec3 normal,inout vec3 albedo,inout float metallic,inout float roughness,
			vec3 vertex,vec2 uv,float damage,float glass,float wear){
	vec3 face=normalize(cross(dFdx(vertex),dFdy(vertex)));
	if(dot(face,normal)<0.) face=-face;
	float slope=1.-clamp(dot(face,normal),0.,1.);
	normal=normalize(mix(normal,face,.31*damage));
	float scrape=smoothstep(.73,.99,slope*.27+wear*.71+.18*sin(uv.x*258.+uv.y*431.))*damage;
	albedo=mix(albedo,vec3(.245,.229,.205),scrape*.54);
	metallic=mix(metallic,.86,scrape);
	roughness=mix(roughness,.51,damage*.65);
	// Broken panes have silver fracture edges and dark missing panels.
	if(glass*damage<.01){return;}
	vec2 p=uv*vec2(82.,60.);
	vec2 grid=floor(p);
	vec2 f=fract(p);
	float near1=9.;
	float near2=9.;
	for(int j=-1;j<2;j++){
		for(int i=-1;i<2;i++){
			vec2 n=vec2(float(i),float(j));
			vec2 cell=grid+n;
			vec2 seed=fract(sin(vec2(dot(cell,vec2(17.3,31.1)),dot(cell,vec2(41.7,53.3))))*1475.);
			vec2 diff=n+seed-f;
			float r=dot(diff,diff);
			near2=min(near2,max(near1,r));
			near1=min(near1,r);
		}
	}
	float crack=(1.-smoothstep(.008,.044,near2-near1));
	vec3 shards=vec3(.013,.022,.024)+vec3(.27,.36,.4)*crack;
	albedo=mix(albedo,shards,damage*glass*.85);
}
