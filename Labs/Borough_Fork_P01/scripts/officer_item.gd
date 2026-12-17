extends Node3D
# Small fictional slot silhouettes and sound cues for the quarter-view camera.
var sound=AudioStreamPlayer3D.new()
var flash=Node3D.new()

func build(hand:BoneAttachment3D,slot:int):
	hand.add_child(self)
	name="Sidearm" if not slot else "LongArm"
	visible=false
	var ink=finish(Color("39404a"),.36,.48)
	var edge=finish(Color("667078"),.47,.3)
	var trim=finish(Color("8f6742"),.12,.58)
	if slot==0:
		block(Vector3(0,.055,.043),Vector3(.053,.191,.058),ink)
		block(Vector3(0,.053,.073),Vector3(.042,.17,.013),edge)
		block(Vector3(0,-.022,-.02),Vector3(.042,.055,.115),trim)
	else:
		block(Vector3(0,.095,.063),Vector3(.078,.46,.094),ink)
		# Close the empty space visibly crossing the avatar's palm.
		block(Vector3(0,-.009,-.031),Vector3(.033,.040,.097),ink)
		block(Vector3(0,-.196,.032),Vector3(.063,.185,.11),trim)
		block(Vector3(0,.171,.106),Vector3(.047,.31,.022),edge)
		block(Vector3(0,.406,.074),Vector3(.034,.23,.033),edge)
		block(Vector3(0,.108,-.032),Vector3(.054,.079,.14),ink)
		block(Vector3(0,.013,.139),Vector3(.039,.118,.05),ink)
		position=Vector3.ZERO
		rotation.x=-.24
	add_child(flash)
	flash.position=Vector3(0,.56 if slot else .18,.073 if slot else .05)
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

func block(at:Vector3,extent:Vector3,mat:Material):
	var m=MeshInstance3D.new()
	# Chamfer the prop silhouettes so the edges catch the street lighting.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim=[Vector2(-.74,-1.),Vector2(.74,-1.),Vector2(1.,-.67),Vector2(1.,.67),Vector2(.74,1.),Vector2(-.74,1.),Vector2(-1.,.67),Vector2(-1.,-.67)]
	var lower=[]
	var upper=[]
	for q in rim:
		lower.append(Vector3(q.x,-1.,q.y)*extent*.5)
		upper.append(Vector3(q.x,1.,q.y)*extent*.5)
	st.set_smooth_group(-1)
	for k in rim.size():
		var j=(k+1)%rim.size()
		for v in [lower[k],lower[j],upper[k],upper[k],lower[j],upper[j],lower[j],lower[k],Vector3.DOWN*extent*.5,upper[k],upper[j],Vector3.UP*extent*.5]:
			st.add_vertex(v)
	st.generate_normals()
	st.index()
	m.mesh=st.commit()
	m.position=at
	m.material_override=mat
	add_child(m)

func finish(c:Color,metal:float,rough:float):
	var mat=StandardMaterial3D.new()
	mat.albedo_color=c
	mat.metallic=metal
	mat.roughness=rough
	return mat
