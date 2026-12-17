extends RefCounted
# Compact cutaway of the ticket hall, blue concourse and twin platforms.
var l
var a
func build(level):
	l=level
	a=l.props
	paving(-4,-1.1,-45.95,11.9)
	paving(-8,-54.1,-98.95,9.5)
	paving(-8,-99.,l.END_Z+.05,11.9)
	ticket_hall()
	blue_hall()
	platforms()

func paving(y,start,end,radius):
	var span=start-end
	var mid=(start+end)*.5
	for j in range(-int(radius),int(radius)+1):
		a.piece(j,.003,mid,.014,.004,span,"404d54")
	for j in ceili(span):
		a.piece(0,.0035,start-j,2.*radius,.004,.014,"404d54")
	for side in [-1,1]:
		for j in range(0,45,3):
			a.piece(side*(radius-.4),.009,start-j-.2,.3,.015,.53,"323f49")
			for line in 4:a.piece(side*(radius-.4),.019,start-j-.38+line*.11,.25,.009,.024,"788b90")
	a.finish(l,Vector3(0,y,0))

func board(x,z,width,text,hue="f5f5e4",y=1.55):
	l.block(l.world(Vector2(x,z),y),Vector3(width,.54,.09),"101e32")
	l.block(l.world(Vector2(x,z),y-.245),Vector3(width,.038,.105),"8197a6",.35)
	var sign=l.sign_at(Vector2(x,z+.06),text,hue,.0061,y)
	sign.rotation.x=0.
	sign.outline_size=1
	sign.pixel_size=minf(.0061,width/(text.length()*31.))

func ticket_hall():
	# Ticket office with a glazed curved counter. The middle aisle stays open.
	var center=Vector2(4.65,-4.05)
	l.walls.append(Rect2(center-Vector2(1.23,1.23),Vector2(2.46,2.46)))
	for k in 24:
		var r=TAU*k/24.
		for layer in [[1.26,.47,.94,"819da2"],[1.38,.98,.1,"ced9ce"],[1.24,1.52,1.02,"285366"],[1.29,2.08,.2,"204273"],[1.3,2.24,.1,"b0cac7"]]:
			var radius=layer[0]
			a.piece(sin(r)*radius,layer[1],cos(r)*radius,radius*.267,layer[2],.12,layer[3],r)
		a.piece(sin(r)*1.27,1.55,cos(r)*1.27,.033,1.03,.13,"96b5bc",r)
	a.piece(0,1.13,0,.36,2.26,.36,"d8e3de")
	a.finish(l,l.world(center))
	l.light_at(4.5,-4,"a4e4f0",5.,6.)
	board(4.65,-2.76,2.26,"Information","ecfeff",2.08)
	for k in 80:
		var r=TAU*k/80.
		for radius in [4.17,4.34]:
			var p=Vector2(sin(r),cos(r))*radius+Vector2(0,-5.8)
			a.piece(p.x,.013,p.y,.342,.008,.065,"95b7be",r)
	# Alternating steel paddles and wide step-free lane.
	for x in [-10.8,-9.,-7.2,-5.4,-3.6,-1.8,1.8,3.6,5.4,7.2,9.,10.8]:
		var gate=Rect2(x-.24,-10.1,.48,1.92)
		l.add_prop_obstacle(gate,1.105)
		a.piece(x,.5,-9.14,.48,.97,1.92,"687d87")
		a.piece(x,1.,-9.14,.47,.08,1.88,"bbc6c4")
		a.piece(x,1.058,-8.55,.36,.045,.48,"172d3b")
		a.piece(x,1.09,-8.5,.225,.03,.22,"efb844")
		a.piece(x,.82,-8.15,.26,.27,.065,"112431")
		a.piece(x,.82,-8.11,.17,.08,.025,"70f6bf")
		for d in [-1,1]:a.piece(x+d*.26,.58,-9.2,.048,.79,.82,"2b4a70")
	for side in [-1,1]:
		for j in range(3):
			var x=side*(7.3+1.35*j)
			l.walls.append(Rect2(x-.59,-1.99,1.18,.83))
			a.piece(x,1.,-1.59,1.18,2.,.83,"3f6287")
			a.piece(x,1.32,-1.15,.95,.99,.09,"253549")
			a.piece(x,1.39,-1.08,.67,.44,.05,"78d3dd")
			a.piece(x,.64,-1.13,.84,.22,.12,"162636")
		l.light_at(side*3,-9,"c5e1ef",5.1,8.4)
		l.light_at(side*9,-5,"f1dcba",4.,6.)
	a.finish(l,Vector3(0,-4,0))
	l.sign_at(Vector2(0,-5.15),"SOUTHWARK","e0f1ea",.012)
	l.sign_at(Vector2(0,-5.98),"T I C K E T   H A L L","96c5ce",.0058)
	l.sign_at(Vector2(0,-10.9),"▲    Jubilee line","ffd998",.008)
	board(-8.3,-12.25,3.15,"STAFF  /  Service")
	board(8.3,-12.25,3.15,"+   First aid")
	board(9,-21.26,3.85,"STAFF ONLY   /   Stores")
	l.sign_at(Vector2(-4.44,-13.95),"◀  STAFF","ffce8a",.006)
	l.sign_at(Vector2(4.44,-13.95),"FIRST AID  ▶","adead3",.0058)

func blue_hall():
	# Three passageways down from the blue glass concourse.
	for side in [-1,1]:
		for j in 16:
			var z=-29.4-j*1.03
			var u=(j-7.5)/7.5
			var x=side*(9.-4.5*u*u)
			var yaw=side*atan(u*1.16)
			var blue=Rect2(x-.4,z-.54,.8,1.08)
			l.add_prop_obstacle(blue,3.3)
			for tier in 4:
				var tint=["255b96","186ca9","2693c6","205184","157dba"][(tier*3+j)%5]
				a.piece(x,.43+tier*.8,z,.19,.752,1.06*sqrt(1.+u*u),tint,yaw)
				a.piece(x-side*.11,.83+tier*.8,z,.1,.045,1.09*sqrt(1.+u*u),"a3c9d7",yaw)
			a.piece(x-side*.1,1.65,z,.21,3.3,.07,"89b6d0",yaw)
			if j%4==0:l.light_at(x-side*1.7,z,"70beff",6.,6.)
		for j in 5:
			var z=-31.5-j*2.6
			a.piece(side*2.25,.02,z,.21,.022,2.6,"96c8d0")
		for y in [.105,.28,.45,.62,.79,.96]:
			a.piece(side*3.36,y,-45.8,.56,.165,.82,"98aeb5")
	a.finish(l,Vector3(0,-4,0))
	l.light_at(0,-37,"d8edf5",3.,8.)
	for x in [-2.,0.,2.]:
		l.sign_at(Vector2(x,-44.55),"▲","ffcf73",.012)
	for x in [-1.,1.]:
		l.add_prop_obstacle(Rect2(x-.09,-53.9,.18,7.8),.77)
		for h in [.32,.7]:
			var rail=l.block(Vector3(x,-6.+h,-50.),Vector3(.14,.42 if h<.5 else .11,8.94),"82949f" if h<.5 else "19232b")
			rail.rotation.x=-atan(.5)
	l.sign_at(Vector2(0,-43.3),"Jubilee line   /   Platforms","f0eee4",.008)
	l.sign_at(Vector2(0,-30),"▲    PLATFORMS","b7deec",.008)
	l.sign_at(Vector2(0,-38),"S O U T H W A R K","ecf5fc",.01)

func platforms():
	for side in [-1,1]:
		# Screen doors, a train beyond, and cross passages to the central hall.
		l.wall(side*9.65,-76.5,.17,44.6,.22,"38424a")
		for j in 18:
			var z=-55.7-j*2.43
			a.piece(side*9.66,1.22,z,.17,2.38,2.41,"1b3348")
			a.piece(side*9.52,1.38,z,.1,1.75,2.31,"375565" if j%3 else "213947")
			a.piece(side*9.45,1.18,z,.075,.052,2.37,"dee3d9")
			a.piece(side*9.43,.33,z,.14,.52,2.38,"66838c")
			a.piece(side*9.43,2.45,z,.18,.35,2.43,"ced4cb")
			a.piece(side*9.4,1.24,z+1.19,.23,2.52,.1,"748d9c")
			a.piece(side*9.44,1.3,z,.08,2.18,.045,"93b3ba")
			a.piece(side*10.9,1.32,z,2.2,2.61,2.43,"d5dcd8")
			a.piece(side*10.9,2.7,z,1.9,.16,2.42,"839299")
			a.piece(side*10.9,2.82,z,1.36,.14,1.75,"526371")
			if j%3==0:
				a.piece(side*9.83,1.43,z,.28,2.63,2.08,"b9393f")
				l.light_at(side*7.9,z,"d8eafb",3.7,6.5)
		for k in 86:
			a.piece(side*8.38,.018,-55.-k*.5,.33,.024,.42,"e0c496")
		a.piece(side*8.95,.019,-76.5,.095,.023,43.6,"ffce62")
		for z in [-61.,-73.,-85.]:
			l.wall(side*3.8,z,.75,7.,2.35,"818d93")
			for j in 7:
				a.piece(side*3.8,1.25,z+3-j,.785,2.16,.95,"96a6ae" if j%2 else "adb9bd")
			a.piece(side*3.8,1.94,z,.82,.23,7.,"1a3851")
			a.piece(side*3.8,.28,z,.85,.39,7.,"364654")
			a.piece(side*5.,.46,z,.81,.13,3.36,"b0b9b9")
			a.piece(side*4.55,.79,z,.13,.72,3.36,"375e82")
			for dz in [-1.33,0.,1.33]:a.piece(side*5.,.265,z+dz,.54,.53,.105,"49525b")
			var bench=Rect2(side*5.-.42,z-1.68,.84,3.36)
			l.add_prop_obstacle(bench,1.15)
		for z in [-56.,-67.,-79.]:
			l.sign_at(Vector2(side*5.85,z),"Westbound" if side<0 else "Eastbound","e9f0f2",.007)
			l.light_at(side*4.,z,"e1f1fc",2.55,6.)
		a.finish(l,Vector3(0,-8,0))
	for z in [-57,-69,-81,-94]:l.light_at(0,z,"ffe3bc",4.1,8.)
	l.sign_at(Vector2(0,-56),"▼   Way out","ffcd62",.01)
	l.sign_at(Vector2(0,-67),"◀   West      East   ▶","dbedf7",.0085)
	l.sign_at(Vector2(0,-79),"S O U T H W A R K","d1dde4",.008)
	extension()

func extension():
	# Two short galleries, with proper end walls at the transitions.
	for s in [-1,1]:
		for span in [Vector2(-99,-121),Vector2(-149,-174)]:
			var center=(span.x+span.y)*.5
			l.wall(s*4.25,center,.35,span.x-span.y,2.25,"566c7c")
			for edge in [span.x,span.y]:l.wall(s*8.1,edge,7.8,.35,2.25,"627889")
			for j in range(int(span.y)+2,int(span.x),4):
				a.piece(s*4.02,1.3,j,.15,2.58,.24,"a7b3b5")
				a.piece(s*3.94,1.03,j,.09,.1,3.98,"c7b076")
				a.piece(s*3.45,.025,j,.14,.025,3.92,"d7af64")
		for z in [-126.,-135.,-144.]:
			l.wall(s*4.8,z,1.05,1.18,2.7,"7597a9")
			for h in [.25,1.82,2.04]:a.piece(s*4.8,h,z,1.12,.15,1.25,"253957")
			l.light_at(s*7.2,z,"c1e6f7",3.6,7.)
		for z in [-130.,-140.]:
			l.wall(s*9.8,z,4.4,.3,2.2,"567281")
			a.piece(s*9.8,1.45,z,4.5,.22,.42,"d4a755")
		for z in [-179.,-188.]:
			l.wall(s*4.9,z,2.6,3.8,1.96,"3c565b")
			for k in 3:
				var x=s*(4.+.9*k)
				a.piece(x,1.,z+1.93,.84,1.83,.08,"607b7e")
				a.piece(x,1.47,z+1.99,.56,.28,.08,"122732")
				a.piece(x,1.18,z+2.,.12,.08,.07,"ffae57")
			l.light_at(s*8,z,"ffd995",3.6,7.)
		l.wall(s*5.,-195,7.5,.38,1.75)
		if s<0:l.split_wall(-5.5,l.END_Z,-195.,-198.,1.75)
		else:l.wall(s*5.5,-200,.38,10.,1.75)
		l.light_at(s*3,-200,"ffcd8b",3.5,6.2)
	a.finish(l,Vector3(0,-8,0))
	for z in [-96,-104,-113,-121,-131,-140,-149,-158,-168,-175,-184,-192]:
		l.light_at(0,z,"ffe3bc" if z>-121 or z<-149 else "c1e6f7",4.2,8.)
	for entry in [[-94,"NORTH HALL"],[-116,"NORTH HALL"],[-136,"S O U T H W A R K"],[-146,"POWER LINK"],[-172,"MAINTENANCE"],[-193,"STAFF ONLY"]]:
		l.sign_at(Vector2(0,entry[0]),"▲    "+entry[1],"ffde88",.008)
	for z in [-101,-124,-151,-178]:l.sign_at(Vector2(0,z),"▼    Platforms   /   Way out","d7e9ff",.007)
	board(-3.38,-195.25,3.8,"STAFF   /   Equipment")
