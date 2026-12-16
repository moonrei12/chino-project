extends "res://scripts/main.gd"

# Bearings are expressed in the player's saved camera frame.
const APPROACH=38.5
const WEST=62.5
const EAST=2.5
const SPINE=32.5
const PILOT=2.12
const WIDTHS=preload("res://scripts/roadbed.gd").FORK_HALF
var plaza:Node3D
var terrace_shadows=preload("res://scripts/terrace_shadows.gd").new()
var night_street=preload("res://scripts/borough_night.gd").new()
var street_daylight=preload("res://scripts/street_daylight.gd").new()
var streets=preload("res://scripts/borough_rows.gd").new()
var vapour=preload("res://scripts/rear_vapour.gd").new()

func point(x:float,z:float,bearing:float=APPROACH)->Vector3:
	return Vector3(x,0.,z).rotated(Vector3.UP,deg_to_rad(bearing))

func _ready():
	fork_mode=true
	super._ready()
	get_node("Apex").prepare_lining()
	night_street.build(self)
	street_daylight.build(self)
	preload("res://scripts/escape_marks.gd").new().setup(self)
	terrace_shadows.collect(self)
	preload("res://scripts/district_visuals.gd").new().setup(self)
	if "street_review" in OS.get_cmdline_user_args():_street_review()
	if "window_review" in OS.get_cmdline_user_args():
		var shop=get_node("Apex")
		tank.transform=Transform3D(shop.global_basis,shop.to_global(Vector3(-1.,0.,9.1)))
		pan_target=tank.rotation.y
		tank.reset_physics_interpolation()
		_update_camera(1.)
		camera.reset_physics_interpolation()
		print("WINDOW REVIEW ",shop.fixtures.size()," sockets")
	if "foot_combat" in OS.get_cmdline_user_args():
		if preload("res://scripts/fork_swarm.gd").spawn(self,18,true):
			officer.zones.prepare(crowd.WALK)
			crowd.toggle()
			wave.group.hide()
			set_meta("combat_waiting",true)
			set_meta("foot_combat",true)
	elif "fork_swarm" in OS.get_cmdline_user_args():
		preload("res://scripts/fork_swarm.gd").spawn(self,600)
	title.text="[color=#ffbf6e][font_size=15]DAY 01    /    SOUTHWARK[/font_size][/color]\n[font_size=23]BOROUGH   ·   SE1[/font_size]"
	surface_hits=preload("res://scripts/surface_hits.gd").new()
	add_child(surface_hits)
	surface_hits.setup(self)
	fixture_damage=preload("res://scripts/fixture_damage.gd").new()
	add_child(fixture_damage)
	fixture_damage.setup(self)
	print("BOROUGH READY ",view_panel.values," pose ",tank.position," props ",props.size()," cover ",cover.groups.size())

func _process(dt:float)->void:
	super._process(dt)
	terrace_shadows.update(self)

func _set_night(value:bool):
	terrace_shadows.refresh_probes()
	super._set_night(value)
	street_daylight.set_time(self,value)

func _make_tank():
	super._make_tank()
	preload("res://scripts/vehicle_lamps.gd").new().build(self)
	add_child(vapour)
	tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(APPROACH)),point(0,35. if "wren_line" in OS.get_cmdline_user_args() or "wren_streets" in OS.get_cmdline_user_args() else 19.))
	if "wren_wall" in OS.get_cmdline_user_args():
		tank.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(APPROACH-90.)),point(-6.,30.8))
	turret.rotation.y=0.
	pan_target=tank.rotation.y
	tank.reset_physics_interpolation()

func _make_map():
	var surf=ShaderMaterial.new()
	surf.shader=preload("res://scripts/fork_road.gdshader")
	surf.set_shader_parameter("half_width",WIDTHS)
	surf.set_shader_parameter("fracture",preload("res://assets/borough/Fracture.png"))
	surf.set_shader_parameter("weather",preload("res://assets/borough/Variation.png"))
	surf.set_shader_parameter("tar",preload("res://assets/southwark/asphalt.png"))
	surf.set_shader_parameter("road_surface",preload("res://assets/borough/AsphaltSurface.res"))
	surf.set_shader_parameter("slab",preload("res://textures/paving_albedo.png"))
	add_child(roadbed)
	roadbed.fork_layout=true
	roadbed.setup(surf)
	# Flat tiles and pavements never encode damage. Retired tiles use the original
	# material via roadbed.mat, including the full fracture and debris channels.
	var clean:ShaderMaterial=surf.duplicate()
	var shader=Shader.new()
	shader.code="#define FLAT_TERRAIN\n"+surf.shader.code
	clean.shader=shader
	# Draw the ground after the large opaque occluders. Depth, not distance,
	# still decides which surface is visible. This does not affect physics.
	clean.render_priority=11
	roadbed.flat.mesh.material=clean
	sidewalks(clean)
	sun.rotation_degrees=Vector3(-36,21,0)
	sun.light_color=Color("ffe2bf")
	sun.light_energy=1.58
	sun.light_angular_distance=1.45
	sun.directional_shadow_max_distance=79.
	env.ambient_light_color=Color("bdc9df")
	env.ambient_light_energy=.49
	env.tonemap_exposure=.89
	env.ssao_intensity=2.25
	env.ssao_radius=.83
	env.ssr_enabled=true
	env.ssr_max_steps=48
	env.glow_intensity=.29
	get_viewport().msaa_3d=Viewport.MSAA_2X
	plaza=kit.root(self,"PublicRealm",Vector3.ZERO)
	streets.build(self)
	landmark()
	streetscape()
	for side in [-1,1]:
		var a=WEST if side<0 else EAST
		var outer=WIDTHS.y+3.05 if side<0 else WIDTHS.z+3.25
		# Solve each frontage intersection at its own pavement offset.
		var ang=deg_to_rad(absf(a-APPROACH))
		var incoming=WIDTHS.x+3.35
		var toe=(incoming-outer*cos(ang))/sin(ang)
		var start=(outer-incoming*cos(ang))/sin(ang)
		var slope=tan(ang*.5)
		var heel=3.*slope
		var span=(22.30-toe-heel)*.5
		for j in 5:
			var s=6.7+j*10.4
			if side==1 and j==2:
				market(point(outer,-s,a),a)
			else:
				var w=span-.04 if j<2 else 10.34
				if j<2:s=toe+heel+(j+.5)*span
				terrace(point(side*outer,-s,a),a-90*side,w,5+j+side,side*slope if j==0 else 0.,side==-1 and j==1)
		var lead=(21.75-start-heel)*.5
		for j in 5:
			var s=start+heel+lead*(j+.5) if j<2 else 6.+j*10.5
			terrace(point(side*incoming,s),APPROACH-90*side,lead-.05 if j<2 else 10.4,j+side+1,-side*slope if j==0 else 0.,side==1 and j==2)
		var seam=point(side*incoming,start)
		var axis=(APPROACH+a)*.5-90.*side
		var pier=preload("res://scripts/corner_pier.gd").new()
		add_child(pier)
		pier.build(self,seam,axis,ang,heel,streets.finishes)
		for s in [6.,14.,24.,34.,44.]:
			post(point(side*(outer-2.41),-s,a),a,s==14.,false,-side)
		for s in [5.,14.,26.,35.]:
			post(point(side*(WIDTHS.x+.62),s),APPROACH,s==14.,false,-side)
		for s in [18.3,24.,32.,40.]:
			post(point(-side*(WIDTHS.y+1.11 if side<0 else WIDTHS.z+.61),-s,a),a,false,true)
		for s in [3.,9.,17.,27.,39.]:
			post(point(side*(WIDTHS.x+.34),s),APPROACH,false,true)
	street.k=kit
	street.rng=rng
	street.actors=self
	street.smoke_material=ShaderMaterial.new()
	street.smoke_material.shader=preload("res://systems/southwark/plume.gdshader")
	var mixed="fleet_streets" in OS.get_cmdline_user_args()
	var trial_streets=mixed or "wren_streets" in OS.get_cmdline_user_args()
	var lineup=["van","estate","suv","estate","truck","estate","van","estate","suv","estate","truck","estate","suv","van","estate","estate","suv"]
	var parked_index=0
	if trial_streets:
		for section in [
			[APPROACH,[[5.69,34.,-3.],[-5.54,30.8,179.],[-1.25,25.9,178.],[5.23,20.2,14.],[-5.85,16.3,3.],[2.93,10.7,99.],[-4.8,5.2,154.]]],
			[WEST,[[-3.75,-10.8,167.],[3.56,-17.,-3.],[-1.54,-21.4,59.],[3.99,-30.4,183.],[-3.57,-36.5,-12.]]],
			[EAST,[[3.59,-7.85,32.],[-3.53,-16.3,175.],[-4.27,-25.8,-6.],[2.35,-29.2,102.],[.85,-37.,186.]]]
		]:
			for slot in section[1]:
				street._vehicle(point(slot[0],slot[1],section[0]),deg_to_rad(section[0]+slot[2]),lineup[parked_index] if mixed else "estate")
				parked_index+=1
	for v in [[WIDTHS.z-1.03,18.,EAST,"bus",.025],[.44-WIDTHS.y,15.,WEST,"estate",-.23]]:
		if trial_streets:
			if v[3]=="bus":
				street._vehicle(point(4.96,-v[1],v[2]),deg_to_rad(v[2])+v[4],v[3])
		elif v[3]=="estate" and "wren_wall" in OS.get_cmdline_user_args():
			street._vehicle(point(6.2,30.8),deg_to_rad(APPROACH),"estate")
		elif v[3]=="estate" and "wren_side" in OS.get_cmdline_user_args():
			var broadside=-90. if "wren_right" in OS.get_cmdline_user_args() else 90.
			street._vehicle(point(0.,6.5),deg_to_rad(APPROACH+broadside),"estate")
		elif v[3]=="estate" and "wren_line" in OS.get_cmdline_user_args():
			# Independent pressure profiles along the straight approach. The two
			# normal side streets and the saved camera remain available.
			for slot in [Vector3(-1.46,180.,26.7),Vector3(0.,180.,19.8),Vector3(1.46,180.,12.9),Vector3(0.,0.,6.),Vector3(-.82,171.,-.9)]:
				street._vehicle(point(slot.x,slot.z),deg_to_rad(APPROACH+slot.y),"estate")
		elif v[3]=="estate" and "wren_review" in OS.get_cmdline_user_args():
			var trial="wren_offset" in OS.get_cmdline_user_args()
			var offset=-1.46 if trial else 0.
			if "wren_mirror" in OS.get_cmdline_user_args():offset=1.46
			street._vehicle(point(offset,10.35),deg_to_rad(APPROACH)+PI,"estate")
		else:street._vehicle(point(v[0],-v[1],v[2]),deg_to_rad(v[2])+v[4],v[3])
	# Finish vehicle overlays before their deformable surfaces are registered.
	kit.flush()
	var colors=[Vector3(.41,.42,.43),Vector3(.23,.033,.025),Vector3.ZERO,Vector3(.044,.05,.055),Vector3(.11,.145,.132),Vector3(.32,.294,.257),Vector3(.105,.125,.16)]
	var paints={}
	var car_idx=0
	for n in get_children():
		if n.is_in_group("street_props"):
			for txt in n.find_children("*","Label3D",true,false):txt.hide()
			var sz=n.get_meta("size")
			_register_prop(n.get_meta("kind"),n,sz.x*.5,sz.z*.5,false)
			if trial_streets and n.has_meta("wren"):
				var body=n.get_node("Wren_Body")
				var tint=colors[car_idx%colors.size()]
				if not paints.has(tint):
					var material=body.material_override.duplicate(false)
					material.set_shader_parameter(&"paint_variant",tint)
					paints[tint]=material
				body.material_override=paints[tint]
				car_idx+=1
	if trial_streets:print("STREET CARS ",car_idx," TOTAL ",props.size())
	for c in [[APPROACH,42.,1],[EAST,43.,-1],[WEST,43.,-1]]:
		var at=point(0,c[1]*c[2],c[0])
		var count=7 if c[0]==APPROACH else 6
		var stop=_static(at+Vector3.UP*.8,Vector3((2*count+1)*1.41,1.6,.42),HARD)
		stop.rotation.y=deg_to_rad(c[0])
		stop.set_meta("map_edge",true)
		for j in range(-count,count+1):
			var t=at+point(j*1.41,0,c[0])
			kit.box(plaza,t+Vector3.UP*.52,Vector3(1.39,1.04,.5),"adafa9",Vector3(0,stop.rotation.y,0))
			kit.box(plaza,t+Vector3.UP*.74,Vector3(1.4,.32,.54),"af4329" if j%2 else "ded7b6",Vector3(0,stop.rotation.y,0))
	kit.flush()

func post(p:Vector3,deg:float,is_signal=false,short=false,road_side:float=0.):
	var h=.92 if short else (3.25 if is_signal else 4.65)
	kit.cyl(plaza,p+Vector3.UP*h*.5,.082,h,"273033")
	kit.cyl(plaza,p+Vector3.UP*.31,.138,.62,"262d2e")
	kit.cyl(plaza,p+Vector3.UP*(h-.16),.105,.077,"b4af94")
	if short:return
	if is_signal:
		kit.box(plaza,p+Vector3.UP*2.85,Vector3(.4,1.26,.31),"212628",Vector3(0,deg_to_rad(deg),0))
		for i in 3:
			kit.part(plaza,kit.globe,p+Vector3.UP*(3.23-i*.38)+point(0,.157,deg),Vector3(.235,.235,.08),"!ed4220" if i==0 else "3c4040",Vector3(0,deg_to_rad(deg),0))
	else:
		night_street.post(self,p,point(road_side,0.,deg))
		kit.cyl(plaza,p+Vector3.UP*(h+.09),.164,.43,"!ffcc83")
		kit.cyl(plaza,p+Vector3.UP*(h+.34),.245,.105,"273033")

func solid(n:Node3D,at:Vector3,sz:Vector3):
	var b=_static(n.to_global(at),sz,HARD)
	b.rotation.y=n.rotation.y
	b.set_meta("blockout",n.name)

func terrace(at:Vector3,ang:float,w:float,idx:int,slope:float=0.,fire:bool=false):
	var n=preload("res://scripts/row_frontage.gd").new()
	n.name="Terrace"
	add_child(n)
	n.position=at
	n.rotation.y=deg_to_rad(ang)
	var h=10.6+float(idx%3)*2.15
	var count=2 if w>16. else 1
	for k in count:
		streets.place(n,"Row"+str((idx+3*k)%6),w*((k+.5)/count-.5),0.,w/count)
	n.arrange(idx,slope,fire)
	n.register(self,w,h)
	n.set_meta("screen_wall",AABB(Vector3(-w*.5,0,-10),Vector3(w,h+2.22,11.42)))

func streetscape():
	# Continue the terraces behind the corner, without moving the playable limits.
	for side in [-1.,1.]:
		var a=WEST if side<0 else EAST
		var inner=WIDTHS.y+2.58 if side<0. else WIDTHS.z+2.08
		var outer=WIDTHS.y+3.05 if side<0 else WIDTHS.z+3.25
		for j in 3:
			terrace(point(-side*inner,-(46.95+10.5*j),a),a+90.*side,10.46,j+6)
		for j in 2:
			terrace(point(side*outer,-(58.8+10.5*j),a),a-90.*side,10.47,j+1)
		terrace(point(0,-78.5,a),a,23.,3)
	# Street clutter stays below the swept body.
	var shop=get_node("Apex")
	var dice=RandomNumberGenerator.new()
	dice.seed=793
	shop.sheets=preload("res://scripts/window_pages.gd").new()
	shop.sheets.build(self,shop,dice)
	for i in 172:
		var side=1. if dice.randf()>.5 else -1.
		var a=side*dice.randf_range(1.05,13.7)
		var p=shop.to_global(Vector3(a,.1,dice.randf_range(2.41,3.88)).rotated(Vector3.UP,side*PI/3.))
		var w=dice.randf_range(.02,.082)
		kit.box(plaza,p,Vector3(w,.006,w*1.46),["836233","815a30","655337","605844"][i%4],Vector3(.034,dice.randf()*TAU,.08))
	for side in [-1.,1.]:
		var edge=WIDTHS.y if side<0. else WIDTHS.z
		var bearing=WEST if side<0. else EAST
		for dist in [17.7,28.4,36.6]:
			var p=point(-side*(edge-.38),-dist,bearing)
			var a=Vector3(0,deg_to_rad(bearing),0)
			kit.box(plaza,p+Vector3.UP*.006,Vector3(.43,.012,.66),"34312d",a)
			for j in range(-4,5):
				kit.box(plaza,p+Vector3.UP*.014+point(0,j*.065,bearing),Vector3(.35,.009,.021),"706556",a)

func landmark():
	# Shift the apex along the two inward normals. Leave both pavements intact.
	var west_offset=WIDTHS.y+4.7
	var east_offset=WIDTHS.z+4.2
	var origin=point((west_offset-east_offset)/sqrt(3.),-west_offset-east_offset,SPINE)
	var n=preload("res://scripts/borough_apex.gd").new()
	n.name="Apex"
	add_child(n)
	n.position=origin
	n.rotation.y=deg_to_rad(SPINE)
	n.build(self)
	var z=preload("res://scripts/borough_apex.gd").BACK-6.
	streets.place(n,"Annex",0.,z+6.,10.37/3.)
	solid(n,Vector3(0,4.,z),Vector3(8,8,12))

func market(at:Vector3,ang:float):
	var n=preload("res://scripts/row_frontage.gd").new()
	n.name="Market"
	add_child(n)
	n.position=at
	n.rotation.y=deg_to_rad(ang-90)
	streets.place(n,"Hall")
	n.arrange(0,0.,false,true)
	n.register(self,10.34,8.3,true)
	n.set_meta("screen_wall",AABB(Vector3(-5.25,0,-11.3),Vector3(10.5,10.1,12.61)))

# Clip the same three pavement wedges used by the surface shader. A shallow
# bevel carries the track supports over the lip, outside the hull collision mask.
func cut_poly(poly:Array,axis:Vector3,dist:float)->Array:
	var result=[]
	var a=poly.back()
	for b in poly:
		var va=axis.dot(a)-dist
		var vb=axis.dot(b)-dist
		if (va>=0.)!=(vb>=0.):result.append(a.lerp(b,va/(va-vb)))
		if vb>=0.:result.append(b)
		a=b
	return result

func sidewalks(surf:ShaderMaterial):
	var centerline=point(1.,0.)
	var west=point(1.,0.,WEST)
	var east=point(1.,0.,EAST)
	for w in [[-centerline,WIDTHS.x,-west,WIDTHS.y],[centerline,WIDTHS.x,east,WIDTHS.z],[west,WIDTHS.y,-east,WIDTHS.z]]:
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var layers=[]
		var points=PackedVector3Array()
		for y in [0.,.09]:
			var rect=[Vector3(-53,y,-58),Vector3(-53,y,54),Vector3(53,y,54),Vector3(53,y,-58)]
			var row=cut_poly(cut_poly(rect,w[0],w[1]+y*1.55),w[2],w[3]+y*1.55)
			if w[0]==west:
				var pivot=point((WIDTHS.y-WIDTHS.z)/sqrt(3.),-WIDTHS.y-WIDTHS.z-8.6,SPINE)
				for step in range(-11,12):
					var dir=point(0,-1.,SPINE+5.*step)
					row=cut_poly(row,dir,pivot.dot(dir)-4.3+y*1.55)
			layers.append(row)
			points.append_array(PackedVector3Array(row))
		var a=layers[0]
		var b=layers[1]
		assert(a.size()==b.size())
		for i in a.size():
			var j=(i+1)%a.size()
			for p in [a[i],a[j],b[j],a[i],b[j],b[i]]:st.add_vertex(p)
			if i>0 and j!=0:
				for p in [b[0],b[i],b[j]]:st.add_vertex(p)
		st.generate_normals()
		# Weld exact attribute matches only after the kerb normals are split.
		st.index()
		var walkway=MeshInstance3D.new()
		walkway.mesh=st.commit()
		walkway.material_override=surf
		walkway.layers|=roadbed.PAVING_RECEIVER
		roadbed.exclude_under_paving(b)
		add_child(walkway)
		var shape=ConvexPolygonShape3D.new()
		shape.points=points
		shape.margin=.002
		var body=_static(Vector3.ZERO,Vector3.ONE,32|4096)
		body.get_child(0).shape=shape
		body.set_meta("walkway",true)

# A separate, opt-in inspection point. Normal play still spawns on the approach.
func _street_review():
	var a=get_node("Apex")
	var id=a.facade_ids[1]
	var f=facades.faces[id]
	var b=f.bays[5]
	tank.transform=Transform3D(Basis(Vector3.UP,atan2(-f.n.x,-f.n.z)),b.at-f.n*(common.half_size().y+.115))
	pan_target=tank.rotation.y
	tank.reset_physics_interpolation()
	_update_camera(1.)
	camera.reset_physics_interpolation()
	roadbed.pattern_rng.seed=1934
	scene_fx.residue.stone_rng.seed=305
	for v in [Vector2(-5.8,1.1),Vector2(4.05,3.7),Vector2(-1.8,6.9)]:
		var p=tank.position+f.t*v.x-f.n*v.y
		if roadbed.dent(p):scene_fx.residue.scatter(roadbed,p)
	print("STREET REVIEW ",roadbed.events," surfaces, ",tank.position)
