from pathlib import Path
p=Path("scripts/street_daylight.gd")
s=p.read_text().replace("c6d3df","c2d0df").replace("b2b6b7","a6b3c1").replace(".65 if night",".67 if night").replace(".00104 if night",".0017 if night").replace("bbb6aa","aebbc3").replace("ambient_inject=0. if night","ambient_inject=.07 if night").replace(".236 if night",".32 if night")
s=s.replace("g.night_street.apply(night)",'''environment.adjustment_enabled=night
	environment.adjustment_saturation=.88 if night else 1.
	environment.adjustment_contrast=.941 if night else 1.
	g.night_street.apply(night)''')
p.write_bytes(s.encode())
p=Path("scripts/borough_night.gd")
s=p.read_text().replace("spot.spot_angle=57.","spot.spot_angle=62.").replace("spot_angle_attenuation=1.18","spot_angle_attenuation=.90").replace("spot.light_specular=.44","spot.light_specular=.63").replace("[3.45,2.45,2.86,3.15]","[4.97,3.53,4.12,4.54]")
a=s.index('		var night=day.duplicate()')
b=s.index('		bulbs.append',a)
s=s[:a]+'''		var night=ShaderMaterial.new()
		night.shader=preload("res://scripts/opal_street.gdshader")
'''+s[b:]
p.write_bytes(s.encode())
