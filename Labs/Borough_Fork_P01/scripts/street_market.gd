extends RefCounted
# Extra catalogued street furniture grouped at the market, loading zone and bus stop.
static func populate(g):
	var k=g.kit
	for v in [
		["Bench",-16.,8.55,PI,1.86,.91,.65],["Pallet",6.5,-15.5,.35,1.2,.17,.86],
		["Sandwich",-9.97,20.67,1.11,.68,1.04,.62],["Kiosk",-23.,9.34,PI,2.4,2.64,1.46],
		["Umbrella",-20.78,9.23,.38,1.62,2.35,1.62],["Basket",-8.18,17.7,-.41,.52,.32,.39],
		["Sign",9.67,24.61,1.6,.34,2.77,.34],["Guard",15.,7.61,0.,2.5,.82,.27],
		["Trolley",-8.46,22.78,.31,.62,1.02,1.04],["Directory",11.13,19.47,-1.57,1.24,2.14,.29],
		["Crates",7.1,-14.48,-.44,.61,.46,.42]]:
		var id=v[0]
		var pos=Vector3(v[1],.064 if absf(v[1])>9. and absf(v[2])>7. else .005,v[2])
		var n=k.root(g,id,pos,v[3])
		var size=Vector3(v[4],v[5],v[6])
		var kind="case"
		var metal="+3c494a"
		match id:
			"Bench":
				for i in 5:
					k.box(n,Vector3(0,.454,i*.12-.23),Vector3(1.85,.047,.107),"975d3a")
				for i in 3:k.box(n,Vector3(0,.595+.125*i,-.29),Vector3(1.85,.104,.04),"7b472c")
				for s in [-1,1]:
					for z in [-.25,.25]:k.box(n,Vector3(.74*s,.219,z),Vector3(.08,.44,.07),metal)
					k.box(n,Vector3(.74*s,.435,-.302),Vector3(.07,.87,.063),metal)
			"Pallet":
				for i in 7:k.box(n,Vector3(i*.175-.525,.14,0),Vector3(.145,.055,.86),"ba9469")
				for j in [-1,0,1]:k.box(n,Vector3(0,.061,j*.38),Vector3(1.2,.12,.072),"896243")
			"Sandwich":
				for s in [-1,1]:
					var panel=k.root(n,"Chalk",Vector3(0,.54,.135*s))
					panel.rotation.x=-.26*s
					k.box(panel,Vector3.ZERO,Vector3(.64,1.02,.056),"a97948")
					k.box(panel,Vector3(0,0,.032*s),Vector3(.55,.91,.012),"273536")
					k.label(panel,"MARKET",Vector3(0,.23,.045*s),.076,"ece7da")
					for j in 4:k.box(panel,Vector3(0,.062-j*.096,.045*s),Vector3(.34-j*.036,.016,.009),"deb984")
			"Kiosk":
				k.box(n,Vector3(0,.51,0),Vector3(2.13,1.02,1.28),"25433c")
				k.box(n,Vector3(0,1.21,-.59),Vector3(2.14,2.42,.082),"384e49")
				for s in [-1,1]:k.box(n,Vector3(1.01*s,1.63,.56),Vector3(.091,1.3,.09),metal)
				for j in 13:k.box(n,Vector3((j-6)*.18,2.37,0),Vector3(.18,.24,1.51),"8d302a" if j%2 else "ede8d0")
				k.box(n,Vector3(0,2.18,.64),Vector3(2.12,.32,.073),"223f3d")
				k.label(n,"NEWS  &  MAGAZINES",Vector3(0,2.18,.69),.124,"e4c19a")
				for j in 7:k.box(n,Vector3((j-3)*.28,1.15,.25),Vector3(.23,.28,.27),["ccbfa4","a14e40","617477"][j%3])
			"Umbrella":
				k.cyl(n,Vector3.UP*.056,.34,.11,metal)
				k.cyl(n,Vector3.UP*1.16,.035,2.32,metal)
				var canopy=CylinderMesh.new()
				canopy.top_radius=.051
				canopy.bottom_radius=.81
				canopy.height=.46
				canopy.radial_segments=10
				k.part(n,canopy,Vector3.UP*2.11,Vector3.ONE,"994638")
				for j in 10:
					var a=j*TAU/10.
					k.box(n,Vector3(sin(a)*.4,2.11,cos(a)*.4),Vector3(.014,.016,.92),"d6bc89",Vector3(.52,a,0))
			"Guard","Sign","Directory":
				kind="fence" if id=="Guard" else ("glass" if id=="Directory" else "lamp")
				if id=="Sign":
					k.cyl(n,Vector3.UP*1.28,.055,2.56,metal)
					k.box(n,Vector3.UP*2.4,Vector3(.59,.71,.054),"254575")
					k.label(n,"P",Vector3(0,2.4,.035),.42,"ffffff")
				else:
					for s in [-1,1]:k.box(n,Vector3(size.x*.42*s,size.y*.5,0),Vector3(.075,size.y,.1),metal)
					if id=="Guard":
						for j in 3:k.box(n,Vector3(0,.48+j*.106,0),Vector3(2.5,.105,.12),"+899496",Vector3(.36 if j!=1 else -.36,0,0))
					else:
						k.box(n,Vector3.UP*1.27,Vector3(1.07,1.61,.067),"~87a2ac")
						k.box(n,Vector3(0,1.98,.045),Vector3(1.07,.21,.028),"944333")
						k.label(n,"SOUTHWARK",Vector3(0,1.98,.07),.107,"ffffff")
			_:
				var cart=id=="Trolley"
				var tint="+808682" if cart else ("a73628" if id=="Basket" else "265341")
				var y=.43 if cart else .04
				k.box(n,Vector3.UP*y,Vector3(size.x,.05,size.z),tint)
				for s in [-1,1]:
					for j in 5:
						var h=lerpf(y,size.y-.08,j*.25)
						k.box(n,Vector3(0,h,size.z*s*.48),Vector3(size.x,.035,.023),tint)
						k.box(n,Vector3(size.x*s*.49,h,0),Vector3(.022,.035,size.z),tint)
					for z in [-1,1]:
						k.box(n,Vector3(s*size.x*.46,size.y*.5,z*size.z*.46),Vector3(.039,size.y-.065,.035),tint)
						if cart:k.cyl(n,Vector3(.27*s,.069,.46*z),.064,.05,"232323",Vector3(0,0,PI/2))
				if cart:k.box(n,Vector3(0,.986,.46),Vector3(.65,.054,.054),"ae322c")
		n.set_meta("catalog",id)
		n.set_meta("size",size)
		g._register_prop(kind,n,size.x*.5,size.z*.5,false)
	k.flush()