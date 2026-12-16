extends RefCounted
# Local X is the depth of the opening. Left/right batches are independently
# hidden as contiguous shop bays disappear. No individual brick nodes.
var st:SurfaceTool
var rng=RandomNumberGenerator.new()
var mat:ShaderMaterial
var straight:ShaderMaterial
var salt=0.
const CLAY=["925840","a76549","784133","95523a","8d5344","b57754","804b39","9f674b"]
const STONE=["cabda5","b6a794","a79b89","dbcaab","b0a08b"]
func r(lo,hi):return rng.randf_range(lo,hi)
func pick(p):return Color(p[rng.randi_range(0,p.size()-1)]).srgb_to_linear()
func tri(a:Vector3,b:Vector3,c:Vector3,shade:Color,kind:float):
	var norm=(c-a).cross(b-a).normalized()
	st.set_color(shade)
	st.set_normal(norm)
	st.set_uv(Vector2(salt,kind))
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
func block(p:Vector3,sz:Vector3,c:Color,cut:float,kind:float=0.,basis:Basis=Basis.IDENTITY):
	# Broken corners on two irregular rings give a chipped cross section.
	var ring=[Vector2(-1.,-.61),Vector2(-.53,-1.),Vector2(.83,-1.),Vector2(1.,-.72),Vector2(1.,.68),Vector2(.52,1.),Vector2(-.73,1.),Vector2(-1.,.81)]
	var corners=[]
	for y in [-1.,1.]:
		for v in ring:
			var x=signf(v.x)*(1.-(1.-absf(v.x))*cut*1.9-r(0.,cut*.29))
			var z=signf(v.y)*(1.-(1.-absf(v.y))*cut*1.9-r(0.,cut*.26))
			corners.append(p+basis*(sz*Vector3(x,y*(1.-r(0.,cut*.24)),z)*.5))
	for i in 8:
		var j=(i+1)%8
		var tone=c*r(.87,1.04)
		tri(corners[i],corners[j],corners[j+8],tone,kind)
		tri(corners[i],corners[j+8],corners[i+8],tone,kind)
	for i in range(1,7):
		tri(corners[8],corners[i+8],corners[i+9],c,kind)
		tri(corners[0],corners[i+1],corners[i],c*.65,kind)
func start():
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
func finish(root:Node3D,label:String):
	st.index()
	var piece=MeshInstance3D.new()
	piece.name=label
	# Only the round nose has open strips and a displaced vertex pass.
	if not straight:
		piece.mesh=st.commit()
		piece.material_override=mat
	else:
		piece.mesh=preload("res://scripts/masonry_depth.gd").build(st.commit_to_arrays())
		piece.material_override=straight
	piece.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(piece)
func strip(x,y,z,u,v,w,c,kind):
	var a=Vector3(x,y,z)
	var b=Vector3(u,v,z)
	var e=Vector3(x,y,w)
	var d=Vector3(u,v,w)
	tri(a,b,d,c,kind)
	tri(a,d,e,c,kind)

func assemble(g,node,width,idx):
	rng.seed=92836+idx*761
	salt=r(0.,4.)
	mat=ShaderMaterial.new()
	mat.shader=preload("res://scripts/torn_wall.gdshader")
	mat.set_shader_parameter("weather",preload("res://assets/borough/Variation.png"))
	mat.set_shader_parameter("fracture",preload("res://assets/borough/Fracture.png"))
	if idx!=0:
		# All copies reuse the same solid material and double-sided cut variant.
		straight=g.get_meta("solid_return",mat)
		if straight==mat:
			straight=mat.duplicate()
			var shader=Shader.new()
			shader.code="#define SOLID_RETURN\n"+mat.shader.code
			straight.shader=shader
			g.set_meta("solid_return",straight)
			g.cover.variants[straight.get_instance_id()]=g.cover.variant(mat)
	var half=width*.5
	for side in [-1.,1.]:
		var end=g.kit.root(node,"Left" if side<0 else "Right",Vector3(0.,0.,side*half))
		start()
		# A return with staggered headers, recessed mortar, and jagged
		# remains of the original ashlar skin at its front.
		block(Vector3(1.82,1.74,0),Vector3(2.36,3.48,.18),Color("90583e").srgb_to_linear(),.012,2.)
		var phase=r(.3,5.)
		for i in 36:
			var y=.048+i*.096
			var bite=.086+.084*sin(phase+i*.31)+.062*cos(i*.83)+r(-.071,.071)
			var depth=.13 if i%2 else .264
			var z=-side*(.023+.096*absf(cos(i*.323+phase))+r(.003,.063))
			block(Vector3(.386+bite*.5,y,z*.3),Vector3(.76-bite,.095,.145),Color("817461").srgb_to_linear(),.14,.5)
			var tx=bite
			for k in 3:
				var length=depth if k==0 else .252
				block(Vector3(tx+length*.5,y,z*.51),Vector3(length-.007,r(.082,.093),absf(z)+.117),pick(CLAY),r(.18,.72) if not k else .15,0.,Basis(Vector3.UP,r(-.14,.14)))
				tx+=length
			if i%4==0 and (sin(i*.34+phase)>.01 or i>=32 or i<5):
				var w=r(.25,.4)
				block(Vector3(-.075,y+.133,-side*.067),Vector3(r(.205,.31),.38,w),pick(STONE),r(.24,.74),1.,Basis(Vector3.RIGHT,side*r(-.12,.12)))
		for j in 3:
			var y=[.33,3.21,3.38][j]
			block(Vector3(-.034,y,-side*.085),Vector3(.48,.16,.48),pick(STONE),.35,1.)
		# Broken plaster flakes with an irregular edge on the exposed reveal.
		for n in 6:
			var start_x=r(.54,1.4)
			var y=r(.8,2.86)
			for j in 7:
				var size=(1.-absf(3.-j)*.23)*r(.42,.84)
				block(Vector3(start_x+.44-.3*size,y+.122*(j-3),-side*.118),Vector3(size,.145,.053),pick(STONE)*.79,.5,1.)
		finish(end,"FracturedReturn")
	start()
	if idx==0:
		# Unrolled 120-degree opening. The curved vertex pass preserves the
		# outer arris at every depth and pulls only the lining inwards.
		width=2.*2.12*PI/3.
		half=width*.5
		var brick=Color("855640").srgb_to_linear()
		var slab=pick(STONE)*.39
		var iron=Color("44342d").srgb_to_linear()
		for k in 36:
			var w=width/36.
			var z0=k*w-half
			var z1=z0+w
			for y in [.075,3.465]:
				var c=slab if y<1. else slab*.76
				for step in 3:
					var x=float(step)
					strip(x,y,z0,x+1.,y,z1,c,1.)
			strip(2.985,.068,z0,2.985,3.49,z1,brick,2.)
			strip(.152,3.26,z0,.152,3.48,z1,iron,3.)
			block(Vector3(.054,3.43,z0+w*.5),Vector3(.32,.088,w+.007),pick(STONE)*.89,.047,1.)
			if k%5!=1:
				var stub=r(.065,.316)
				block(Vector3(r(-.055,.04),3.41-stub*.5,z0+w*.5),Vector3(.234,stub,w-.005),pick(CLAY),.56)
		for k in 54:
			var z=r(-half*.95,half*.95)
			var h=r(.21,3.16)
			block(Vector3(2.93,h,z),Vector3(.099,r(.067,.108),r(.124,.33)),pick(CLAY)*.73,.33)
	else:
		block(Vector3(1.5,.04,0),Vector3(3.,.08,width),pick(STONE)*.39,.002,1.)
		block(Vector3(2.977,1.74,0),Vector3(.078,3.48,width+.008),Color("875a40").srgb_to_linear(),.001,2.)
		block(Vector3(1.5,3.48,0),Vector3(3.,.115,width+.01),pick(STONE)*.46,.004,1.)
		for k in 2:
			block(Vector3(.13,3.38+.19*k,0),Vector3(.4,.075,width),pick(STONE)*.72,.02,1.)
		block(Vector3(.21,3.39,0),Vector3(.06,.245,width),Color("4c3a30").srgb_to_linear(),.02,3.)
	for k in 22:
		var z=(k+.5)*width/22.-half
		var height=r(.135,.36) if k%7 else r(.35,.52)
		if idx!=0 and k%6!=1:
			block(Vector3(r(-.03,.09),3.51-height*.5,z),Vector3(r(.18,.305),height,width/22.),pick(CLAY),.48)
		if k%3==1:
			block(Vector3(-.114,3.435,z),Vector3(.157,r(.115,.266),width*r(.053,.13)),pick(STONE),.59,1.)
	# Broken frame, torn timber and bent wire ends.
	for k in 2:
		var z=r(-half*.83,half*.83)
		var p=Vector3(.043,3.375,z)
		for i in 5:
			var b=Basis(Vector3.RIGHT,r(-.43,.12)+i*.25)*Basis(Vector3.FORWARD,r(-.28,.28))
			var step=b.y*.127
			block(p-step*.5,Vector3(.022,.144,.025),Color("564137").srgb_to_linear(),.015,3.,b)
			p-=step
	for i in (1 if idx%2 else 2):
		var z=r(-half*.72,half*.72)
		block(Vector3(r(1.52,2.46),.78,z),Vector3(.094,r(1.59,2.14),.106),Color("5c4133").srgb_to_linear(),.13,3.,Basis.from_euler(Vector3(r(-.52,.52),.2,r(-.54,.54))))
	finish(node,"LintelAndCore")
