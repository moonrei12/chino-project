extends RefCounted
# Offline only. Identify the disconnected coachwork, hardware and glazing by
# island bounds. Split just the lower hatch seam where it shares the tail skin.
static func tag(v:Array,idx:PackedInt32Array,n:Array,uv:Array,c:Array,t:Array,rims:Array)->PackedByteArray:
	var parent=range(v.size())
	for k in range(0,idx.size(),3):
		var a=_root(parent,idx[k])
		parent[_root(parent,idx[k+1])]=a
		parent[_root(parent,idx[k+2])]=a
	var bounds={}
	for i in v.size():
		var root=_root(parent,i)
		if not bounds.has(root):bounds[root]=AABB(v[i],Vector3.ZERO)
		else:bounds[root]=bounds[root].expand(v[i])
	var result=PackedByteArray()
	result.resize(v.size())
	var split={}
	for k in range(0,idx.size(),3):
		var b=bounds[_root(parent,idx[k])]
		var lo=b.position
		var hi=b.end
		var p=(v[idx[k]]+v[idx[k+1]]+v[idx[k+2]])/3.
		# Front door including the mirror, handle, window rubber and pane.
		var door=(lo.x>.695 or hi.x<-.695) and lo.z>=-.928 and hi.z<=.215 and lo.y>.18 and hi.y>.72 and lo.z<.196
		var hatch=lo.z>1.46 and hi.y>1.09 and maxf(absf(lo.x),absf(hi.x))<.77
		var rear_skin=lo.z>1.89 and hi.z>2.17 and hi.y<1.09
		if rear_skin:
			# The wraparound lamp spans the hatch and quarter panel. Cut
			# through both at the same longitudinal panel gap before rotation.
			var lamp=lo.y>.82 and b.size.x>.49
			var inner_fitting=b.size.x<1.65 and lo.y>.488 and maxf(absf(lo.x),absf(hi.x))<.675
			var width=.645 if p.y>.817 else .467+.56*(p.y-.492)
			hatch=inner_fitting or (p.y>.502+.033*absf(p.x) and absf(p.x)<width and p.z>2.176)
			if lamp:hatch=absf(p.x)<.645
		# The dashboard projects under the bonnet. Keep its leading edge below the skin.
		var dash=lo.z> -1.06 and lo.z< -1.035 and hi.y<.912 and lo.y>.69
		# Separate the centre bonnet from the shared wing skin along the
		# existing pressed seam. Keep the lamps, scuttle and wipers fixed.
		var bonnet=lo.z< -2.23 and hi.z> -1.0 and hi.z< -.91 and lo.y>.715 and b.size.x>1.65 and p.z> -2.155 and absf(p.x)<.742
		if not door and not hatch and not dash and not bonnet:continue
		for j in range(k,k+3):
			var i=idx[j]
			if bonnet or (hatch and rear_skin):
				if not split.has(i):
					split[i]=v.size()
					v.append(v[i])
					n.append(n[i])
					uv.append(uv[i])
					rims.append(rims[i])
					if c.size():c.append(c[i])
					if t.size():
						for h in 4:t.append(t[i*4+h])
					result.append(0)
				i=split[i]
				idx[j]=i
			result[i]=4 if bonnet else (1 if door else (3 if dash else 2))
	return result

static func _root(p:Array,i:int)->int:
	while p[i]!=i:
		p[i]=p[p[i]]
		i=p[i]
	return i
