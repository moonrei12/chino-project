extends RefCounted
# One shared set of animation frames. The skin atlas supplies the limb IDs.
const SKIN=preload("res://assets/people/fall_skin.res")
const FRAMES=24
const HEAD=0
const TORSO=1
const ARM=2
const LEG=3
const NAMES=["HEAD","BODY","ARM","LEG"]
const DAMAGE=[[100.,34.,25.,25.],[100.,50.,34.,34.]]
var frames:Array[TriangleMesh]=[]
var zones=PackedByteArray()

func prepare(mesh:Mesh):
	if not frames.is_empty():return
	var poses:Image=mesh.surface_get_material(0).get_shader_parameter("poses").get_image()
	var skin:Image=SKIN.get_image()
	var indices:PackedInt32Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var vertices=PackedVector3Array()
	vertices.resize(poses.get_width())
	var faces=PackedVector3Array()
	faces.resize(indices.size())
	for frame in FRAMES:
		for i in vertices.size():
			var pixel=poses.get_pixel(i,frame*2)
			var slump=smoothstep(.87,1.72,pixel.g)*.4
			vertices[i]=Vector3(pixel.r,pixel.g-.12*slump,pixel.b+.22*slump)
		for j in indices.size():faces[j]=vertices[indices[j]]
		if frame==0:
			for j in range(0,indices.size(),3):
				var arms=0
				var legs=0
				var center=(faces[j]+faces[j+1]+faces[j+2])/3.
				for k in 3:
					var w=skin.get_pixel(indices[j+k],0)
					var bone=roundi(w.r if w.b>w.a else w.g)
					if maxf(w.b,w.a)<.25:continue
					if bone>=5:legs+=1
					elif bone>0:arms+=1
				if arms>=2:zones.append(ARM)
				elif center.y>=1.49:zones.append(HEAD)
				elif center.y<.84 or (center.y<.95 and legs>=2):zones.append(LEG)
				else:zones.append(TORSO)
		var tri=TriangleMesh.new()
		tri.create_from_faces(faces)
		frames.append(tri)

func pick(game,start:Vector3,ray:Vector3,limit:float)->Dictionary:
	if not game.crowd.enabled:return {}
	prepare(game.crowd.WALK)
	var best={}
	for pool in [game.crowd,game.wave]:
		if not pool:continue
		var many=pool==game.wave
		for i in pool.pos.size():
			if (pool.down[i]>0. if many else not pool.alive[i]):continue
			var center:Vector3=pool.pos[i]+Vector3.UP*.92
			var along=clampf((center-start).dot(ray),0.,limit)
			var radius=2.6 if pool.harm.time[i]>0. else 1.45
			if center.distance_squared_to(start+ray*along)>radius*radius:continue
			var pose:Transform3D=pool.harm.displayed[i]
			if pose.origin.distance_squared_to(pool.pos[i])>1.:continue
			var phase:float=pool.phase[i] if many else pool.walk[i]/TAU
			var frame=posmod(roundi(phase*FRAMES),FRAMES)
			var inv=pose.affine_inverse()
			var hit=frames[frame].intersect_segment(inv*start,inv*(start+ray*limit))
			if hit.is_empty():continue
			var point:Vector3=pose*hit.position
			limit=start.distance_to(point)
			best={"point":point,"pool":pool,"index":i,"type":"crowd","zone":zones[hit.face_index]}
	return best
