// Slots are local to hit_a mesh instance, including when cover swaps its shader.
// Integer tens encode the material. Units are accumulated game hit_wear.
instance uniform vec4 chip_a=vec4(0.);
instance uniform vec4 chip_b=vec4(0.);
instance uniform vec4 chip_c=vec4(0.);
instance uniform vec4 chip_d=vec4(0.);
instance uniform vec4 chip_e=vec4(0.);
instance uniform vec4 chip_f=vec4(0.);
void nearest_chip(vec3 hit_p,vec4 hit_slot,inout vec4 hit_best,inout float hit_dist2){
	vec3 hit_q=hit_p-hit_slot.xyz;
	float hit_r=dot(hit_q,hit_q);
	if(hit_slot.w>0. && hit_r<hit_dist2){hit_best=vec4(hit_q,hit_slot.w);hit_dist2=hit_r;}
}
bool worn_patch(vec3 hit_p,inout vec3 hit_col,inout float hit_rough,inout float hit_metal,inout vec3 hit_norm,mat3 hit_mv){
	if(chip_a.w<.5)return false;
	float hit_rr=.36;
	vec4 hit_q=vec4(0.);
	nearest_chip(hit_p,chip_a,hit_q,hit_rr);
	nearest_chip(hit_p,chip_b,hit_q,hit_rr);
	nearest_chip(hit_p,chip_c,hit_q,hit_rr);
	nearest_chip(hit_p,chip_d,hit_q,hit_rr);
	nearest_chip(hit_p,chip_e,hit_q,hit_rr);
	nearest_chip(hit_p,chip_f,hit_q,hit_rr);
	if(hit_q.w<.5)return false;
	float hit_wear=mod(hit_q.w,10.);
	vec3 hit_v=hit_q.xyz;
	float hit_radius=sqrt(hit_rr);
	float hit_grit=sin(dot(hit_v,vec3(91.,62.,141.)))*sin(dot(hit_v,vec3(-39.,97.,55.)));
	float hit_d=hit_radius*(1.+.14*hit_grit);
	if(hit_q.w>=30.){
		float hit_a=atan(hit_v.y+.38*hit_v.z+.00001,hit_v.x+.78*hit_v.z+.00001);
		float hit_edge=.18+.04*sin(7.*hit_a)+.026*sin(13.*hit_a+2.);
		if(hit_wear>=5. && hit_d<hit_edge)return true;
		float hit_lines=abs(sin(5.*hit_a+1.6*sin(3.*hit_a)+.28*hit_grit));
		float hit_web=(1.-smoothstep(.015,.055,hit_lines*hit_radius))*.87;
		hit_web=max(hit_web,.6*(1.-smoothstep(.001,.012,abs(hit_d-hit_edge*.74))));
		hit_web=max(hit_web,1.-smoothstep(.02,.057,hit_d));
		hit_web*=1.-smoothstep(.07,.18+.044*hit_wear,hit_d);
		hit_col=mix(hit_col,vec3(.55,.64,.67),hit_web);
		hit_rough=mix(hit_rough,.62,hit_web);
		return false;
	}
	bool hit_frame=hit_q.w>=10. && hit_q.w<20.;
	bool hit_steel=hit_q.w>=20.;
	float hit_sz=.041+.009*hit_wear;
	if(hit_frame && hit_wear>=7.){
		if(hit_d<.143)return true;
		hit_sz=.19;
	}
	float hit_t=hit_d/hit_sz;
	if(hit_t>=1.5)return false;
	float hit_ring=smoothstep(.28,.61,hit_t)*(1.-smoothstep(.65,1.,hit_t));
	float hit_fade=1.-smoothstep(.8,1.5,hit_t);
	vec3 hit_edge=hit_steel?vec3(.49,.47,.43):(hit_frame?vec3(.34,.2,.091):vec3(.35,.31,.26));
	hit_col=mix(hit_col,hit_col*.13+hit_edge*hit_ring*(.71+.26*hit_grit),hit_fade);
	hit_rough=mix(hit_rough,hit_steel?.38:.94,hit_fade);
	hit_metal=mix(hit_metal,hit_steel?.88:0.,hit_fade);
	hit_norm=normalize(hit_norm-(hit_mv*hit_v)*(hit_ring*.44/hit_sz));
	return false;
}