from pathlib import Path
import shutil
backup=Path('_qa/p17_backup')
backup.mkdir(exist_ok=False)
def edit(name,changes):
 p=Path(name)
 shutil.copy2(p,backup/p.name)
 data=p.read_bytes()
 s=data.decode().replace('\r\n','\n')
 for a,b in changes:
  assert s.count(a)==1,(name,a)
  s=s.replace(a,b)
 if b'\r\n' in data:s=s.replace('\n','\r\n')
 p.write_bytes(s.encode())

edit('scripts/roadbed.gd',[
 ('var flat:=MultiMesh.new()', '''# Additive visual layers. Keep layer 1 for the camera, lights and probes.
const ASPHALT_RECEIVER=1<<16
const PAVING_RECEIVER=1<<17
var flat:=MultiMesh.new()
# Physics keys stay stable when a rendered tile leaves the dense prefix.
var slot_for_key:=PackedInt32Array()
var key_for_slot:=PackedInt32Array()'''),
 ('tiles.multimesh=flat','''if fork_layout:
		tiles.layers|=ASPHALT_RECEIVER
		slot_for_key.resize(flat.instance_count)
		for i in flat.instance_count:slot_for_key[i]=i
		key_for_slot=slot_for_key.duplicate()
		flat.visible_instance_count=flat.instance_count
	tiles.multimesh=flat'''),
 ('func height_at(p:Vector3)->float:', '''# Only the convex top polygons actually built by fork.sidewalks are used.
# A tile crossing any edge stays in the batch so the bevel has a backing.
func exclude_under_paving(top:Array):
	var poly:=PackedVector2Array()
	for v:Vector3 in top:poly.append(Vector2(v.x,v.z))
	var pad:=HALF+.03
	for key in NX*NZ:
		if slot_for_key[key]<0:continue
		var p:=Vector2((key%NX)*TILE-X0+HALF,int(key/NX)*TILE-Z0+HALF)
		if edge(Vector3(p.x,0.,p.y))>=-3.:continue
		var covered:=true
		for corner in [Vector2(-pad,-pad),Vector2(-pad,pad),Vector2(pad,pad),Vector2(pad,-pad)]:
			if not Geometry2D.is_point_in_polygon(p+corner,poly):
				covered=false
				break
		if covered:_retire_flat(key)

func _retire_flat(key:int):
	if not fork_layout:
		flat.set_instance_transform(key,Transform3D(Basis.IDENTITY,Vector3.DOWN*4.))
		return
	var slot:=slot_for_key[key]
	if slot<0:return
	var tail:=flat.visible_instance_count-1
	if slot!=tail:
		var moved:=key_for_slot[tail]
		flat.set_instance_transform(slot,flat.get_instance_transform(tail))
		key_for_slot[slot]=moved
		slot_for_key[moved]=slot
	slot_for_key[key]=-1
	key_for_slot[tail]=-1
	flat.visible_instance_count=tail

func height_at(p:Vector3)->float:'''),
 ('visible_tile.material_override=mat','visible_tile.material_override=mat\n\t\tif fork_layout:visible_tile.layers|=ASPHALT_RECEIVER'),
 ('cells[key]=visible_tile\n\t\tflat.set_instance_transform(key,Transform3D(Basis.IDENTITY,Vector3.DOWN*4.))','cells[key]=visible_tile\n\t\t_retire_flat(key)')])
edit('scripts/fork.gd',[('walkway.material_override=surf','''walkway.material_override=surf
		walkway.layers|=roadbed.PAVING_RECEIVER
		roadbed.exclude_under_paving(b)''')])
edit('project.godot',[('[layer_names]','[layer_names]\n3d_render/layer_17="Asphalt marks"\n3d_render/layer_18="Paving marks"')])
p=Path('scripts/fork_road.gdshader')
s=p.read_text()
def part(a,b):return s[s.index(a):s.index(b)]
def indent(txt):return ''.join('   '+line for line in txt.splitlines(True))
# Keep all derivatives in uniform control flow, including the anti-aliased bands.
road=part(' float wear=',' float dash=').replace(' vec3 color=',' color=')
road=road.replace(' float freckle=smoothstep(.58,.79,grit.r*.57+patch.b*.43);\n','')
slab=part(' vec2 gap=',' color=mix(color,walkway,').replace('dFdx(slab_uv)*.2125,dFdy(slab_uv)*.2125','slab_dx,slab_dy').replace('band(mod(road.y,.846)-.423,.009)','edging_gap').replace('band(edge+.125,.11)','curb').replace('band(edge+.24,.018)','curb_joint')
new=''' // The original 48 mm transition still evaluates both finishes.
 // Gradients and fwidth-based lines must be computed before divergent branches.
 vec2 dx=dFdx(wp),dz=dFdy(wp);
 vec3 color=vec3(0.);
 vec3 rock=vec3(0.);
'''+part(' float dash=',' color=mix(color,vec3(.46')+''' if(edge>-.024){
    rock=textureGrad(tar,uv,dx*.176,dz*.176).rgb;
    float fine=textureGrad(tar,wp*.61,dx*.61,dz*.61).g;
'''+indent(road+part(' color=mix(color,vec3(.46',' vec2 slab_uv='))+''' }
'''+part(' vec2 slab_uv=',' vec2 gap=')+''' vec2 slab_dx=dFdx(slab_uv)*.2125,slab_dy=dFdy(slab_uv)*.2125;
 float edging_gap=band(mod(road.y,.846)-.423,.009);
 float curb=band(edge+.125,.11);
 float curb_joint=band(edge+.24,.018);
 if(edge<.024){
'''+indent(slab+part(' color=mix(color,walkway,',' color*=1.-.52'))+''' }
'''
edit(str(p),[(part(' vec3 rock=',' vec3 noise='),''),(part(' float wear=',' color*=1.-.52'),new),(' #ifndef FLAT_TERRAIN\n vec2 dx=dFdx(wp),dz=dFdy(wp);\n #endif\n','')])
