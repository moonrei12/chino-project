extends RefCounted
# One batch for old pavement litter and the seven circulating leaves of paper.
const FIXED_COUNT=37
const DELAYS=[.25,.67,1.43,6.13,6.58,7.1,7.94]
var mm=MultiMesh.new()
var fallen=[]
var flights={}
var clock=0.
var emitted=0

func build(g,shop,dice):
	var mesh=PlaneMesh.new()
	mesh.size=Vector2(.73,1.)
	mesh.subdivide_width=2
	mesh.subdivide_depth=4
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://scripts/loose_page.gdshader")
	mesh.material=mat
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=mesh
	mm.instance_count=FIXED_COUNT+DELAYS.size()
	var batch=MultiMeshInstance3D.new()
	batch.name="LooseNotices"
	batch.multimesh=mm
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(batch)
	for i in FIXED_COUNT:
		var p=shop.to_global(Vector3(dice.randfn(.17,.66),.096+dice.randf()*.011,2.61+dice.randf()*1.14))
		var l=dice.randf_range(.09,.304)
		var pose=Transform3D(Basis(Vector3.UP,dice.randf()*TAU).scaled(Vector3.ONE*l),p)
		mm.set_instance_color(i,Color("dfdac9" if i%3 else "baaa8d").srgb_to_linear())
		register_page(g,i,pose)
	for i in DELAYS.size():
		mm.set_instance_transform(FIXED_COUNT+i,Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO),shop.to_global(Vector3(0,5.38,2.07))))
		mm.set_instance_color(FIXED_COUNT+i,Color(["ebe6d8","c5bfac","eee6c8"][i%3]).srgb_to_linear())
		fallen.append(null)

func register_page(g,i,pose):
	mm.set_instance_transform(i,pose)
	var bits=g.bits
	bits.register(bits.items,mm,i,"Sheet",bits.DB.data.items.Sheet.kg,false,pose)
	var f=bits.items.back()
	f.page=true
	return f

func advance(dt,shop,g):
	var previous=clock
	clock+=dt
	for slot in DELAYS.size():
		var delay=DELAYS[slot]
		if previous<delay and clock>=delay:
			var f=fallen[slot]
			if f and g.bits.active.has(f.uid):continue
			if f:
				g.bits.cells[f.cell].erase(f)
				fallen[slot]=null
			flights[slot]=[clock,emitted,f]
			emitted+=1
	if not flights:
		if clock>=12.:clock-=12.
		return
	for i in flights.keys():
		var flight=flights[i]
		var seed=flight[1]*2.399
		var t=clock-flight[0]
		var u=minf(t/(3.51+.54*sin(seed)),1.)
		var fan=1.-exp(-3.*t)
		var roll=sin(5.*t+seed)
		var side=(.21*sin(seed)+fan*(.87*sin(seed)+.47*sin(3.41*t+seed)+.36*u))
		var out=2.03+.93*fan+u*(.74+.53*cos(seed))+.26*fan*sin(4.6*t+seed)
		var p=shop.to_global(Vector3(side,0.,out))
		var floor_y=(.09 if g.roadbed.edge(p)<-.12 else g.roadbed.height_at(p))+.011+.001*i
		p.y=lerpf(5.385,floor_y,pow(u,1.22))+(.12*roll+.26)*fan*(1.-u)
		var flying=1.-smoothstep(.88,1.,u)
		var basis=shop.global_basis*Basis(Vector3.UP,seed+u*4.1+roll*.44)
		basis=basis*Basis(Vector3.RIGHT,flying*(roll*1.19+.39))*Basis(Vector3.BACK,flying*.74*cos(7.1*t+seed))
		var pose=Transform3D(basis.scaled(Vector3.ONE*(.28+.042*sin(seed))),p)
		var slot=FIXED_COUNT+i
		mm.set_instance_transform(slot,pose)
		if t==0.:mm.reset_instance_physics_interpolation(slot)
		if u>=1.:
			var f=flight[2]
			if f:
				f.pose=pose
				f.at=p
				f.cell=g.bits.key(p)
				f.floor=p.y
				f.yaw=0.
				f.squash=1.
				f.pressed=false
				g.bits.cells.get_or_add(f.cell,[]).append(f)
			else:f=register_page(g,slot,pose)
			fallen[i]=f
			flights.erase(i)
	if clock>=12.:clock-=12.
