extends SceneTree

# Offline paint masks in Apex metres. No gameplay RNG or runtime texture generation.
const DIR="res://assets/borough/"
const RES=1536
const PPM=64.
var grain:=FastNoiseLite.new()
var rng:=RandomNumberGenerator.new()
var mask:=Image.create_empty(RES,RES,false,Image.FORMAT_RGBA8)

func save_map(img:Image,key:String):
	img.generate_mipmaps()
	var error=ResourceSaver.save(ImageTexture.create_from_image(img),DIR+key+".res",ResourceSaver.FLAG_COMPRESS)
	if error!=OK:
		push_error(key)
		quit(1)

func field(x:float,y:float,s:float)->float:
	return grain.get_noise_2d(x*s,y*s)

# Irregular elliptical droplets and dry brush marks; varying width across each stroke.
func dab(c:Vector2,size:Vector2,angle:float,amount:float):
	var p=(c+Vector2(10,4))*PPM
	var axis=Vector2.from_angle(angle)
	var radius=size*PPM
	var span=radius.x+radius.y+2.
	for j in range(maxi(0,int(p.y-span)),mini(RES,int(p.y+span+1))):
		for i in range(maxi(0,int(p.x-span)),mini(RES,int(p.x+span+1))):
			var d=Vector2(i,j)-p
			var u=d.dot(axis)/radius.x
			var v=d.dot(axis.orthogonal())/radius.y
			var f=field(i,j,.087)
			var edge=u*u+v*v+.25*f+.28*field(i,j,.41)
			var a=amount*(1.-smoothstep(.68,1.14,edge))*(.95+.13*f+.12*field(i,j,.68))
			if a<=0.:continue
			var m=mask.get_pixel(i,j)
			m.b=maxf(m.b,a)
			mask.set_pixel(i,j,m)

func ground():
	for j in RES:
		var z=j/PPM-4.
		for i in RES:
			var x=i/PPM-10.
			var fade=smoothstep(0.,1.1,minf(minf(x+10.,14.-x),minf(z+4.,20.-z)))
			var salt=field(x,z,21.)
			var g=field(x,z,4.6)
			var n=field(x,z,.85)
			var breakup=.32*n+.16*g+.08*salt
			# A pair of braking tyres, feathered edges with intermittent ribs.
			var dist=Vector2(x-21.,z-17.).length()-16.
			var tire=absf(dist)-.827+.008*g
			var t=1.-smoothstep(.093,.137,absf(tire)+.019*salt)
			var slip=(.81+.12*g+.18*salt+.10*n+.23*sin(149.*tire)+.14*sin(266.*tire))
			var rubber=t*slip*smoothstep(1.,6.,z)*(1.-smoothstep(15.4,19.4,z+dist))*(.95+.09*cos(4.7*z))
			# Road film around bus, a slick by the drain and a shallow kerb runnel.
			var rim=Vector2(x+.29,z-.30).length()-4.3
			var run=absf(rim-.61)+.32*absf(sin(1.26*x+.63*z))+.16+.16*absf(n)+absf(x)*.077
			var bus=Vector2((x-10.25)*.75,(z-6.3)*.47).length()
			var spot=Vector2((x+4.88)*.52,(z-7.17)*1.04).length()
			var water=1.-smoothstep(.57,.81,minf(run,minf(bus,spot))+1.27*breakup)
			var grime=(1.-smoothstep(.12,1.03,absf(rim-.12)+breakup))*(.59+.36*g+.35*n)*(1.-smoothstep(2.1,4.,absf(x)))
			grime+=.58*(1.-smoothstep(.2,1.12,absf(Vector2(x,z).length()-2.61)+breakup))
			grime+=.75*(1.-smoothstep(.68,1.45,spot+breakup))
			mask.set_pixel(i,j,Color(rubber,water*(.89+.13*salt),0.,grime*(.77+.25*g+.26*salt))*fade)
	# A broken smear runs from the stone pier down the pavement, across the kerb
	# to the crossing. Narrow bristle streaks and a secondary, older stain.
	dab(Vector2(-1.18,3.26),Vector2(.57,.29),2.56,.88)
	dab(Vector2(-.9,3.11),Vector2(.28,.24),1.,.96)
	dab(Vector2(-2.74,5.83),Vector2(.52,.35),1.82,1.)
	dab(Vector2(-3.,6.21),Vector2(.43,.17),2.2,.82)
	for i in 130:
		var t=rng.randf()
		var q=Vector2(-1.14-1.58*t-.17*sin(t*5.),3.22+2.68*t)
		q.x+=rng.randfn(0.,.117)
		dab(q,Vector2(rng.randf_range(.05,.40),rng.randf_range(.009,.052)),2.11+.24*cos(t*5.)+rng.randfn(0.,.061),rng.randf_range(.27,.86))
	for i in 350:
		var t=rng.randf_range(-.2,1.45)
		var q=Vector2(-1.1-1.59*t,3.22+2.68*t)+Vector2(rng.randfn(0.,.4),rng.randfn(0.,.23))
		var r=.012+.073*pow(rng.randf(),4.)
		dab(q,Vector2(r*1.38,r),2.18+rng.randfn(0.,.39),rng.randf_range(.46,1.))
	# A few transfer scuffs trailing across the broken white line.
	for i in 21:
		var t=rng.randf()
		var q=Vector2(-2.86-t*2.53,6.22+1.54*t)
		q+=Vector2(rng.randfn(0.,.10),rng.randfn(0.,.12))
		dab(q,Vector2(rng.randf_range(.065,.25),rng.randf_range(.019,.061)),2.59+rng.randfn(0.,.12),.87-.41*t)
	for i in 145:
		var t=rng.randf()
		var q=Vector2(-2.86-t*2.98,6.22+1.75*t)
		q+=Vector2(rng.randfn(0.,.21),rng.randfn(0.,.23))
		var r=rng.randf_range(.014,.059)
		dab(q,Vector2(1.46*r,r),2.65,.89-.4*t)
	save_map(mask,"EscapeGround")

func relief(key:String,w:int,h:int,wall:bool):
	var albedo=Image.create_empty(w,h,false,Image.FORMAT_RGBA8)
	var orm=Image.create_empty(w,h,false,Image.FORMAT_RGB8)
	var normal=Image.create_empty(w,h,false,Image.FORMAT_RGB8)
	for j in h:
		for i in w:
			var x=float(i)/w-.5
			var y=float(j)/h-.5
			var f=field(i,j,.19)
			var g=field(i,j,.046)
			var a=0.
			if wall:
				# Finger-width drag and rain runs on the outside face of stone only.
				var line=x+.125*sin(5.*y)+.019*g
				a=1.-smoothstep(.19,.35,Vector2(line*.88,(y+.13)*1.7).length()+.07*g+.062*f)
				a*=.71+.17*sin(49.*line)+.15*f
				for k in 4:
					var x0=-.22+.126*k
					a=maxf(a,(1.-smoothstep(.005,.025,absf(x-x0+.009*g+.02*sin(8.*y))))*(1.-smoothstep(.09+.07*k,.16+.07*k,y))*smoothstep(-.19,-.035,y)*(.79+.21*f))
			else:
				var toe=Vector2(x/.41,(y+.182)/.28).length()
				var heel=Vector2((x-.032)/.344,(y-.30)/.16).length()
				var tread=float(fposmod((y-.09*absf(x))*18.,1.)>=.26)
				a=(1.-smoothstep(.87,1.,minf(toe,heel)+.14*g))*(.42+.58*tread)*(.75+.36*f+.29*g)
			a*=1.-smoothstep(.43,.50,maxf(absf(x),absf(y)))
			var rgb=Color("761d11") if wall else Color("3d1f14")
			albedo.set_pixel(i,j,Color(rgb.r,rgb.g,rgb.b,a))
			orm.set_pixel(i,j,Color(.84,.42+.17*g if wall else .27+.16*g,0.))
			var v=Vector3(.13*f,.11*field(j,i,.17),1.).normalized()*.5+Vector3.ONE*.5
			normal.set_pixel(i,j,Color(v.x,v.y,v.z))
	save_map(albedo,key+"Color")
	save_map(orm,key+"ORM")
	save_map(normal,key+"Normal")

func _initialize():
	grain.seed=7293
	grain.frequency=1.
	grain.fractal_octaves=2
	rng.seed=1923
	ground()
	relief("Pier",96,256,true)
	relief("Sole",64,128,false)
	print("BAKE DONE")
	quit()
