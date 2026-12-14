extends RefCounted
# All geometry here is visual only. Each torn return belongs to an open bay.
var rng=RandomNumberGenerator.new()
var powder:StandardMaterial3D
var gradient:Gradient

func _init():
	rng.seed=41009
	var image=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var dist=Vector2(x-31.5,y-31.5).length()/31.5
			image.set_pixel(x,y,Color(1,1,1,pow(1-smoothstep(0,1,dist),1.6)*rng.randf_range(.65,1)))
	powder=StandardMaterial3D.new()
	powder.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	powder.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	powder.albedo_texture=ImageTexture.create_from_image(image)
	powder.vertex_color_use_as_albedo=true
	gradient=Gradient.new()
	gradient.offsets=PackedFloat32Array([0,.13,.59,1])
	gradient.colors=PackedColorArray([Color(.43,.35,.28,.18),Color(.58,.5,.41,.81),Color(.66,.59,.5,.23),Color(.6,.54,.45,0)])

func _dust(parent):
	var d=CPUParticles3D.new()
	d.emitting=false
	d.amount=22
	d.one_shot=true
	d.lifetime=1.45
	d.explosiveness=.89
	d.direction=Vector3(-1,.4,0)
	d.gravity=Vector3(0,-.76,0)
	d.spread=58
	d.initial_velocity_min=1.1
	d.initial_velocity_max=2.75
	d.scale_amount_min=1.2
	d.scale_amount_max=3.8
	d.color_ramp=gradient
	d.mesh=QuadMesh.new()
	d.mesh.material=powder
	d.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(d)
	d.position=Vector3(-.4,1.28,0)
	return d

func _tri(st,a,b,c):
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func _face(st,a,b,c,d):
	_tri(st,a,b,c)
	_tri(st,c,d,a)

# Closed slabs with a chipped lip. Top and bottom have opposite winding.
func _slab(parent,material,y,thick,reach):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var h=Vector3.UP*thick
	var a=Vector3(2.09,y,-1)
	var b=Vector3(2.09-reach,y,-1)
	_face(st,a,a-h,b-h,b)
	for i in range(1,14):
		var z=-1.0+i*2.0/13
		var c=Vector3(2.09,y,z)
		var d=Vector3(2.09-reach*rng.randf_range(.44,1.36),y-rng.randf_range(0,.105),z)
		_face(st,a,c,d,b)
		_face(st,a-h,b-h,d-h,c-h)
		_face(st,b,d,d-h,b-h)
		a=c
		b=d
	_face(st,b,b-h,a-h,a)
	st.generate_normals()
	var m=MeshInstance3D.new()
	m.mesh=st.commit()
	m.material_override=material
	parent.add_child(m)

func _beam(kit,parent,a,b,size,key):
	var delta=b-a
	var rotation=Basis.looking_at(delta.normalized(),Vector3.UP if absf(delta.normalized().y)<.95 else Vector3.RIGHT)
	kit.box(parent,(a+b)*.5,Vector3(size,size,delta.length()),key,rotation.get_euler())

func build(kit,art,w,i):
	var base=w.rubble
	var concrete=kit.paint("cement")
	var edges=[]
	for side in [-1,1]:
		var lip=art.group(base,Vector3(0,0,side*.996))
		edges.append(lip)
		for j in 36:
			var depth=rng.randf_range(.08,.42)
			kit.box(lip,Vector3(-.19,.1+j*.211,-side*depth*.43),Vector3(.48,.204,depth),"brick",Vector3(.0,rng.randf_range(-.06,.06),.0))
		kit.box(lip,Vector3(1.01,3.46,-side*.049),Vector3(1.94,6.92,.1),"cement")
		for level in [1.98,5.12]:
			var pivot=Vector3(-.44,level,-side*.04)
			kit.box(lip,pivot,Vector3(.093,1.93,.08),"+493e35")
			for end in [-1,1]:
				var a=pivot+Vector3.UP*end*.92
				var b=a+Vector3(-.11,-.2,-side*rng.randf_range(.22,.64))
				_beam(kit,lip,a,b,.062,"+786453")
			for k in 4:
				kit.box(lip,pivot+Vector3(.005,k*.37-.71,-side*.095),Vector3(.024,.33,rng.randf_range(.09,.3)),"+557483",Vector3(rng.randf_range(-.58,.58),0,0))
	for level in [3.62,7.47]:
		_slab(base,concrete,level,.225,rng.randf_range(.52,1.1))
		for j in 5:
			var a=Vector3(1.92,level-.125,-.82+j*.41)
			var b=a+Vector3(-rng.randf_range(.64,1.42),-.11,rng.randf_range(-.105,.105))
			_beam(kit,base,a,b,.028,"+684432")
			_beam(kit,base,b,b+Vector3(-.16,-rng.randf_range(.13,.64),.04),.027,"+684432")
		var back=Vector3(2.035,level-1.97,0)
		kit.box(base,back,Vector3(.046,3.51,1.999),"brick" if i%3==0 else "cement")
		kit.box(base,back+Vector3(-.045,-1.5,0),Vector3(.088,.29,1.995),"483f38")
		if i%2:
			kit.box(base,back+Vector3(-.04,-.56,.2),Vector3(.035,2.18,1.02),"241e1b")
			kit.box(base,back+Vector3(-.09,.53,.2),Vector3(.125,.11,1.22),"+624a34")
			for side in [-1,1]: kit.box(base,back+Vector3(-.082,-.56,.2+side*.53),Vector3(.116,2.2,.079),"+564738")
	# Dynamic debris comes from the shared pool. Only the torn edges stay fixed.
	var cracks=art.group(w.visual,Vector3(-.35,-1.93,0))
	for j in 7:
		var a=Vector3.ZERO
		for k in 4:
			var b=a+Vector3(0,cos(j*.897)*.147+rng.randf_range(-.052,.052),sin(j*.897)*.13+rng.randf_range(-.048,.048))
			_beam(kit,cracks,a,b,.014,"b1bdb9")
			a=b
	cracks.hide()
	w.cracks=cracks
	w.edges=edges
	w.dust=_dust(base)
	base.hide()

func open(walls,i):
	var w=walls[i]
	w.rubble.show()
	w.dust.restart()
	for k in range(maxi(0,i-1),mini(walls.size(),i+2)):
		if not walls[k].broken: continue
		walls[k].edges[0].visible=k==0 or not walls[k-1].broken
		walls[k].edges[1].visible=k==walls.size()-1 or not walls[k+1].broken
