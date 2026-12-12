extends Node3D
## Limited-lifetime physics chips and short light bursts. No persistence or combat stats.
const Kit := preload("res://systems/southwark/kit.gd")
var rng: RandomNumberGenerator
var cfg: Dictionary
var k: Kit
var rubble: Array[RigidBody3D] = []
var bursts: Array[Node3D] = []
var broken := 0
var dust: StandardMaterial3D
var sparks: StandardMaterial3D

func start(_district: Node3D, kit: Kit, random: RandomNumberGenerator, config: Dictionary) -> void:
	k=kit
	cfg=config
	rng=random
	dust=StandardMaterial3D.new()
	dust.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	dust.vertex_color_use_as_albedo=true
	dust.albedo_color=Color(.46,.403,.335,.38)
	sparks=StandardMaterial3D.new()
	sparks.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	sparks.vertex_color_use_as_albedo=true
	sparks.albedo_color=Color(3.8,1.35,.24)

func _particles(at: Node3D, hot: bool, outward: Vector3) -> void:
	if DisplayServer.get_name()=="headless":return
	var e := CPUParticles3D.new()
	e.amount=32 if hot else 24
	e.lifetime=.67 if hot else 1.38
	e.one_shot=true
	e.explosiveness=.96
	e.randomness=.35
	e.local_coords=false
	e.direction=(outward+Vector3.UP*1.3).normalized()
	e.spread=79.
	e.initial_velocity_min=4.8 if hot else .8
	e.initial_velocity_max=12.3 if hot else 4.1
	e.gravity=Vector3(0,-14.0 if hot else .27,0)
	e.damping_min=.56
	e.damping_max=1.2
	e.scale_amount_min=.48
	e.scale_amount_max=1.55
	var curve := Curve.new()
	curve.add_point(Vector2(0,.91 if hot else .32))
	curve.add_point(Vector2(.36,.75 if hot else 1.0))
	curve.add_point(Vector2(1,0))
	e.scale_amount_curve=curve
	if hot:
		var chip := BoxMesh.new()
		chip.size = Vector3(.032,.026,.103)
		chip.material=sparks
		e.mesh=chip
	else:
		var puff := SphereMesh.new()
		puff.radius=.5
		puff.height=.88
		puff.radial_segments=8
		puff.rings=4
		puff.material=dust
		e.mesh=puff
		var fade := Gradient.new()
		fade.colors=PackedColorArray([Color(1,1,1,.91),Color(1,1,1,0)])
		e.color_ramp=fade
	e.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	at.add_child(e)
	e.emitting=true

func _effect(pos: Vector3) -> Node3D:
	while bursts.size()>=int(cfg.effect_limit):
		var old: Variant = bursts.pop_front()
		if is_instance_valid(old):old.queue_free()
	var fx := k.root(self,"Dust",pos)
	bursts.append(fx)
	var tween := fx.create_tween()
	tween.tween_interval(1.73)
	tween.tween_callback(fx.queue_free)
	return fx

func collapse(obj: StaticBody3D, point: Vector3, push: Vector3) -> void:
	if obj.is_queued_for_deletion():return
	broken+=1
	var sz: Vector3 = obj.get_meta("size")
	var col: String = obj.get_meta("debris")
	var kind: String = obj.get_meta("kind")
	obj.collision_layer=0
	obj.collision_mask=0
	obj.hide()
	obj.queue_free()
	var power := 1. if kind in ["cone","lamp"] else 2.7
	var count := 4 if power<2 else (14 if kind in ["car","bus"] else 9)
	for i: int in count:
		var pos := obj.to_global(Vector3(rng.randf_range(-.42,.42)*sz.x,rng.randf_range(.28,.84)*sz.y,rng.randf_range(-.44,.44)*sz.z))
		var scale_factor := rng.randf_range(.054,.159)*power
		var size := Vector3(scale_factor*1.24,scale_factor*.61,scale_factor*.84)
		if kind=="brick":size=Vector3(.41,.216,.22)
		if kind=="lamp" and i==0:size=Vector3(.105,minf(sz.y,2.6),.105)
		if kind in ["car","bus"] and i%3==0:size=Vector3(.67,.086,1.12)
		_shard(pos,size,col if i%3 else "403e39",push*power)
	var p := point.lerp(obj.global_position+Vector3.UP*.6,.4)
	_particles(_effect(p),false,push)
	if kind in ["car","bus","lamp"]:_particles(_effect(p),true,Vector3.UP)

func _shard(p: Vector3,size: Vector3,tint: String,velocity: Vector3) -> void:
	while rubble.size()>=int(cfg.rubble_limit):
		var old: Variant = rubble.pop_front()
		if is_instance_valid(old):old.queue_free()
	var b := RigidBody3D.new()
	b.collision_layer=0
	b.collision_mask=1
	b.position=p
	b.angular_velocity=Vector3(rng.randf_range(-6,6),rng.randf_range(-8,8),rng.randf_range(-4,4))
	b.linear_velocity=velocity+Vector3(rng.randf_range(-2.7,2.7),rng.randf_range(1.8,5.2),rng.randf_range(-2.7,2.7))
	var c := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size=size
	c.shape=sh
	b.add_child(c)
	var m := MeshInstance3D.new()
	m.mesh=k.unit
	m.scale=size
	m.material_override=k.paint(tint)
	b.add_child(m)
	add_child(b)
	rubble.append(b)
	var life := b.create_tween()
	life.tween_interval(rng.randf_range(13.,20.))
	life.tween_property(m,"scale",Vector3.ONE*.001,1.2)
	life.tween_callback(b.queue_free)

func burst(point: Vector3, normal: Vector3) -> void:
	var center := point+normal*.32+Vector3.UP*.15
	var fx := _effect(center)
	var flash := k.lamp(fx,Vector3.UP*.36,"ffae5c",cfg.flash_energy,10.)
	var t := flash.create_tween()
	t.tween_property(flash,"light_energy",0.,.41).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	_particles(fx,false,normal)
	_particles(fx,true,normal)
	for i: int in 14:
		var u := rng.randf_range(.073,.247)
		_shard(center+Vector3(rng.randf_range(-.45,.45),.12,rng.randf_range(-.45,.45)),Vector3(u,u*.52,u*1.21),"494642",normal*2.0)
