extends SceneTree
# Offline only. Keep the imported positions, skin, UVs, LOD thresholds and
# material. Emit opposite indices on open or inconsistently wound islands.
func root_of(forest:PackedInt32Array,i:int)->int:
	while forest[i]!=i:
		forest[i]=forest[forest[i]]
		i=forest[i]
	return i

func classify(data:PackedByteArray, pos:PackedVector3Array, ids:PackedInt32Array)->PackedByteArray:
	var n=data.size()/6
	var forest=PackedInt32Array()
	forest.resize(n)
	var edge_owner={}
	var balance={}
	var volume=PackedFloat64Array()
	volume.resize(n)
	for i in n:
		forest[i]=i
		var a=data.decode_u16(6*i)
		var b=data.decode_u16(6*i+2)
		var c=data.decode_u16(6*i+4)
		# Imported winding is clockwise in Godot.
		volume[i]=pos[a].dot(pos[c].cross(pos[b]))
		var prev=ids[c]
		for next in [ids[a],ids[b],ids[c]]:
			if prev!=next:
				var key=(mini(prev,next)<<32)|maxi(prev,next)
				if edge_owner.has(key):
					var r=root_of(forest,i)
					var s=root_of(forest,edge_owner[key])
					if r!=s:forest[r]=s
				else:edge_owner[key]=i
				balance[key]=balance.get(key,0)+(1 if next>prev else -1)
			prev=next
	var open={}
	for key in balance:
		if balance[key]!=0:open[root_of(forest,edge_owner[key])]=true
	for i in n:
		var r=root_of(forest,i)
		if r!=i:volume[r]+=volume[i]
	var extra=PackedByteArray()
	for i in n:
		var r=root_of(forest,i)
		if open.has(r) or volume[r]<=0.0000001:
			extra.append_array(data.slice(i*6,i*6+2))
			extra.append_array(data.slice(i*6+4,i*6+6))
			extra.append_array(data.slice(i*6+2,i*6+4))
	return extra

func _initialize():
	var scene=preload("res://assets/borough/Borough_Rows.glb").instantiate()
	var cache=Resource.new()
	var records={}
	for node in scene.find_children("*","MeshInstance3D",true,false):
		if not node.name.begins_with("Row") or not node.name.ends_with("_Trim"):continue
		var m=node.mesh
		var p=m.surface_get_arrays(0)[0]
		var surface=m._surfaces[0]
		assert(p.size()<65536 and surface.index_data.size()==surface.index_count*2)
		var weld={}
		var ids=PackedInt32Array()
		for v in p:ids.append(weld.get_or_add(v,weld.size()))
		var arrays=[surface.index_data]
		for k in range(1,surface.lods.size(),2):arrays.append(surface.lods[k])
		var values=[]
		var counts=[]
		for data in arrays:
			var back=classify(data,p,ids)
			values.append([hash(data),back])
			counts.append([data.size()/6,back.size()/6])
		records[String(node.name)]=[hash(surface.vertex_data),values]
		print(node.name," ",counts)
	cache.set_meta("records",records)
	scene.free()
	var result=ResourceSaver.save(cache,"res://assets/borough/RowSheets.res",ResourceSaver.FLAG_COMPRESS)
	quit(result)
