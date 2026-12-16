extends Node3D
# Surface-only feedback for the Fork scene. No rigid bodies or structural damage.
enum Mode { PISTOL, RIFLE, AUX }
const WEAR=[1,2,3]
const SLOTS=["chip_a","chip_b","chip_c","chip_d","chip_e","chip_f"]

const GLASS=30
const METAL=20
const FRAME=10
const STONE=0
const LIMIT=96
var g
var selected=Mode.PISTOL
var held=false
var queued=false
var delay=0.
var last=""
var count=[0,0,0]
var panes={}
var geometry={}
var skins={}
var ignore_proxy:Array[RID]=[]
var surfaces={}
var images={}
var panel_sets={}
var stock=preload('res://scripts/shop_stock.gd').new()
var cue=Label.new()
var card=preload("res://scripts/crew_card.gd").new()
var clips=[]
var dust=MultiMeshInstance3D.new()
var bits=[]
var cursor=0
var stamps=[]
var stamp_tex
var stamp_index=0
var rng=RandomNumberGenerator.new()

func setup(game):
	g=game
	name="SurfaceHits"
	cue.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cue.add_theme_font_size_override("font_size",17)
	cue.add_theme_constant_override("outline_size",5)
	cue.add_theme_color_override("font_outline_color",Color("181613"))
	g.hud.get_parent().add_child(cue)
	g.hud.get_parent().add_child(card)
	card.bind(g.officer.crew)
	card.hide()
	var style=StyleBoxFlat.new()
	style.bg_color=Color("101620df")
	style.border_width_left=3
	style.border_color=Color("edb761")
	style.content_margin_left=15.
	style.content_margin_right=15.
	style.content_margin_top=9.
	style.content_margin_bottom=9.
	cue.add_theme_stylebox_override("normal",style)
	cue.add_theme_color_override("font_color",Color("fff1d6"))
	cue.hide()
	for coach in g.coaches:ignore_proxy.append(coach.body.get_rid())
	for car in g.crowd.parked:
		var parts=car.deform.duplicate()
		# Read the shared placeholder atlas at load, never on first impact.
		for original in parts:
			var surface_mat=original.get_active_material(0)
			if surface_mat is ShaderMaterial and surface_mat.shader==preload("res://systems/southwark/coachwork.gdshader") and not original.has_meta("impact_surface"):
				for param in ["enamel","packed_orm"]:
					var tex=surface_mat.get_shader_parameter(param)
					if tex:channel(tex,Vector2.ZERO)
		for m in car.profile.parts:
			var mat=m.get_active_material(0)
			if m in parts:continue
			if mat is ShaderMaterial and mat.shader==preload("res://systems/southwark/bus_skin.gdshader"):
				m.set_meta("impact_surface","glass" if mat.get_shader_parameter("window")>.5 else "body")
				parts.append(m)
			elif m.has_meta("impact_surface"):parts.append(m)
		skins[car.node.get_instance_id()]=parts
		for obj in parts:prepare_mesh(obj.mesh)
	for f in g.facades.faces:
		if f.get("apex"):prepare_panels(f.apex)
	rng.seed=125
	setup_fx()
	add_child(stock)
	stock.setup(g)

func cancel():
	held=false
	queued=false

func select_mode(mode:int):
	cancel()
	selected=mode
	if g.on_foot and g.officer:g.officer.equip(mode)

func press():
	if g.view_panel.panel.visible:return
	queued=true
	held=selected==Mode.RIFLE

func step(dt):
	delay=maxf(0.,delay-dt)
	cue.visible=g.on_foot and not g.view_panel.panel.visible
	card.visible=cue.visible
	if card.visible:card.queue_redraw()
	if not cue.visible or g.life.disabled or g.bench:
		cancel()
		return
	var size=get_viewport().get_visible_rect().size
	cue.position=Vector2(256.,size.y-90.)
	var crew=g.officer.crew
	cue.text=("[1  PISTOL]    2  RIFLE" if selected==Mode.PISTOL else "1  PISTOL    [2  RIFLE]")+"    "+crew.status(selected)+"     ·     RMB  AIM     ·     LMB  FIRE     ·     "+("F  BOARD" if g.foot.position.distance_to(g.tank.position)<=5. else "RETURN TO TANK")
	if g.officer and g.officer.hit_timer>0.:cue.text+="     ·     "+g.officer.hit_note
	if g.wave and g.wave.fork_streets and g.crowd.enabled:cue.text+="     ·     Z "+str(g.wave.remaining)
	if not crew.available(selected):
		cancel()
		return
	if delay>0. or not (held or queued):return
	queued=false
	delay=.31 if selected==Mode.PISTOL else .16
	var screen=g.pointer_uv*size
	var start=g.camera.project_ray_origin(screen)
	var aim=g.camera.project_ray_normal(screen)
	var target=pick(start,aim,160.,false)
	if g.fixture_damage:
		var selected_lamp=g.fixture_damage.under_cursor(start,aim)
		if selected_lamp:target=selected_lamp
	var person=g.officer.crowd_pick(start,aim,start.distance_to(target.point) if target else 160.)
	if person:target=person
	if not target:return
	var source=g.foot.global_position+Vector3.UP*(1.35+g.walker.position.y)
	var offset:Vector3=target.point-source
	if offset.length()<.1:return
	var dir=offset.normalized()
	g.officer.fire(dir)
	var seen=pick(source,dir,offset.length()+.12,true,true)
	if target.has("fixture") and g.fixture_damage.clear_to(source,target.fixture,true):
		seen=target
	var cap=source.distance_to(seen.point) if seen else offset.length()+.12
	person=g.officer.crowd_pick(source,dir,cap)
	if person:
		# Preserve the visible face under the pointer unless another actor intercepted.
		if target.get("type")=="crowd" and person.pool==target.pool and person.index==target.index:
			person.zone=target.zone
		g.officer.contact(person,dir)
		return
	if seen and seen.type!="blocked":apply(seen,selected)

func aux_contact(solid,origin:Vector3,end:Vector3)->Vector3:
	if solid.vehicle==null and not solid.wall:return end
	var h={}
	if solid.vehicle!=null:
		h=vehicle_hit(solid.vehicle,origin,end+solid.dir*4.)
		if not h:return end
	else:
		h=wall_hit(solid.wall,solid.dir)
	if not h:return end
	apply(h,Mode.AUX)
	if solid.vehicle==null:stock.touch(solid.wall,solid.dir,h)
	return h.point

func pick(start:Vector3,dir:Vector3,reach:float,body:bool,report_block=false)->Dictionary:
	var mask=g.HARD|g.WALL|4096
	if body:mask|=g.TANK
	var ray=PhysicsRayQueryParameters3D.create(start,start+dir*reach,mask)
	ray.exclude=ignore_proxy
	var hit=get_world_3d().direct_space_state.intersect_ray(ray)
	var dist=reach
	var best={}
	if hit:
		dist=start.distance_to(hit.position)
		if hit.collider!=g.tank:best=wall_hit(hit,dir)
		elif report_block:best={"point":hit.position,"type":"blocked"}
	# Ground may be a rendered tile without a physics surface.
	if dir.y<-.001:
		var ground=-start.y/dir.y
		if ground>0. and ground<=dist+.01:
			var at=start+dir*ground
			at.y=g.roadbed.paving_height(at)+g.roadbed.height_at(at)
			best={"point":at,"normal":Vector3.UP,"type":"street"}
			dist=ground
	for p in g.crowd.parked:
		if not is_instance_valid(p.node) or not p.node.is_visible_in_tree():continue
		var h=vehicle_hit(p,start,start+dir*dist)
		if h:
			dist=start.distance_to(h.point)
			best=h
	return best

func prepare_mesh(mesh):
	var key=mesh.get_instance_id()
	if not geometry.has(key):
		var data=mesh.surface_get_arrays(0)
		geometry[key]={"tri":mesh.generate_triangle_mesh(),"v":data[Mesh.ARRAY_VERTEX],"uv":data[Mesh.ARRAY_TEX_UV],"index":data[Mesh.ARRAY_INDEX]}
	return geometry[key]

func prepare_panels(obj):
	var id=obj.get_instance_id()
	var row="panels" in obj
	if not panel_sets.has(id):
		var parts=[]
		var meshes=obj.panels if row else obj.find_children("*","MeshInstance3D",true,false)
		for panel in meshes:
			var kind=String(panel.name).get_slice("_",1)
			if not row and not obj.materials.has(kind):continue
			if kind in ["Clear","Glass","Wood","Brass","Iron","Stock","Portland","Trim","Glaze","Detail"]:
				parts.append(panel)
				prepare_mesh(panel.mesh)
		panel_sets[id]=parts

# Cache CPU geometry per shared mesh. For crushed cars refresh only on a
# changed pose while querying that car. Slots are anchored in rest space.
func surface(obj:MeshInstance3D,a:Vector3,b:Vector3,car=false)->Dictionary:
	var mesh=obj.mesh
	var x=obj.to_local(a)
	var y=obj.to_local(b)
	if mesh.get_aabb().grow(.18 if car else .01).intersects_segment(x,y)==null:return {}
	var info=geometry.get(mesh.get_instance_id())
	if not info:info=prepare_mesh(mesh)
	var tri=info.tri
	var verts:PackedVector3Array=info.v
	var idx=info.index
	if car and obj.get_blend_shape_count()>0:
		var weights=[]
		for i in obj.get_blend_shape_count():weights.append(obj.get_blend_shape_value(i))
		if weights.max()>.0001:
			var pose=obj.get_meta("impact_pose",{})
			if pose.get("w")!=weights:
				var shifts=mesh.surface_get_blend_shape_arrays(0)
				for i in weights.size():
					if is_zero_approx(weights[i]):continue
					var delta:PackedVector3Array=shifts[i][0]
					for j in verts.size():verts[j]+=delta[j]*weights[i]
				var faces=PackedVector3Array()
				if idx!=null:
					faces.resize(idx.size())
					for i in idx.size():faces[i]=verts[idx[i]]
				else:faces=verts
				tri=TriangleMesh.new()
				tri.create_from_faces(faces)
				pose={"w":weights,"tri":tri,"verts":verts}
				obj.set_meta("impact_pose",pose)
			tri=pose.tri
			verts=pose.verts
	var found=tri.intersect_segment(x,y)
	if not found:return {}
	var fi=found.face_index*3
	var u=fi if idx==null else idx[fi]
	var v=fi+1 if idx==null else idx[fi+1]
	var w=fi+2 if idx==null else idx[fi+2]
	var bc=Geometry3D.get_triangle_barycentric_coords(found.position,verts[u],verts[v],verts[w])
	var uv=Vector2.ZERO
	if info.uv!=null:uv=info.uv[u]*bc.x+info.uv[v]*bc.y+info.uv[w]*bc.z
	var rest:Vector3=info.v[u]*bc.x+info.v[v]*bc.y+info.v[w]*bc.z
	var normal=(obj.global_basis.inverse().transposed()*found.normal).normalized()
	if normal.dot(b-a)>0.:normal=-normal
	return {"obj":obj,"local":rest,"uv":uv,"point":obj.to_global(found.position),"normal":normal}

func channel(tex,uv)->float:
	var key=tex.get_instance_id()
	if not images.has(key):
		var im=tex.get_image()
		if im.is_compressed():im.decompress()
		im.clear_mipmaps()
		images[key]=im
	var image=images[key]
	return image.get_pixel(floori(fposmod(uv.x,1.)*image.get_width()),floori(fposmod(uv.y,1.)*image.get_height())).g

func vehicle_hit(p,a:Vector3,b:Vector3)->Dictionary:
	var result={}
	for obj in skins.get(p.node.get_instance_id(),p.get("deform",[])):
		if not obj.is_visible_in_tree():continue
		var hit=surface(obj,a,b,true)
		if not hit:continue
		if obj.has_meta("bus_damage") and obj.get_meta("bus_damage").broken(hit.local):continue
		b=hit.point
		var mat=obj.get_active_material(0)
		# Replacement assets can opt in without any dependence on UV or paint.
		var label=String(obj.get_meta("impact_surface","")).to_lower()
		var title=(String(obj.name)+" "+(mat.resource_name if mat else "")).to_lower()
		if label=="":
			if "glass" in title or "window" in title or "windscreen" in title:label="glass"
			elif "body" in title or "paint" in title:label="body"
		var pane=label=="glass"
		if label=="" and mat is ShaderMaterial and hit.local.y>.92:
			var paint=mat.get_shader_parameter("enamel")
			var orm=mat.get_shader_parameter("packed_orm")
			if paint and orm:
				pane=channel(paint,hit.uv)<.42 and channel(orm,hit.uv)<.56
		if pane and result and obj.has_meta("impact_surface") and not p.node.has_meta("wren"):
			hit.backing=result
		hit.type="car_glass" if pane else "body"
		result=hit
	return result

func wall_hit(raw,dir:Vector3)->Dictionary:
	var loc:Vector3=raw.position
	var node=raw.get("collider")
	var h={"point":loc,"normal":raw.get("normal",-dir),"type":"street" if loc.y<.14 else "stone"}
	if not is_instance_valid(node):return h
	var f
	var i=-1
	var upper=node.has_meta("upper_owner")
	if upper:
		var owner_id=node.get_meta("upper_owner")
		var nearest=INF
		for face in g.facades.faces:
			if not face.get("apex") or face.apex.get_instance_id()!=owner_id:continue
			for j in face.bays.size():
				var delta:Vector3=loc-face.bays[j].at
				delta.y=0.
				if delta.length_squared()<nearest:
					f=face
					i=j
					nearest=delta.length_squared()
	elif node.has_meta("outer_bay"):
		f=g.facades.faces[node.get_meta("outer_bay")]
		i=node.get_meta("outer_index")
	if i<0 or not f.get("apex"):return h
	var bay=f.bays[i]
	if not upper and bay.depth>0.:return h
	var obj=f.apex
	var id=obj.get_instance_id()
	var row="panels" in obj
	if not panel_sets.has(id):prepare_panels(obj)
	var start=loc-dir*.83
	var end=loc+dir*1.03
	for panel in panel_sets[id]:
		if not panel.is_visible_in_tree():continue
		var near=surface(panel,start,end)
		if not near:continue
		if near.point.distance_squared_to(start)<.00001:continue
		var kind=String(panel.name).get_slice("_",1)
		if kind=="Detail" and floori(near.uv.x) not in [1,5]:continue
		var pane=kind in ["Clear","Glass","Glaze","Detail"]
		if pane and upper and (near.point.y<4.55 or near.point.y>(8. if row else 7.48)):continue
		if pane and (obj.upper_broken if upper else obj.shattered)&(1<<bay.slot):continue
		near.type="stone"
		if pane:near.type="upper" if upper else "pane"
		elif kind in ["Brass","Iron","Wood"] or (kind=="Trim" and (near.uv.x<39. or near.uv.x>79.)):near.type="frame"
		near.kind=kind
		near.face=f
		near.index=i
		near.row=row
		h=near
		end=near.point
	return h

func scar(h,material:int,amount:int)->int:
	var obj=h.obj
	var slots=surfaces.get_or_add(obj.get_instance_id(),[])
	var target=-1
	var closest=.29 if material==GLASS else .105
	for i in slots.size():
		if slots[i].material!=material:continue
		var dist=slots[i].anchor.distance_to(h.local)
		if dist<closest:
			closest=dist
			target=i
	if target==-1:
		target=slots.size()
		if target==SLOTS.size():
			var oldest=INF
			target=-1
			for i in slots.size():
				if slots[i].permanent:continue
				if slots[i].tick<oldest:
					target=i
					oldest=slots[i].tick
			if target<0:return 0
		else:slots.append({})
		slots[target]={"anchor":h.local,"wear":0,"material":material,"permanent":false}
	var entry=slots[target]
	if entry.permanent:return 0
	entry.wear=mini(9,entry.wear+amount)
	entry.tick=Engine.get_physics_frames()
	entry.permanent=(material==FRAME and entry.wear>=7) or (material==GLASS and entry.wear>=5)
	if h.has("face"):
		if h.row:
			if obj.has_meta("damage_finish"):
				obj.material_override=obj.get_meta("damage_finish")
				obj.remove_meta("damage_finish")
		else:h.face.apex.promote_finish(h.kind)
	preload("res://scripts/fleet42.gd").activate(obj)
	var at=entry.anchor
	obj.set_instance_shader_parameter(SLOTS[target],Vector4(at.x,at.y,at.z,material+entry.wear))
	return entry.wear

func apply(h,mode:int):
	count[mode]+=1
	last=h.type
	var amount=WEAR[mode]
	var chips=3+amount
	match h.type:
		"lamp":
			g.fixture_damage.strike(h.fixture,amount)
			return
		"upper","pane":
			var wall=h.face.apex
			var bay=h.face.bays[h.index]
			var top=h.type=="upper"
			var bit=1<<bay.slot
			if not top and bay.depth>0.:return
			if ((wall.upper_broken if top else wall.shattered)&bit)!=0:return
			var key=bay.body.get_instance_id()*(1 if top else -1)
			var initial=1 if ((wall.upper_cracks if top else wall.cracked)&bit)!=0 else 0
			var total=panes.get(key,initial)+amount
			panes[key]=total
			if top:wall.shock_window(h.face,h.index,total>=5)
			else:wall.break_pane(bay,2 if total>=5 else 1)
			# Arc glass changes mesh at both stages. Anchor the local chip to
			# the visible variant after the switch, not the original pane.
			if not h.row and bay.slot==0 and h.obj.name.get_slice("_",0) in ["Intact","Cracked","Shattered"]:
				for active in wall.glass[wall.glass_state]:
					if active.name.ends_with("_Clear"):h.obj=active
			scar(h,GLASS,mini(9,total) if total>=5 else amount)
			if total>=5:chips+=9
		"car_glass":
			var stage=scar(h,GLASS,amount)
			if stage==0:return
			if h.has("backing"):scar(h.backing,GLASS,amount)
			if stage>=5:
				chips+=13
				if h.obj.has_meta("bus_damage"):h.obj.get_meta("bus_damage").glass_events.append(h.local)
		"body":
			scar(h,METAL,amount)
		"frame":
			var stage=scar(h,FRAME,amount)
			if stage==0:return
			if stage>=7:chips+=9
		"stone":
			if h.has("obj"):scar(h,STONE,amount)
		"street":stamp(h.point,amount)
	spray(h,chips)

# Pool one mesh draw for transient chips, and keep street projections bounded.
func setup_fx():
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	var prism=PrismMesh.new()
	prism.size=Vector3.ONE
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	prism.material=mat
	mm.mesh=prism
	mm.instance_count=LIMIT
	mm.visible_instance_count=0
	dust.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	dust.multimesh=mm
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	var image=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r=Vector2(x-31.5,y-31.5).length()/32.*rng.randf_range(.83,1.2)
			var c=Color("1a1513") if r<.44 else Color("998575")
			c.a=(1.-smoothstep(.35,.97,r))*.92
			image.set_pixel(x,y,c)
	image.generate_mipmaps()
	stamp_tex=ImageTexture.create_from_image(image)
	g.roadbed.surface_changed.connect(clear_patch)
	for k in 4:
		var player=AudioStreamPlayer3D.new()
		var clip=AudioStreamWAV.new()
		clip.mix_rate=22050
		clip.format=AudioStreamWAV.FORMAT_16_BITS
		var data=PackedByteArray()
		data.resize(8000)
		var low=0.
		for i in 4000:
			var t=i/22050.
			var n=rng.randf_range(-1.,1.)
			low=lerpf(low,n,.21)
			var hit=low*exp(-t*38.)
			if k==0:hit+=(.17*sin(t*13190.)+.14*sin(t*17800.)+.25*n)*exp(-t*23.)
			if k==1:hit+=.39*sin(t*7430.)*exp(-t*32.)
			if k==2:hit+=.36*sin(t*1010.)*exp(-t*49.)
			if k==3:hit+=.48*n*exp(-t*57.)
			data.encode_s16(2*i,int(clampf(hit,-1.,1.)*26000.))
		clip.data=data
		player.stream=clip
		player.volume_db=-10.
		player.unit_size=17.
		add_child(player)
		clips.append(player)
	set_process(false)

func clear_patch(center):
	for d in stamps:
		if d.global_position.distance_squared_to(center)<12.:d.hide()

func stamp(point,amount):
	if stamps.size()<24:
		var d=Decal.new()
		d.texture_albedo=stamp_tex
		d.cull_mask=g.roadbed.ASPHALT_RECEIVER|g.roadbed.PAVING_RECEIVER
		add_child(d)
		stamps.append(d)
	var item=stamps[stamp_index]
	stamp_index=(stamp_index+1)%24
	item.global_position=point
	var side=.16+.048*amount
	item.size=Vector3(side,.29,side)
	item.rotation.y=rng.randf_range(0.,TAU)
	item.show()

func spray(h,n):
	var kind=3
	if h.type in ["pane","upper","car_glass"]:kind=0
	if h.type=="body" or h.get("kind","") in ["Brass","Iron"]:kind=1
	elif h.type=="frame":kind=2
	if not g.motors.muted:
		clips[kind].global_position=h.point
		clips[kind].pitch_scale=rng.randf_range(.89,1.12)
		clips[kind].play()
	for i in n:
		var v=(h.normal*1.8+Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.2,1.9),rng.randf_range(-1.,1.)))*rng.randf_range(.61,1.65)
		var item={"pos":h.point+h.normal*.025,"v":v,"age":0.,"life":rng.randf_range(.12,.26) if kind==1 else rng.randf_range(.2,.57),"kind":kind}
		if bits.size()<LIMIT:bits.append(item)
		else:
			bits[cursor]=item
			cursor=(cursor+1)%LIMIT
	set_process(true)

func _process(dt):
	var mm=dust.multimesh
	for j in range(bits.size()-1,-1,-1):
		var item=bits[j]
		item.age+=dt
		if item.age>=item.life or item.pos.y<-.08:
			bits.remove_at(j)
			continue
		item.v.y-=dt*9.8
		item.pos+=item.v*dt
	for i in bits.size():
		var b=bits[i]
		var fade=1.-b.age/b.life
		var streak=b.kind==1
		var scale3=Vector3(.026,.023,.19) if streak else Vector3(.047,.032,.084)
		var basis=Basis.looking_at(b.v.normalized(),Vector3.RIGHT).scaled_local(scale3*sqrt(fade))
		var color=[Color("cbe2ec"),Color(3.8,1.45,.32),Color("ab7748"),Color("998774")][b.kind]
		mm.set_instance_transform(i,Transform3D(basis,b.pos))
		mm.set_instance_color(i,color*(.42+.58*fade))
	mm.visible_instance_count=bits.size()
	if bits.is_empty():set_process(false)
