extends SceneTree

# Offline pack. Preserve every imported mip, including renormalized vectors.
# R/G tangent X/Y, B ambient occlusion, A roughness. Linear RGBA8.
func _initialize():
	for kind in ["Stock","Slate","Portland"]:
		if not bake(kind):
			push_error("Failed to pack "+kind)
			quit(1)
			return
	print("DONE failures=0")
	quit()

func bake(kind:String) -> bool:
	var base="res://assets/borough/"+kind
	var normal:Image=load(base+"_cast.png").get_image()
	var orm:Image=load(base+"_packed.png").get_image()
	if not normal or not orm or not normal.has_mipmaps() or not orm.has_mipmaps() or normal.get_size()!=orm.get_size():return false
	for img in [normal,orm]:
		if img.is_compressed() and img.decompress()!=OK:return false
		img.convert(Image.FORMAT_RGBA8)
	var pixels=normal.get_data()
	var surface=orm.get_data()
	if pixels.size()!=surface.size():return false
	for i in range(0,pixels.size(),4):
		pixels[i+2]=surface[i]
		pixels[i+3]=surface[i+1]
	var data=Image.create_from_data(normal.get_width(),normal.get_height(),true,Image.FORMAT_RGBA8,pixels)
	var path="res://_qa/"+kind+"_surface.res"
	if ResourceSaver.save(ImageTexture.create_from_image(data),path,ResourceSaver.FLAG_COMPRESS)!=OK:return false
	var saved=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	if not saved or saved.get_image().get_data()!=pixels:return false
	print("TEST ",kind," ",data.get_size()," mip levels ",data.get_mipmap_count()," bytes ",pixels.size())
	return true
