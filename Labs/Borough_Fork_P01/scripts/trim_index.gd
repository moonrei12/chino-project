extends RefCounted
# Only rewrite index streams of the six verified trim meshes. Import settings,
# LODs and winding are part of the fingerprint. Any mismatch uses the old mesh.
static func build(src:ArrayMesh,record:Array):
	if record.size()!=2 or src.get_surface_count()!=1:return null
	var surfaces=src.get("_surfaces")
	if not surfaces is Array or surfaces.size()!=1:return null
	var s=surfaces[0]
	if not s.has_all(["vertex_count","vertex_data","index_data","index_count"]) or s.vertex_count>=65536 or hash(s.vertex_data)!=record[0]:return null
	var strips=record[1]
	if strips.size()!=1+s.get("lods",[]).size()/2:return null
	for k in strips.size():
		var indices:PackedByteArray=s.index_data if k==0 else s.lods[k*2-1]
		if hash(indices)!=strips[k][0]:return null
		indices.append_array(strips[k][1])
		if k==0:
			s.index_data=indices
			s.index_count=indices.size()/2
		else:s.lods[k*2-1]=indices
	var result=ArrayMesh.new()
	result.set("_surfaces",surfaces)
	if result.get_surface_count()!=1:return null
	result.shadow_mesh=src.shadow_mesh
	return result
