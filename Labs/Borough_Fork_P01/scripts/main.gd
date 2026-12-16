extends Node3D
const ART = preload("res://scripts/art.gd")
const CROWD = preload("res://scripts/crowd.gd")
const Shared=preload("res://scripts/common.gd")
@export var common:Shared=preload("res://common.tres")
const HARD=Shared.HARD
const WALL=Shared.WALL
const TANK=Shared.TANK
const GATE=Shared.GATE
const FOOT=Shared.FOOT
const CONTACT_POLICY = preload("res://scripts/obstacles.gd")
const Motion=preload("res://scripts/inertia.gd")
# Set before _ready so classification and motion share one mass for this scene.
var mass_kg:float:
	get: return common.mass_kg
	set(v): common.mass_kg=v
var load_ratio:float:
	get: return inertia.mass_kg/Motion.BASE_KG
var blocked_impacts:=0
var coaches=[]
var tyre_scrub=preload("res://scripts/tyre_scrub.gd").new()
const VEHICLE_LANE=["van","saloon","suv","truck","bus"]
const ENTRY=["FRONT","REAR","SIDE"]
var vehicle_lane=-1
var vehicle_angle=0
var falling_trees=[]
var prop_index={}
var supply=preload("res://scripts/crowd_supply.gd").new()
var props_ready=false
var active_props={}
var nearby=[]
var previous_cell=Vector2i(999,999)

func prop_cell(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/8.),floori(p.z/8.))

func near_props(p:Vector3)->Array:
	# The static props only move after a hit. The movable vehicles are always tested.
	var cell=prop_cell(p)
	if cell!=previous_cell:
		previous_cell=cell
		nearby.clear()
		nearby.append_array(crowd.parked)
		for x in range(-1,2):
			for y in range(-1,2):
				var bin=prop_index.get(cell+Vector2i(x,y))
				if bin!=null: nearby.append_array(bin)
	return nearby

const SPEED = 10.0 # 36 km/h
var art
var kit=preload("res://systems/southwark/kit.gd").new()
var street=preload("res://systems/southwark/props.gd").new()
var time_s=0.0
var wheels=[]
var suspension=preload("res://scripts/gear.gd").new()
var diagnostic=false
var mouse_active=false
var pointer_uv=Vector2(.5,.5)
var speed_label: Label
var crowd
var flights=preload("res://scripts/flight.gd").new()
var cover=preload("res://scripts/cover_view.gd").new()
var guide=preload("res://scripts/guide.gd").new()
var prediction={}
# Top-down gameplay limits. Mouse distance never sets travel or impact.
const CROWD_NEAR=8.
const CONTACT_EPSILON=.01
const RANGE_LIMIT=150.
var shots:Array[Dictionary]=[]
var last_impact:Dictionary={}
var detonations:=0
var blast=preload("res://scripts/blast.gd").new()
var blast_light:OmniLight3D
var pulses=[]
var scene_fx=preload("res://scripts/scene_fx.gd").new()
var bits=preload("res://scripts/street_bits.gd").new()
var matter=preload("res://scripts/prop_reactions.gd").new()
var concrete=preload("res://scripts/concrete.gd").new()
var life=preload("res://scripts/integrity.gd").new()
var plumes=[]
var pop_sound=AudioStreamPlayer.new()
var boom_sound=AudioStreamPlayer.new()
var tip_node:MeshInstance3D
var tip_offset:Vector3
var shot_pose=preload("res://scripts/shot_pose.gd").new()
var articulation=preload("res://scripts/articulation.gd").new()
const ROAD_Z=100.
var tank: CharacterBody3D
var foot: CharacterBody3D
var tank_mesh: Node3D
var turret: Node3D
var tracks: Array = []
var track_rigs=[]
var camera: Camera3D
var sun: DirectionalLight3D
var env: Environment
var lights: Array[Light3D] = []
var roof: MeshInstance3D
var room_light: OmniLight3D
var props: Array = []
var walls: Array = []
var blocks: Array = []
var fragments: Array = []
var wren_chips=preload("res://scripts/wren_chips.gd").new()
var rng = RandomNumberGenerator.new()
var speed = 0.0
var measured = 0.0
var balance=preload("res://scripts/balance.gd").new()
var terrain=preload("res://scripts/track_grade.gd").new()
var inertia=Motion.new()
var burden=preload("res://scripts/contact_load.gd").new()
var signed_travel=0.0
# One signed displacement per side drives all visual surfaces and the mixer.
var belt_motion:=Vector2.ZERO
var belt_uv:=Vector2.ZERO
var motors=preload("res://scripts/motors.gd").new()
var wave
var horde_mode=false
var road600:=false
var fork_mode:=false
var play_view:=false
var request_600:=false
var packed_trial:=false
var request_packed:=false
var request_lite:=false
var population:Label
var on_screen=0
var view_panel=preload("res://scripts/camera_panel.gd").new()
var steep=false
var inspect_side=false
var viewpoint=0.0
var stop_normal=Vector3.ZERO
var pending_wave=false
var pending_course=0
var brake_trial=false
var brake_distance=0.
var brake_elapsed=0.
var brake_recording=false
var brake_start_speed=0.
var wrecks=[]
var facades=preload("res://scripts/frontage.gd").new()
var breach=preload("res://scripts/breach_art.gd").new()
var pan_target=0.0
var walker: Node3D
var movement: AnimationPlayer
var officer
var board_note=""
var board_time=0.0
var cooldown = 0.0
var on_foot = false
var night = false
var pending_fire = false
var surface_hits
var fixture_damage
var coax=preload("res://scripts/coax.gd").new()
var pending_bench = false
var pending_mount = false
var pending_reset = false
var pending_night = false
var pending_crowd = false
var auto_exit = false
var bench = false
var bench_min = 1.0
var bench_hit = 0
var bench_ticks = 0
var bench_elapsed = 0.0
var bench_frames: Array[float] = []
var bench_note = "F6: automated 30-barrier run"
var status = "LAB v1.9.1 | Jolt / 60 Hz"
var hud: Label
var info: Label
var hint: Label
var refresh = 0.0
var last_frame_us=0
var pool: Array[MeshInstance3D]=[]
var trace=PackedFloat32Array()
var hull_col: CollisionShape3D
var foot_col: CollisionShape3D
var dirty_grid = true
var hit_count = 0
var crush_count = 0
var wall_count = 0
var wall_start:=false
var flash: OmniLight3D
var flash_time = 0.0

func _ready() -> void:
	add_child(wren_chips)
	add_child(tyre_scrub)
	roadbed.surface_changed.connect(tyre_scrub.surface_changed.bind(roadbed))
	inertia=Motion.new(mass_kg)
	if "fleet" in OS.get_cmdline_user_args() and not get_tree().has_meta("lab_course"):
		get_tree().set_meta("lab_course",30)
	var lane_code=int(get_tree().get_meta("lab_course",0))
	if lane_code>=30 and lane_code<45:
		vehicle_lane=(lane_code-30)%5
		vehicle_angle=floori((lane_code-30)/5.)
		get_tree().set_meta("breakthrough",false)
	rng.seed=1926
	blast.dice.randomize()
	horde_mode=get_tree().get_meta("breakthrough",not ("--benchmark" in OS.get_cmdline_user_args() or "normal" in OS.get_cmdline_user_args()))
	var args:=OS.get_cmdline_user_args()
	play_view="playview" in args
	road600=get_tree().get_meta("road600",not get_tree().has_meta("lab_course") and ("road600" in args or (args.is_empty() and not get_tree().has_meta("recorded_keys"))))
	packed_trial=get_tree().get_meta("packed_trial","packed_trial" in args)
	if fork_mode:
		packed_trial=false
		road600=false
		horde_mode=false
	if packed_trial:road600=true
	if road600:horde_mode=true
	add_child(motors)
	art=ART.new()
	add_child(art)
	_make_light()
	facades.setup(self)
	_make_map()
	if fork_mode:
		concrete.pieces.setup(self)
	else:
		preload("res://scripts/prop_models.gd").populate(self)
		preload("res://scripts/street_market.gd").populate(self)
		concrete.build(self)
	_make_tank()
	coax.setup(self)
	_make_foot()
	crowd=CROWD.new()
	add_child(crowd)
	crowd.configure_contact(common)
	crowd.setup()
	if fork_mode and crowd.enabled:crowd.toggle()
	crowd.roadbed=roadbed
	flights.roadbed=roadbed
	add_child(flights)
	flights.common=common
	flights.setup(crowd.WALK,packed_trial)
	crowd.reactions=flights
	flights.dividers=crowd.dividers
	for item in props:
		if item.kind in ["car","bus"]:
			blast.register(item)
			crowd.parked.append(item)
	_rebuild_grid()
	if horde_mode:
		tank.position=Vector3(0,0,79. if packed_trial else (ROAD_Z-8. if road600 else 12.))
		turret.rotation.y=0
		wave=preload("res://scripts/horde.gd").new()
		add_child(wave)
		if road600:
			crowd.alive.fill(false)
			crowd.people.visible_instance_count=0
		supply.enabled=not get_tree().has_meta("recorded_keys") or "continuous" in OS.get_cmdline_user_args()
	var course=get_tree().get_meta("lab_course",0)
	if ("balance" in OS.get_cmdline_user_args() or "rain" in OS.get_cmdline_user_args()) and not get_tree().has_meta("lab_course"):
		course=27 if "rain" in OS.get_cmdline_user_args() else 21
		get_tree().set_meta("lab_course",course)
	terrain.setup(self,course)
	balance.setup(self,course)
	if get_tree().has_meta("brake_trial"):
		brake_trial=course in [27,28] and get_tree().get_meta("brake_trial")==course
		get_tree().remove_meta("brake_trial")
		if brake_trial: speed=10.
	if vehicle_lane>=0:
		tank.position=Vector3(0,0,28)
		terrain.label="VEHICLE"
	if course>=21:
		diagnostic=true
		turret.rotation.y=0.
		bench_note=terrain.label
	_rebuild_grid()
	if course in [1,2,11,12,14,4,5,7,8,9,10,17,18]:
		_course(course)
	if get_tree().has_meta("runup") or ("long_drive" in OS.get_cmdline_user_args() and not get_tree().has_meta("runup_started")):
		if get_tree().has_meta("runup"):get_tree().remove_meta("runup")
		get_tree().set_meta("runup_started",true)
		tank.position=Vector3(0.,0.,ROAD_Z-8.)
		turret.rotation.y=0.
		pan_target=0.
		bench_note="200 m    /    W DRIVE    G CAR    SHIFT+G BUS    SHIFT+R CLEAR    WHEEL TILT    Q LOW"
	if course==44 and get_tree().has_meta("push_trial"):
		get_tree().remove_meta("push_trial")
		tank.position=Vector3(0,0,33.)
		bench_note="SHIFT+J    /    PUSH TEST    Hold W"
		crowd.alive.fill(false)
		var bus=crowd.parked[0]
		for i in 24:
			crowd.alive[i]=true
			crowd.pos[i]=bus.origin+Vector3((i%8-3.5)*.88,0,-bus.width-.65-floori(i/8.)*.83)
			crowd.heading[i]=0.
	if course==4 and get_tree().has_meta("divider_trial"):
		get_tree().remove_meta("divider_trial")
		bench_note="SHIFT+H    /    DIVIDER CONTACT    Hold W"
		tank.position=Vector3(0.,0.,31.)
		for i in 6:
			crowd.pos[i]=Vector3((i%3-1)*.95,0.,22.35-floori(i/3.)*1.15)
			crowd.heading[i]=0.
	# Resolve after course placement. All contact queries (including pivot) see the same hull.
	for item in props:
		if not item.rule.block: continue
		var sz=item.node.get_meta("size",Vector3(item.width*2,1.,item.length*2))
		var block=_static(item.origin+Vector3.UP*sz.y*.5,sz,HARD)
		block.rotation.y=item.yaw
		block.set_meta("obstacle",item.node.get_instance_id())
		block.set_meta("model",item.node.get_meta("crush_type",item.kind))
		item.solid=block
	for item in crowd.parked:
		preload("res://scripts/panels.gd").new().setup(self,item)
	# Keep the original coach at index zero for the bus diagnostics.
	for kind in ["bus","car"]:
		for item in crowd.parked:
			if item.kind!=kind: continue
			var actor=preload("res://scripts/coach_motion.gd").new(item)
			item.actor_id=coaches.size()
			actor.body.set_meta("coach_id",item.actor_id)
			coaches.append(actor)
	add_child(suspension)
	suspension.setup(self)
	concrete.connect_player(self)
	concrete.pieces.connect_shell(self)
	life.setup(self)
	crowd.dividers.setup(props,blocks,walls,facades.cells)
	matter.setup(self)
	bits.setup(street.loose)
	if not fork_mode:preload("res://scripts/windfall.gd").scatter(self,bits)
	scene_fx.setup(self)
	props_ready=true
	_make_camera()
	cover.setup(self)
	_make_hud()
	if wave:
		crowd.dividers.prepare(concrete.blocks)
		for i in crowd.COUNT:
			if crowd.alive[i]:
				crowd.pos[i]=crowd.dividers.resolve(crowd.keep_clear(crowd.pos[i],tank,false))
		if not road600:wave.setup(crowd,tank.position)
	if road600:
		if packed_trial:
			view_panel.apply([17.,35.,55.,11.,0.,1.8])
			_update_camera(1.)
			camera.reset_physics_interpolation()
			wave.setup(crowd,tank.position,840 if get_tree().get_meta("swarm_lite",false) else wave.PACKED,camera)
			supply.enabled=false
		else:wave.setup(crowd,tank.position,600,camera)
	for i in 72:
		var piece=art.box(self,Vector3.ZERO,Vector3.ONE,art.mat("pool",Color.GRAY))
		piece.hide()
		pool.append(piece)
	reset_physics_interpolation()
	if get_tree().get_meta("restart_bench",false):
		get_tree().remove_meta("restart_bench")
		pending_bench=true
	if "--benchmark" in OS.get_cmdline_user_args():
		auto_exit=true
		pending_bench=true

# Fresh standard scene per shortcut. Move only the selected demonstration prop.
func _course(code:int):
	diagnostic=true
	turret.rotation.y=0
	if code in [1,2,11,12]:
		tank.position=Vector3(0,0,41)
		bench_note=terrain.label
	elif code in [4,5]:
		tank.position=Vector3(0,0,36)
		bench_note="F4   /   CONCRETE    Hold W" if code==4 else "F5   /   MATERIALS    Hold W"
	elif code==14:
		tank.position=Vector3(0,0,34)
		bench_note=terrain.label
	elif code==10:
		tank.position=Vector3(0,0,36)
		bench_note="F10   /   TREE    Hold W"
	elif code==9:
		tank.position=Vector3(-3.0,0,-21)
		tank.rotation.y=-PI/2
		bench_note="F9   /   FACADE     Hold W for first impact"
		if get_tree().has_meta("wall_runup"):
			get_tree().remove_meta("wall_runup")
			wall_start=true
			bench_note="SHIFT+F9    /    FAST WALL TEST    W to start"
	else:
		var kind="bus" if code%10==8 else "car"
		for p in props:
			if p.kind!=kind: continue
			p.node.transform=Transform3D(Basis.IDENTITY,Vector3(0,0,15))
			p.origin=p.node.position
			p.yaw=0.0
			break
		tank.position=Vector3(0.0 if code>=10 else 2.04,0,31)
		bench_note=("F8   /   BUS   /   SLIDE   /   Reverse with S" if kind=="bus" else "F7   /   CAR   /   CRUSH")+("    CENTRE" if code>=10 else "    OFFSET")
	pan_target=tank.rotation.y

func _make_light() -> void:
	env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("8292a5")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("a6bbdf")
	env.ambient_light_energy=0.63
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=.94
	env.glow_enabled=true
	env.glow_intensity=0.45
	env.glow_bloom=0.04
	env.ssao_intensity=2.3
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.sky=Sky.new()
	env.sky.sky_material=ProceduralSkyMaterial.new()
	env.ssao_enabled=true
	env.ssao_radius=1.3
	env.ssao_intensity=1.45
	var we=WorldEnvironment.new()
	we.environment=env
	add_child(we)
	sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-46,-68,0)
	sun.light_color=Color("fff0d9")
	sun.light_energy=1.95
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=95.0
	add_child(sun)
	flash=OmniLight3D.new()
	flash.light_color=common.flash_color
	flash.light_energy=0
	flash.omni_range=common.flash_range
	flash.shadow_enabled=common.flash_shadows
	flash.shadow_bias=.045
	flash.shadow_normal_bias=.9
	flash.hide()
	add_child(flash)
	for i in common.light_slots:
		var light=OmniLight3D.new()
		light.light_color=common.impact_color
		light.omni_range=common.impact_range
		light.light_energy=0.
		light.hide()
		add_child(light)
		pulses.append({"node":light,"age":2.,"gain":1.})
		blast_light=light
	for i in common.light_slots:
		var cloud=MeshInstance3D.new()
		cloud.mesh=QuadMesh.new()
		cloud.mesh.size=Vector2(6.,6.)
		cloud.extra_cull_margin=6.
		cloud.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.material_override=ShaderMaterial.new()
		cloud.material_override.shader=preload("res://scripts/cloud.gdshader")
		cloud.hide()
		add_child(cloud)
		plumes.append({"cloud":cloud,"age":2.})
	# Bound the in-game mix when multiple tails overlap. Never change the OS volume.
	var limited=false
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0,i) is AudioEffectHardLimiter:limited=true
	if not limited:
		var limiter=AudioEffectHardLimiter.new()
		limiter.ceiling_db=-1.2
		AudioServer.add_bus_effect(0,limiter)
	pop_sound.stream=preload("res://assets/motion/heavy_report.wav")
	pop_sound.max_polyphony=4
	boom_sound.stream=preload("res://assets/motion/rumble.wav")
	pop_sound.volume_db=-1.6
	boom_sound.volume_db=-5.
	add_child(pop_sound)
	add_child(boom_sound)

func _static(p: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var body=StaticBody3D.new()
	body.collision_layer=layer
	body.collision_mask=0
	add_child(body)
	body.position=p
	var shape=BoxShape3D.new()
	shape.size=size
	var col=CollisionShape3D.new()
	col.shape=shape
	body.add_child(col)
	return body

func _rect(p: Vector3, size: Vector3) -> Rect2:
	return Rect2(Vector2(p.x-size.x/2,p.z-size.z/2),Vector2(size.x,size.z))

func _hard(p: Vector3,size: Vector3) -> StaticBody3D:
	blocks.append(_rect(p,size))
	return _static(p,size,HARD)

var roadbed=preload("res://scripts/roadbed.gd").new()

func _make_map() -> void:
	var surface=ShaderMaterial.new()
	surface.shader=preload("res://systems/southwark/road.gdshader")
	var maps={"tar":"","road_normal":"_normal","road_orm":"_orm"}
	for param in maps:
		var suffix=maps[param]
		surface.set_shader_parameter(param,load("res://assets/southwark/asphalt"+suffix+".png"))
	add_child(roadbed)
	roadbed.setup(surface)
	for q in [Vector3(6.55,0,3.45),Vector3(-4,0,-20),Vector3(-20,0,2.6)]:
		var dent=Decal.new()
		dent.texture_albedo=preload("res://assets/southwark/break.png")
		dent.position=q
		dent.size=Vector3(5.1,0.12,5.1)
		add_child(dent)
	var pavement=kit.root(self,"Pavement",Vector3.ZERO)
	for sx in [-1,1]:
		for sz in [-1,1]:
			kit.box(pavement,Vector3(sx*25.75,0.002,sz*24.75),Vector3(33.5,0.116,35.5),"stone")
			kit.box(pavement,Vector3(sx*9.1,.061,sz*24.75),Vector3(.2,.075,35.5),"cement")
			kit.box(pavement,Vector3(sx*25.75,.061,sz*7.1),Vector3(33.5,.075,.2),"cement")
	var city=preload("res://systems/southwark/architecture.gd").new()
	city.build(self,kit,rng)
	var cfg=JSON.parse_string(FileAccess.get_file_as_string("res://systems/southwark/southwark.json"))
	if vehicle_lane>=0:
		var model=VEHICLE_LANE[vehicle_lane]
		var yaw=[PI,0.,PI*.5][vehicle_angle]
		if model=="bus": yaw+=PI
		cfg.cars=[[0.,15.,yaw,"estate" if model=="saloon" else model]]
	else:
		cfg.cars.append([21.,-4.65,1.57,"suv"])
		cfg.cars.append([-29.,3.7,-1.57,"truck"])
	street.build(self,kit,rng,cfg)
	_extend_avenue(city,pavement)
	if get_tree().get_meta("lab_course",0)==10: street._plane_tree(Vector3(.70,0,24.))
	kit.flush()
	for node in get_children():
		if node.is_in_group("street_props"):
			var size=node.get_meta("size")
			_register_prop(node.get_meta("kind"),node,size.x*0.5,size.z*0.5,false)
	# Three metres of outer shell, existing structural core retained.
	_facade_building(Vector3(20,0,-22))
	# Station rectangle plus the circular entrance. Visual geometry never owns collision.
	_hard(Vector3(-21.05,2.6,-22.96),Vector3(16.9,5.2,11.1))
	var lobby=_static(Vector3(-19.95,2.36,-18.23),Vector3.ONE,HARD)
	var cylinder=CylinderShape3D.new()
	cylinder.radius=7.9
	cylinder.height=4.72
	lobby.get_child(0).shape=cylinder
	for z in range(-25,-10):
		var dx=sqrt(maxf(0,62.41-pow(z+18.23,2)))
		blocks.append(Rect2(-19.95-dx,z-0.5,dx*2,1.0))
	facades.block(Vector3(23,0,23),22.,12.5,24.,city.buildings.slice(2,6))
	_make_room()
	for x in [-50,50]:
		_static(Vector3(x,1.5,0),Vector3(0.5,3,ROAD_Z*2.),HARD).set_meta("map_edge",true)
	for z in [-ROAD_Z,ROAD_Z]:
		_static(Vector3(0,1.5,z),Vector3(100,3,0.5),HARD).set_meta("map_edge",true)
	# Guaranteed clear 30-barrier test lane (only the small objects themselves).
	for i in range(30):
		_add_prop("barrier",Vector3(0,0,13.5-i*1.10),0.0,true)
	for i in 8:
		_add_prop("crate",Vector3(4.5+float(i%2),0,14+i*1.5),rng.randf()*TAU)

func _extend_avenue(city,pavement):
	var detail=RandomNumberGenerator.new()
	detail.seed=38115
	city.rng=detail
	street.rng=detail
	for side in [-1,1]:
		for end in [-1,1]:
			# Leave the side road at 48 m open. Continue kerbs along the main street.
			kit.box(pavement,Vector3(side*25.75,.002,end*91.),Vector3(33.5,.116,75.),"stone")
			kit.box(pavement,Vector3(side*9.1,.061,end*91.),Vector3(.2,.075,75.),"cement")
			kit.box(pavement,Vector3(side*25.75,.061,end*53.6),Vector3(33.5,.075,.2),"cement")
			var roots=[]
			for j in 4:
				var pos:=Vector3(side*19.,0.,end*(61.+12.*j))
				var h:=8.25+float((j*5+end+side+8)%4)*1.28
				city._house(self,pos,14.,12.,h,(j+side+end+4)%4,[j==0 and end<0,side<0,j==0 and end>0,side>0])
				roots.append(city.buildings.back())
				if j%2==0:street._post(Vector3(9.72*side,.06,end*(57.+j*12.)),-side*PI*.5)
				else:street._plane_tree(Vector3(10.28*side,0.,end*(58.+j*12.+side)))
			facades.block(Vector3(side*19.,0.,end*79.),14.,13.,48.,roots)
	street.rng=rng
	city.rng=rng

func _facade_building(center: Vector3) -> void:
	var brick=kit.paint("brick")
	var stone=art.mat("stone",Color("b0a696"),0.86)
	var glass=art.mat("window",Color("293c45"),0.3,0.33)
	var inside=art.mat("exposed",Color("514b43"),0.96)
	# Left face of immutable core is x=13.0; destructible face x=10.0.
	var core=Vector3(21.5,0,center.z)
	_hard(core+Vector3.UP*4.1,Vector3(17,8.2,20)).set_meta("catalog","BuildingCore")
	var inner=art.box(self,Vector3(12.99,4.0,center.z),Vector3(0.02,8.0,20),inside)
	inner.set_meta("screen_wall",inner.get_aabb())
	for i in range(10):
		var zz=center.z-9+i*2.0
		var p=Vector3(10.25,3.75,zz)
		var volume=Vector3(3.,7.5,2.0)
		var body=_static(p+Vector3.RIGHT*1.25,volume,WALL)
		var g=art.group(body,Vector3.LEFT*1.25)
		art.box(g,Vector3(1.24,0,0),Vector3(2.98,7.5,1.999),brick)
		art.box(g,Vector3(1.24,3.82,0),Vector3(2.96,.15,1.999),kit.paint("roof"))
		kit.box(g,Vector3(.93,3.93,.91),Vector3(2.35,.065,.045),"+636665")
		kit.box(g,Vector3(-.36,3.9,.85),Vector3(.095,.21,.14),"cement")
		for y in [-1.9,1.25]:
			art.box(g,Vector3(-0.3,y,0),Vector3(0.06,1.8,1.18),glass)
			art.box(g,Vector3(-0.4,y-0.96,0),Vector3(0.27,0.13,1.4),stone)
			art.box(g,Vector3(-0.36,y,0),Vector3(0.08,1.8,0.065),stone)
		art.box(g,Vector3(-0.13,3.68,0),Vector3(0.88,0.22,1.99),stone)
		var damage=art.group(self,Vector3(10.9,0,zz))
		body.set_meta("catalog","Facade")
		body.set_meta("wall_id",i)
		walls.append({"body":body,"visual":g,"rubble":damage,"rect":_rect(p+Vector3.RIGHT*1.25,volume),"hp":int(concrete.db.materials.Shell.hp),"broken":false})
		breach.build(kit,art,walls.back(),i)
	# Visual shell cap is fixed to the core, not a structural collapse simulation.
	art.box(self,Vector3(11.5,0.04,center.z),Vector3(3.,0.08,20),kit.paint("cement"))
	facades.add_face(Vector3(10.,0.,center.z),Vector3.RIGHT,20.,[],true)

func _make_room() -> void:
	var wallmat=kit.paint("brick")
	var floor_mat=art.tiled("paving",Vector3(0.75,0.75,0.75))
	var p=Vector3(-20,0,20)
	art.box(self,p+Vector3(0,0.12,0),Vector3(18,0.24,18),floor_mat)
	for spec in [[Vector3(-9,1.7,0),Vector3(0.45,3.4,18)],[Vector3(0,1.7,-9),Vector3(18,3.4,0.45)],[Vector3(0,1.7,9),Vector3(18,3.4,0.45)],[Vector3(9,1.7,-5.5),Vector3(0.45,3.4,7)],[Vector3(9,1.7,5.5),Vector3(0.45,3.4,7)]]:
		var outer=art.box(self,p+spec[0],spec[1],wallmat)
		outer.set_meta("screen_wall",outer.get_aabb())
		_hard(p+spec[0],spec[1])
	# Opening x=-11, z=18..22; tank-only gate invisible.
	_static(p+Vector3(9,1.4,0),Vector3(0.55,2.8,4.1),GATE)
	roof=art.box(self,p+Vector3(0,3.5,0),Vector3(18.5,0.4,18.5),kit.paint("roof"))
	# Shopfront, pilasters, sill and doorway trim share the damage-independent wall.
	roof.set_meta("screen_wall",roof.get_aabb())
	var shell=kit.root(self,"Corner market",p)
	shell.set_meta("screen_wall",AABB(Vector3(-9.,0.,-9.3),Vector3(18.5,3.6,18.6)))
	for side in [-1,1]:
		var panel=Vector3(9.24,1.67,side*5.5)
		kit.part(shell,kit.panel,panel,Vector3(6.92,3.34,1),"shop2" if side<0 else "shop1",Vector3(0,PI/2,0))
		for z in [2.12,5.48,8.94]:
			kit.box(shell,Vector3(9.31,1.72,side*z),Vector3(.29,3.43,.23),"cement")
		kit.box(shell,panel+Vector3(.25,1.35,0),Vector3(1.05,.12,6.71),"+704139",Vector3(0,0,-.18))
	for j in 2:
		kit.part(shell,kit.panel,Vector3(-4.5+j*9,1.7,-9.24),Vector3(8.95,3.4,1),"shop%d"%j,Vector3(0,PI,0))
	kit.box(shell,Vector3(9.25,3.18,0),Vector3(.3,.49,4.08),"172932")
	kit.label(shell,"MARKET",Vector3(9.42,3.18,0),.3,"f6dfb6",Vector3(0,PI/2,0))
	kit.flush()
	var shelves=kit.root(self,"Groceries",p)
	var stock=RandomNumberGenerator.new()
	stock.seed=330
	for i in 3:
		for side in [-1,1]:
			var at=Vector3(-5+i*4,0,side*5.8)
			var rack=_hard(p+at+Vector3.UP*.89,Vector3(2.8,1.52,.7))
			rack.set_meta("catalog","Shelf")
			var batch=kit.root(self,"ShelfStock",p+at)
			batch.set_meta("catalog","ShopStock")
			rack.set_meta("stock",batch.get_instance_id())
			_register_prop("case",batch,1.4,.35,false)
			for edge in [-1,1]:
				kit.box(shelves,at+Vector3(edge*1.35,1,0),Vector3(.051,1.55,.68),"+424d49")
			for tier in 4:
				var shelf=at+Vector3.UP*(.32+tier*.39)
				kit.box(shelves,shelf,Vector3(2.79,.061,.68),"+a99e84")
				kit.box(shelves,shelf+Vector3(0,0,-side*.34),Vector3(2.8,.093,.035),"6d2930")
				for slot in 11:
					if stock.randf()<.28: continue
					var h=stock.randf_range(.135,.31)
					var col=["e8c069","ccccb7","9b5746","648283","53452f"][stock.randi_range(0,4)]
					kit.box(batch,shelf-at+Vector3((slot-5)*.228,.032+h*.5,stock.randf_range(-.18,.18)),Vector3(.19,h,.24),col)
	for j in 75:
		kit.box(shelves,Vector3(stock.randf_range(-7,7),.25,stock.randf_range(-5,5)),Vector3(.19,.013,.24),"b6a580" if j%3 else "eee6d6",Vector3(0,stock.randf()*PI,0))
	kit.flush()
	room_light=OmniLight3D.new()
	room_light.position=p+Vector3(0,3.0,0)
	room_light.light_color=Color("ffe1a8")
	room_light.light_energy=3.6
	room_light.omni_range=13.0
	room_light.shadow_enabled=true
	add_child(room_light)

func _add_prop(kind: String,p: Vector3,yaw: float,lane: bool=false) -> void:
	var visual: Node3D
	if lane:
		visual=street.fleet.place(self,"barrier")
		visual.set_meta("catalog","TestRail")
		visual.hide()
	else:
		visual=art.prop(self,kind)
	visual.position=p
	visual.rotation.y=yaw
	_register_prop(kind,visual,1.365 if lane else 0.55,0.395 if lane else 0.5,lane)

func _register_prop(kind: String,visual: Node3D,width: float,length: float,lane: bool) -> void:
	var p=visual.position
	var rule=CONTACT_POLICY.classify(kind,visual.get_meta("crush_type",""),visual.get_meta("size",Vector3.ONE).y,load_ratio)
	var deform=[]
	if kind in ["car","bus"]:
		for n in visual.find_children("*","MeshInstance3D",true,false):
			if n.material_override is ShaderMaterial and n.mesh is ArrayMesh: deform.append(n)
	var profile=preload("res://scripts/crush_profile.gd").new(visual,deform) if kind in ["car","bus"] else null
	props.append({"rule":rule,"solid":null,"profile":profile,"kind":kind,"node":visual,"origin":p,"yaw":visual.rotation.y,"lane":lane,"hit":false,"age":0.0,"from":p,"push":Vector3.ZERO,"sign":1.0,"length":length,"width":width,"deform":deform})
	if kind not in ["car","bus"]:
		prop_index.get_or_add(prop_cell(p),[]).append(props.back())
		previous_cell=Vector2i(999,999)
		if props_ready and not lane:
			matter.register_prop(self,props.back())
			life.street_items.append(props.back())

func _make_tank() -> void:
	tank=CharacterBody3D.new()
	tank.name="Tank"
	tank.collision_layer=TANK
	tank.collision_mask=Shared.DRIVE
	tank.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	add_child(tank)
	tank.position=Vector3.ZERO
	var shape=BoxShape3D.new()
	shape.size=common.hull_size
	var col=CollisionShape3D.new()
	col.position.y=common.hull_center_y
	col.shape=shape
	tank.add_child(col)
	hull_col=col
	tank_mesh=preload("res://assets/tanks/tiger/tiger.glb").instantiate()
	tank.add_child(tank_mesh)
	turret=tank_mesh.find_child("TurretPivot",true,false)
	turret.rotation.y=.83
	tip_node=turret.find_child("Gun_Recoil",true,false)
	articulation.bind(tip_node.get_parent())
	# Use the imported model's animated marker for both the world path and its HUD.
	guide.visual_tip=tip_node.get_node("Muzzle")
	tip_offset=guide.visual_tip.position
	shot_pose.bind(self)
	for side in ["L","R"]:
		var belt=tank_mesh.find_child("Track_"+side,true,false)
		var sign_side=1.0 if side=="L" else -1.0
		for key in ["Wheel_"+side+"_*","Sprocket_"+side,"Idler_"+side]:
			for wheel in tank_mesh.find_children(key,"Node3D",true,false):
				wheels.append([wheel,sign_side,wheel.position,wheel.name.begins_with("Wheel_")])
		track_rigs.append(preload("res://scripts/track_flex.gd").new(belt,wheels,sign_side))
		for j in belt.mesh.get_surface_count():
			var mat=belt.get_active_material(j).duplicate()
			belt.set_surface_override_material(j,mat)
			tracks.append([mat,sign_side])
	for x in [-1.25,1.25]:
		var l=SpotLight3D.new()
		l.position=Vector3(x,1.5,-2.85)
		l.rotation_degrees.x=-10
		l.spot_range=22
		l.spot_angle=29
		l.light_energy=4.0
		l.light_color=Color("fff0c9")
		l.shadow_enabled=false
		tank.add_child(l)
		l.hide()
		lights.append(l)

func _make_foot() -> void:
	foot=CharacterBody3D.new()
	foot.name="PlayerOnFoot"
	foot.collision_layer=0
	foot.collision_mask=Shared.WORLD | (Shared.TANK if fork_mode else 0)
	foot.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	add_child(foot)
	var shape=CapsuleShape3D.new()
	shape.radius=0.32
	shape.height=1.65
	var col=CollisionShape3D.new()
	col.shape=shape
	col.position.y=common.hull_center_y
	foot.add_child(col)
	foot_col=col
	foot.hide()
	foot.position=Vector3(0,-100,0)
	if fork_mode:
		officer=preload("res://scripts/officer.gd").new()
		officer.setup(self)
		return
	walker=preload("res://assets/people/crew_young_man.glb").instantiate()
	foot.add_child(walker)
	movement=walker.find_children("*","AnimationPlayer",true,false)[0]
	for clip in ["walk","idle","run"]:
		var loop=movement.get_animation(clip)
		loop.loop_mode=Animation.LOOP_LINEAR
	movement.play("idle")
	foot.hide()
	foot.position=Vector3(0,-100,0)

func _make_camera() -> void:
	camera=Camera3D.new()
	camera.fov=33
	camera.far=180
	add_child(camera)
	camera.current=true
	_update_camera(1.0)

var title: RichTextLabel
func _make_hud() -> void:
	var layer=CanvasLayer.new()
	add_child(layer)
	hud=Label.new()
	hud.position=Vector2(20,14)
	hud.add_theme_font_size_override("font_size",20)
	hud.add_theme_color_override("font_shadow_color",Color.BLACK)
	hud.add_theme_constant_override("shadow_offset_x",2)
	hud.add_theme_constant_override("shadow_offset_y",2)
	layer.add_child(guide)
	var meter=preload("res://scripts/integrity_hud.gd").new()
	layer.add_child(meter)
	meter.bind(life,self)
	layer.add_child(hud)
	title=RichTextLabel.new()
	title.position=Vector2(28,23)
	title.size=Vector2(310,70)
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	title.bbcode_enabled=true
	title.text="[color=#ffb558][font_size=15]OUTBREAK   /   DAY 01[/font_size][/color]\n[font_size=23]LONDON   ·   SE1[/font_size]"
	title.add_theme_color_override("font_shadow_color",Color.BLACK)
	title.add_theme_constant_override("shadow_offset_y",2)
	layer.add_child(title)
	var accent=ColorRect.new()
	accent.position=Vector2(16,23)
	accent.size=Vector2(4,48)
	accent.color=Color("ffaa4d")
	title.add_sibling(accent)
	accent.name="Accent"
	info=Label.new()
	info.position=Vector2(20,99)
	info.add_theme_font_size_override("font_size",15)
	info.add_theme_color_override("font_shadow_color",Color.BLACK)
	info.add_theme_constant_override("shadow_offset_x",2)
	info.add_theme_constant_override("shadow_offset_y",2)
	layer.add_child(info)
	hint=Label.new()
	speed_label=Label.new()
	speed_label.add_theme_font_size_override("font_size",26)
	speed_label.add_theme_color_override("font_shadow_color",Color.BLACK)
	speed_label.add_theme_constant_override("shadow_offset_y",2)
	layer.add_child(speed_label)
	population=Label.new()
	population.position=Vector2(28,84)
	population.add_theme_font_size_override("font_size",15)
	population.add_theme_color_override("font_shadow_color",Color.BLACK)
	population.add_theme_constant_override("shadow_offset_y",2)
	layer.add_child(population)
	hint.position=Vector2(20,675)
	hint.add_theme_font_size_override("font_size",16)
	hint.add_theme_color_override("font_shadow_color",Color.BLACK)
	hint.add_theme_constant_override("shadow_offset_x",2)
	hint.add_theme_constant_override("shadow_offset_y",2)
	hint.text="W/S drive   A/D turn   Mouse aim   LMB main  RMB MG   F exit/enter   N night   Z crowd   R reset   1-8 grip   9 vehicle   0 angle   F1 step   F2 ramp   F4 concrete   F6 run   F7 car   F8 bus   F9 wall   F10 tree   F11 fullscreen"
	layer.add_child(hint)
	layer.add_child(view_panel)
	layer.add_child(articulation.readout)
	_update_camera(1.)
	camera.reset_physics_interpolation()

# Recorded inputs are only present in the automated SceneTree runner.
func _held(code:Key)->bool:
	if get_tree().has_meta("recorded_keys"):
		return get_tree().get_meta("recorded_keys").get(code,false)
	if code==KEY_S and Input.is_key_pressed(KEY_CTRL):return false
	return Input.is_physical_key_pressed(code)

func _input(event:InputEvent):
	if surface_hits and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		surface_hits.held=false
	# Release must also reach us over UI controls.
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and not event.pressed:
		if officer:officer.aiming=false
		coax.held=false

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if coax:coax.cancel()
		if surface_hits:surface_hits.cancel()
		if officer:officer.reset_input()

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().has_meta("recorded_keys") and event.device!=61: return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_MIDDLE]:
		if event.pressed and not (bench or on_foot or balance.rigid or life.disabled or view_panel.panel.visible):
			if not _held(KEY_Q):articulation.adjust(event.button_index)
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		pointer_uv=event.position/get_viewport().get_visible_rect().size
		mouse_active=true
	if event is InputEventKey and event.pressed and not event.echo:
		if officer and on_foot:
			if officer.crew.hp<=0:
				if event.physical_keycode==KEY_R:pending_reset=true
				return
			if event.physical_keycode==KEY_TAB:
				officer.crew.show_card=not officer.crew.show_card
				return
			if event.physical_keycode==KEY_R:
				officer.reload_mag()
				return
		if surface_hits and on_foot and event.physical_keycode in [KEY_1,KEY_2]:
			surface_hits.select_mode(event.physical_keycode-KEY_1)
			return
		if fork_mode and event.physical_keycode not in [KEY_F,KEY_R,KEY_F11,KEY_N,KEY_F3,KEY_M,KEY_C,KEY_Z]:return
		if fork_mode and event.physical_keycode==KEY_R:
			pending_reset=true
			return
		match event.physical_keycode:
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8: pending_course=21+event.physical_keycode-KEY_1
			KEY_9:
				pending_course=30+vehicle_angle*5+(vehicle_lane+1)%5
			KEY_0:
				pending_course=30+((vehicle_angle+1)%3)*5+maxi(0,vehicle_lane)
			KEY_B:
				if balance.course in [27,28]:
					pending_course=balance.course
					get_tree().set_meta("brake_trial",pending_course)
			KEY_F1: pending_course=11 if event.shift_pressed else 1
			KEY_F2: pending_course=12 if event.shift_pressed else 2
			KEY_F4: pending_course=14 if event.shift_pressed else 4
			KEY_F5: pending_course=5
			KEY_F6:
				if packed_trial or get_tree().get_meta("lab_course",0)!=0:
					get_tree().set_meta("restart_bench",true)
					pending_reset=true
				else: pending_bench=true
			KEY_F7: pending_course=17 if event.shift_pressed else 7
			KEY_F8: pending_course=18 if event.shift_pressed else 8
			KEY_F9:
				if event.shift_pressed:get_tree().set_meta("wall_runup",true)
				pending_course=9
			KEY_F10: pending_course=10
			KEY_F11:
				var mode=DisplayServer.window_get_mode()
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
			KEY_F3: diagnostic=not diagnostic
			KEY_F: pending_mount=true
			KEY_N: pending_night=true
			KEY_Z: pending_crowd=true
			KEY_R:
				if event.shift_pressed:get_tree().set_meta("runup",true)
				pending_reset=true
			KEY_G:
				get_tree().set_meta("runup",true)
				pending_course=18 if event.shift_pressed else 17
			KEY_K:
				request_packed=true
				request_lite=event.shift_pressed
				pending_wave=true
			KEY_L:
				if packed_trial:wave.resistance=not wave.resistance
			KEY_J:
				if event.shift_pressed:
					get_tree().set_meta("push_trial",true)
					pending_course=44
				else:
					request_600=true
					pending_wave=true
			KEY_H:
				if event.shift_pressed:
					get_tree().set_meta("divider_trial",true)
					pending_course=4
				else:pending_wave=true
			KEY_U:
				if not bench and not on_foot and not view_panel.panel.visible:
					var patch=tank.to_global(Vector3(.85,0.,-8.))
					if roadbed.dent(patch):
						scene_fx.residue.scatter(roadbed,patch)
						_burst(patch,14,Color("544c43"))
			KEY_T: supply.enabled=not supply.enabled
			KEY_M: motors.muted=not motors.muted
			KEY_C:
				if "capture_side" in OS.get_cmdline_user_args(): inspect_side=not inspect_side
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if surface_hits and on_foot:
			surface_hits.press()
			return
		pending_fire=true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		if officer and on_foot:
			officer.aiming=not view_panel.panel.visible
			return
		coax.pending=true
		coax.held=true

func _physics_process(dt: float) -> void:
	shot_pose.strip()
	belt_motion=Vector2.ZERO
	if pending_reset or pending_wave or pending_course:
		get_tree().set_meta("lab_course",pending_course)
		get_tree().set_meta("breakthrough",pending_wave)
		get_tree().set_meta("road600",request_600)
		get_tree().set_meta("packed_trial",request_packed)
		get_tree().set_meta("swarm_lite",request_lite)
		pending_reset=false
		pending_wave=false
		get_tree().reload_current_scene()
		return
	if life.disabled or balance.rigid:
		pending_mount=false
		pending_bench=false
		pending_fire=false
	if pending_bench:
		pending_bench=false
		_begin_bench()
	if pending_night:
		pending_night=false
		_set_night(not night)
	if pending_crowd:
		pending_crowd=false
		crowd.toggle()
	if pending_mount:
		pending_mount=false
		if not bench and not brake_trial and not view_panel.panel.visible:
			var was_mounted=not on_foot
			_mount()
			if officer:
				if was_mounted==on_foot:
					officer.mount_change()
					board_time=0.
				else:
					board_time=1.6
					board_note="MOVE CLOSER TO TANK" if on_foot else "EXIT BLOCKED"
	board_time=maxf(0.,board_time-dt)
	concrete.step(self,dt)
	# The player pose and mass do not change during passive prop updates.
	var check_entry:bool=not on_foot and not balance.rigid
	var at:=tank.position
	var forward:=-tank.basis.z
	var ratio:=load_ratio
	var allowance:=minf(.22,.19*ratio)
	var nose:float=terrain.climb_limit(true,allowance)
	var tail:float=terrain.climb_limit(false,allowance)
	for coach in coaches:
		coach.step(self,dt)
		if check_entry:coach.prepare(self,at,forward,nose,tail,ratio)
	cooldown=maxf(0,cooldown-dt)
	var contact_yaw=tank.rotation.y
	var old_base=tank.global_position
	var old_tip=tip_node.to_global(tip_offset)
	var old_root=tip_node.global_position
	life.step(self,dt)
	shot_pose.move_body(self,dt)
	if balance.rigid:
		balance.follow(self,dt)
	elif life.disabled:
		speed=0.
		measured=0.
		_update_suspension(dt,0.,0.)
	elif on_foot and officer:
		officer.update(dt)
		measured=0.
	elif on_foot:
		var v=Vector3(float(_held(KEY_D))-float(_held(KEY_A)),0,float(_held(KEY_S))-float(_held(KEY_W)))
		foot.velocity=v.normalized()*4.6
		foot.move_and_slide()
		var clip="idle" if v.is_zero_approx() else "run"
		if movement.current_animation!=clip: movement.play(clip,0.15)
		if not v.is_zero_approx(): walker.rotation.y=lerp_angle(walker.rotation.y,atan2(v.x,v.z),dt*14.)
		walker.position.y=roadbed.paving_height(foot.position)+roadbed.height_at(foot.position)+.06 if fork_mode else .24 if absf(foot.position.x+20)<9 and absf(foot.position.z-20)<9 else .06+roadbed.height_at(foot.position)
		measured=0
	else:
		_drive(dt)
		_aim(dt)
		if not bench and not balance.rigid:articulation.step(self,old_tip,dt)
		if crowd.enabled and not bench and not balance.rigid:
			flights.sweep(self,old_root,old_tip,tip_node.global_position,tip_node.to_global(tip_offset),dt)
		if not bench and not life.disabled and not balance.rigid:
			prediction=_predict()
			if pending_fire and cooldown<=0: _fire(prediction)
	if bench or on_foot or balance.rigid:
		articulation.low_hold=false
		articulation.readout.hide()
	if surface_hits:surface_hits.step(dt)
	coax.step(self,dt,not (bench or on_foot or life.disabled or balance.rigid or view_panel.panel.visible))
	_advance_shots(dt)
	pending_fire=false
	var in_room=on_foot and foot.position.x<-11.0 and foot.position.x>-29.0 and absf(foot.position.z-20)<9.0
	if roof:roof.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if in_room else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	blast.step(crowd.parked,dt)
	if roadbed.active:
		for coach in coaches:coach.follow_road(roadbed,dt)
	_step_props(dt)
	matter.step(self,dt)
	bits.step(dt,self)
	_step_fragments(dt)
	wren_chips.advance(dt)
	concrete.pieces.catcher.transform=tank.transform
	if dirty_grid:
		_rebuild_grid()
	var focus=foot.position if on_foot else tank.position
	if crowd.enabled:crowd.dividers.prepare(concrete.blocks,active_props,falling_trees,dt)
	else:
		crowd.dividers.last_poses.clear()
		crowd.dividers.first_pose.clear()
		crowd.dividers.bins.clear()
	flights.motion(tank,tank.global_position-old_base,angle_difference(contact_yaw,tank.rotation.y),dt)
	var moving=not on_foot and maxf(measured,absf(flights.yaw_speed)*2.8)>common.crowd_speed_gate
	crowd.step(dt,focus,tank,moving)
	_update_camera(1.0)
	if wave:
		# Wait until the camera has the actual game viewport before checking the fit.
		if road600 and not play_view and not packed_trial and wave.frame==0 and crowd.enabled and wave.count_in_view(camera)<wave.capacity:
			view_panel.apply([54.,43.,49.,10.,0.,7.])
			_update_camera(1.0)
			camera.reset_physics_interpolation()
		wave.step(dt,focus,tank,moving)
		supply.step(self,wave,focus)
	flights.step(dt,crowd.enabled)
	motors.update(measured,inertia.yaw_rate,inertia.load_factor,on_foot,dt,belt_motion,belt_uv,maxf(burden.strength,wave.load_ratio if packed_trial else 0.))
	cover.step(self,dt)
	shot_pose.animate(self,dt)
	scene_fx.residue.step(self,dt)
	coax.present()
	guide.show_radii=diagnostic
	guide.fx_gain=common.gain(night)*common.overlay_gain
	guide.update_view(camera,tip_node.to_global(tip_offset),prediction,dt,not life.disabled and not on_foot and not bench and not inspect_side and camera.current and not balance.rigid)
	if flash_time>0:
		flash_time=maxf(0,flash_time-dt)
		flash.light_energy=common.flash_at(flash_time,night)
		flash.visible=flash.light_energy>.0001

# Stationary turns and dismounts need an overlap query, not a zero-length cast.
func _clear(body: CharacterBody3D, col: CollisionShape3D, pose: Transform3D) -> bool:
	var q=PhysicsShapeQueryParameters3D.new()
	q.shape=col.shape
	q.transform=pose*col.transform
	q.collision_mask=body.collision_mask
	q.exclude=[body.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func _drive(dt: float) -> void:
	facades.release()
	if wall_start and _held(KEY_W):
		speed=9.5
		wall_start=false
		bench_note="HIGH SPEED    /    F9 normal start"
	var old_yaw=tank.rotation.y
	var throttle=1.0 if bench else float(_held(KEY_W))-float(_held(KEY_S))
	var turn=0.0 if bench else float(_held(KEY_A))-float(_held(KEY_D))
	if balance.waiting:
		if throttle==0. and turn==0.:
			_update_suspension(dt,0.,0.)
			return
		balance.waiting=false
	var previous_speed=speed
	var brake=brake_trial or (not bench and _held(KEY_SPACE))
	if brake_trial:
		throttle=0.
		turn=0.
	if balance.course in [27,28] and not brake_recording and brake and absf(speed)>.01:
		brake_recording=true
		brake_start_speed=absf(speed)*3.6
		brake_distance=0.
		brake_elapsed=0.
	speed=terrain.advance(self,throttle,turn,brake,dt)
	if balance.rigid: return
	speed=burden.apply(previous_speed,speed,dt)
	if packed_trial and not bench:speed=wave.oppose(speed,throttle,brake,dt,inertia.mass_kg)
	if concrete.held(self,throttle):
		speed=0.
		inertia.arrest()
	var actual_yaw=inertia.yaw_rate+balance.bias
	if absf(actual_yaw)>0.0:
		var trial=tank.transform
		trial.basis=Basis(Vector3.UP,tank.rotation.y+actual_yaw*dt)
		if _clear(tank,hull_col,trial) and terrain.allowed(tank.transform,trial):
			tank.transform=trial
		else:
			inertia.yaw_rate=0.0
	# When hard contact settles, don't ask Jolt to recover against repeated sub-mm inputs.
	# Keep a blocking contact latched while static friction absorbs drive input.
	var direction=-tank.basis.z*signf(speed if speed!=0. else throttle)
	if not stop_normal.is_zero_approx() and old_yaw!=tank.rotation.y and not tank.test_move(tank.transform,direction*.003):
		stop_normal=Vector3.ZERO
	if fork_mode and facades.pressing:
		var push_axis:Vector3=Vector3.ZERO if brake else -tank.basis.z*throttle
		if facades.press(push_axis,dt):stop_normal=Vector3.ZERO
	if stop_normal.dot(direction)<-.01:
		speed=0.0
		inertia.arrest()
	elif not direction.is_zero_approx():
		stop_normal=Vector3.ZERO
	var start=tank.position
	var motion=terrain.sweep(tank.transform,(-tank.basis.z*speed*cos(terrain.grade)+tank.basis.x*balance.side_v)*dt)
	if terrain.blocked:
		if absf(speed)>.1: inertia.obstacle_contact(speed,0.,.62)
		speed=0.
		inertia.arrest()
	var collision=tank.move_and_collide(motion) if motion.length_squared()>0.0 else null
	if collision:
		balance.side_v=0.
		var body=collision.get_collider()
		var arrival=speed
		var new_contact=true
		var follow_time=0.
		if body.has_meta("structure"):
			concrete.press(self,collision,arrival)
			speed=0.
			inertia.arrest()
			stop_normal=collision.get_normal()
		elif body.has_meta("coach_id"):
			var coach=coaches[body.get_meta("coach_id")]
			var events=coach.events
			speed=coach.hit(self,collision,arrival)
			new_contact=events!=coach.events
			if new_contact and absf(arrival)>.1:
				follow_time=clampf(collision.get_remainder().length()/absf(arrival),0.,dt)
				if follow_time>.00001: coach.step(self,follow_time)
			if absf(speed)<.001:
				stop_normal=collision.get_normal()
				inertia.arrest()
		elif body.has_meta("outer_bay"):
			if facades.impact(body,motion/dt,collision.get_normal(),throttle!=0. and not brake):
				speed=inertia.facade_speed(speed)
			else:
				stop_normal=collision.get_normal()
				speed=0.
				inertia.arrest()
		else:
			speed=0.0
			if not body.has_meta("wall_id"): stop_normal=collision.get_normal()
			if body.has_meta("obstacle") and not body.has_meta("dented") and absf(previous_speed)>1.0:
				body.set_meta("dented",true)
				blocked_impacts+=1
				_burst(collision.get_position(),6,Color("98b7c7"),true)
				motors.fold(true,previous_speed)
			inertia.arrest()
		if new_contact: life.impact(self,arrival,speed)
		if new_contact: inertia.obstacle_contact(arrival,speed,absf(collision.get_normal().dot(tank.basis.z)))
	# Continue only for the unused part of this physics tick, with a second sweep.
		if follow_time>.00001 and speed!=0.:
			tank.move_and_collide(-tank.basis.z*speed*follow_time)
	# Jolt may accept the last fraction of travel inside a moving contact.
	# Search only along the swept segment. Never push sideways or change speed.
	for coach in coaches:
		if not coach.pressure or _clear(tank,hull_col,tank.transform): continue
		var pose=tank.transform
		var end_point=tank.position
		var low=0.
		var high=1.
		for j in 10:
			var mid=.5*(low+high)
			pose.origin=start.lerp(end_point,mid)
			if _clear(tank,hull_col,pose): low=mid
			else: high=mid
		tank.position=start.lerp(end_point,low)
		break
	var travel=tank.position-start
	if brake_recording:
		if not brake or collision or terrain.blocked:
			brake_start_speed=0.
			brake_recording=false
			brake_trial=false
		else:
			brake_distance+=travel.length()
			brake_elapsed+=dt
			if absf(speed)<.0001:
				brake_recording=false
				brake_trial=false
	measured=travel.length()/dt
	var angle=angle_difference(old_yaw,tank.rotation.y)
	if travel.length_squared()>0.00000001 or absf(angle)>0.00001:
		_touch_props(start,travel,old_yaw,angle)
	concrete.feed(self,start,old_yaw,travel,angle,dt)
	inertia.load_factor=maxf(inertia.load_factor,concrete.resistance)
	var extra=Vector2(balance.travel(1.,throttle,dt),balance.travel(-1.,throttle,dt))
	var plastic_work=_resolve_vehicles(travel,angle,dt,extra)
	var dist=-travel.dot(tank.basis.z)/cos(terrain.grade)
	signed_travel=dist/dt
	belt_motion=Vector2(dist-angle*1.42+extra.x,
		dist+angle*1.42+extra.y)
	belt_uv=(belt_uv+belt_motion/3.2).posmod(1.)
	for track in tracks:
		var mat=track[0]
		mat.uv1_offset.y=belt_uv[0 if track[1]>0. else 1]
	for w in wheels:
		w[0].rotate_x(-belt_motion[0 if w[1]>0. else 1]/.4)
	_update_suspension(dt,0. if collision or terrain.blocked else (speed-previous_speed)/dt,angle/dt)
	burden.sample(plastic_work,travel.length(),dt,stance.rise,load_ratio)
	if bench:
		bench_ticks+=1
		bench_elapsed+=dt
		# Fixed starting axis and speed. Include stopped ticks and regressions.
		var ratio=-travel.z/(dt*SPEED)
		trace.append(ratio)
		bench_min=minf(bench_min,ratio)
		if tank.position.z<=-23.0 or bench_elapsed>10.0:
			_finish_bench()

func _resolve_vehicles(travel:Vector3,angle:float,dt:float,extra:Vector2)->float:
	var ds=travel.length()
	var stroke=ds+absf(angle)*2.4
	burden.folding_car=false
	var work=0.
	for p in wrecks:
		var cf=p.profile
		if not cf.pending and p.node.position.distance_squared_to(tank.position)>120: continue
		var rel=tank.transform.affine_inverse()*p.node.transform
		var old_push=cf.pushed
		var cost=cf.press(rel,hull_col.shape.size*.5,stroke,dt)
		if cf.panel_motion and cost>.000001:burden.folding_car=true
		var bus=p.kind=="bus"
		if cost>0 and ds>.00001:
			# Tyre slip ends as the structure bottoms out. Limit the motion by
			# unconsumed crush work and check against the fixed street geometry.
			var fraction=clampf(cost/ds,0,1)*(1-smoothstep(.05,.82,cf.peak))
			var inertia_share=inertia.mass_kg/(inertia.mass_kg+p.mass_kg)
			var shove=ds*fraction*cf.spec.slip*inertia_share*lerpf(.55,1.12,clampf(measured/SPEED,0.,1.))
			if shove>.0001:
				var offset=travel.normalized()*shove
				var yaw_delta=cf.spin*signf(-travel.dot(tank.basis.z))*shove*cf.spec.spin
				var candidate=p.node.position+offset
				var rot=p.yaw+yaw_delta
				if _prop_room(candidate,rot,cf.half):
					tyre_scrub.record(self,p,p.node.transform,Transform3D(Basis(Vector3.UP,rot),candidate),measured)
					p.node.position=candidate
					p.node.rotation.y=rot
					p.origin=candidate
					cf.form.body.transform=Transform3D(p.node.basis,candidate+Vector3.UP*cf.form.dy)
					cf.form.body.force_update_transform()
					p.yaw=rot
					cf.pushed+=shove
					work+=shove*cf.spec.slide_drag
		if cf.panel_motion:cf.panel_motion.rub(extra,cf.pushed-old_push+absf(angle)*.48)
		work+=cost*sqrt(p.mass_kg/1500.)
		if cf.just_broke: motors.fold(bus,speed)
		for point in cf.shattered:
			point.x*=1.17 if cf.panel_motion else 1.35
			point.y=1.76 if bus else minf(1.55,cf.half.y*1.24)
			if cf.fleet:point.y=cf.half.y*1.46
			elif cf.wren:point.y=1.19 if absf(point.x)>.35 else 1.31
			if cf.panel_motion:
				var hit_pt=p.node.to_global(point)
				wren_chips.spray(hit_pt,travel.normalized(),measured,true,roadbed.height_at(hit_pt))
			else:coaches[p.actor_id].throw_trim(self,p.node.to_global(point),measured,travel.normalized())
		cf.shattered.clear()
		for point in cf.torn:
			var outward=p.node.basis.x*signf(point.x)
			var origin=p.node.to_global(point)+Vector3.UP*.64+outward*.35
			if cf.panel_motion:
				wren_chips.spray(origin,outward,measured,false,roadbed.height_at(origin))
				continue
			_burst(origin,2,Color("4d5051"),false,outward)
			_burst(origin,1,Color("9e2e28") if bus else Color("a6aaa3"),false,outward)
		cf.torn.clear()
	return work

var vehicle_clearance=BoxShape3D.new()
func _prop_room(pos:Vector3,rot:float,sz:Vector3)->bool:
	var query=PhysicsShapeQueryParameters3D.new()
	vehicle_clearance.size=sz*2
	query.shape=vehicle_clearance
	query.transform=Transform3D(Basis(Vector3.UP,rot),pos+Vector3.UP*sz.y)
	query.collision_mask=Shared.DRIVE
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

# All wheel, pad and centre heights in one solve see the same wreck poses.
# Refill at every align, after vehicles move. Standalone queries stay uncached.
class DeckSample:
	var origin:Vector3
	var inverse_yaw:Basis
	var width:float
	var length:float
	var profile
	var node:Node3D
	func bind(car:Dictionary):
		node=car.node
		origin=node.position
		inverse_yaw=Basis(Vector3.UP,-car.yaw)
		width=car.width
		length=car.length
		profile=car.profile

var decks_in_pass:Array[DeckSample]=[]
var single_deck:=DeckSample.new()

func _prepare_support():
	while decks_in_pass.size()<wrecks.size():decks_in_pass.append(DeckSample.new())
	for i in wrecks.size():decks_in_pass[i].bind(wrecks[i])

func _support_height(p:Vector3,inside:bool=false,prepared:bool=false)->float:
	# Match the low visual sidewalk, never add a physical lip.
	var y:float=roadbed.paving_height(p) if fork_mode else .06*smoothstep(8.85,9.12,absf(p.x))*smoothstep(6.85,7.12,absf(p.z))
	if roadbed.active:y+=roadbed.height_at(p)
	for i in wrecks.size():
		var wreck:=decks_in_pass[i] if prepared else single_deck
		if not prepared:wreck.bind(wrecks[i])
		var q:=wreck.inverse_yaw*(p-wreck.origin)
		var margin:=.20 if not inside else .06
		var edge:=maxf(absf(q.x)-wreck.width-margin,absf(q.z)-wreck.length)
		if edge>.50: continue
		var height=wreck.profile.support(q)
		if roadbed.active:height+=wreck.node.to_global(Vector3(q.x,0.,q.z)).y
		# The centreline can ride on a folded cabin between the two strips.
		if inside: height=maxf(0.0,height-.135)
		y=maxf(y,height*(1.0-smoothstep(-.22,.5,edge)))
	if terrain.near_ground:
		var slab=terrain.floor_at(p)
		if slab>0.:y=maxf(y,slab)
	return y

# Resolve two contact rails and the raised underside separately. Their
# longitudinal positions are in hull space, independent of travel direction.
var wheel_travel_gain:float:
	get: return common.wheel_travel_gain
	set(v): common.wheel_travel_gain=v
var stance=preload("res://scripts/stance.gd").new()
func _update_suspension(dt:float,a:float,w:float):
	suspension.align(self)
	var decks=[stance.left,stance.right]
	var frame:=tank.transform
	for j in 11:
		var p=frame.origin+frame.basis.z*((j-5)*.52)
		var ramp=.105 if j==0 or j==10 else 0.
		var middle=_support_height(p,true,true) if not wrecks.is_empty() or roadbed.active else 0.
		if roadbed.active and middle<=roadbed.height_at(p)+.001:
			stance.centre[j]=middle-.26
		else:stance.centre[j]=maxf(0.,middle-ramp)
		for side in 2:
			var index:=side*11+j
			var pad=suspension.pad_response(index,suspension.pads[index].support_y)
			decks[side][j]=minf(pad,0.)+maxf(0.,pad-ramp)
	var bank_limit=stance.BANK
	for wreck in wrecks:
		if not wreck.profile.wren:continue
		var rel=wreck.node.to_local(tank.position)
		var nearby=1.-smoothstep(5.4,6.2,rel.length())
		bank_limit=maxf(bank_limit,lerpf(stance.BANK,.216,nearby))
	stance.solve(bank_limit)
	var target=stance.attitude
	if terrain.near_ground:
		terrain.current(tank.transform)
		if terrain.plane.y>.0001:
			target=terrain.plane
			if not wrecks.is_empty() and stance.attitude.y>target.y and target.y<.25:
				target=stance.attitude
		stance.rise=0.
	var old_pose=inertia.spring
	inertia.settle(target,a,speed*w,dt)
	# Keep the world-space hull collider and the proxy centred on the same lift.
	hull_col.position.y=common.hull_center_y+(inertia.spring.y if roadbed.active and target.y<0. else terrain.plane.y)
	if terrain.plane.y>.001:
		terrain.constrain(inertia,old_pose,dt)
	tank_mesh.rotation=Vector3(inertia.spring.x,0,inertia.spring.z)
	tank_mesh.position.y=inertia.spring.y
	var k=1-exp(-dt*16)
	var wheel_id=0
	var roll_tan:=tan(inertia.spring.z)
	var pitch_tan:=tan(inertia.spring.x)
	for wv in wheels:
		if not wv[3]: continue
		var rest:Vector3=wv[2]
		var strip:PackedFloat32Array=decks[0 if wv[1]>0 else 1]
		var t=clampf(rest.z/.52+5,0,9.999)
		var local_ground=lerpf(strip[int(t)],strip[int(t)+1],t-int(t))
		local_ground=suspension.wheel_response(wheel_id,local_ground)
		wheel_id+=1
		var plane=inertia.spring.y+rest.x*roll_tan-rest.z*pitch_tan
		var offset=wheel_travel_gain*clampf(local_ground-plane,-.062,.084)
		wv[0].position.y=lerpf(wv[0].position.y,rest.y+offset,k)
	for flex in track_rigs: flex.sync()

func reset_motion():
	shot_pose.reset()
	if concrete.pieces.catcher:concrete.pieces.catcher.transform=tank.transform
	facades.last_face=-1
	articulation.reset()
	balance.reset()
	terrain.sample(self)
	hull_col.position.y=common.hull_center_y+terrain.plane.y
	concrete.reset(self)
	suspension.align(self,true)
	stance=preload("res://scripts/stance.gd").new()
	burden.clear()
	signed_travel=0.0
	belt_motion=Vector2.ZERO
	for wv in wheels: wv[0].position=wv[2]
	for flex in track_rigs: flex.sync()
	stop_normal=Vector3.ZERO
	inertia=Motion.new(inertia.mass_kg)
	inertia.spring=terrain.plane
	tank_mesh.position.y=terrain.plane.y
	tank_mesh.rotation=Vector3(terrain.plane.x,0.,terrain.plane.z)

# A turn is followed by a straight translation in hull space. The union for
# the latter is a longer box. Test all four separating axes against each prop.
func _overlap(prop: Dictionary, delta: Vector3, yaw: float, extension: float) -> bool:
	var v=delta.rotated(Vector3.UP,-yaw)
	var rel=prop.yaw-yaw
	var c=absf(cos(rel))
	var s=absf(sin(rel))
	var hw=hull_col.shape.size.x*0.5
	var hl=hull_col.shape.size.z*0.5+extension
	if absf(v.x)>hw+c*prop.width+s*prop.length or absf(v.z)>hl+s*prop.width+c*prop.length:
		return false
	var u=delta.rotated(Vector3.UP,-prop.yaw)
	return absf(u.x)<=prop.width+c*hw+s*hl and absf(u.z)<=prop.length+s*hw+c*hl

func _touch_props(start_pos: Vector3,travel: Vector3,old_yaw: float,angle: float) -> void:
	var b=tank.global_transform.basis
	var direction=travel.normalized()
	var half=travel.length()*0.5
	bits.sweep(self,start_pos,travel,angle)
	for prop in near_props(start_pos):
		if prop.has("heavy_id") or prop.rule.block or prop.hit or not prop.node.visible:
			continue
		var offset=prop.origin-start_pos
		if offset.length_squared()>110.0:
			continue
		var v=b.transposed()*offset
		var touched=_overlap(prop,offset-travel*0.5,tank.rotation.y,half)
		if not touched and absf(angle)>0.00001:
			# At 60 Hz the farthest corner sweeps <7 cm per tick.
			touched=_overlap(prop,offset,old_yaw,0) or _overlap(prop,offset,old_yaw+angle*0.5,0)
		if touched:
			if prop.has("hp") and prop.kind not in ["bus","car"]:
				if prop.lane and bench:bench_hit+=1
				var fall=direction+b.x*(.24 if v.x>=0. else -.24)
				life.prop(self,prop,prop.max_hp,fall,maxf(measured,absf(inertia.yaw_rate)*2.8))
				hit_count+=1
				continue
			prop.hit=true
			prop.age=0.0
			active_props[prop.node.get_instance_id()]=prop
			prop.sign=1.0 if v.x>=0 else -1.0
			prop.push=direction*0.9+b.x*prop.sign*1.1
			hit_count+=1
			if prop.lane and bench:
				bench_hit+=1
			if prop.rule.climb:
				crush_count+=1
				wrecks.append(prop)
				burden.count+=1
			elif prop.kind in ["barrier","barricade"]:
				_burst(prop.origin+Vector3.UP*0.35,3,Color("bc6553"))
			elif prop.kind=="crate":
				_burst(prop.origin+Vector3.UP*0.3,4,Color("a28354"))
			# No speed modification at all for small objects.

func _tip(item:Dictionary,dir:Vector3,v:float):
	if item.has("fall"): return
	item.hit=true
	item.fall=preload("res://scripts/tree_fall.gd").new(item.node,dir,v)
	falling_trees.append(item)

func _push_props(bus:Dictionary,dir:Vector3,v:float):
	for item in props:
		if item.has("heavy_id") or item.rule.block or item.rule.climb or item.hit or not item.node.visible: continue
		var q=bus.node.to_local(item.origin)
		if absf(q.x)<bus.width+minf(.45,item.width) and absf(q.z)<bus.length+minf(.45,item.length):
			if item.has("hp"):
				life.prop(self,item,item.max_hp,dir,v)
			else:
				item.hit=true
				active_props[item.node.get_instance_id()]=item
				item.sign=1. if q.x>0 else -1.
				item.push=dir*1.1+bus.node.basis.x*item.sign*.65

func _step_props(dt: float) -> void:
	for i in range(falling_trees.size()-1,-1,-1):
		var item=falling_trees[i]
		var touched=item.fall.landed
		item.fall.step(dt,item.node)
		if not touched and item.fall.landed:
			var tip=item.origin+item.node.basis.y*4.
			_burst(tip,4,Color("765438"),false,item.node.basis.y*.3)
		if item.fall.rest: falling_trees.remove_at(i)

	if active_props.is_empty(): return
	for id in active_props.keys():
		var p=active_props[id]
		if not p.hit or p.age>=2.0:
			active_props.erase(id)
			continue
		p.age=minf(2.0,p.age+dt)
		var t=clampf(p.age/0.62,0.0,1.0)
		var ease=1.0-pow(1.0-t,3.0)
		var node: Node3D=p.node
		if p.has("spec"):
			if not p.split and node.visible and not matter.sliding.has(id):matter.deform(self,p)
			continue
		match p.kind:
			"car","bus","tree":
				continue
			"lamp","fence","barricade","glass":
				node.rotation.z=p.sign*ease*1.43
				node.position=p.origin+p.push*0.45*ease
				concrete.support(p)
			_:
				node.scale=Vector3(1.0+0.22*ease,1.0-0.79*ease,1.0+0.12*ease)
				node.rotation.z=p.sign*ease*0.28
				node.position=p.origin+p.push*ease
				concrete.support(p)

func _aim(dt: float) -> void:
	if bench or not mouse_active: return
	var mouse=pointer_uv*get_viewport().get_visible_rect().size
	var ray=camera.project_ray_normal(mouse)
	var origin=camera.project_ray_origin(mouse)
	if absf(ray.y)<0.00001:
		return
	# Use the same horizontal plane for the pointer, the barrel and the guide.
	var target=origin+ray*((tip_node.to_global(tip_offset).y-origin.y)/ray.y)
	_turn_to(target,dt)

func _turn_to(target:Vector3,dt:float):
	var delta=target-tank.global_position
	if delta.x*delta.x+delta.z*delta.z>.07:
		pan_target=atan2(-delta.x,-delta.z)
	turret.rotation.y=inertia.pan(turret.rotation.y,pan_target-tank.rotation.y,dt)

func _predict()->Dictionary:
	var tip=tip_node.to_global(tip_offset)
	var origin=tank.global_position
	origin.y=tip.y
	var dir:Vector3=-guide.visual_tip.global_basis.z.normalized()
	# Only solid contact at the visual start point cancels the click.
	var probe=PhysicsRayQueryParameters3D.create(tip,tip+dir*CONTACT_EPSILON,Shared.WORLD)
	probe.hit_from_inside=true
	var guard=get_world_3d().direct_space_state.intersect_ray(probe)
	if guard:
		return {"blocked":true,"near":tip,"point":guard.position,"id":-1,"wall":guard,"dir":dir}
	var offset=origin.distance_to(tip)
	var actor_gap=maxf(0.,CROWD_NEAR-offset)
	var aim=flights.trace(self,tip,dir,RANGE_LIMIT-offset,actor_gap)
	aim.blocked=false
	aim.actor_gap=actor_gap
	aim.reach=RANGE_LIMIT-offset
	aim.near=tip+dir*actor_gap if aim.range>actor_gap else tip
	return aim

func _fire(aim:Dictionary={}) -> void:
	if life.disabled: return
	if aim.is_empty(): aim=_predict()
	if aim.blocked: return
	var p=tip_node.to_global(tip_offset)
	cooldown=.52
	flash.global_position=p+aim.dir*common.flash_clearance+Vector3.UP*.14
	flash_time=common.flash_seconds
	flash.reset_physics_interpolation()
	flash.show()
	shot_pose.begin(self,aim.dir)
	scene_fx.emit_at(self,p,aim.dir,false)
	bits.gust(self,p)
	if not motors.muted: pop_sound.play()
	# World-space copy. A later turn or pointer event cannot steer this shot.
	shots.append({"p":p,"dir":aim.dir,"left":aim.reach,"actor_gap":aim.actor_gap})

func pulse(at:Vector3,strength:float=1.0)->OmniLight3D:
	# Recycle an inactive slot, otherwise retire the oldest transient.
	var best=pulses[0]
	for item in pulses:
		if item.age>=common.impact_seconds:
			best=item
			break
		if item.age>best.age: best=item
	pulses.erase(best)
	pulses.append(best)
	best.age=0.
	best.gain=strength
	var lamp:OmniLight3D=best.node
	lamp.position=at
	lamp.reset_physics_interpolation()
	lamp.light_energy=common.impact_at(0.,night)*strength
	lamp.visible=lamp.light_energy>0.
	return lamp

func _advance_shots(dt:float):
	scene_fx.step(self,dt)
	if motors.muted:
		if pop_sound.playing: pop_sound.stop()
		if boom_sound.playing: boom_sound.stop()
	for p in plumes:
		if p.age>=1.16: continue
		p.age+=dt
		p.cloud.material_override.set_shader_parameter("age",p.age)
		p.cloud.material_override.set_shader_parameter("gain",common.gain(night)*common.flame_gain)
		p.cloud.visible=p.age<1.16
	for item in pulses:
		if item.age>=common.impact_seconds and not item.node.visible: continue
		item.age+=dt
		item.node.light_energy=common.impact_at(item.age,night)*item.gain
		item.node.visible=item.node.light_energy>.0001
	for j in range(shots.size()-1,-1,-1):
		var s=shots[j]
		var distance=minf(s.left,dt*114.)
		var a:Vector3=s.p
		var dir:Vector3=s.dir
		# Solid scenery participates from the very first tick.
		var h=flights.trace(self,a,dir,distance,s.actor_gap)
		if fixture_damage:
			var fixture=fixture_damage.along(a,dir,h.range)
			if fixture:
				h.point=fixture.point
				h.range=a.distance_to(h.point)
				h.vehicle=null
				h.wall={}
				h.id=-1
				h.group=null
				h.fixture=true
		s.actor_gap=maxf(0.,s.actor_gap-distance)
		s.left-=distance
		s.p=a+dir*distance
		if h and (h.id>=0 or h.wall or h.vehicle or h.has("fixture")):
			shots.remove_at(j)
			if h.wall and h.wall.collider.has_meta("map_edge"): continue
			guide.streak(a,h.point)
			_detonate(h)
		else:
			guide.streak(a,s.p)
			if s.left<=0.: shots.remove_at(j)

func _detonate(h:Dictionary):
	detonations+=1
	# Project a street-level effect onto the road at its actual XZ position.
	# Use the street datum so a prior depression does not suppress the next one.
	# The road mask excludes interiors. Upper-storey effects stay on the facade.
	var road_changed:bool=false
	if not bench and h.point.y<=facades.OPEN_HEIGHT and h.point.y>=-roadbed.LIMIT-.05:
		road_changed=roadbed.dent(Vector3(h.point.x,0.,h.point.z))
	var p=plumes[detonations%plumes.size()]
	p.age=0.
	p.cloud.position=h.point-h.dir*.32
	p.cloud.material_override.set_shader_parameter("age",0.)
	p.cloud.material_override.set_shader_parameter("gain",common.gain(night)*common.flame_gain)
	p.cloud.material_override.set_shader_parameter("seed",float(detonations%41))
	p.cloud.reset_physics_interpolation()
	p.cloud.show()
	scene_fx.emit_at(self,p.cloud.position,h.dir,true)
	if not motors.muted: boom_sound.play()
	if fixture_damage:fixture_damage.explosion(h.point,h.dir)
	var count=flights.area(self,h.point,h.dir)
	var broken=blast.apply(self,h)
	life.area(self,h)
	concrete.area(self,h)
	last_impact={"point":h.point,"road_changed":road_changed,"count":count,"direct":h.id,"injured":flights.injured,"vehicles":broken}
	guide.ping(h.point,count,blast.CORE,blast.OUTER,broken)
	blast_light=pulse(h.point-h.dir*.38)
	var first_chip=fragments.size()
	_burst(h.point,12,Color("544c43"))
	_burst(h.point,8,Color("393837"))
	scene_fx.dress_chips(fragments,first_chip)
	if road_changed:scene_fx.residue.scatter(roadbed,h.point)
	last_impact["facade_hits"]=facades.burst(h)

func _damage_wall(id: int, amount: int, impact: Vector3,depth:float=3.) -> void:
	if id<0 or id>=walls.size():return
	if walls[id].broken:
		facades.open(facades.row_start,id,depth)
		return
	var w=walls[id]
	w.hp-=amount
	if w.hp>0:
		w.cracks.show()
		_burst(impact,4,Color("a58b77"))
		return
	w.broken=true
	facades.open(facades.row_start,id,depth)
	w.visual.hide()
	breach.open(walls,id)
	wall_count+=1
	dirty_grid=true
	_burst(impact,8,Color("a58b77"))
	_burst(impact,4,Color("779398"),true)

func _burst(p: Vector3, count: int, color: Color, glass:bool=false,peel:Vector3=Vector3.ZERO) -> void:
	var m=art.mat("debris"+str(color),color,0.92)
	for i in range(mini(count,72-fragments.size())):
		var sz=rng.randf_range(0.09,0.25)
		var node=pool.pop_back()
		node.position=p
		node.rotation=Vector3.ZERO
		node.scale=Vector3(sz*.55,.014,sz*.9) if glass else Vector3(sz,sz*0.75,sz)
		if not peel.is_zero_approx(): node.scale=Vector3(sz*1.74,sz*.115,sz*.83)
		node.material_override=m
		node.show()
		node.reset_physics_interpolation()
		fragments.append({"node":node,"v":Vector3(rng.randf_range(-3,3),rng.randf_range(1,4),rng.randf_range(-3,3))+peel*2.3,"life":1.2})

func _step_fragments(dt: float) -> void:
	for i in range(fragments.size()-1,-1,-1):
		var f=fragments[i]
		f.life-=dt
		if f.life<=0:
			f.node.hide()
			if f.has("base_mesh"):f.node.mesh=f.base_mesh
			pool.append(f.node)
			fragments.remove_at(i)
			continue
		f.v.y-=9.8*dt
		f.node.position+=f.v*dt
		f.node.rotation+=Vector3(3,2,4)*dt
		var y_min=f.node.scale.length()*.5+roadbed.height_at(f.node.position)
		if f.has("car"):
			var horizontal=f.node.position-f.initial
			horizontal.y=0.
			f.car.scatter=maxf(f.car.scatter,horizontal.length())
		if f.node.position.y<y_min:
			f.node.position.y=y_min
			f.v*=0.4
			f.v.y=absf(f.v.y)*0.35

func _rebuild_grid() -> void:
	var all_blocks=blocks.duplicate()
	for item in concrete.blocks:
		if not item.broken: all_blocks.append(item.rect.grow(.35))
	for bay in facades.cells:
		if bay.depth<3.:all_blocks.append(bay.rect)
	for w in walls:
		if not w.broken or w.depth<3.:
			all_blocks.append(w.rect.grow(0.65))
	crowd.set_blocks(all_blocks)
	dirty_grid=false

func _mount() -> void:
	if on_foot:
		if foot.position.distance_to(tank.position)<=5.0:
			on_foot=false
			foot.hide()
			foot.position=Vector3(0,-100,0)
		return
	if terrain.plane.y>.08 or balance.rigid: return
	var original=foot.transform
	for exit in ([Vector2(1,0),Vector2(-1,0),Vector2(1,1.5),Vector2(-1,1.5),Vector2(1,-1.5),Vector2(-1,-1.5)] if officer else [Vector2(1,0),Vector2(-1,0)]):
		var t=Transform3D(Basis.IDENTITY,tank.position+tank.global_transform.basis.x*exit.x*2.55+tank.global_transform.basis.z*exit.y)
		if _clear(foot,foot_col,t):
			foot.transform=t
			foot.reset_physics_interpolation()
			foot.show()
			on_foot=true
			reset_motion()
			speed=0
			return
	foot.transform=original

func _set_night(value: bool) -> void:
	night=value
	sun.light_energy=0.18 if night else 1.95
	sun.light_color=Color("99b2ed") if night else Color("fff0d9")
	env.ambient_light_energy=0.2 if night else 0.63
	env.background_color=Color("192438") if night else Color("8292a5")
	for light in lights:
		light.visible=night and not life.disabled and not light.has_meta("lamp_failed")

func _begin_bench() -> void:
	shots.clear()
	coax.cancel()
	guide.clear_fx()
	scene_fx.clear()
	reset_motion()
	on_foot=false
	foot.hide()
	foot.position=Vector3(0,-100,0)
	tank.position=Vector3(0,0,28)
	tank.rotation=Vector3.ZERO
	speed=SPEED
	for p in props:
		if p.lane:
			p.node.show()
			p.hp=p.max_hp
			p.hit=false
			p.age=0.0
			p.node.position=p.origin
			p.node.rotation=Vector3(0,p.yaw,0)
			p.node.scale=Vector3.ONE
			p.node.reset_physics_interpolation()
	diagnostic=true
	bench=true
	bench_min=1.0
	bench_ticks=0
	bench_hit=0
	bench_elapsed=0.0
	bench_frames.clear()
	trace.clear()
	last_frame_us=Time.get_ticks_usec()
	tank.reset_physics_interpolation()
	bench_note="RUNNING: 30 barriers / target 36 km/h"
	_update_camera(1.0)
	camera.reset_physics_interpolation()

func _finish_bench() -> void:
	bench=false
	var finished=tank.position.z<=-23.0 and bench_elapsed<=10.0
	var pass_test=finished and bench_hit==30 and bench_min>=0.99
	var fps_avg=0.0
	var fps_low=0.0
	if not bench_frames.is_empty() and DisplayServer.get_name()!="headless":
		var total=0.0
		for frame in bench_frames:
			total+=frame
		fps_avg=1000.0*bench_frames.size()/maxf(total,0.001)
		var ordered=bench_frames.duplicate()
		ordered.sort()
		var n=maxi(1,int(ceil(ordered.size()*0.01)))
		var slow_sum=0.0
		for j in range(n):
			slow_sum+=ordered[ordered.size()-1-j]
		fps_low=1000.0*n/maxf(slow_sum,0.001)
	bench_note="%s | %d/30 | min travel %.2f%% | avg %.1f | 1%% low %.1f" % ["PASS" if pass_test else "FAIL",bench_hit,bench_min*100.0,fps_avg,fps_low]
	var ticks_csv=FileAccess.open("user://travel_%s.csv"%str(crowd.enabled),FileAccess.WRITE)
	if ticks_csv:
		ticks_csv.store_line("tick,ratio")
		for i in trace.size():
			ticks_csv.store_line("%d,%.9f"%[i+1,trace[i]])
		ticks_csv.close()
	var file=FileAccess.open("user://benchmark.csv",FileAccess.READ_WRITE)
	if file==null:
		file=FileAccess.open("user://benchmark.csv",FileAccess.WRITE)
	if file!=null:
		file.seek_end()
		if file.get_position()==0:
			file.store_csv_line(PackedStringArray(["date","pass","barriers","min_travel_ratio","seconds","avg_fps","1pct_low_fps","samples","window","crowd_enabled","night"]))
		file.store_csv_line(PackedStringArray([Time.get_datetime_string_from_system(),str(pass_test),str(bench_hit),str(bench_min),str(bench_elapsed),str(fps_avg),str(fps_low),str(bench_frames.size()),str(get_viewport().get_visible_rect().size),str(crowd.enabled),str(night)]))
		file.close()
	speed=0.0
	print(bench_note)
	if auto_exit:
		get_tree().quit(0 if pass_test else 1)

func _process(dt: float) -> void:
	time_s+=dt
	for beacon in street.pulses:
		var t=fposmod(time_s+beacon.get_meta("phase")*.2,.81)
		beacon.light_energy=street.cfg.beacon_energy if t<.1 or (t>.17 and t<.3) else .33
	if bench:
		var us=Time.get_ticks_usec()
		bench_frames.append((us-last_frame_us)*0.001)
		last_frame_us=us
	refresh-=dt
	if refresh<=0:
		refresh=0.15
		hint.position=Vector2(20,get_viewport().get_visible_rect().size.y-36)
		var counts=crowd.counts()
		on_screen=0
		if crowd.enabled:
			for i in crowd.COUNT:
				if crowd.alive[i] and camera.is_position_in_frustum(crowd.pos[i]+Vector3.UP):
					on_screen+=1
		var alive=counts.x+counts.y
		var extra=""
		if wave and crowd.enabled:
			alive+=wave.remaining
			on_screen+=wave.count_in_view(camera)
			extra="    /    WAVE  %03d"%[wave.remaining]
			extra+="    T  %s   +%d    TOSS %d   PRESS %d"%[("OPEN 600" if road600 and not supply.steady else "FLOW 50-60") if supply.enabled else "FIXED",supply.supplied,flights.tossed,flights.pressed]
		if facades.last_depth>0.:extra+="    WALL  %.2f m"%facades.last_depth
		if facades.last_depth>0. and get_tree().get_meta("lab_course",0)==9:
			bench_note="WALL  %.1f km/h   /   %.2f m   /   S reverse"%[facades.last_speed*3.6,facades.last_depth]
		if crowd.dividers.falls>0:extra+="    PROP  %d"%crowd.dividers.falls
		population.position.y=184 if diagnostic else 84
		population.text="IN VIEW  %03d    /    ALIVE  %03d%s\nK  SWARM   J  600   SHIFT+J  BUS PUSH   H  HORDE   SHIFT+H  RAIL   G  CAR   WHEEL  TILT   Q  LOW   RMB  MG   C  CAMERA   M  AUDIO %s"%[on_screen,alive,extra,"OFF" if motors.muted else "ON"]
		if packed_trial:
			population.text="SWARM   /   IN VIEW %d    ALIVE %d    %s   %.0f%%   /   %.2f t\nK  1200    SHIFT+K  840    L  RESISTANCE    J  600    R  STANDARD"%[on_screen,wave.remaining,"LOAD" if wave.resistance else "FREE",wave.load_ratio*100.,(wave.back_kg if speed<0. else wave.front_kg)*.001]
		if not crowd.enabled: population.text="Z  CROWD OFF     H  HORDE     R  STANDARD"
		status="LAB v1.9.1   |   %.1f t   |   %s   |   %.1f km/h   |   %.1f deg/s"%[inertia.mass_kg/1000.,"BREAKTHROUGH" if wave else "STANDARD",speed*3.6,rad_to_deg(inertia.yaw_rate)]
		hud.text="LONDON  /  BLACKFRIARS LAB\n%s  |  %02d KM/H  |  %d FPS" % ["ON FOOT" if on_foot else "TIGER 131",int(measured*3.6),Engine.get_frames_per_second()]
		if terrain.label!="":
			var mode="FACE STOP" if terrain.blocked else ("SLIP" if terrain.slipping else "GRIP")
			bench_note="%s    |    PITCH %+.1f deg    LIFT %.2f m    %s    |    W / S    SPACE brake"%[terrain.label,rad_to_deg(inertia.spring.x),inertia.spring.y,mode]
		if vehicle_lane>=0:
			var actor=coaches[0]
			var car=actor.p
			var action="WRECK" if car.destroyed else ("CLIMB" if car.profile.all_flat or car.hit else ("PUSH" if actor.events else ENTRY[vehicle_angle]))
			bench_note="%s  %d kg   |   %s   |   SHIFT %.2f m   LIFT %.2f m   DEBRIS %.2f m   |   9 model   0 angle   W drive"%[VEHICLE_LANE[vehicle_lane].to_upper(),car.mass_kg,action,actor.slides+car.profile.pushed,stance.top,car.scatter]
		elif balance.course in [27,28]:
			var report="SPACE brake" if brake_start_speed==0. else "%.1f km/h  >  %.2f m   %.2f s"%[brake_start_speed,brake_distance,brake_elapsed]
			bench_note="%s   |   GRIP %.2f / %.2f   |   %s   |   %s   |   B  36 km/h test    7 wet   8 dry"%[terrain.label,balance.grip.x,balance.grip.y,balance.mode,report]
		elif balance.course in [21,22,26]:
			bench_note="%s    /    %s    |    GRIP  L %.2f   R %.2f    |    SIDE %+.2f m/s   |   W start   SPACE brake"%[terrain.label,"READY" if balance.waiting else balance.mode,balance.grip.x,balance.grip.y,balance.side_v]
		elif balance.course>=21 or balance.rigid:
			bench_note="%s   /   %s    |    L %02d%%   R %02d%%    |    SIDE %+.2f m/s   IMPACT %.2f m/s   |   W start "%[terrain.label,"READY" if balance.waiting else balance.mode,roundi(balance.load_share.x*100),roundi(balance.load_share.y*100),balance.side_v,balance.impact]
		info.text="OUTSIDE %d  /  INSIDE GROUP %d   |   hits %d   |   crushed %d   |   facade %d/10\n%s\n%s" % [counts.x,counts.y,hit_count,crush_count,wall_count,bench_note,status]

		hint.visible=diagnostic
		info.visible=diagnostic
		speed_label.visible=not diagnostic
		speed_label.position=get_viewport().get_visible_rect().size-Vector2(174,66)
		speed_label.text="%02d  KM/H"%roundi(measured*3.6)
		hud.visible=diagnostic
		if fork_mode:
			population.text="P56   /   WASD   DRIVE     F   EXIT     SPACE   BRAKE     R   RESET     C   CAMERA     N   LIGHT"
			if on_foot:
				population.text="MOUSE   TURN     W   FORWARD     S   BACK     A / D   STRAFE     SHIFT   RUN     F   BOARD     R   RELOAD     TAB   STATS     Z   CROWD"
				speed_label.text="ON FOOT"
			if board_time>0.:population.text=board_note
			if wave and not on_foot:population.text="STRESS   /   %d IN VIEW    %d ALIVE    R RESET   C CAMERA   F3 FPS"%[on_screen,alive]
			if get_meta("foot_combat",false) and not on_foot:population.text="F   EXIT     /     ZOMBIES   %02d     R   RESET"%wave.remaining
			hud.text="BOROUGH FORK   /   P01     %d FPS"%Engine.get_frames_per_second()
		title.visible=not diagnostic
		title.get_node("../Accent").visible=not diagnostic

func _update_camera(weight: float) -> void:
	var target=foot.position if on_foot else tank.position-shot_pose.lag
	var offset:Vector3=view_panel.offset
	if on_foot and officer and not inspect_side:
		# Dolly along the view axis around the 0.8 m look target, leaving the saved camera intact.
		var pivot=Vector3.UP*0.8
		offset=pivot+(offset-pivot)*((offset.y*0.70-pivot.y)/(offset.y-pivot.y))
	target+=view_panel.pan
	if inspect_side:
		target=tank.position if not on_foot else foot.position
		# F7 places the wreck on the negative X side. Observe the loaded run.
		offset=Vector3(-6.6,2.5,.55) if get_tree().get_meta("lab_course",0)==7 else Vector3(8.6,4.1,-2.9)
	if terrain.near_ground or terrain.label!="":
		balance.cam_y=move_toward(balance.cam_y,terrain.plane.y,.094)
		target.y+=balance.cam_y if balance.course>=21 or balance.rigid else terrain.plane.y
		if inspect_side:
			offset=Vector3(8.75,2.7,.85)
			target.z-=.65
			if balance.course in [21,26,24,22]: offset=Vector3(3.6,4.7,9.)
			if balance.course==24: offset=Vector3(3.35,6.85,8.25)
			if balance.course==25: offset=Vector3(4.6,4.15,-7.5)
	camera.fov=49 if inspect_side else view_panel.fov
	camera.position=camera.position.lerp(target+offset,weight)
	camera.look_at(target+Vector3(0,0.8,0),Vector3.UP)
