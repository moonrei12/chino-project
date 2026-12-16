extends SceneTree
# Offline orthographic relief bake: albedo + roughness, tangent XY + AO + metal.
const N=512
var color=Image.create(N,N,false,Image.FORMAT_RGBA8)
var height=Image.create(N,N,false,Image.FORMAT_RF)
var metal=Image.create(N,N,false,Image.FORMAT_RF)
func box(x,y,w,h,r,z,c,rough=.56,iron=.13):
	var half=Vector2(w,h)*.5
	var base=Vector2(x,y)+half
	var rgb=Color(c)
	rgb.a=rough
	for j in range(maxi(0,int(y)),mini(N,int(y+h+1))):
		for i in range(maxi(0,int(x)),mini(N,int(x+w+1))):
			var a=(Vector2(i,j)-base).abs()-half+Vector2.ONE*r
			var d=r-a.max(Vector2.ZERO).length()-minf(0.,maxf(a.x,a.y))
			if d<=0.:continue
			var v=z-minf(3.,z)*(1.-smoothstep(0.,minf(r,5.),d))
			if height.get_pixel(i,j).r>v:continue
			height.set_pixel(i,j,Color(v,0.,0.))
			color.set_pixel(i,j,rgb)
			metal.set_pixel(i,j,Color(iron,0.,0.))
func bolt(x,y,z,r=6):
	box(x-r,y-r,2*r,2*r,r,z,"9d9a92",.38,.83)
	box(x-3,y-1,6,2,1,z+.2,"322f31",.5,.56)
func pipe(path,r,z,c):
	for k in range(1,path.size()):
		var a=Vector2(path[k-1][0],path[k-1][1])
		var b=Vector2(path[k][0],path[k][1])
		var count=ceili(a.distance_to(b)/1.7)
		for s in count:
			var p=a.lerp(b,float(s)/count)
			box(p.x-r,p.y-r,2*r,2*r,r,z,c,.52,.22)
func sample_h(i,j):
	return height.get_pixel(clampi(i,0,N-1),clampi(j,0,N-1)).r
func _initialize():
	var rng=RandomNumberGenerator.new()
	rng.seed=341
	color.fill(Color("242526"))
	box(6,6,500,500,15,4,"333336")
	for i in 10:box(20+i*48,42,38,419,8,5,"212024")
	# Fan shroud and transverse top rail at the grille.
	box(24,8,464,79,9,10,"19191b")
	for i in 72:box(42+6*i,14,3,61,1,12,"5b5b57",.4,.75)
	box(18,36,476,19,4,15,"37383a")
	for i in 6:bolt(45+i*84,45,18,5)
	for x in [63,449]:
		box(x-53,343,106,106,53,10,"243541")
		box(x-36,360,72,72,36,14,"545153",.36,.7)
		box(x-26,370,52,52,26,16,"202124")
		bolt(x,396,20,10)
	for i in range(4):
		box(144+i*52,89,44,123,21,13,"6a6966",.5,.65)
		box(151+i*52,101,30,84,11,16,"45484a")
	box(113,168,268,218,25,18,"696766",.43,.73)
	box(124,177,244,202,20,22,"29292a")
	box(152,182,140,190,16,24,"404144")
	for j in 9:box(164,196+j*19,116,6,2,27,"81807b",.41,.74)
	box(296,214,59,108,12,26,"393a39")
	box(300,322,43,43,21,28,"111114")
	box(308,339,28,8,3,32,"bb8c32")
	for x in [138,351]:
		for y in [195,358]:bolt(x,y,27)
	# Battery, terminal covers, fusebox, coolant reservoir.
	box(385,113,109,173,9,18,"202324")
	box(394,121,91,154,6,20,"424244")
	box(404,168,68,49,4,22,"a9a8a0")
	for i in 6:box(411,176+i*6,46+i%2*8,3,1,24,"414445")
	for y in [130,237]:box(402,y,42,30,6,25,"8b3027" if y<200 else "1a1b1c")
	box(19,100,86,108,19,16,"998e77")
	box(38,112,43,43,21,19,"293335")
	box(25,222,80,103,10,16,"292b2c")
	for i in 6:box(35+i*11,235,5,70,2,19,"525457")
	for j in 6:box(26,455+j*7,464,3,1,10,"686360")
	pipe([[66,284],[99,356],[146,411],[293,415],[363,360]],12,26,"181a1c")
	for x in [157,166,264,273]:box(x,400,6,28,2,28,"a7a29a",.34,.76)
	pipe([[49,145],[89,128],[113,141],[132,178]],6,25,"242729")
	pipe([[435,247],[465,300],[457,333],[373,416],[340,422]],6,25,"151719")
	pipe([[428,147],[396,103],[275,91],[253,68]],4,26,"763931")
	for i in 3:pipe([[109+i*6,219],[80+i*6,330],[109+i*6,422],[137+i*6,448],[272,448+i*5]],2,28,"77736b")
	var packed=Image.create(N,N,false,Image.FORMAT_RGBA8)
	for j in N:
		for i in N:
			var v=sample_h(i,j)
			var normal=Vector3(sample_h(i-1,j)-sample_h(i+1,j),sample_h(i,j+1)-sample_h(i,j-1),3.3).normalized()
			var occ=0.
			for d in [4,12]:
				occ+=maxf(0.,sample_h(i+d,j)-v)+maxf(0.,sample_h(i-d,j)-v)+maxf(0.,sample_h(i,j+d)-v)+maxf(0.,sample_h(i,j-d)-v)
			var ao=clampf(1.-occ*.018,.32,1.)
			packed.set_pixel(i,j,Color(.5+.5*normal.x,.5+.5*normal.y,ao,metal.get_pixel(i,j).r))
			var c=color.get_pixel(i,j)
			var grain=rng.randf_range(.92,1.08)
			color.set_pixel(i,j,Color(c.r*grain,c.g*grain,c.b*grain,c.a))
	for entry in [[color,"Bay_Color"],[packed,"Bay_Structure"]]:
		entry[0].generate_mipmaps()
		var tex=ImageTexture.create_from_image(entry[0])
		if ResourceSaver.save(tex,"res://assets/borough/Hatch28/"+entry[1]+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
	color.save_png("res://_qa/p34bay.png")
	print("BAKED ",N)
	quit()
