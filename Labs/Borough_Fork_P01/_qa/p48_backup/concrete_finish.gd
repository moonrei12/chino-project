extends RefCounted
# One surface per visual state. Local random stream never changes the gameplay seed.
var rng=RandomNumberGenerator.new()
var st:SurfaceTool
var mat:StandardMaterial3D

func start():
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish(parent):
	if not mat:
		mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.roughness=.97
	var n=MeshInstance3D.new()
	n.mesh=st.commit()
	n.material_override=mat
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)

func tri(a,b,c,col,normal=Vector3.BACK):
	st.set_normal(normal)
	st.set_color(col)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func crack(a:Vector3,b:Vector3,w:float,depth:int):
	var last=a
	var perp=(b-a).cross(Vector3.BACK).normalized()
	for i in range(1,10):
		var t=i/9.
		var p=a.lerp(b,t)
		if i<9: p+=perp*rng.randf_range(-.038,.038)
		var u=perp*w*(1.07-t*.86)
		var dark=Color("302c26")
		tri(last-u,last+u,p+u,dark)
		tri(last-u,p+u,p-u,dark)
		tri(last+u,last+u*1.7,p+u,Color("ada697"))
		if depth>0 and i in [3,6]:
			var end=p+(b-a)*.29+perp*(.14 if i==3 else -.12)
			crack(p,end,w*.48,depth-1)
		last=p

func pit(at:Vector3,sx,sy,count):
	var last=Vector3.RIGHT*sx
	for j in range(1,count+1):
		var a=j*TAU/count
		var d=Vector3(cos(a)*sx,sin(a)*sy,0.)*rng.randf_range(.69,1.13) if j<count else Vector3.RIGHT*sx
		var rim=Color("ae9e85") if d.y<0. else Color("413b32")
		var core=Color("64594a").lightened(rng.randf()*.07)
		tri(at,at+last*.78,at+d*.78,core)
		tri(at+last*.78,at+last,at+d,rim)
		tri(at+d,at+d*.78,at+last*.78,Color("71675a"))
		last=d

func build(parent,fixed):
	rng.seed=551
	start()
	var h=1.21 if fixed else .83
	var z=.489 if fixed else .214
	var origin=Vector3(-.03,h,z)
	if fixed:
		for v in [Vector2(.19,.68),Vector2(-.34,-.55),Vector2(.39,-.32),Vector2(-.29,.39)]:
			crack(origin,origin+Vector3(v.x,v.y,0),.012,1)
	else:
		for v in [Vector2(.48,.23),Vector2(-.54,.21),Vector2(.83,-.14),Vector2(-.36,-.21)]:
			crack(origin,origin+Vector3(v.x,v.y,0),.012,1)
		pit(origin+Vector3.BACK*.002,.12,.12,30)
	finish(parent)
	if not fixed: return
	start()
	origin.z+=.003
	pit(origin,.286,.435,48)
	for i in 180:
		var a=rng.randf()*TAU
		var r=sqrt(rng.randf())
		var p=origin+Vector3(cos(a)*.207*r,sin(a)*.31*r,.002)
		var dx=Vector3.RIGHT*rng.randf_range(.004,.023)
		var dy=Vector3.UP*rng.randf_range(.007,.027)
		var shade=Color("a79c88") if i%3==0 else Color("39342e")
		tri(p-dx,p+dy,p+dx,shade)
		tri(p-dx,p-dy,p+dx,shade.darkened(.24))
	finish(parent.get_node("Spall"))

