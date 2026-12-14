shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D weather:filter_linear_mipmap,repeat_enable;
void fragment(){
 float y=1.-UV.y;
 vec2 v=vec2(UV.x,y);
 float t=TIME;
 vec3 broad=texture(weather,v*vec2(.54,.51)-vec2(.04*t,.24*t)).rgb;
 vec3 fine=texture(weather,v*vec2(1.51,1.09)+.11*broad.rg-vec2(.09*t,.43*t)).rgb;
 float billow=.59*broad.r+.41*fine.g;
 float curl=sin(9.*y-4.*t+3.*broad.b)*.045+sin(18.*y-6.*t)*.018;
 float x=abs(UV.x-.5+.44*(billow-.5)-.09*y+curl);
 float smoke=(1.-smoothstep(.03,.14+.29*y,x))*smoothstep(.18,.47,y)*(1.-smoothstep(.52,1.,y));
 float teeth=.14*sin(36.*UV.x+fine.b*3.+t*2.)+.1*cos(57.*UV.x-6.*y+t);
 float heat=.82-length(vec2(x*3.65,(y-.215)*3.86))+1.24*(broad.g-.5)+.79*(fine.r-.5)+teeth;
 float burn=smoothstep(.14,.59,heat)*smoothstep(.136,.186,y);
 vec3 tint=mix(vec3(2.4,.182,.013),vec3(5.7,2.41,.49),smoothstep(.46,1.05,heat));
 ALBEDO=mix(vec3(.018,.016,.015)*(.58+billow),tint,burn);
 ALPHA=clamp(burn+smoke*smoothstep(.17,.62,billow)*.93,0.,.96);
}