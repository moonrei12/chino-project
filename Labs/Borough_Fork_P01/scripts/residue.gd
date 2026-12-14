extends RefCounted
# Cosmetic gravel has no collision layer. One batch keeps the most recent
# 24 patches. Only airborne pieces are updated during normal play.
const PER_PATCH=32
const MAX_PATCHES=24
const MAX_FLYING=4
var stone:=MultiMesh.new()
var stored:=0
var cursor:=0
var centers:=PackedVector3Array()
var resting:Array[Transform3D]=[]
var flying:Dictionary={}
var stone_rng:=RandomNumberGenerator.new()
var trail:=MultiMesh.new()
var trail_time:=0.
var smoke:Array=[]
var serial:=0
# Sample a continuous field in time so adjacent wisps vary without flickering.
var breath:=FastNoiseLite.new()
var breath_offset:=0.
var last_source:=Vector3.ZERO
var high_water:=0
var peak_y:=0.
var landings:=0
const TRAIL_TIME=1.72
const COUNT=144

func setup(g,mesh):
	stone_rng.randomize()
	breath.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	breath.fractal_type=FastNoiseLite.FRACTAL_NONE
	breath.frequency=1.
	stone.transform_format=MultiMesh.TRANSFORM_3D
	stone.use_colors=true
	stone.mesh=mesh
	stone.instance_count=PER_PATCH*MAX_PATCHES
	stone.visible_instance_count=0
	centers.resize(MAX_PATCHES)
	resting.resize(stone.instance_count)
	var rock:=MultiMeshInstance3D.new()
	rock.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	rock.multimesh=stone
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.roughness=.95
	rock.material_override=material
	rock.name="StreetChips"
	g.add_child(rock)
	trail.transform_format=MultiMesh.TRANSFORM_3D
	trail.use_custom_data=true
	trail.mesh=QuadMesh.new()
	trail.instance_count=COUNT
	trail.visible_instance_count=0
	var haze:=MultiMeshInstance3D.new()
	haze.name="AfterSmoke"
	haze.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	haze.multimesh=trail
	haze.extra_cull_margin=3.
	haze.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haze.material_override=ShaderMaterial.new()
	haze.material_override.shader=preload("res://scripts/after_smoke.gdshader")
	g.add_child(haze)

func scatter(road,center:Vector3):
	# Re-seat old gravel only on edits, including edits across cell boundaries.
	# Bound each group first, and never read transforms back from the renderer.
	for group in int(stored/PER_PATCH):
		if group==cursor or centers[group].distance_squared_to(center)>100.:continue
		var active:Array=flying.get(group,[])
		for j in PER_PATCH:
			var slot:=group*PER_PATCH+j
			var pose:=resting[slot]
			if pose.origin.distance_squared_to(center)>12.25:continue
			pose.origin.y=road.height_at(pose.origin)+pose.basis.y.length()*.07
			resting[slot]=pose
			if not active.is_empty() and active[0]<active[1][j][4]+.27:
				active[1][j][1]=pose.origin
			else:
				stone.set_instance_transform(slot,pose)
	if flying.size()>=MAX_FLYING:
		_advance(flying.keys()[0],4.)
	var patch:=cursor
	centers[patch]=center
	cursor=(cursor+1)%MAX_PATCHES
	var pieces:Array=[]
	var direction:=stone_rng.randf_range(0.,TAU)
	for j in PER_PATCH:
		var a:=direction+j*2.39996+stone_rng.randf_range(-.33,.33)
		var radial:=Vector3(cos(a),0.,sin(a))
		var scale_x:=stone_rng.randf_range(.34,.61) if j<10 else stone_rng.randf_range(.105,.28)
		var size:=Vector3(scale_x,scale_x*.85,scale_x*stone_rng.randf_range(.61,1.33))
		if road.fork_layout:
			size.y*=.57 if j<10 else .77
		var origin:=center+radial*stone_rng.randf_range(.3,1.65)
		var dest:=center+radial*(1.84+4.23*pow(stone_rng.randf(),1.8))
		for attempt in 5:
			if road.road_mask(dest.x,dest.z)>.4 and absf(dest.x)<49.6 and absf(dest.z)<99.6:break
			dest=dest.lerp(center,.4)
		dest.y=road.height_at(dest)+size.y*.07
		origin.y=road.height_at(origin)+size.y*.2
		var air:=stone_rng.randf_range(.62,1.54) if j>=10 else stone_rng.randf_range(1.54,2.27)
		var slot:=patch*PER_PATCH+j
		resting[slot]=Transform3D(Basis(Vector3.UP,a).scaled_local(size),dest)
		var gray:=stone_rng.randf_range(.025,.155)
		if road.fork_layout:stone.set_instance_color(slot,Color(gray*.69,gray*.67,gray*.64))
		else:stone.set_instance_color(slot,Color(gray*1.09,gray,gray*.89))
		pieces.append([origin,dest,size,a,air,stone_rng.randf_range(-11.,11.)])
	stored=mini(stored+PER_PATCH,stone.instance_count)
	stone.visible_instance_count=stored
	flying[patch]=[0.,pieces]
	high_water=maxi(high_water,flying.size()*PER_PATCH)
	_advance(patch,0.)

func _advance(id:int,dt:float):
	var batch:Array=flying[id]
	batch[0]+=dt
	var age:float=batch[0]
	var done:=true
	for j in PER_PATCH:
		var part:Array=batch[1][j]
		var size:Vector3=part[2]
		var life:float=part[4]
		if age-dt>=life+.27:continue
		if age>=life+.27:
			var slot:=PER_PATCH*id+j
			stone.set_instance_transform(slot,resting[slot])
			continue
		var time:=minf(age,life)
		var u:=time/life
		var bounce:=clampf((age-life)/.27,0.,1.)
		var end:Vector3=part[1]
		var start:Vector3=part[0]
		var pos:=start.lerp(end,u+.13*u*(1.-u))
		pos.y=lerpf(start.y,end.y,u)+4.905*time*(life-time)+.37*bounce*(1.-bounce)
		peak_y=maxf(peak_y,pos.y)
		done=false
		var rot:=Basis(Vector3.UP,part[3])*Basis(Vector3.RIGHT,(life-time)*part[5]+bounce*(1.-bounce))
		stone.set_instance_transform(PER_PATCH*id+j,Transform3D(rot.scaled_local(size),pos))
	if done:
		flying.erase(id)
		landings+=PER_PATCH

# Two brief wisps in the GLB marker's local frame. Store each sample in
# world space so only newly formed smoke follows the animated mesh.
const SIDE_LIFE=.86
const SIDE_ANCHOR=Vector3(.144,0.,.158)
var next_pair:=0.

func _side_wisps(marker:Node3D,elapsed:float):
	if elapsed>=SIDE_LIFE or elapsed<next_pair:return
	next_pair=elapsed+(.014 if elapsed<.32 else .031)
	var frame:=marker.global_basis.orthonormalized()
	var taper:=1.-smoothstep(.06,SIDE_LIFE,elapsed)
	for sign_x in [-1.,1.]:
		var local:=SIDE_ANCHOR
		local.x*=sign_x
		var at:=marker.to_global(local)
		var f:=fract_seed(elapsed,sign_x)
		var pulse:=breath.get_noise_1d(breath_offset+sign_x*6.7+elapsed*5.3)
		var strength:=taper*clampf(.89+.42*pulse,.45,1.18)
		var width:float=(.43+.67*taper)*(.91+.19*f)
		var flow:=frame*Vector3(sign_x,.065+.15*f,.17+.13*pulse).normalized()
		var reach:=.53+(.97+f*.76)*taper
		if smoke.size()>=COUNT:smoke.pop_front()
		smoke.append([at,flow,0.,.75+.27*f,f,strength,width,reach])

func fract_seed(t:float,side:float)->float:
	return fposmod(breath_offset*.13+side*.23+t*23.17,1.)

func begin():
	next_pair=0.
	trail_time=TRAIL_TIME
	breath_offset=fmod(breath_offset+19.37,1024.)

func step(g,dt:float):
	if not flying.is_empty():
		for id in flying.keys():_advance(id,dt)
	if trail_time<=0. and smoke.is_empty():return
	for i in range(smoke.size()-1,-1,-1):
		smoke[i][2]+=dt
		if smoke[i][2]>=smoke[i][3]:smoke.remove_at(i)
	trail_time=maxf(0.,trail_time-dt)
	if trail_time>TRAIL_TIME-SIDE_LIFE:
		_side_wisps(g.guide.visual_tip,TRAIL_TIME-trail_time)
	if trail_time>0. and trail_time<TRAIL_TIME-.09:
		# Sample the animated marker after the visual pose has been applied.
		# Earlier wisps retain their own world-space origin and direction.
		var marker:Node3D=g.guide.visual_tip
		last_source=marker.global_position
		var f:=float(serial%127)/127.
		# Store thickness at birth so detached smoke never shrinks with the source.
		var t:=TRAIL_TIME-trail_time-.09
		var remaining:=clampf(trail_time/(TRAIL_TIME-.09),0.,1.)
		var n:=breath.get_noise_1d(breath_offset+t*3.9)
		var fine:=breath.get_noise_1d(breath_offset+52.+t*9.3)
		var pulse:=smoothstep(-.49,.49,n+.34*fine)
		var width:float=(.28+.72*pow(remaining,.79))*(.88+.17*pulse)
		var strength:float=pow(remaining,.94)*lerpf(.25,1.12,pulse)*smoothstep(0.,.14,remaining)
		strength=lerpf(.94,strength,smoothstep(.02,.35,t))
		if smoke.size()>=COUNT:smoke.pop_front()
		smoke.append([last_source,-marker.global_basis.z.normalized(),0.,.96+.31*f,f,strength,width,0.])
		serial+=47
	for i in smoke.size():
		var w:Array=smoke[i]
		var age:float=w[2]
		var seed_value:float=w[4]
		var phase:float=age/w[3]
		var reach:float=w[7]
		var advance:float=reach*(1.-exp(-5.6*age)) if reach>0. else (1.74+.58*seed_value)*(1.-exp(-3.15*age))
		var pos:Vector3=w[0]+w[1]*advance
		pos+=Vector3(.46+.37*seed_value,.35+age*.42,-.22)*age
		pos+=Vector3(sin(33.*seed_value),cos(23.*seed_value),sin(17.*seed_value))*.18*age
		trail.set_instance_transform(i,Transform3D(Basis.IDENTITY,pos))
		trail.set_instance_custom_data(i,Color(phase,seed_value,w[5],w[6]))
	trail.visible_instance_count=smoke.size()

func clear():
	stored=0
	cursor=0
	flying.clear()
	stone.visible_instance_count=0
	trail.visible_instance_count=0
	smoke.clear()
	trail_time=0.
