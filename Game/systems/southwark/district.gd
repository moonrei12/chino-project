@tool
extends Node3D
## Day One — one fixed district, with render geometry shared by editor and runtime.
const Kit := preload("res://systems/southwark/kit.gd")
const Streets := preload("res://systems/southwark/terrain.gd")
const Architecture := preload("res://systems/southwark/architecture.gd")
const Props := preload("res://systems/southwark/props.gd")
const CONFIG := preload("res://data/locations/southwark.json")
const Effects := preload("res://systems/southwark/impacts.gd")
var settings: Dictionary
var roads: Streets
var architecture: Architecture
var props: Props
var kit: Kit
var effects: Effects
var tiger: CharacterBody3D
var camera: Camera3D
var last_speed := 0.0
var elapsed := 0.0
var clock := 0.0
var built := false

func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	if Engine.is_editor_hint():
		_preview.call_deferred()

func _preview() -> void:
	if is_inside_tree() and Engine.is_editor_hint() and not built:
		_build(SeededRng.make_rng(int(CONFIG.data.seed),"southwark"))

func start(vehicle: CharacterBody3D, follow: Camera3D, random: RandomNumberGenerator) -> void:
	tiger = vehicle
	camera = follow
	_build(random)
	effects = Effects.new()
	effects.name = "TemporaryEffects"
	add_child(effects)
	effects.start(self, kit, random, settings)
	var event_source: Node = tiger.get_node("Weapons")
	event_source.connect("shell_impact",_on_impact)
	for lamp_name: String in ["HeadlightL","HeadlightR"]:
		var lamp: SpotLight3D = tiger.get_node(lamp_name)
		lamp.light_energy = settings.headlight_energy
		lamp.spot_range = 28.
		lamp.spot_angle = 24.
		lamp.light_color = Color("ffeac3")
		lamp.rotation.x = deg_to_rad(-10.5)
	set_process(true)
	process_physics_priority = tiger.process_physics_priority+4
	set_physics_process(true)

func _build(random: RandomNumberGenerator) -> void:
	if built:return
	built = true
	settings = CONFIG.data
	kit = Kit.new()
	roads = Streets.new()
	roads.name = "Road network"
	add_child(roads)
	roads.build(settings)
	architecture = Architecture.new()
	architecture.build(kit.root(self,"Southwark SE1",Vector3.ZERO),kit,random,settings)
	props = Props.new()
	props.build(kit.root(self,"Evacuation",Vector3.ZERO),kit,random,settings)
	kit.flush()

func _process(delta: float) -> void:
	elapsed += delta
	clock -= delta
	for light in props.pulses:
		if not is_instance_valid(light):continue
		var phase: float = elapsed*1.71+float(light.get_meta("phase"))*.25
		var t := fposmod(phase,1.)
		light.light_energy = settings.beacon_energy * (1.0 if t<.108 or (t>.178 and t<.31) else .016)
	for light in props.hazards:
		if is_instance_valid(light):
			light.light_energy = 9.2+2.2*sin(elapsed*14.7)+1.48*cos(elapsed*26.88)
	if clock <= 0.:
		clock = .05
		_cutaway()

func _cutaway() -> void:
	var eye := camera.global_position
	var focus := tiger.global_position + Vector3.UP*1.2
	for crown in props.crowns:
		if is_instance_valid(crown):
			var centre: Vector3 = crown.global_position+Vector3.UP*1.46
			crown.visible = Geometry3D.get_closest_point_to_segment(centre,focus,eye).distance_squared_to(centre)>14.6
	for n: Node3D in architecture.buildings:
		var centre := n.global_position
		if centre.distance_squared_to(focus)>2400.0 and n.visible:continue
		var size: Vector3 = n.get_meta("footprint")
		var lower := 5.4 if n.name=="Girder" else 0.
		var bound := AABB(centre+Vector3(-size.x-1.55,lower,-size.z-1.55), Vector3(size.x*2+3.1,size.y-lower,size.z*2+3.1))
		var see_through: bool = bound.intersects_segment(focus,eye)!=null
		if see_through==n.visible:
			n.visible = not see_through

func _physics_process(_delta: float) -> void:
	var speed := Vector2(tiger.velocity.x,tiger.velocity.z).length()
	for i: int in tiger.get_slide_collision_count():
		var collision := tiger.get_slide_collision(i)
		var obj := collision.get_collider() as StaticBody3D
		if obj == null or not obj.is_in_group("street_props"):continue
		var kind: String = obj.get_meta("kind")
		var minimum: float = settings.ram_speed_mps
		if kind in ["lamp","cone","glass","case","bicycle"]:minimum *= .22
		if kind=="bus":minimum *= 1.5
		if maxf(speed,last_speed)>=minimum:
			var point := collision.get_position()
			var push := -collision.get_normal()
			effects.collapse(obj,point,push)
			# A seam between adjacent pieces must not trap the hull after the first hit.
			if kind in ["barricade","brick"]:
				var hull: CollisionShape3D = tiger.get_node("HullCollision")
				var box := hull.shape as BoxShape3D
				var sweep := hull.global_transform
				sweep.origin += push*.43
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = box
				query.transform = sweep
				query.exclude = [tiger.get_rid()]
				for item: Dictionary in get_world_3d().direct_space_state.intersect_shape(query):
					var near := item.collider as StaticBody3D
					if near and near.is_in_group("street_props") and near.get_meta("kind")==kind:
						effects.collapse(near,point,push)
			camera.shake(.22)
	last_speed = speed

func _on_impact(point: Vector3, normal: Vector3, _surface_id: String) -> void:
	# Shell events are produced during a physics step. Rebuild the local collider outside that step.
	impact.call_deferred(point,normal)

func impact(point: Vector3, normal: Vector3) -> void:
	if not is_inside_tree():return
	var r: float = settings.blast_radius_m
	for obj: Node in get_tree().get_nodes_in_group("street_props"):
		if not is_ancestor_of(obj) or obj.is_queued_for_deletion():continue
		var sz: Vector3 = obj.get_meta("size")
		var local: Vector3 = obj.to_local(point) - Vector3.UP*sz.y*.5
		if local.distance_to(local.clamp(-sz*.5,sz*.5)) < r:
			effects.collapse(obj,point,(obj.global_position-point).normalized())
	if point.y < 1.55 and absf(point.x)<settings.half_size_m and absf(point.z)<settings.half_size_m:
		roads.dent(point)
	effects.burst(point,normal)
	if point.distance_to(tiger.global_position)<28.:camera.shake(.24)
