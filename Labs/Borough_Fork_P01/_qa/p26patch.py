from pathlib import Path
import shutil
bak=Path('_qa/p26_backup')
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

edit("scripts/main.gd",[
('var h=flights.trace(self,a,dir,distance,s.actor_gap)','''var h=flights.trace(self,a,dir,distance,s.actor_gap)
		if fixture_damage:
			var fixture=fixture_damage.along(a,dir,h.range)
			if fixture:
				h.point=fixture.point
				h.range=a.distance_to(h.point)
				h.vehicle=null
				h.wall={}
				h.id=-1
				h.group=null
				h.fixture=true'''),
('if h and (h.id>=0 or h.wall or h.vehicle):','if h and (h.id>=0 or h.wall or h.vehicle or h.has("fixture")):'),
('var surface_hits\n','var surface_hits\nvar fixture_damage\n'),
('var count=flights.area(self,h.point,h.dir)','if fixture_damage:fixture_damage.explosion(h.point,h.dir)\n\tvar count=flights.area(self,h.point,h.dir)'),
('light.visible=night and not life.disabled','light.visible=night and not life.disabled and not light.has_meta("lamp_failed")')])
edit("scripts/fork.gd",[('surface_hits.setup(self)','''surface_hits.setup(self)
	fixture_damage=preload("res://scripts/fixture_damage.gd").new()
	add_child(fixture_damage)
	fixture_damage.setup(self)''')])
edit("scripts/borough_night.gd",[('for lamp in street:lamp.visible=night','for lamp in street:lamp.visible=night and not lamp.has_meta("lamp_failed")')])
edit("scripts/opal_street.gdshader",[("height = VERTEX.y;", "if(COLOR.r<.05)glass_white=vec3(.006);\n    height = VERTEX.y;")])
edit("scripts/row_frontage.gd",[
('lamp.set_meta("window_bits",bits)','''lamp.set_meta("room_panel",detail)
		lamp.set_meta("room_bit",1<<(level*4+k))
		lamp.set_meta("window_bits",bits)'''),
('lamp.visible=(upper_broken','lamp.visible=not lamp.has_meta("lamp_failed") and (upper_broken'),
('lamp.visible=(mask&bits)==0','lamp.visible=not lamp.has_meta("lamp_failed") and (mask&bits)==0')])
edit("scripts/borough_apex.gd",[
('lamp.set_meta("slot",slot)','lamp.set_meta("bulb_position",Vector3(item[2],item[3],item[4]))\n\t\tlamp.set_meta("slot",slot)'),
('light.visible=enabled and not (mask','light.visible=enabled and not light.has_meta("lamp_failed") and not (mask')])
edit("scripts/borough_rows.gdshader",[('EMISSION=mix(vec3(.39,.21,.065),vec3(.152,.11,.066),night_mix)*foil;', 'EMISSION=mix(vec3(.39,.21,.065),vec3(.152,.11,.066),night_mix)*foil*(1.-shop_power.z);')])
edit("scripts/borough_apex.gdshader",[
('instance uniform int weather_zone=0;', '''instance uniform int weather_zone=0;
instance uniform ivec2 failed_bulbs=ivec2(0);
instance uniform int dim_displays=0;
instance uniform int dark_rooms=0;'''),
('light*=mix(1.,room_hit.z,district_fx.w);','''light*=mix(1.,room_hit.z,district_fx.w);
        int room_id=s<=.012 ? 0 : (building.x<0.?1:9)+int(clamp(floor(s/2.7),0.,7.));
        if((dark_rooms&(1<<room_id))!=0)light=vec3(0.);'''),
('EMISSION+=vec3(.29,.31,.32)*spider;', '''// The local bulb number is baked into the lamp mesh's unused colour alpha.
 if(surface_id==0 && glow>1.){
    int lamp_number=int(round(COLOR.a*255.));
    int bank=lamp_number<24 ? failed_bulbs.x : failed_bulbs.y;
    if((bank&(1<<(lamp_number%24)))!=0){
        ALBEDO=vec3(.036,.031,.026);
        ROUGHNESS=.8;
        EMISSION=vec3(0.);
    }
 }
 if(dim_displays!=0 && (surface_id==7 || (surface_id==0 && glow>0. && glow<1.))){
    int shop_id=s<=.012 ? 0 : (building.x<0.?1:9)+int(clamp(floor(s/2.7),0.,7.));
    if((dim_displays&(1<<shop_id))!=0)EMISSION*=.045;
 }
 EMISSION+=vec3(.29,.31,.32)*spider;''')])
edit("scripts/surface_hits.gd",[
('var target=pick(start,aim,160.,false)','''var target=pick(start,aim,160.,false)
	if g.fixture_damage:
		var selected_lamp=g.fixture_damage.under_cursor(start,aim)
		if selected_lamp:target=selected_lamp'''),
('if not seen:return\n\tapply(seen,selected)','''if target.has("fixture") and g.fixture_damage.clear_to(source,target.fixture,true):
		seen=target
	if not seen:return
	apply(seen,selected)'''),
('match h.type:\n\t\t"upper","pane":','''match h.type:
		"lamp":
			g.fixture_damage.strike(h.fixture,amount)
			return
		"upper","pane":''')])
edit("scripts/coax.gd",[
('var end:float=solid.range','''var end:float=solid.range
	var light_hit={}
	if g.fixture_damage:
		light_hit=g.fixture_damage.aux_target(origin,dir,end)
		if light_hit:end=origin.distance_to(light_hit.point)'''),
('visual_target=g.surface_hits.aux_contact(solid,origin,visual_target)','''if light_hit:
			g.surface_hits.apply(light_hit,g.surface_hits.Mode.AUX)
			visual_target=light_hit.point
		else:visual_target=g.surface_hits.aux_contact(solid,origin,visual_target)''')])

edit("systems/southwark/coachwork.gdshader",[
("instance uniform float charred=0.;","""instance uniform float charred=0.;
instance uniform int failed_lenses=0;"""),
("if(charred>0.){","""if(failed_lenses!=0){
		int side=(impact_rest.x<0.?0:1)+(impact_rest.z<0.?0:2);
		if((failed_lenses&(1<<side))!=0){
			bool bus=(failed_lenses&16)!=0;
			vec3 q=abs(impact_rest)- (bus?vec3(.88,.818,5.30):vec3(.625,.74,2.27));
			vec3 bound=bus?vec3(.229,.12,.069):vec3(.207,.107,.112);
			if(all(lessThan(abs(q),bound))){
				float shards=fract(sin(dot(floor(impact_rest.xy*52.),vec2(7.77,19.6)))*4151.);
				ALBEDO=ALBEDO*.035+vec3(.015,.014,.013)*shards;
				METALLIC=.13;
				ROUGHNESS=.74;
				CLEARCOAT=0.;
			}
		}
	}
	if(charred>0.){""")])
