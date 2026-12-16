profile=src('body_final').split('\nif suv:')[0]
profile=profile.replace('n=8,steps=0','n=4,steps=0').replace('R,5)','R,2)').replace('R,10,230','R,4,52').replace('  if steps and i',"""  if i==3 and steps:
   for j in range(1,16):pts.append(((X-R)*(j/8-1),F))
  if steps and i""")
exe(profile,'commercial base')
if bus:
 bsrc=src('Curve40/london')
 bsrc=bsrc[bsrc.index("mat('Maroon'"):bsrc.index("run((folder")]
 bsrc=splice(bsrc," for ma,R,d in ["," group('Cab wipers')", """ def faceoptic(t,v,d):
  xx0,zz=2*t-1,2*v-1
  return front(s*.729+xx0*.136*sqrt(1-zz*zz*.5),.627+zz*.166*sqrt(1-xx0*xx0*.5),d)
 light('LampFace',faceoptic,False,8,8)
""")
 bsrc=bsrc.replace("ribbon(ma,lambda t,v:disc(t,.001+.999*v),46,7,e>0)","grid(ma,[[disc(a,d) for a in splitset(12)[::-e]] for d in [.005,1]])")
 bsrc=splice(bsrc," for i in range(15):"," span('London',s,3.068",""" patch('adLeft' if s>0 else 'adRight',lambda t,v:side(s,mix(a+.019,b-.019,t if s>0 else 1-t),mix(2.366,2.937,v),.012),4,1)
 patch('Pressure',lambda t,v:side(s,mix(4.052,4.46,t),2.409+v*.469,.013),1,2,s<0)
""")
 bsrc=splice(bsrc,"for i in range(21):","stripe(1,.206)","patch('Pressure',lambda t,v:back(.763-.18*v+.105*t,2.535+.678*v,.012),3,6,True)\n")
 bsrc=bsrc.replace('seq(0,1,38),seq(lo,hi,n)','seq(0,1,4),seq(lo,hi,6 if hi>3.3 else 2)').replace('seq(0,pi,54)','seq(0,pi,20)').replace('seq(0,1,11)','seq(0,1,2)')
 bsrc=bsrc.replace("label('Trafalgar Square'", """patch('place',lambda t,v:front(-.69+1.042*t,2.434+v*.208,.023),10,2)
patch('route',lambda t,v:front(.455+t*.24,2.382+.354*v,.023),5,3)
label('Trafalgar Square'""")
 exe(bsrc,'bus shell')
 lay=src('Curve40/layout').split('bpy.context.view_layer.update()')[0]
 lay=lay.replace("   for x0 in [.546,.991]:","   for x0 in [.767]:").replace("(.409,.087,.684)","(.835,.087,.684)").replace("(.412,.445,.11)","(.84,.445,.11)")
 exe(lay,'coach seats')
 for j in range(11):
  box('Seat',(.936-j*.191,4.522,.298+j*.185),(.058,.641,.189))
  box('Seat',(-.759,-3.479+j*.176,.298+j*.185),(.688,.064,.189))
 for y in [4.29,4.731]:rod('Fascia',(1.,y,.203),(-1.049,y,2.21),.061)
 rod('Fascia',(-.825,-3.592,.208),(-.825,-1.642,2.246),.058)
else:
 co=src('Curve39/commercial')
 co=co[co.index('def fp('):]
 co=splice(co," ribbon('Piano',radiator"," group('Impact bumper')"," grille41('Mesh',radiator,16,10)\n")
 co=splice(co," broad('Well',0,.384"," plate_at(-1"," patch('Duct',lambda t,v:fp(1.39*(t-.5),.302+.167*v,.051),12,3)\n")
 co=splice(co,"  ribbon('Indigo',unit","  for y in [-1.985","""  light('LampFace',unit,s<0,9,9)
  patch('Fog',lambda t,v:fp(s*(.78+.265*t),.329+.127*v,.057),5,2,s<0)
  patch('CabMark',lambda t,v:(s*1.202,-3.274+t*1.448,.89+v*.554),5,3,s<0)
  for z in [.336,.547]:patch('Pressure',lambda t,v:(s*(1.139+.127*v),-3.342+.424*t,z+.075),2,1,s>0)
""").replace('seq(0,1,35)','seq(0,1,9)')
 co=splice(co," ribbon('Fascia',lambda t,v:fp((2*t-1)*(1.152"," patch('Duct'", """ def bumper(t,v):
  q=2*t-1
  return fp(q*(1.136-clipped(v,.042,.22)),.265+.26*v+.043*q**4,.051-.019*q**12)
 grid('Fascia',[[bumper(t,v) for t in splitset(28)] for v in splitset(6)])
 for e in [0,1]:
  for fn,n in [(lambda t:bumper(e,t),6),(lambda t:bumper(t,e),28)]:
   grid('Fascia',[[fn(t)+V((0,offset,0)) for t in splitset(n)] for offset in [0,.121]])
""")
 co=co.replace(".302+.167*v,.051",".302+.167*v,.068").replace(".329+.127*v,.057",".329+.127*v,.064")
 exe(co,'truck patches')
 trucksrc=src('commercial').split('if bus:')[0]
 trucksrc=splice(trucksrc," face(-l,1.414)","  handle(s,-1.888"," truck_front()\n for s in [-1,1]:\n")
 trucksrc=splice(trucksrc," group('Wind deflector')"," group('Load box')"," fairing()\n")
 trucksrc=splice(trucksrc,"  box('Seal',(s*1.198,-2.074"," cabin(-3.686","")
 trucksrc=splice(trucksrc,"  for i in range(24):","  for y in [-1.517","  patch('Ribs',lambda t,v:(s*1.168,-1.505+5.088*t,.96+2.049*v),8,3,s<0)\n")
 trucksrc=splice(trucksrc,' for i in range(22):',' for s in [-1,1]:\n  box(\'Steel\',(s*1.094'," patch('Ribs',lambda t,v:((t-.5)*2.039,l+.023,1.023+1.941*v),5,6,True,lambda t,v:(v,t))\n")
 trucksrc=splice(trucksrc,"  for j,m in enumerate(['Orange','Lens','Tail'])","  box('Seal',(s*.729","  light('Rear',lambda t,v,d:(s*(.511+.516*t),l+.061+d,.674+.135*v),s>0,5,2)\n")
 exe(trucksrc,'truck assembly')
 sw=src('Curve40/build40')
 from textwrap import dedent
 exe(dedent(sw[sw.index(' def swept(pt):'):sw.index(' for ob in list(sc.objects):',sw.index(' def swept(pt):'))]),'sweep')
 box('Fascia',(0,-3.202,1.514),(2.04,.47,.16))
 box('Seat',(0,-1.777,1.97),(2.07,.103,.909))
 for i in range(12):
  def steering(t):return V((-.531+.192*cos(t),-2.827-.112*sin(t),1.652+.117*sin(t)))
  rod('Seal',steering(i*pi/6),steering((i+1)*pi/6),.018)
 rod('Piano',(-.53,-3.18,1.48),(-.53,-2.827,1.652),.063)
 for s in [-1,1]:
  box('Seat',(s*.54,-2.086,1.676),(.49,.218,.68))
  box('Fascia',(s*.54,-2.079,2.061),(.25,.127,.146))
