extends RefCounted

const HITS={"쇠파이프":3,"야구방망이":4,"빠루":2,"나이프":3}
const PERIOD=.60
const REACH=2.2

static func kind(item):
	if item.contains("나이프"):return "나이프"
	return item if HITS.has(item) else ""

static func period(key):
	return PERIOD/1.2 if key=="나이프" else PERIOD

static func reach(key):
	return REACH*.5 if key=="나이프" else REACH

static func target(game,m,key):
	var nearest=reach(key)
	var found=-1
	for i in game.swarm.units.size():
		var z=game.swarm.units[i]
		if z.hp<=0:continue
		var delta=z.p-m.p
		var d=delta.length()
		if d>nearest or delta.dot(m.dir)<d*.60:continue
		if not game.level.line(m.p,z.p):continue
		found=i
		nearest=d
	return found

static func start(game):
	var m=game.active()
	var key=m.melee_kind()
	if key=="":
		game.toast("해나는 근접 장비를 사용할 수 없습니다" if m.num==19 else "Tab  ·  근접 무기를 착용하세요")
		return
	if m.hp<=0 or m.swing_left>0. or m.reloading>=0 or m.cooldown>0.:return
	game.fired=false
	game.holding=false
	game.busy=0.
	m.swing_item=key
	m.swing_left=period(key)
	m.swing_pending=true
	m.cooldown=m.swing_left

static func advance(game,m,dt):
	if m.swing_left<=0.:return
	var key=m.swing_item
	if game.mounted or m.hp<=0 or m.melee_kind()!=key or game.active()!=m:
		m.swing_left=0.
		m.swing_pending=false
		return
	m.swing_left=maxf(0.,m.swing_left-dt)
	# Resolve contact once, after the windup. A moving target can leave the arc.
	if not m.swing_pending or m.swing_left>period(key)*.68+.000001:return
	m.swing_pending=false
	var index=target(game,m,key)
	if index<0:return
	var z=game.swarm.units[index]
	game.swarm.damage(index,ceili(100./HITS[key]),Vector2.ZERO)
	game.feedback.play_at(game.feedback.hits[0],game.level.world(z.p,1.),-5.,1.1)
	game.swarm.noise(m.p,4.)
	game.last_shot=index

# Short-lived hand prop, shared by successive swings of the same item.
static func prop(key):
	var root=Node3D.new()
	var tone={"나이프":"cbd7dc","쇠파이프":"84969f","빠루":"b84732","야구방망이":"ce9657"}[key]
	var length=.28 if key=="나이프" else .82
	var bat=key=="야구방망이"
	var description=[[Vector3(0,length*.5,0),length,.055 if bat else .027,.019,tone,0.],
		[Vector3(0,.02,0),.19,.026,.026,"383d43",0.]]
	if key=="빠루":
		description.append([Vector3(0,.858,-.042),.14,.022,.025,tone,-.94])
		description.append([Vector3(0,.86,-.13),.09,.012,.022,"848d92",-2.1])
	if key=="쇠파이프":description.append([Vector3(0,.78,0),.08,.036,.036,"a9bbc3",0.])
	for part in description:
		var node=MeshInstance3D.new()
		var mesh=CylinderMesh.new()
		mesh.radial_segments=10
		mesh.rings=1
		mesh.height=part[1]
		mesh.top_radius=part[2]
		mesh.bottom_radius=part[3]
		if key=="나이프" and part==description[0]:
			mesh.top_radius=0.
			node.scale.x=.24
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color(part[4])
		mat.roughness=.58
		mesh.material=mat
		node.mesh=mesh
		node.position=part[0]
		node.rotation.x=part[5]
		root.add_child(node)
	return root
