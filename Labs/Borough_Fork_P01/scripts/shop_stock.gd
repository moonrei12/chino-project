extends Node3D
# Cosmetic stock loss for the authored Borough windows. No collision or actor queries.
const LIMIT=216
const PER_BURST=54
const PAPER=["d5c8aa","ad906b","b2ada0","99937f"]
const LABEL=["9b5435","456054","843429","c8984b","526575","c4aa82"]
const WOOD=["805638","bf9666","70503b","bca17e"]
var g
var rng=RandomNumberGenerator.new()
var groups=[]
var lost={}
var bursts=0
var active=0
var peak=0
var apex_panels=[]
# Cosmetic, non-shadow-casting batches. Keep offscreen motion and lifetime
# current, including settling against newly damaged ground.
var bounds:AABB
var deferred_upload:=false

func setup(game):
	g=game
	rng.seed=2709
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)
	var shop=g.get_node("Apex")
	for k in ["Goods","Display","Brass"]:
		apex_panels.append(shop.find_child("Showcase_"+k,true,false))
	var can=CylinderMesh.new()
	can.top_radius=.45
	can.bottom_radius=.5
	can.height=1.
	can.radial_segments=8
	can.rings=0
	for mesh in [BoxMesh.new(),can]:
		var batch=MultiMeshInstance3D.new()
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=mesh
		mm.instance_count=168 if mesh is BoxMesh else 48
		mm.visible_instance_count=0
		batch.multimesh=mm
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.metallic=.21 if mesh==can else 0.
		mat.roughness=.39 if mesh==can else .75
		batch.material_override=mat
		add_child(batch)
		groups.append({"mm":mm,"bits":[]})

func touch(raw,dir:Vector3,h):
	var body=raw.get("collider")
	if not is_instance_valid(body) or not body.has_meta("outer_bay"):return
	var face=g.facades.faces[body.get_meta("outer_bay")]
	var owner_node=face.get("apex")
	if not owner_node or dir.dot(face.n)<.24:return
	var bay=face.bays[body.get_meta("outer_index")]
	var bit=1<<bay.slot
	if bay.depth>0. or (owner_node.shattered&bit)==0:return
	var key=body.get_instance_id()
	var stage=lost.get(key,0)
	if stage>=2:return
	var row="panels" in owner_node
	if row:
		if not owner_node.hall and (bay.slot-1)%5==2:return
	elif bay.slot in [2,5,6,7,8,10,13,15]:return
	# Require an actual opening even after a pane has changed to its broken variant.
	var at:Vector3=raw.position
	if at.y<.8 or at.y>2.82:return
	var opening={}
	var a=at-dir*.84
	var b=at+dir*1.06
	for panel in g.surface_hits.panel_sets[owner_node.get_instance_id()]:
		if not (panel.name.ends_with("_Glaze") or panel.name.ends_with("_Clear")):continue
		opening=g.surface_hits.surface(panel,a,b)
		if opening:break
	if not opening:return
	if h.has("obj") and h.type!="pane" and (opening.point-h.point).dot(dir)>.008:return
	if absf((opening.point-bay.at).dot(face.t))>face.span*.48:return
	stage+=1
	lost[key]=stage
	if row:
		for panel in owner_node.panels:
			if not panel.name.ends_with("_Trim"):continue
			if panel.has_meta("damage_finish"):
				panel.material_override=panel.get_meta("damage_finish")
				panel.remove_meta("damage_finish")
			var layout=panel.get_instance_shader_parameter("shop_layout")
			layout.w=int(layout.w)|(bit if stage==1 else bit<<11)
			panel.set_instance_shader_parameter("shop_layout",layout)
	else:
		for panel in apex_panels:
			if not panel:continue
			owner_node.promote_finish(panel.name.get_slice("_",1))
			var state=panel.get_instance_shader_parameter("stock_loss")
			if state==null:state=Vector2i.ZERO
			if stage==1:state.x|=bit
			else:state.y|=bit
			panel.set_instance_shader_parameter("stock_loss",state)
	var outward=-face.n
	if not row and bay.slot==0:outward=(opening.point-owner_node.global_position).slide(Vector3.UP).normalized()
	scatter(opening.point,outward,stage)

func scatter(at:Vector3,outward:Vector3,stage:int):
	bursts+=1
	var side=Vector3.UP.cross(outward)
	for j in PER_BURST:
		var tin=j%9<2
		var group=groups[1 if tin else 0]
		if group.bits.size()>=group.mm.instance_count:continue
		var paper=not tin and j%3==0
		var plank=stage==2 and not tin and not paper and j%2==1
		var palette=PAPER if paper else (WOOD if plank else LABEL)
		var size=Vector3(.088,.167,.088) if tin else Vector3(.082,.091,.062)
		if paper:size=Vector3(.147,.008,.099)
		if plank:size=Vector3(.31,.037,.059)
		size*=rng.randf_range(.54,1.41)
		var vel=side*rng.randf_range(-3.9,3.9)+outward*rng.randf_range(.85,5.25)
		if j%7==1:vel*=.24
		vel.y=rng.randf_range(-.8,4.55)
		var pos=at+side*rng.randf_range(-.38,.38)+Vector3.UP*rng.randf_range(-.19,.42)-outward*.16
		var rot=Basis(Vector3.UP,rng.randf_range(-PI,PI))
		var axis=Vector3(rng.randf_range(-1.,1.),.45,rng.randf_range(-1.,1.)).normalized()
		bounds=bounds.expand(pos) if active>0 else AABB(pos,Vector3.ZERO)
		group.bits.append({"dirty":true,"p":pos,"v":vel,"spin":axis,"speed":rng.randf_range(6.,19.),"rot":rot,
			"size":size,"color":Color(palette[rng.randi_range(0,palette.size()-1)]),
			"paper":paper,"sleeping":false,"life":rng.randf_range(2.8,5.1)})
		active+=1
	peak=maxi(peak,active)
	set_process(true)

func _process(delta):
	var dt=minf(delta,.05)
	for group in groups:
		var bits=group.bits
		for i in range(bits.size()-1,-1,-1):
			var shard=bits[i]
			shard.life-=delta
			if shard.life<=0.:
				bits[i]=bits.back()
				bits[i].dirty=true
				bits.pop_back()
				active-=1
				continue
			if shard.sleeping:continue
			shard.v.y-=dt*(6.3 if shard.paper else 10.8)
			shard.v*=exp(-dt*(1.42 if shard.paper else .43))
			shard.p+=shard.v*dt
			bounds=bounds.expand(shard.p)
			shard.rot=shard.rot.rotated(shard.spin,shard.speed*dt)
			if shard.v.y>=0. or shard.p.y>.42:continue
			var floor_y=g.roadbed.paving_height(shard.p)+g.roadbed.height_at(shard.p)+.008
			if shard.p.y>floor_y+shard.size.y*.5:continue
			shard.p.y=floor_y+shard.size.y*.5
			bounds=bounds.expand(shard.p)
			shard.v*=Vector3(.49,-.29,.49)
			shard.speed*=.46
			if shard.v.y<.65 or shard.paper:
				shard.sleeping=true
				shard.dirty=true
				shard.rot=Basis(Vector3.UP,shard.rot.get_euler().y)

	# All groups share a conservative box, expanded for quad size and the
	# camera's interpolation margin. Keep all draws for indirect lighting.
	var cam=get_viewport().get_camera_3d()
	var skip:=false
	if active>0 and cam and not g.env.sdfgi_enabled:
		var box:=bounds.grow(2.)
		var half:=box.size*.5
		var center:=box.get_center()
		for plane:Plane in cam.get_frustum():
			if plane.distance_to(center)>plane.normal.abs().dot(half):
				skip=true
				break
	if skip:
		if not deferred_upload:
			for group in groups:group.mm.visible_instance_count=0
		deferred_upload=true
		return
	for group in groups:
		var bits=group.bits
		var mm:MultiMesh=group.mm
		if mm.visible_instance_count!=bits.size():mm.visible_instance_count=bits.size()
		for i in bits.size():
			var shard=bits[i]
			if not deferred_upload and shard.sleeping and not shard.dirty and shard.life>.42:continue
			var scale_out=clampf(shard.life*2.4,.001,1.)
			mm.set_instance_transform(i,Transform3D(shard.rot.scaled_local(shard.size*scale_out),shard.p))
			if shard.dirty:
				mm.set_instance_color(i,shard.color)
				shard.dirty=false
	deferred_upload=false
	if active==0:set_process(false)
