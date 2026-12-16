extends RefCounted
# Generated triangle lists only. Source positions and index order are preserved.
# Share exact coincident positions across different flat normals, UVs and colours.
static func build(arrays:Array)->ArrayMesh:
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX].duplicate()
	var positions=PackedVector3Array()
	var remap=PackedInt32Array()
	var seen={}
	remap.resize(points.size())
	for i in points.size():
		var p=points[i]
		if not seen.has(p):
			seen[p]=positions.size()
			positions.append(p)
		remap[i]=seen[p]
	for i in indices.size():indices[i]=remap[indices[i]]
	var shadow=[]
	shadow.resize(Mesh.ARRAY_MAX)
	shadow[Mesh.ARRAY_VERTEX]=positions
	shadow[Mesh.ARRAY_INDEX]=indices
	var depth=ArrayMesh.new()
	depth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,shadow)
	result.shadow_mesh=depth
	return result
