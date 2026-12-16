extends RefCounted
# Stock brick and slate share local coordinates and the same building state.
# Keep the original LOD thresholds and index streams, including the shadow mesh.
# Unsupported import layouts fall back to the original independent drawables.
static func merge_rows(wall:ArrayMesh, roof:ArrayMesh) -> ArrayMesh:
	var combined=combine(wall,roof,false)
	if not combined:return null
	if wall.shadow_mesh and roof.shadow_mesh:
		var shadow=combine(wall.shadow_mesh,roof.shadow_mesh,true)
		if not shadow:return null
		combined.shadow_mesh=shadow
	combined.set_meta("wall_surface",wall)
	return combined

static func combine(wall:ArrayMesh,roof:ArrayMesh,shadow:bool):
	var streams=[]
	var levels=[]
	var sizes=[]
	var edges:Dictionary={}
	for mesh in [wall,roof]:
		if mesh.get_surface_count()!=1 or mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES or mesh.get_blend_shape_count()!=0:return null
		var a=mesh.surface_get_arrays(0)
		if a[Mesh.ARRAY_INDEX]==null:return null
		for i in range(1,Mesh.ARRAY_INDEX):
			if shadow or i>=Mesh.ARRAY_TEX_UV2:
				if a[i]!=null:return null
			elif a[i]==null:return null
		var count=a[Mesh.ARRAY_VERTEX].size()
		var raw=mesh.get("_surfaces")
		if count>=65536 or not raw is Array or raw.size()!=1:return null
		var lods=raw[0].get("lods",[])
		if lods.size()%2:return null
		var parts={}
		for j in range(0,lods.size(),2):
			if typeof(lods[j])!=TYPE_FLOAT or not lods[j+1] is PackedByteArray:return null
			var data:PackedByteArray=lods[j+1]
			if data.size()%6:return null
			var indices:=PackedInt32Array()
			for off in range(0,data.size(),2):
				var index=data.decode_u16(off)
				if index>=count:return null
				indices.append(index)
			parts[lods[j]]=indices
			edges[lods[j]]=true
		levels.append(parts)
		streams.append(a)
		sizes.append(count)
	var a=streams[0]
	var b=streams[1]
	var lods={}
	var thresholds=edges.keys()
	thresholds.sort()
	var w=a[Mesh.ARRAY_INDEX]
	var r=b[Mesh.ARRAY_INDEX]
	for distance in thresholds:
		w=levels[0].get(distance,w)
		r=levels[1].get(distance,r)
		lods[distance]=join_indices(w,r,sizes[0])
	a[Mesh.ARRAY_INDEX]=join_indices(a[Mesh.ARRAY_INDEX],b[Mesh.ARRAY_INDEX],sizes[0])
	for i in Mesh.ARRAY_INDEX:
		if a[i]!=null:a[i].append_array(b[i])
	if not shadow:
		var flag:=PackedVector2Array()
		flag.resize(sizes[0]+sizes[1])
		for i in range(sizes[0],flag.size()):flag[i]=Vector2.RIGHT
		a[Mesh.ARRAY_TEX_UV2]=flag
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],lods)
	return result

static func join_indices(w:PackedInt32Array,r:PackedInt32Array,offset:int):
	var indices=w.duplicate()
	for idx in r:indices.append(idx+offset)
	return indices
