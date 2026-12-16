extends RefCounted
# Authored whites in sRGB. Capture day values once; the damage systems own visibility.
var fixtures=[]
var finishes=[]
var street=[]
var bulbs=[]
const SHOP=["ffe0bb","ffebd3","f5eee0","ffd5a7"]
const HOME=["ffcf9c","ffe7c8","e7ebe4","ffdda9"]

func post(game,base:Vector3,roadward:Vector3):
	var i=street.size()
	var spot=SpotLight3D.new()
	spot.name="PavementLight"
	spot.position=base+Vector3.UP*4.57
	spot.basis=Basis.looking_at((Vector3.DOWN+.24*roadward).normalized(),roadward)
	spot.light_color=Color(["ffefd8","f3efe2","ffe8c8","edece3"][i%4])
	spot.light_energy=[4.97,3.53,4.12,4.54][i%4]
	spot.spot_angle=62.
	spot.spot_angle_attenuation=.90
	spot.spot_attenuation=1.21
	spot.spot_range=9.5
	spot.light_specular=.63
	spot.light_volumetric_fog_energy=.43
	spot.distance_fade_enabled=true
	spot.distance_fade_begin=44.
	spot.distance_fade_length=14.
	spot.shadow_enabled=false
	spot.hide()
	game.plaza.add_child(spot)
	street.append(spot)

func save_lamp(lamp:Light3D,tint:String,gain:float):
	fixtures.append([lamp,lamp.light_color,lamp.light_energy,Color(tint),gain])

func build(game):
	var apex=game.get_node("Apex")
	for light in apex.fixtures:
		var slot=int(light.get_meta("slot"))
		var role=light.get_meta("role")
		var index=slot%4
		if role=="lantern":
			save_lamp(light,"ffd3a0" if slot<9 else "ffdfb6",.78 if slot<9 else .68)
		elif role=="counter":
			save_lamp(light,"ffe6c2",.62)
		else:
			save_lamp(light,SHOP[index],[.79,.66,.74,.60][index])
	for row in game.get_children():
		if row.get_script()!=preload("res://scripts/row_frontage.gd"):continue
		for lamp in row.room_lights:
			var index=int(lamp.get_meta("room_tint"))
			save_lamp(lamp,HOME[index],[.66,.55,.42,.73][index])
		if row.hall:
			for lamp in row.lights:save_lamp(lamp,"f7edcf",.74)
		elif row.hot and not row.blaze:
			save_lamp(row.hot,"ffebd1" if row.power==6 else "ffdbac",.72)
	# Opaque, broken and camera-cut variants use the same night parameters.
	for group in [apex.materials,apex.clean_materials,game.streets.intact,game.streets.finishes]:
		for material in group.values():
			if material.shader.code.contains("uniform float night_mix"):
				finishes.append(material)
				var variant=game.cover.variants.get(material.get_instance_id())
				if variant and not finishes.has(variant):finishes.append(variant)
	# The illuminated cylinders are batched independently from the traffic signals.
	for batch in game.plaza.get_children():
		if not batch is MultiMeshInstance3D or batch.multimesh.mesh!=game.kit.tube:continue
		var day=batch.material_override
		if not day is StandardMaterial3D or not day.emission_enabled:continue
		var night=ShaderMaterial.new()
		night.shader=preload("res://scripts/opal_street.gdshader")
		bulbs.append([batch,day,night])

# Run after the fixture registry has found the emissive cylinder batches.
func bind_glass(at_night:bool):
	for entry in bulbs:
		var day=entry[2].duplicate()
		day.set_shader_parameter("daylight",true)
		day.set_shader_parameter("day_energy",entry[1].emission_energy_multiplier)
		entry[1]=day
		entry[0].material_override=entry[2] if at_night else day

func apply(night:bool):
	for entry in fixtures:
		entry[0].light_color=entry[3] if night else entry[1]
		entry[0].light_energy=entry[2]*entry[4] if night else entry[2]
	for material in finishes:material.set_shader_parameter("night_mix",1.0 if night else 0.0)
	for lamp in street:lamp.visible=night and not lamp.has_meta("lamp_failed")
	for entry in bulbs:entry[0].material_override=entry[2] if night else entry[1]
