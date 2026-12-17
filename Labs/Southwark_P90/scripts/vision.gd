extends MeshInstance3D

# A one-dimensional visibility buffer shared by all screen pixels.
const N=721
const RANGE=18.
const STEP=TAU/(N-1)
var rays=PackedVector2Array()
var limits=PackedFloat32Array()
var image=Image.create(N,4,false,Image.FORMAT_RF)
var light_limits=[PackedFloat32Array(),PackedFloat32Array(),PackedFloat32Array()]
var last_beams=[Vector2.INF,Vector2.INF,Vector2.INF]
var old_aim=[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
var beam_count=0
var tex
var shader_mat=ShaderMaterial.new()
var beam_margin=0.
var revision=-1
var last=Vector2(INF,INF)
var facing=Vector2.ZERO
var torch=false
func setup(camera):
	limits.resize(N)
	for row in light_limits:row.resize(N)
	for i in N:
		var d=Vector2.from_angle(i*STEP-PI)
		rays.append(Vector2(1./d.x if absf(d.x)>.00001 else 100000.,1./d.y if absf(d.y)>.00001 else 100000.))
	var quad=QuadMesh.new()
	quad.size=Vector2(2.,2.)
	mesh=quad
	extra_cull_margin=500.
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shader_mat.shader=preload("res://scripts/vision.gdshader")
	shader_mat.render_priority=112
	tex=ImageTexture.create_from_image(image)
	shader_mat.set_shader_parameter("distances",tex)
	material_override=shader_mat
	camera.add_child(self)
	position.z=-1.
	hide()

func refresh(level,person):
	show()
	if revision<0:
		beam_margin=deg_to_rad(level.SPILL_DEGREES)+.12
		shader_mat.set_shader_parameter("blackout",PackedVector2Array(level.DARK_BANDS))
		shader_mat.set_shader_parameter("beam_cos",level.BEAM_COS)
		shader_mat.set_shader_parameter("beam_range",level.BEAM_RANGE)
		shader_mat.set_shader_parameter("darkness_amount",level.DARKNESS)
		shader_mat.set_shader_parameter("spill_cos",cos(deg_to_rad(level.SPILL_DEGREES)))
	if torch!=person.flashlight:
		torch=person.flashlight
		shader_mat.set_shader_parameter("torch",torch)
	var pos=person.p
	if facing!=person.dir:
		facing=person.dir
		shader_mat.set_shader_parameter("heading",facing)
	if level.has_method("trace_visibility"):
		# The station's unpowered strips are local to its own map.
		if revision<0:
			shader_mat.set_shader_parameter("darkness_amount",0.)
			shader_mat.set_shader_parameter("outdoor",true)
		if level.trace_visibility(pos,limits,RANGE):
			last=pos
			revision=level.revision
			shader_mat.set_shader_parameter("origin",pos)
			var outdoor=limits.to_byte_array()
			outdoor.resize(N*4*4)
			image.set_data(N,4,false,Image.FORMAT_RF,outdoor)
			tex.update(image)
		return
	var dirty=false
	var beams=PackedVector4Array()
	if level.revision!=revision:last_beams.fill(Vector2.INF)
	for other in level.party:
		if other==person or not other.flashlight or other.hp<=0:continue
		var i=beams.size()
		beams.append(Vector4(other.p.x,other.p.y,other.dir.x,other.dir.y))
		if level.revision!=revision or last_beams[i].distance_squared_to(other.p)>.0025 or old_aim[i].dot(other.dir)<.996:
			trace(level,other.p,light_limits[i],other.dir)
			last_beams[i]=other.p
			old_aim[i]=other.dir
			dirty=true
	if beams.size()!=beam_count:
		beam_count=beams.size()
		shader_mat.set_shader_parameter("beam_count",beam_count)
	if beam_count:
		beams.resize(3)
		shader_mat.set_shader_parameter("team_beams",beams)
	if revision!=level.revision or last!=pos:
		trace(level,pos,limits,Vector2.ZERO)
		shader_mat.set_shader_parameter("origin",pos)
		shader_mat.set_shader_parameter("ground_y",level.height(pos))
		dirty=true
	if not dirty:return
	revision=level.revision
	last=pos
	var pixels=limits.duplicate()
	for row in light_limits:pixels.append_array(row)
	image.set_data(N,4,false,Image.FORMAT_RF,pixels.to_byte_array())
	tex.update(image)

func trace(level,pos,row,beam):
	row.fill(RANGE)
	# Scan only the angular interval spanned by each nearby wall.
	for rect in level.walls:
		if level.low_props.has(rect):continue
		if not rect.grow(RANGE).has_point(pos):continue
		var lo=rect.position-pos
		var hi=rect.end-pos
		var center=(lo+hi).angle()
		var first=0.
		var final=0.
		for corner in [lo,hi,Vector2(lo.x,hi.y),Vector2(hi.x,lo.y)]:
			var delta=angle_difference(center,corner.angle())
			first=minf(first,delta)
			final=maxf(final,delta)
		if beam!=Vector2.ZERO:
			# Include the fringe and a margin for cached head turns.
			var angle=angle_difference(center,beam.angle())
			first=maxf(first,angle-beam_margin)
			final=minf(final,angle+beam_margin)
			if first>final:continue
		for k in range(floori((center+PI+first)/STEP),ceili((center+PI+final)/STEP)+1):
			var i=posmod(k,N-1)
			var t0=lo*rays[i]
			var t1=hi*rays[i]
			var a=maxf(minf(t0.x,t1.x),minf(t0.y,t1.y))
			var b=minf(maxf(t0.x,t1.x),maxf(t0.y,t1.y))
			if a>=0. and b>=a:row[i]=minf(row[i],a)
	row[N-1]=row[0]
