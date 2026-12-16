from pathlib import Path
import shutil
bak=Path('_qa/p27_backup')
bak.mkdir(exist_ok=True)
def edit(name, changes):
    file=Path(name)
    original=bak/file.name
    if not original.exists():shutil.copyfile(file,original)
    s=original.read_text(encoding='utf8')
    for key,val in changes:
        assert s.count(key)==1,(name,key,s.count(key))
        s=s.replace(key,val)
    file.write_bytes(s.encode('utf8'))


edit("scripts/fixture_damage.gd",[
("\tstreet()\n","\tstreet()\n\tg.night_street.bind_glass(g.night)\n"),
("func under_cursor(start:Vector3,dir:Vector3):",'''var near_lamp={}
const GLANCING=.42
const SPLINTER=1.52
func under_cursor(start:Vector3,dir:Vector3,collect=false):
	var margin=GLANCING'''),
("		if (diff-dir*t).length_squared()>f.radius*f.radius:continue",'''		var gap=(diff-dir*t).length_squared()
		if gap>f.radius*f.radius:
			if collect and f.kind!="headlamp" and gap<(f.radius+margin)*(f.radius+margin) and available(f) and clear_to(start,f):
				margin=sqrt(gap)-f.radius
				near_lamp=f
			continue'''),
("limit:float):\n\tif g.mouse_active:","limit:float):\n\tnear_lamp={}\n\tif g.mouse_active:"),
("var selected=under_cursor(eye,view)",'''var selected=under_cursor(eye,view,true)
		if near_lamp:
			var flat=eye+view*((g.tip_node.to_global(g.tip_offset).y-eye.y)/view.y)
			var aim_dir=(flat-g.tank.global_position).slide(Vector3.UP).normalized()
			var distance=origin.distance_to(near_lamp.pos)
			if selected or aim_dir.dot(dir)<=.992 or distance>minf(g.coax.REACH,limit+SPLINTER) or not clear_to(origin,near_lamp):
				near_lamp={}'''),
("func along(start:",'''# Only environmental fixtures see the extra event. Never shorten an actor trace.
func aux_splash(origin:Vector3,point:Vector3,impact:bool):
	var pick=near_lamp
	near_lamp={}
	if pick and available(pick):
		trip(pick,"fragment")
		return
	if not impact:return
	var best=SPLINTER*SPLINTER
	var source=point+point.direction_to(origin)*.12
	for f in nearby(point,SPLINTER):
		if f.dead or f.kind=="headlamp":continue
		var d=locate(f).distance_squared_to(point)
		if d>=best or not available(f) or not clear_to(source,f):continue
		pick=f
		best=d
	if pick and available(pick):trip(pick,"fragment")

func along(start:''')])
edit("scripts/coax.gd",[
("else:visual_target=g.surface_hits.aux_contact(solid,origin,visual_target)",'''else:visual_target=g.surface_hits.aux_contact(solid,origin,visual_target)
		if g.fixture_damage:
			g.fixture_damage.aux_splash(origin,visual_target,not light_hit.is_empty() or not solid.wall.is_empty() or solid.vehicle!=null)''')])
edit("scripts/borough_night.gd",[
("func apply(night:bool):",'''# Run after the fixture registry has found the emissive cylinder batches.
func bind_glass(at_night:bool):
	for entry in bulbs:
		var day=entry[2].duplicate()
		day.set_shader_parameter("daylight",true)
		day.set_shader_parameter("day_energy",entry[1].emission_energy_multiplier)
		entry[1]=day
		entry[0].material_override=entry[2] if at_night else day

func apply(night:bool):''')])
edit("scripts/opal_street.gdshader",[
("varying vec3 glass_white;",'''uniform bool daylight=false;
uniform float day_energy=4.1;
varying vec3 glass_white;
varying flat float failed;'''),
("if(COLOR.r<.05)glass_white=vec3(.006);",'''failed=COLOR.r<.05 ? 1. : 0.;
    if(daylight)glass_white=pow((COLOR.rgb+.055)/1.055,vec3(2.4));'''),
("    ROUGHNESS = .34;",'''    ROUGHNESS = .34;
    if(daylight){
        ALBEDO=glass_white;
        EMISSION=glass_white*day_energy;
        ROUGHNESS=.7;
    }
    if(failed>.5){
        // Opaque opal diffuser. Only the surrounding street lights and sky remain.
        ALBEDO=vec3(.39,.426,.42)*(.65+.35*band);
        EMISSION=vec3(0.);
        ROUGHNESS=.27+.09*(1.-band);
        SPECULAR=.52;
    }''')])
edit("scripts/borough_apex.gdshader",[
("ALBEDO=vec3(.036,.031,.026);\n        ROUGHNESS=.8;","ALBEDO=vec3(.31,.298,.262);\n        ROUGHNESS=.31;"),
("instance uniform int dim_displays=0;","instance uniform int dim_displays=0;\ninstance uniform ivec2 stock_loss=ivec2(0);"),
(" if ((breached|cracked|missing_glass)",''' if ((stock_loss.x|stock_loss.y)!=0 && y>.749 && y<2.98){
    int shelf=s<=.012 ? 0 : (building.x<0.?1:9)+int(clamp(floor(s/2.7),0.,7.));
    int shelf_bit=1<<shelf;
    if((stock_loss.x&shelf_bit)!=0){
        float inset=2.12-(s<=.012 ? length(building.xz) : abs(building.x)*.8660254+building.z*.5);
        bool cleared=(stock_loss.y&shelf_bit)!=0;
        if(surface_id==0 && glow>0. && glow<1.)discard;
        if(surface_id==7 && inset<1.18 && (cleared || y<1.294 && inset<.54))discard;
        if(cleared && surface_id==6 && inset>.49 && inset<.56)discard;
    }
 }
 if ((breached|cracked|missing_glass)''')])
edit("scripts/row_frontage.gd",[('"shop_layout",Vector3(obj.scale.x/width,obj.position.x/width+.5,count)','"shop_layout",Vector4(obj.scale.x/width,obj.position.x/width+.5,count,0.)')])
edit("scripts/borough_rows.gdshader",[
("vec3 shop_layout=vec3(0.)","vec4 shop_layout=vec4(0.)"),
("else{base=vec3(.076,.068,.055);}","else{base=vec3(.295,.278,.234);ROUGHNESS=.32;}"),
(" if(p.y<3.48 && (int(shop_state.x)&bit)!=0)discard;",''' if(p.y<3.48 && (int(shop_state.x)&bit)!=0)discard;
 if(kind==0 && shop_layout.w>0. && p.y<2.68 && UV.x<1.){
    int damage=int(shop_layout.w);
    float inner=abs(fract((p.x*shop_layout.x+shop_layout.y)*shop_layout.z)-.5);
    #ifdef MARKET_METAL
    if((damage&bit)!=0 && abs(p.x)>3.14 && abs(p.x)<4.56 && p.y<1.45 && p.z>-.34 && p.z<1.32)discard;
    #endif
    #ifdef MARKET_METAL
    vec2 shelf_yz=p.yz+vec2(.41,1.2);
    #else
    vec2 shelf_yz=p.yz;
    #endif
    if((damage&bit)!=0 && inner<.45 && shelf_yz.x>.59 && shelf_yz.x<2.206 && shelf_yz.y<.102 && shelf_yz.y>-1.65){
        if(shelf_yz.y>-.955 || (damage&(bit<<11))!=0)discard;
    }
 }''')])
edit("scripts/surface_hits.gd",[
("var panel_sets={}","var panel_sets={}\nvar stock=preload('res://scripts/shop_stock.gd').new()"),
("\tsetup_fx()\n","\tsetup_fx()\n\tadd_child(stock)\n\tstock.setup(g)\n"),
("\tapply(h,Mode.AUX)\n","\tapply(h,Mode.AUX)\n\tif solid.vehicle==null:stock.touch(solid.wall,solid.dir,h)\n")])
edit("scripts/shop_glaze.gdshader",[("instance uniform vec3 shop_layout;","instance uniform vec4 shop_layout;")])
