extends SceneTree
# Run after importing the source maps. Preserve each original mip instead of
# regenerating normals from a packed RGB image. No gamma conversion.
const TARGET="res://assets/borough/AsphaltSurface.res"

func _initialize():
	var normal=load("res://assets/southwark/asphalt_normal.png").get_image()
	var orm=load("res://assets/southwark/asphalt_orm.png").get_image()
	if normal.get_size()!=orm.get_size() or normal.get_mipmap_count()!=orm.get_mipmap_count() or not normal.has_mipmaps():
		push_error("Expected equal size and mip chains")
		quit(1)
		return
	print("INPUT ",normal.get_size()," levels ",normal.get_mipmap_count()+1," formats ",normal.get_format()," ",orm.get_format())
	normal.convert(Image.FORMAT_RGBA8)
	orm.convert(Image.FORMAT_RGBA8)
	var a:PackedByteArray=normal.get_data()
	var b:PackedByteArray=orm.get_data()
	var pixels:=a.size()>>2
	var out:=PackedByteArray()
	out.resize(pixels*4)
	for i in range(0,a.size(),4):
		out[i]=a[i]
		out[i+1]=a[i+1]
		out[i+2]=b[i+1]
		out[i+3]=255
	var img=Image.create_from_data(normal.get_width(),normal.get_height(),true,Image.FORMAT_RGBA8,out)
	if not ("verify" in OS.get_cmdline_user_args()):
		var err=ResourceSaver.save(ImageTexture.create_from_image(img),TARGET,ResourceSaver.FLAG_COMPRESS)
		if err!=OK:
			push_error(error_string(err))
			quit(1)
			return
	var packed=ResourceLoader.load(TARGET,"",ResourceLoader.CACHE_MODE_IGNORE).get_image()
	var exact=packed.get_size()==normal.get_size() and packed.get_mipmap_count()==normal.get_mipmap_count() and packed.get_data()==out
	print("MATCH ",exact," texels ",pixels," bytes ",out.size())
	quit(0 if exact else 1)
