extends RefCounted
# Permanent heaps are render-only. Short-lived chunks use the existing Jolt pool.
# Local X follows the storefront, +Z points towards the pavement.
var piles={}
var shapes=[]
var rng=RandomNumberGenerator.new()
var st:SurfaceTool
var phase=Vector2.ZERO
var wide=false
var width=1.35
var mass_scale=1.
var material:ShaderMaterial
const STONE=["b4a28b","c5b194","928473","b9ae99","cdbba4"]
const BRICK=["8d5236","713d2b","965b40","9d704e","815238","755647","ad8463"]
const BASE=["62564c","6b6055","79685a","5c5146","8b7867"]

func setup():
	material=ShaderMaterial.new()
	material.shader=preload("res://scripts/ruin.gdshader")
	material.set_shader_parameter("weather",preload("res://assets/borough/Variation.png"))
	for i in 4:
		shapes.append(make(i))

func place(g,slot:int,at:Vector3,normal:Vector3,depth:float):
	if not piles.has(slot):
		var instance=MeshInstance3D.new()
		instance.name="ShopDebris_%02d"%slot
		instance.mesh=shapes[0 if slot==0 else (1+slot%3)]
		instance.material_override=material
		instance.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		if slot==0:
			# The round nose bends beyond the source XZ bounds.
			instance.extra_cull_margin=2.4
		else:
			# Straight piles contract in XZ. Lift <= 1.24 m + .085 m bounce.
			var box=instance.mesh.get_aabb()
			box.size.y+=1.4
			instance.custom_aabb=box.grow(.05)
		g.add_child(instance)
		instance.global_transform=Transform3D(Basis(normal.cross(Vector3.UP),Vector3.UP,-normal),at+Vector3.UP*.091)
		instance.set_instance_shader_parameter("seed_offset",float(slot)*.317)
		instance.set_instance_shader_parameter("elapsed",0.)
		if slot==0:instance.set_instance_shader_parameter("rounded",true)
		piles[slot]=instance
		# Last chip settles at .37 * max(UV.x) + .71 <= 1.08 seconds.
		var tween=instance.create_tween()
		tween.tween_method(func(t):instance.set_instance_shader_parameter("elapsed",t),0.,1.1,1.1)
		if slot!=0:
			tween.tween_callback(func():
				instance.custom_aabb=AABB()
				instance.extra_cull_margin=.05
			)
	# Deeper openings uncover the rear of the same heap, never build a duplicate.
	var pile=piles[slot]
	pile.set_instance_shader_parameter("breach_depth",clampf(depth,.05,3.))
	pile.set_meta("depth",depth)

func r(lo,hi):return rng.randf_range(lo,hi)
func pick(palette):return Color(palette[rng.randi_range(0,palette.size()-1)]).srgb_to_linear()
func tri(a:Vector3,b:Vector3,c:Vector3,tone:Color,outside:Vector3):
	var n=(c-a).cross(b-a)
	if n.length_squared()<1.e-13:return
	if n.dot(outside)<0.:
		var tmp=c
		c=b
		b=tmp
		n=-n
	st.set_normal(n.normalized())
	st.set_color(tone)
	st.set_uv(phase)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func join(a,b,tint:Color,center:Vector3):
	for j in a.size():
		var out=(a[j]+a[j-1]+b[j]+b[j-1])*.25-center
		var c=tint*r(.82,1.05)
		c.a=1.
		tri(a[j-1],a[j],b[j],c,out)
		tri(a[j-1],b[j],b[j-1],c,out)

func block(p:Vector3,sz:Vector3,rot:Basis,c:Color,fracture:float=.18,kind=0):
	phase=Vector2(r(.0,1.),float(kind))
	var corners=[Vector2(-.99,-.61),Vector2(-.77,-1),Vector2(.72,-1),Vector2(1,-.72),Vector2(1,.71),Vector2(.62,1),Vector2(-.86,1),Vector2(-1,.8)]
	var last=[]
	for k in 3:
		var row=[]
		var f=[.938,1.,.897][k]
		var y=[-.5,.29,.5][k]
		for xy in corners:
			var v=Vector3(xy.x*f*(1.+r(-fracture,fracture)),y*2.+r(-fracture,fracture),xy.y*f*(1.+r(-fracture,fracture)))
			row.append(p+rot*(v*sz*.5))
		if k>0:join(last,row,c if k==1 else c.lightened(.043),p)
		if k!=1:
			var mid=p+rot.y*sz.y*y
			for i in row.size():tri(row[i-1],row[i],mid,c,mid-p)
		last=row

func foot(x:float,z:float)->float:
	var X=x/width
	var a=Vector2((X+.55)*1.6,(z+.19)*.74).length()
	var b=Vector2((X-.63)*1.89,(z-.114)*.84).length()
	var c=Vector2(X*1.1,(z+1.16)*1.13).length()
	return mass_scale*(.74*maxf(0.,1.-a)+.64*maxf(0.,1.-b)+.34*maxf(0.,1.-c)+.19*maxf(0.,1.-absf(X)*.41-absf(z)*.55))

func bed():
	phase=Vector2(-1.,0.)
	var last=[]
	for j in range(8):
		var row=[]
		for i in range(32):
			var t=float(i)*TAU/32.
			var x=width*cos(t)*j*.169*r(.917,1.085)
			var z=-.23+sin(t)*j*.294*r(.91,1.12)
			var y=-.028 if j==7 else (.018+foot(x,z)*r(.85,1.1))
			row.append(Vector3(x,y,z))
		if j:
			for i in row.size():
				tri(last[i],last[i-1],row[i],pick(BASE),Vector3.UP)
				tri(row[i-1],last[i-1],row[i],pick(BASE),Vector3.UP)
		last=row

func make(id:int):
	wide=id==0
	width=1.832 if wide else 1.35
	rng.seed=170801+id*459
	mass_scale=1. if wide else r(.73,1.0)
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	bed()
	# Broken stone & brick clusters, with fine aggregate scattered past the toe.
	for j in (198 if wide else 149):
		var x=r(-width,width)
		var z=r(-1.68,1.34)
		var h=foot(x,z)
		var scale=r(.51,1.06) if h>.13 else r(.19,.65)
		var sz=Vector3(.226,.089,.113)*scale
		var c=pick(BRICK)
		if j%3==1:
			sz=Vector3(r(.23,.53),r(.118,.31),r(.179,.33))*scale
			c=pick(STONE)
		elif j%3==2:
			sz=Vector3(.154,.105,.137)*scale
			c=pick(BASE)
		var roll=r(-.41,.41)
		var tilt=r(-.43,.43)
		var b=Basis.from_euler(Vector3(tilt,r(-PI,PI),roll))
		var p=Vector3(x,maxf(sz.y*.36,h+sz.y*r(-.12,.38)),z)
		block(p,sz,b,c,.082 if j%3==0 else .29)
	# A few mortared courses have survived as bonded fragments.
	for side in [-1,1]:
		var x=width*side*r(.53,.71)
		var z=r(-.38,.42)
		var p=Vector3(x,foot(x,z)-.02,z)
		var b=Basis.from_euler(Vector3(r(-.88,.78),r(-.88,.88),side*r(-.63,-.28)))
		for j in 3:
			for k in (3-j%2):
				var offset=Vector3((k-1.+.5*(j%2))*.232,j*.09,0.)
				block(p+b*offset,Vector3(.224,.082,.136),b,pick(BRICK),.048)
			if j<2:block(p+b*Vector3(0,.043+j*.09,0),Vector3(.46,.022,.129),b,Color("a0927e").srgb_to_linear(),.03)
	# Two ledge courses with a lip and the splintered window surround.
	for j in 2:
		var x=width*(.58 if j==0 else -.43)
		var z=r(.36,.78) if j==0 else r(.53,1.02)
		var b=Basis.from_euler(Vector3(.38,r(-1.6,1.6),r(-.32,.24)))
		var p=Vector3(x,foot(x,z)+.082,z)
		block(p,Vector3(.79,.218,.267),b,pick(STONE),.153)
		block(p+b*Vector3(.03,.109,.058),Vector3(.76,.058,.27),b,pick(STONE),.055)
	for j in range(5):
		var x=r(-.68,.69)
		var z=r(.31,.97)
		var p=Vector3(x,foot(x,z)+.087,z)
		var b=Basis.from_euler(Vector3(-.16,r(-1.2,1.2),r(-.22,.22)))
		block(p,Vector3(r(.66,1.46),.054,.068),b,Color("453934" if j%2==0 else "776047").srgb_to_linear(),.095,1)
		if j%2==0:block(p+b*Vector3(.24,.036,-.226),Vector3(.046,.041,.562),b,Color("4b453a").srgb_to_linear(),.063,1)
	for j in 90:
		var x=r(-width*1.09,width*1.09)
		var z=r(.08,1.976)
		var p=Vector3(x,foot(x,z)+.011,z)
		var s=r(.015,.107)
		var b=Basis(Vector3.UP,r(-PI,PI))
		phase=Vector2(r(.1,.96),2. if j%3==0 else 0.)
		var c=pick(["789399","a6a49b","547077"]) if j%3==0 else pick(BRICK)
		var a=p+b.x*s
		var u=p-b.x*s*.64+b.z*s*.62
		var v=p-b.z*s*r(.28,.71)
		var top=p+Vector3.UP*s*r(.23,.77)
		for pair in [[a,u],[u,v],[v,a]]:tri(top,pair[0],pair[1],c,Vector3.UP)
	st.index()
	return st.commit()
