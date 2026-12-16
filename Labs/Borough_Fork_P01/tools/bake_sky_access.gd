extends SceneTree

# Unroll the upper storey faces from the actual shared GLBs. Each texel
# samples the highest occluder along eight azimuths on the visible relief.
const SCALE=16
const STEP=192
const H=192
var atlas=Image.create_empty(1024,576,false,Image.FORMAT_RGBA8)
func _initialize():
	atlas.fill(Color(.5,.5,1.,1.))
	var rows=preload("res://assets/borough/Borough_Rows.glb").instantiate()
	for i in 6:
		bake(rows,"Row"+str(i)+"_",STEP,Vector2i((i%4)*STEP,int(i/4)*H))
	rows.free()
	var corner=preload("res://assets/borough/Borough_Apex.glb").instantiate()
	bake(corner,"",768,Vector2i(0,384))
	corner.free()
	atlas.generate_mipmaps()
	var err=ResourceSaver.save(ImageTexture.create_from_image(atlas),"res://assets/borough/SkyAccess.res",ResourceSaver.FLAG_COMPRESS)
	print("SAVED ",err)
	quit(err)

func bake(model,prefix:String,w:int,offset:Vector2i):
	var faces:=PackedVector3Array()
	for obj in model.find_children(prefix+"*","MeshInstance3D",true,false):
		if obj.mesh.get_aabb().end.y<3.4:continue
		if String(obj.name).get_slice("_",0) in ["Cracked","Shattered","UpperPaper"]:continue
		faces.append_array(obj.mesh.get_faces())
	var tri=TriangleMesh.new()
	assert(tri.create_from_faces(faces))
	var depth:=PackedFloat32Array()
	depth.resize(w*H)
	var count=0
	for i in w:
		var s=(i+.5-w*.5)/SCALE
		var pos=Vector3(s,0,0)
		var front=Vector3.BACK
		if prefix.is_empty():
			var a=clampf(s/2.12,-PI/3.,PI/3.)
			front=Vector3(sin(a),0.,cos(a))
			pos=front*2.12+Vector3(front.z,0,-front.x)*(s-2.12*a)
		for j in H:
			pos.y=3.+(j+.5)/SCALE
			var hit=tri.intersect_segment(pos+front*1.14,pos-front*.72)
			if hit.is_empty():continue
			depth[j*w+i]=front.dot(hit.position-pos)
			count+=1
	print("BAKE ",prefix," hits ",count," / ",w*H)
	if count<w*H*.25:push_error("empty bake");quit(1);return
	var dirs=[Vector2i.RIGHT,Vector2i(1,1),Vector2i.DOWN,Vector2i(-1,1),Vector2i.LEFT,Vector2i(-1,-1),Vector2i.UP,Vector2i(1,-1)]
	for j in range(1,H-1):
		for i in range(1,w-1):
			var chart=depth[j*w+i]+.016
			var bent=Vector2.ZERO
			var access=0.
			for d:Vector2i in dirs:
				var peak=0.
				for step in [1,2,3,5,8,12]:
					var x=i+step*d.x
					var y=j+step*d.y
					if x<0 or y<0 or x>=w or y>=H:break
					peak=maxf(peak,(depth[y*w+x]-chart)*SCALE/step)
				var axis=Vector2(d)
				peak/=axis.length()
				var open=1./(1.+peak*peak)
				access+=open
				bent+=axis.normalized()*open
			var normal=Vector3(bent.x,bent.y,4.).normalized()
			atlas.set_pixel(offset.x+i,offset.y+j,Color(.5+.5*normal.x,.5+.5*normal.y,access/8.,normal.z))
