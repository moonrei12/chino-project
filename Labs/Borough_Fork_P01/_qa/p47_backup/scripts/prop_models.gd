extends RefCounted
# The visual parent is the interaction unit. Contents are batched under it.
static func make(g,id:String,p:Vector3,yaw:float=0.):
	var k=g.kit
	var n=k.root(g,id,p,yaw)
	var size=Vector3(.66,.47,.5)
	match id:
		"Delivery":
			k.box(n,Vector3(0,.235,0),size,"b48956")
			for side in [-1,1]:
				k.box(n,Vector3(.165*side,.476,0),Vector3(.322,.012,.5),"c49963")
				k.box(n,Vector3(0,.29,.251*side),Vector3(.09,.36,.006),"d3b688")
			k.box(n,Vector3(0,.486,0),Vector3(.09,.008,.51),"dfc295")
			k.box(n,Vector3(.16,.486,.07),Vector3(.17,.008,.12),"eee0c6")
			for i in 5: k.box(n,Vector3(.11+i*.013,.491,.08),Vector3(.007,.003,.06),"4d4940")
		"FruitCrate":
			size=Vector3(.84,.61,.62)
			k.box(n,Vector3(0,.05,0),Vector3(.81,.07,.58),"735235")
			for side in [-1,1]:
				for other in [-1,1]:
					k.box(n,Vector3(side*.359,.31,other*.25),Vector3(.068,.59,.056),"865936")
				for j in 4:
					var y=.113+j*.14
					var tint=["99633b","bf9054","ac7949","c89558"][j]
					k.box(n,Vector3(0,y,side*.29),Vector3(.84,.112,.035),tint)
					k.box(n,Vector3(.4*side,y,0),Vector3(.037,.112,.55),tint)
					for x in [-.35,.35]: k.cyl(n,Vector3(x,y,side*.31),.012,.011,"+48382a",Vector3(PI/2,0,0))
		"Newspapers":
			size=Vector3(.46,.135,.32)
			for i in 6:
				k.box(n,Vector3(0,.011+i*.022,0),Vector3(.46,.021,.32),"c9bda1" if i%2 else "e1d7bd",Vector3(0,i*.015,0))
			for x in [-.13,.13]: k.box(n,Vector3(x,.138,0),Vector3(.012,.009,.33),"68462d")
			k.box(n,Vector3(0,.14,-.09),Vector3(.21,.004,.038),"49443b")
		"BottlePack":
			size=Vector3(.48,.34,.36)
			for i in 4:
				for j in 3:
					var q=Vector3(i*.115-.17,0,j*.115-.115)
					k.cyl(n,q+Vector3.UP*.117,.049,.233,"~35614b")
					k.cyl(n,q+Vector3.UP*.27,.022,.1,"~20412d")
					k.cyl(n,q+Vector3.UP*.32,.026,.026,"+cbaa58")
					k.cyl(n,q+Vector3.UP*.13,.05,.078,"c7b77c")
		"Planter":
			size=Vector3(.65,.62,.65)
			k.cyl(n,Vector3.UP*.245,.26,.49,"9c5037")
			k.cyl(n,Vector3.UP*.46,.31,.1,"c37550")
			k.cyl(n,Vector3.UP*.51,.26,.026,"47382d")
			for j in 13:
				var a=j*2.4
				k.box(n,Vector3(.15*cos(a),.59,.15*sin(a)),Vector3(.08,.04,.31),"708244" if j%2 else "435735",Vector3(-.5,-a+PI/2,0))
		_: assert(false,id)
	n.set_meta("catalog",id)
	n.set_meta("size",size)
	g._register_prop("case",n,size.x*.5,size.z*.5,false)
	return g.props.back()

static func populate(g):
	var ids=["FruitCrate","Delivery","Newspapers","BottlePack","Planter"]
	for i in ids.size():
		make(g,ids[i],Vector3(-26.4+i*1.08,.244,16.45),.2*i)
		make(g,ids[i],Vector3(-14.15-i*.81,.244,23.57),-.24*i)
		make(g,ids[i],Vector3(7.15,.01,24.9-i*.92),.28*i)
	# A second group beside the shop entrance can be reached from the street.
	make(g,"Delivery",Vector3(-10.05,.08,17.25),.34)
	make(g,"Newspapers",Vector3(-10.02,.08,16.49),-.26)
	make(g,"FruitCrate",Vector3(-9.96,.08,15.52),.18)
	if g.get_tree().get_meta("lab_course",0)==5:
		for j in 5:
			for side in [-1,1]:
				var q=make(g,ids[j],Vector3(side*1.25,.01,29.-j*2.05),side*.23)
				q.demo=true
				q.start_fire=j==0 or j==1
	g.kit.flush()
