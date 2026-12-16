extends RefCounted

# Single game camera, static terrace panels only. No changes to visibility,
# damage materials, light intensity, shadow maps or camera draw distance.
const MIN_Y=-2.0
const GUARD=2.0
const STEP=.65
var blocks=[]
var last:Transform3D
var last_projection:Projection
var last_ray:Vector3
var valid=false
var warmup=40

class Block:
	var center:Vector3
	var half:Vector3
	var panels=[]
	var sleeping=false

	func sleep(value:bool):
		if value==sleeping:return
		sleeping=value
		for p in panels:
			p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if value else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func collect(game):
	for row in game.get_children():
		if row.get_script()!=preload("res://scripts/row_frontage.gd"):continue
		var b=Block.new()
		var bounds=AABB()
		for p in row.panels:
			if p.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON:continue
			var box=p.global_transform*p.get_aabb().grow(p.extra_cull_margin)
			bounds=box if b.panels.is_empty() else bounds.merge(box)
			b.panels.append(p)
		if b.panels.is_empty():continue
		b.center=bounds.get_center()
		b.half=bounds.size*.5
		blocks.append(b)

func restore():
	if not valid:return
	for block in blocks:block.sleep(false)
	valid=false

func refresh_probes():
	restore()
	warmup=40

func update(game):
	if warmup>0:
		warmup-=1
		return
	var cam:Camera3D=game.camera
	var ray:Vector3=-game.sun.global_basis.z
	# Other shadow views and low inspection angles need the complete set.
	if not cam.current or game.on_foot or game.inspect_side or ray.y>-.2 or not game.sun.shadow_enabled or (game.flash.shadow_enabled and game.flash.is_visible_in_tree()) or (game.room_light and game.room_light.is_visible_in_tree()):
		restore()
		return
	var pose=cam.get_camera_transform()
	var projection=cam.get_camera_projection()
	if valid and last_ray==ray and projection==last_projection and pose.basis.is_equal_approx(last.basis) and pose.origin.distance_squared_to(last.origin)<STEP*STEP:return
	last=pose
	last_projection=projection
	last_ray=ray
	valid=true
	# For any separating plane, the complete light extrusion has to stay
	# outside. For rays moving towards the plane, test their lowest endpoints.
	var planes=cam.get_frustum()
	for i in planes.size():
		var plane:Plane=planes[i]
		var k=maxf(0.,plane.normal.dot(ray)/ray.y)
		planes[i]=Plane(plane.normal-Vector3.UP*k,plane.d-MIN_Y*k).normalized()
	for block in blocks:
		var outside=false
		for plane in planes:
			if plane.distance_to(block.center)-plane.normal.abs().dot(block.half)>GUARD:
				outside=true
				break
		block.sleep(outside)
