extends Node3D

# Visual-only scene queries. Reuse the station triangles and transform moving
# pieces locally so that the sliding doors and furniture follow their animations.
var g
var fixed=TriangleMesh.new()
var moving=[]
var beams=[]
var dots=[]
var origins=[]
var contacts=[]
var leader_style=[]
var cursor_screen=Vector2.ZERO

func setup(game):
	g=game
	# Update visibility before the mixers, then sample BoneAttachment3D only
	# after the skeleton and all deferred transforms are final for this frame.
	process_priority=-50
	RenderingServer.frame_pre_draw.connect(draw_markers)
	var parts=[g.tank]
	for d in g.level.doors+g.level.shelters.values():parts.append(d.panel)
	for s in g.level.stations:parts.append(s.moving)
	var faces=PackedVector3Array()
	for node in g.level.find_children("*","MeshInstance3D",true,false):
		if not parts.has(node) and node.mesh!=null:
			faces.append_array(node.global_transform*node.mesh.get_faces())
	fixed.create_from_faces(faces)
	for part in parts:
		var local=PackedVector3Array()
		var meshes=part.find_children("*","MeshInstance3D",true,false)
		if part is MeshInstance3D:meshes.append(part)
		var inv=part.global_transform.affine_inverse()
		for node in meshes:
			if node.mesh!=null:local.append_array((inv*node.global_transform)*node.mesh.get_faces())
		if local.is_empty():continue
		var model=TriangleMesh.new()
		model.create_from_faces(local)
		moving.append([part,model,7. if part==g.tank else 2.7])
	for i in 4:
		beams.append(make_quad(preload("res://scripts/laser_haze.gdshader")))
		dots.append(make_quad(preload("res://scripts/laser_dot.gdshader")))
		origins.append(Vector3.ZERO)
		contacts.append(Vector3.ZERO)
		leader_style.append(null)
	hide()

func make_quad(shader):
	var n=MeshInstance3D.new()
	# These are already positioned in the pre-draw callback.
	n.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.mesh=QuadMesh.new()
	n.material_override=ShaderMaterial.new()
	n.material_override.shader=shader
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.hide()
	add_child(n)
	return n

func in_play():
	return g.squad.size()==4 and not (g.comparing or g.deck or g.mounted or g.inventory or g.events.opened or not g.opened.is_empty() or g.ui.help_open or g.lost or g.completed)

func surface(a:Vector3,b:Vector3,camera_pick=false)->Vector3:
	var stop:Vector3=fixed.intersect_segment(a,b).get("position",b)
	for entry in moving:
		var part:Node3D=entry[0]
		var center=part.global_position
		var r:float=entry[2]
		if absf(center.z-a.z)>absf(stop.z-a.z)+r or absf(center.x-a.x)>absf(stop.x-a.x)+r:continue
		if not part.is_visible_in_tree():continue
		var inv=part.global_transform.affine_inverse()
		var hit=entry[1].intersect_segment(inv*a,inv*stop)
		if not hit.is_empty():stop=part.global_transform*hit.position
	if g.level.has_method("vehicle_stop"):return g.level.vehicle_stop(a,stop,camera_pick)
	return stop

func trace(a:Vector3,b:Vector3,camera_pick=false)->Vector3:
	var stop=surface(a,b,camera_pick)
	# Only already visible actors can interrupt the effect.
	for j in g.swarm.units.size():
		var z=g.swarm.units[j]
		if z.hp<=0 or not g.swarm.visible_units[j]:continue
		var floor_at=g.level.world(z.p)
		var body=AABB(floor_at-Vector3(.21,0,.21),Vector3(.42,1.76*z.size,.42))
		var hit=body.intersects_segment(a,stop)
		if hit!=null:stop=hit
	return stop

func _exit_tree():
	if RenderingServer.frame_pre_draw.is_connected(draw_markers):
		RenderingServer.frame_pre_draw.disconnect(draw_markers)

func _process(_dt):
	prepare(g.aim_input())

func refresh(mouse:Vector2):
	prepare(mouse)
	draw_markers()

func cursor_contact(mouse:Vector2,m)->Vector3:
	var eye=g.cam.project_ray_origin(mouse)
	var ray=g.cam.project_ray_normal(mouse)
	var goal=trace(eye,eye+ray*60.,true)
	if goal.distance_squared_to(eye)>3500.:
		var plane=Plane(Vector3.UP,g.level.height(m.p))
		var point=plane.intersects_ray(eye,ray)
		if point!=null:return point
	return goal

func prepare(mouse:Vector2):
	cursor_screen=g.aim_pixel(mouse)
	visible=in_play()
	for i in g.squad.size():
		var m=g.squad[i]
		var on=visible and not m.departed and m.hp>0 and m.grabber<0 and not m.melee_selected and m.swing_left<=0. and m.reloading<0. and m.root.is_visible_in_tree()
		var leader=i==g.lead
		if on and not leader and not g.visible_from(g.active(),m.p):on=false
		m.rig.marker_visible=on and not m.rig.running
		m.rig.cursor_goal=Vector3.INF
		if leader and m.rig.marker_visible and g.aim and m.aim:
			# Reproject after camera follow, using the same visible surfaces as steering.
			m.rig.cursor_goal=cursor_contact(cursor_screen,m)

func draw_markers():
	for i in g.squad.size():
		var m=g.squad[i]
		var on=visible and m.rig.marker_visible and m.rig.gear[m.mode].is_visible_in_tree()
		for item in m.rig.gear:item.emitter.visible=on and item.visible
		beams[i].visible=on
		dots[i].visible=on
		if not on:continue
		var emitter=m.rig.gear[m.mode].emitter
		var pose=emitter.get_global_transform_interpolated() if emitter.is_physics_interpolated_and_enabled() else emitter.global_transform
		var source=pose.origin
		var forward=pose.basis.y.normalized()
		# Never start a line outside a wall if the hand clips the scenery.
		var anchor=g.level.world(m.p,1.1)
		if surface(anchor,source).distance_squared_to(source)>.0001:
			beams[i].hide()
			dots[i].hide()
			continue
		var far=source+forward*24.
		var stop=trace(source,far)
		origins[i]=source
		contacts[i]=stop
		place(i,source,stop,i==g.lead)
		if stop.is_equal_approx(far):dots[i].hide()

func place(i,a:Vector3,b:Vector3,leader:bool):
	var camera=g.cam.get_global_transform_interpolated() if g.cam.is_physics_interpolated_and_enabled() else g.cam.global_transform
	var axis=b-a
	var width=axis.cross(camera.basis.z).normalized()
	if axis.length_squared()<.0001 or width.length_squared()<.01:
		beams[i].hide()
	else:
		var basis=Basis(width*.145,axis,width.cross(axis).normalized())
		beams[i].global_transform=Transform3D(basis,(a+b)*.5)
	var distance=b.distance_to(camera.origin)
	var glow_size=.35*clampf(distance*.029,.18,.66)*(1.0 if leader else .69)
	dots[i].global_transform=Transform3D(camera.basis.scaled(Vector3.ONE*glow_size),b)
	dots[i].material_override.set_shader_parameter("incident",axis.normalized())
	if leader_style[i]!=leader:
		leader_style[i]=leader
		for n in [dots[i],beams[i]]:
			n.material_override.set_shader_parameter("intensity",1. if leader else .40)
			n.material_override.render_priority=105 if leader else 90
