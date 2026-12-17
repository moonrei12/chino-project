extends Node3D
const Art=preload("res://scripts/field_art.gd")
var skin=""
var body=MeshInstance3D.new()
var sound=AudioStreamPlayer3D.new()
var flash=Node3D.new()
var lens=MeshInstance3D.new()
var emitter=MeshInstance3D.new()

var avatar_scale=1.

func build(hand:BoneAttachment3D,slot:int,visual_scale:float):
	avatar_scale=visual_scale
	hand.add_child(self)
	name="Sidearm" if not slot else "LongArm"
	visible=false
	rotation.x=-.24 if slot else 0.
	body.name="Silhouette"
	add_child(body)
	lens.name="LampLens"
	var glass=SphereMesh.new()
	glass.radius=.028
	glass.height=.042
	glass.radial_segments=10
	glass.rings=4
	lens.mesh=glass
	var white=finish(Color("fff5dd"),0.,.2)
	white.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	white.emission_enabled=true
	white.emission=Color("fff5dd")
	white.emission_energy_multiplier=2.2
	lens.material_override=white
	lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.hide()
	add_child(lens)
	emitter.name="RedEmitter"
	var diode=SphereMesh.new()
	diode.radius=.014
	diode.height=.026
	diode.radial_segments=8
	diode.rings=4
	emitter.mesh=diode
	var red=finish(Color("ff1c17"),0.,.35)
	red.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	red.emission_enabled=true
	red.emission=Color("ff0704")
	red.emission_energy_multiplier=3.
	emitter.material_override=red
	emitter.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.hide()
	add_child(emitter)
	add_child(flash)
	var flare=finish(Color("ffc578"),0.,1.)
	flare.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	flare.emission_enabled=true
	flare.emission=Color("ffab51")
	flare.emission_energy_multiplier=4.5
	for i in 3:
		var m=MeshInstance3D.new()
		m.mesh=PrismMesh.new()
		m.mesh.size=Vector3(.025,.13 if slot else .09,.046)
		m.rotation.y=i*PI/3.
		m.material_override=flare
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flash.add_child(m)
	var light=OmniLight3D.new()
	light.light_color=Color("ffbd75")
	light.light_energy=2.25
	light.omni_range=1.7
	flash.add_child(light)
	flash.hide()
	add_child(sound)
	sound.unit_size=24.
	sound.volume_db=-4.
	var clip=AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=22050
	var bytes=PackedByteArray()
	bytes.resize(12000)
	var rng=RandomNumberGenerator.new()
	rng.seed=655+slot
	var bass=0.
	for i in 6000:
		var t=i/22050.
		var n=rng.randf_range(-1.,1.)
		bass=lerpf(bass,n,.09+.045*slot)
		var s=n*.56*exp(-t*105.)+bass*1.55*exp(-t*18.)+.41*sin(t*(980.-slot*370.)+6.*sin(t*70.))*exp(-t*30.)
		bytes.encode_s16(i*2,int(clampf(s,-1.,1.)*30500.))
	clip.data=bytes
	sound.stream=clip

func show_kind(key:String):
	if skin==key:return
	skin=key
	body.mesh=Art.appearance(key)
	body.scale=Art.visual_scale(key,body.mesh.get_aabb().size,avatar_scale)
	var size=Art.light_size(key)
	lens.position=Art.lamp(key)*body.scale
	lens.scale=body.scale*size
	emitter.position=lens.position+Vector3(.039*size,.004,.006)*body.scale
	emitter.scale=body.scale*size
	flash.position=Art.tip(key)*body.scale

func finish(c:Color,metal:float,rough:float):
	var mat=StandardMaterial3D.new()
	mat.albedo_color=c
	mat.metallic=metal
	mat.roughness=rough
	return mat
