from pathlib import Path
import shutil
bak=Path('_qa/p22_backup')
def original(name):return (bak/name).read_text(encoding='utf8')
def write(name,text):(Path("scripts")/name).write_bytes(text.encode('utf8'))
write("row_frontage.gd",original("row_frontage.gd"))
s=original("shop_debris.gd").replace('		instance.extra_cull_margin=2.4','''		if slot==0:
			# The round nose bends beyond the source XZ bounds.
			instance.extra_cull_margin=2.4
		else:
			# Straight piles contract in XZ. Lift <= 1.24 m + .085 m bounce.
			var box=instance.mesh.get_aabb()
			box.size.y+=1.4
			instance.custom_aabb=box.grow(.05)''').replace('		instance.create_tween().tween_method(func(t):instance.set_instance_shader_parameter("elapsed",t),0.,1.65,1.65)','''		# Last chip settles at .37 * max(UV.x) + .71 <= 1.08 seconds.
		var tween=instance.create_tween()
		tween.tween_method(func(t):instance.set_instance_shader_parameter("elapsed",t),0.,1.1,1.1)
		if slot!=0:
			tween.tween_callback(func():
				instance.custom_aabb=AABB()
				instance.extra_cull_margin=.05
			)''')
write('shop_debris.gd',s)
s=original("ruin.gdshader")
i=s.index(" float t=clamp")
j=s.index(" if(rounded)")
s=s[:i]+''' // Keep one shared double-sided batch for partial and full openings.
 float settle=1.;
 float displacement=0.;
 if(elapsed<1.09){
    float t=clamp((elapsed-.37*max(UV.x,0.))/.71,0.,1.);
    settle=smoothstep(.04,.65,t);
    float lift=(UV.x<0.?0.:.32+UV.x*.92)*(1.-t*t);
    displacement=lift+max(0.,sin(t*18.8))*t*(1.-t)*.34;
 }
 p.y*=mix(.46,1.,magnitude)*(.16+.84*settle);
 p.y+=displacement;
 p.z*=p.z<0.?min(1.,(breach_depth+.12)/1.95):(.56+.44*magnitude)*(.57+.43*settle);
'''+s[j:]
write("ruin.gdshader",s)
