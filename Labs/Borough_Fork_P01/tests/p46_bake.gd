extends SceneTree
# Offline only. Cut original triangles at door seams. Preserve the baked
# tangent frame, UV and vertex normals. UV2 stores hinge group and leaf.
const DIR="res://assets/borough/Panel46/"
var st:SurfaceTool
var counts:Dictionary
var cuts:Array
var truck:bool
var bench_total=0
# Split the baked double bench at the centre of its two seat positions.
func seat(poly):
	var mid=(poly[0][0]+poly[1][0]+poly[2][0])/3.
	var level=int(mid.y>2.3)
	var j=roundi((3.846-mid.z)/.704)
	if j<0 or j>=12:return false
	var z=3.846-j*.704
	var base=.35 if level==0 else 2.387
	if level==0 and ((mid.x>0 and absf(-z-.13)<.883) or (mid.x<0 and z>1.344)):return false
	if level==1 and mid.x<0 and z>1.57:return false
	for v in poly:
		var p=v[0]
		if absf(p.x)<.342 or absf(p.x)>1.192 or p.y<base+.418 or p.y>base+1.15 or p.z<z-.05 or p.z>z+.429:return false
	var bank=level*2+int(mid.x>0)
	var inner=[]
	var outer=clip(poly,Plane(Vector3(signf(mid.x),0,0),.767),inner)
	emit_poly(inner,Vector2(10+24*bank+2*j,0))
	emit_poly(outer,Vector2(11+24*bank+2*j,0))
	bench_total+=1
	return true


func box(code,leaf,x0,x1,y0,y1,z0,z1,extra=[]):
	var planes=[Plane(Vector3.RIGHT,x0),Plane(Vector3.LEFT,-x1),Plane(Vector3.UP,y0),Plane(Vector3.DOWN,-y1),Plane(Vector3.BACK,z0),Plane(Vector3.FORWARD,-z1)]
	cuts.append([Vector2(code,leaf),planes+extra])

func layout(kind):
	cuts=[]
	truck=kind=="truck"
	for s in [-1,1]:
		match kind:
			"suv":
				box(1,s,.69 if s>0 else -1.2,1.2 if s>0 else -.69,.36,1.71,-1.018,.31,[Plane(Vector3(0,-.74,1).normalized(),-1.89/sqrt(1.+.74*.74))])
			"van":
				box(1,s,.76 if s>0 else -1.23,1.23 if s>0 else -.76,.315,2.15,-1.32,-.293)
				box(2,s,0 if s>0 else -.773,.773 if s>0 else 0,.456,2.35,2.47,3.)
			"truck":
				box(1,s,.96 if s>0 else -1.4,1.4 if s>0 else -.96,.948,2.45,-3.36,-1.745)
	if kind=="suv":
		box(2,0,-.732,.732,.596,1.78,1.50,2.6,[Plane(Vector3(0,.85,1).normalized(),2.965/sqrt(1.+.85*.85))])
	elif truck:
		box(2,0,-1.025,1.025,1.02,2.965,3.62,3.84)
	elif kind=="bus":
		for pair in [[4.105,4.898,1],[-.761,.511,3],[-4.908,-4.105,2]]:
			var mid=(pair[0]+pair[1])*.5
			box(pair[2],-1,1.072,1.36,.235,2.244,pair[0]-.026,mid)
			box(pair[2],1,1.072,1.36,.235,2.244,mid,pair[1]+.026)

func clip(poly,plane,other):
	var result=[]
	var a=poly.back()
	var h=plane.distance_to(a[0])
	for b in poly:
		var d=plane.distance_to(b[0])
		if (d<0.)!=(h<0.):
			var t=h/(h-d)
			var v=[a[0].lerp(b[0],t),a[1].lerp(b[1],t),a[2].lerp(b[2],t),a[3].lerp(b[3],t)]
			result.append(v)
			other.append(v)
		if d>=0.:result.append(b)
		else:other.append(b)
		a=b
		h=d
	return result

func emit_poly(poly,tag):
	if poly.size()<3:return
	for i in range(1,poly.size()-1):
		if (poly[i][0]-poly[0][0]).cross(poly[i+1][0]-poly[0][0]).length_squared()<1.e-17:continue
		counts[tag]=counts.get(tag,0)+1
		for v in [poly[0],poly[i],poly[i+1]]:
			var normal=v[1].normalized()
			var tan=Vector3(v[3].x,v[3].y,v[3].z)
			tan=(tan-normal*normal.dot(tan)).normalized()
			st.set_normal(normal)
			st.set_tangent(Plane(tan,signf(v[3].w)))
			st.set_uv(v[2])
			st.set_uv2(tag)
			st.add_vertex(v[0])

func divide(poly,index):
	if poly.size()<3:return
	for j in range(index,cuts.size()):
		var planes=cuts[j][1]
		var miss=false
		for plane in planes:
			var outside=true
			for v in poly:
				if plane.distance_to(v[0])>=0.:
					outside=false
					break
			if outside:
				miss=true
				break
		if miss:continue
		for plane in planes:
			var other=[]
			poly=clip(poly,plane,other)
			if other.size()>=3:divide(other,j+1)
			if poly.size()<3:return
		emit_poly(poly,cuts[j][0])
		return
	emit_poly(poly,Vector2.ZERO)

func grid(poly,axis,step_size):
	var lo=100.
	var hi=-100.
	for v in poly:
		lo=minf(lo,v[0][axis])
		hi=maxf(hi,v[0][axis])
	var cursor=(floor(lo/step_size)+1)*step_size
	while cursor<hi-.00001:
		var other=[]
		poly=clip(poly,Plane([Vector3.RIGHT,Vector3.UP,Vector3.BACK][axis],cursor),other)
		if other.size()>=3:
			if axis==2 and step_size<.3:grid(other,0,step_size)
			elif axis==2:grid(other,1,.43)
			else:divide(other,0)
		cursor+=step_size
	if axis==2 and step_size<.3:grid(poly,0,step_size)
	elif axis==2:grid(poly,1,.43)
	else:divide(poly,0)

func bake(mesh,kind,label):
	var a=mesh.surface_get_arrays(0)
	var idx=a[Mesh.ARRAY_INDEX]
	var pts=[]
	for i in a[0].size():
		var t=a[Mesh.ARRAY_TANGENT]
		var tan=Vector4(t[i*4],t[i*4+1],t[i*4+2],t[i*4+3]) if t!=null else Vector4(1,0,0,1)
		pts.append([a[0][i],a[1][i],a[Mesh.ARRAY_TEX_UV][i],tan])
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	counts={}
	var n=idx.size() if idx!=null else pts.size()
	for i in range(0,n,3):
		var poly=[]
		for j in 3:poly.append(pts[idx[i+j] if idx!=null else i+j])
		if kind=="bus" and label=="Shell" and seat(poly):continue
		var centroid=(poly[0][0]+poly[1][0]+poly[2][0])/3.
		var top=label=="Bonnet" or (label=="Shell" and centroid.y>1.0 and absf(poly[0][1].y)>.52 and kind!="bus")
		if top and maxf(poly[0][0].distance_to(poly[1][0]),poly[0][0].distance_to(poly[2][0]))>.19:
			grid(poly,2,.155 if truck else .125)
		elif truck and label=="Shell" and maxf(poly[0][0].z,maxf(poly[1][0].z,poly[2][0].z))>-.99 and (poly[0][0].distance_to(poly[1][0])>1.2 or poly[0][0].distance_to(poly[2][0])>1.2):grid(poly,2,.45)
		else:divide(poly,0)
	st.index()
	var out=st.commit()
	print(kind," ",label," ",mesh.get_aabb()," triangles ",n/3," -> ",out.surface_get_array_index_len(0)/3," ",counts.size()," groups, seat tris ",bench_total)
	var err=ResourceSaver.save(out,DIR+kind+"_"+label+".res",ResourceSaver.FLAG_COMPRESS)
	if err:push_error(error_string(err))

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for kind in ["suv","van","truck","bus"]:
		var item=Node3D.new()
		item.set_meta("size",Vector3.ONE)
		layout(kind)
		preload("res://scripts/fleet42.gd").install(item,kind)
		for part in item.get_children():
			if part.name in ["Shell","Windows","LampGlass","Bonnet"]:bake(part.mesh,kind,String(part.name))
			if part.name=="Tyres":
				var a=part.mesh.surface_get_arrays(0)
				for bank in [1.,-1.]:
					var bounds=AABB()
					for p in a[0]:
						if p.x<0. or p.z*bank<0.:continue
						bounds=AABB(p,Vector3.ONE*.0001) if bounds.size==Vector3.ZERO else bounds.expand(p)
					print(kind," axle ",bounds.get_center()," ",bounds.size)
		item.free()
	quit()
