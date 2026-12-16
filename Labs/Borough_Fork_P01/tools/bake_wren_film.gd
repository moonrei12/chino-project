extends SceneTree
# Periodic data texture, linear channels. No runtime baking or per-car images.
const N=512
var rng=RandomNumberGenerator.new()
var stains=PackedFloat32Array()
var grit=PackedFloat32Array()
var fields={}
func field(n:int,x:int,y:int)->float:
	var samples:PackedFloat32Array=fields[n]
	var u=x*float(n)/N
	var v=y*float(n)/N
	var i=int(u)
	var j=int(v)
	var a=(i+1)%n
	var b=(j+1)%n
	var t=smoothstep(0.,1.,u-i)
	return lerpf(lerpf(samples[j*n+i],samples[j*n+a],t),lerpf(samples[b*n+i],samples[b*n+a],t),smoothstep(0.,1.,v-j))

func scatter(out:PackedFloat32Array,x:int,y:int,r:float,amp:float,ring:bool):
	var bound=ceili(r*1.25)
	var squash=rng.randf_range(.76,1.18)
	for j in range(-bound,bound+1):
		for i in range(-bound,bound+1):
			var d=sqrt(i*i+j*j*squash)/r
			if d>1.19:continue
			var idx=posmod(y+j,N)*N+posmod(x+i,N)
			var fade=1.-smoothstep(.50,1.16,d)
			if ring:fade*=.26+.93*smoothstep(.32,.69,d)
			out[idx]=maxf(out[idx],fade*amp)
func _initialize():
	rng.seed=51041
	stains.resize(N*N)
	grit.resize(N*N)
	for n in [4,9,19,38,82,167]:
		var a=PackedFloat32Array()
		a.resize(n*n)
		for i in a.size():a[i]=rng.randf()
		fields[n]=a
	for group in 270:
		var x=rng.randi_range(0,N-1)
		var y=rng.randi_range(0,N-1)
		for k in rng.randi_range(5,28):
			scatter(stains,x+roundi(rng.randfn(0,19)),y+roundi(rng.randfn(0,17)),rng.randf_range(1.2,6.1),rng.randf_range(.32,.92),true)
	for group in 440:
		var x=rng.randi_range(0,N-1)
		var y=rng.randi_range(0,N-1)
		for k in rng.randi_range(9,41):
			var s=rng.randfn(0,18)
			scatter(grit,x+roundi(s),y+roundi(.38*s+rng.randfn(0,6)),.65+3.2*pow(rng.randf(),4.),rng.randf_range(.32,1.),false)
	var im=Image.create(N,N,false,Image.FORMAT_RGBA8)
	for j in N:
		for i in N:
			var broad=.39*field(4,i,j)+.27*field(9,i,j)+.18*field(19,i,j)+.11*field(38,i,j)+.05*field(82,i,j)
			var fine=.33*field(38,i,j)+.3*field(82,i,j)+.22*field(167,i,j)+.15*rng.randf()
			im.set_pixel(i,j,Color(clampf(.5+(broad-.5)*1.75,0.,1.),clampf(.5+(fine-.5)*1.58,0.,1.),stains[j*N+i],grit[j*N+i]))
	im.generate_mipmaps()
	var map=ImageTexture.create_from_image(im)
	var err=ResourceSaver.save(map,"res://assets/borough/Hatch28/Wren_Film.res",ResourceSaver.FLAG_COMPRESS)
	print("FILM ",err)
	quit(err)
