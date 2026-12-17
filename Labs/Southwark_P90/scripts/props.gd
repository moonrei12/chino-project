extends RefCounted
# Each rigid section shares a single vertex-coloured mesh.
var cube=BoxMesh.new().get_mesh_arrays()
var mat=StandardMaterial3D.new()
var st
func _init():
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.68
	begin()

func begin():
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)

func piece(x,y,z,w,h,d,tint,yaw=0.):
	var color=Color(tint)
	var size=Vector3(w,h,d)
	var center=Vector3(x,y,z)
	var spin=Basis(Vector3.UP,yaw)
	for i in cube[Mesh.ARRAY_INDEX]:
		st.set_color(color)
		st.set_normal(spin*cube[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(center+spin*(cube[Mesh.ARRAY_VERTEX][i]*size))

func finish(parent,pos=Vector3.ZERO):
	var part=MeshInstance3D.new()
	part.mesh=st.commit()
	parent.add_child(part)
	part.position=pos
	begin()
	return part

func handle(x,y,z):
	piece(x,y,z,.4,.094,.028,"20272b")
	for side in [-1,1]:piece(x+side*.14,y,z+.04,.032,.06,.084,"986c38")
	piece(x,y,z+.092,.32,.043,.042,"efbf75")

func build(level,p,kind):
	var base=Node3D.new()
	level.add_child(base)
	base.position=level.world(p)
	var moving
	if kind=="chest":
		piece(0,.13,0,1.45,.2,.92,"302922")
		for k in 4:
			var y=.25+k*.119
			for s in [-1,1]:
				piece(0,y,s*.414,1.45,.114,.082,"956443" if k%2 else "b17d51")
				piece(s*.684,y,0,.08,.114,.76,"906447")
		for s in [-1,1]:
			piece(s*.56,.43,.466,.098,.63,.035,"394549")
			piece(s*.56,.64,.493,.12,.13,.035,"d3ad72")
		handle(0,.43,.47)
		finish(base)
		for k in 5:piece(0,.045,.096+k*.19,1.49,.09,.182,"be8859" if k%2 else "ac7447")
		for s in [-1,1]:piece(s*.56,.102,.47,.1,.034,.96,"485153")
		piece(-.21,.098,.53,.38,.012,.22,"dfcba4")
		piece(-.21,.107,.53,.25,.007,.032,"71685a")
		moving=finish(base,Vector3(0,.67,-.475))
	elif kind=="drawer":
		piece(0,.61,-.07,1.17,1.22,.64,"35474c")
		piece(0,1.26,0,1.25,.09,.87,"8a9998")
		for k in 2:
			piece(0,.25+.38*k,.325,1.1,.355,.13,"5e7474")
			handle(0,.26+.38*k,.396)
		finish(base)
		piece(0,0,0,1.08,.045,.7,"252d30")
		for s in [-1,1]:piece(s*.528,.11,0,.026,.21,.68,"768283")
		piece(0,.17,.335,1.1,.352,.1,"708787")
		handle(0,.18,.39)
		piece(-.36,.19,.395,.195,.094,.016,"e6dbbf")
		moving=finish(base,Vector3(0,.835,0))
	else:
		for x in [-.92,.92]:
			for z in [-.35,.35]:piece(x,.93,z,.075,1.86,.076,"71858c")
		for y in [.12,.74,1.34,1.84]:
			piece(0,y,0,1.96,.072,.82,"967357")
			piece(0,y,.415,1.97,.081,.03,"a0aea5")
		for x in [-.61,-.05,.55]:
			piece(x,.375,0,.51,.43,.64,"8c7156")
			piece(x,.375,.325,.16,.43,.02,"b59f78")
		for j in 6:
			piece(-.74+.135*j,1.005,0,.12,.45,.57,"6a837c" if j%2 else "ad7350")
			piece(-.74+.135*j,1.06,.29,.066,.115,.015,"dfd3bb")
		finish(base)
		piece(0,.036,0,1.58,.072,.66,"293338")
		piece(0,.21,.33,1.6,.37,.07,"657679")
		for x in [-.77,.77]:piece(x,.14,0,.05,.25,.65,"5b676c")
		handle(0,.19,.37)
		moving=finish(base,Vector3(0,1.39,0))
	return moving

func door(level,p):
	var frame=Node3D.new()
	level.add_child(frame)
	frame.position=level.world(p)
	for s in [-1,1]:
		piece(0,1.09,s*1.025,.46,2.18,.09,"83999a")
		piece(0,.03,s*.94,.46,.054,.1,"d7b079")
	piece(0,2.2,0,.46,.088,2.14,"849295")
	finish(frame)
	piece(0,1.08,0,.135,2.15,1.98,"54686d")
	for s in [-1,1]:
		for z in [-.49,.49]:
			piece(.077*s,1.5,z,.024,.6,.75,"233944")
			piece(.094*s,1.81,z,.03,.04,.8,"a2ada5")
		piece(.084*s,.25,0,.046,.4,1.86,"344447")
		piece(.11*s,.96,.7,.1,.18,.17,"232c2f")
		piece(.18*s,.96,.57,.08,.057,.31,"e6be72")
	return finish(frame)

func pose(box,amount):
	if box.kind=="chest":box.moving.rotation.x=-1.77*amount
	else:box.moving.position.z=amount*.57

func reveal(box):
	var parent=box.moving if box.kind!="chest" else box.moving.get_parent()
	var rack=Node3D.new()
	parent.add_child(rack)
	box.display=rack
	var cols=3 if box.kind=="shelf" else 2
	for j in box.capacity:
		var item=box.contents[j]
		if item==null:continue
		var t="탄약" if item is Dictionary else item
		var c="b88649" if t=="탄약" else "68b6b7" if t=="물병" else "c8835b" if t in ["통조림","연료통","엔진 오일"] else "e1cb94"
		if t=="항생제":
			piece(0,.04,0,.18,.08,.12,"edf0e1")
			piece(.042,.081,0,.046,.004,.12,"3b927d")
		elif t.contains("붕대"):
			piece(0,.046,0,.24,.085,.19,"daddcc")
			piece(0,.093,0,.055,.014,.18,"548175")
		elif t=="물병":
			piece(0,.105,0,.115,.21,.12,c)
			piece(0,.23,0,.075,.05,.078,"eceddd")
		else:
			piece(0,.052,0,.27,.1,.17,c)
			piece(0,.103,0,.065,.009,.15,"544f47")
		var row=floori(j/cols)
		var x=(j%cols-(cols-1)*.5)*.42
		var pos=Vector3(x,.53 if box.kind=="chest" else .077,-.145+row*.275)
		var model=finish(rack,pos)
		model.name=str(j)
		model.rotation.y=.18 if j%2 else -.19
