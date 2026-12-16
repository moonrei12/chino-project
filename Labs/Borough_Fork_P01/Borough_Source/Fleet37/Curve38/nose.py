mat('Gunmetal','47525b',.76,.24,.28)
mat('Projector','678196',.72,.103,.59)
mat('Ruby','660714',.43,.15,.55)
def plate38(e,z,d):
 group('Registration '+str(e))
 y=panel(e,0,z,d).y
 box('Seal',(0,y,z),(.552,.032,.137),.011)
 box('Yellow' if e>0 else 'Ivory',(0,y+e*.018,z),(.522,.01,.113),.005)
 label(plate,'Ink',0,y+e*.024,z,.089,e)
 for x in [-.244,.244]:rod('Steel',(x,y+e*.019,z),(x,y+e*.026,z),.004)
def duct(e,s,t,v,a,b,lo,hi,d=.01):
 z=mix(lo,hi,v)
 return panel(e,s*mix(a,b,t),z,d)
group('Grille')
def grille(t,v,d=.012):
 z=mix(.671,.93,v) if suv else mix(.592,.994,v)
 h=(.409+.115*v-.035*sm(.79,1,v)) if suv else (.455+.101*sm(-.17,.54,v)-.083*sm(.53,1,v))
 h-=clipped(v,.031,.172)
 return panel(-1,(2*t-1)*h,z+.016*(2*t-1)**2,d)
ribbon('Well',grille,48,32,False,('Gunmetal' if van else 'Alloy',.014))
for t in [0,1]:path3('Seal',lambda v:grille(t,v,.017),0,1,.009)
if suv:
 for t in seq(.024,.976,29):
  ribbon('Gunmetal',lambda a,v:grille(t+.009*(a-.5),.036+v*.93,.016+.017*sin(a*pi*.88)),4,14)
 for v in [.236,.48,.736]:path3('Fascia',lambda t:grille(t,v,.016),.02,.98,.004)
 path3('Edge',lambda t:grille(t,.994,.021),0,1,.008)
else:
 for t in seq(.06,.94,10):path3('Seal',lambda v:grille(t,v,.021),.029,.968,.004,19)
 for v in [.158,.381,.606,.829]:
  ribbon('Fascia',lambda t,a:grille(.027+.946*t,v+.095*(a-.5),.022+.023*sin(a*pi*.89)),36,6)
  path3('Gunmetal',lambda t:grille(t,v+.023,.045),.038,.962,.006)
for i in [0,1]:
 path3('Piano',lambda t:grille(t,i,.012),0,1,.009)
def scoop(t,v,d=.012):
 h=(.612-.083*v if suv else .578-.07*v)-clipped(v,.044,.201)
 return panel(-1,(t*2-1)*h,mix(.361,.523,v) if suv else mix(.245,.386,v),d)
ribbon('Well',scoop,42,14,False,('Fascia',.014))
for v in [.186,.495,.80]:path3('Gunmetal',lambda t:scoop(t,v,.022),.007,.993,.006)
for t in seq(.029,.971,21):path3('Fascia',lambda v:scoop(t,v,.016),.016,.984,.005,7)
if suv:
 ribbon('Steel',lambda t,v:panel(-1,(2*t-1)*(.585+.076*v),.265+.045*v+.029*(2*t-1)**4,.019),58,8,False,('Fascia',.006))
for s in [-1,1]:
 group('Headlight '+str(s))
 def lamp(t,v,d=.012):
  if suv:
   a=.467+.082*v;b=.952+.038*v
   lo=.742+.067*t+.079*t**4;hi=.906+.022*t+.027*t*t
  else:
   a=.606-.038*v+.049*(1-v)**3;b=.915+.063*v
   lo=.806+.03*t+.043*t**2;hi=1.013+.041*t+.087*t*t
  u=mix(a,b,t)+clipped(v,.023,.238)*(1-2*t)
  return panel(-1,s*u,mix(lo,hi,v),d)
 ribbon('Piano',lamp,44,32,s<0,('Seal',.008))
 ribbon('Gunmetal',lambda t,v:lamp(.044+.902*t,.092+v*.786,.016),38,24,s<0)
 ribbon('Visor',lambda t,v:lamp(.059+.84*t,.182+v*.642,.018),38,23,s<0)
 for i,t in enumerate([.205,.51]):
  z=.505 if suv else .59
  for m,d,scale in [('Alloy',.023,1.),('Seal',.026,.85),('Projector',.029,.687),('Lens',.033,.432)]:
   ribbon(m,lambda a,v:lamp(t+(.124 if suv else (.132 if i==0 else .16))*scale*(a*2-1)*sqrt(max(.0001,1-(2*v-1)**2)),z+(.283 if suv else (.212 if i==0 else .291))*scale*(v*2-1),d+.003*sin(pi*a)*sin(pi*v)),14,15,s<0)
  path3('Lamp',lambda a:lamp(t+.078*cos(a),z+.151*sin(a),.036),.38,2.63,.0035,10)
 path3('Lens',lambda t:lamp(t,.88,.022),.034,.925,.006)
 path3('Lamp' if suv else 'Alloy',lambda t:lamp(t,.139+.23*sm(.68,.92,t),.024),.078,.895,.009)
 path3('Orange',lambda t:lamp(t,.544 if suv else .283,.024),.713 if suv else .106,.892 if suv else .676,.009)
 if van:
  for a in seq(.735,.891,8):path3('Steel',lambda v:lamp(a,v,.024),.407,.811,.003,6)
 group('Lower intakes '+str(s))
 def fog(t,v,d=.009):
  return duct(-1,s,t,v,(.689-.062*v if suv else .698)+clipped(v,.027,.27),(.912+.012*v if suv else .921)-clipped(v,.038,.273),.384+.014*t if suv else .327+.024*t,.637+.041*t if suv else .484+.028*t,d)
 ribbon('Fascia',fog,30,16,s<0,('Piano',.008))
 ribbon('Well',lambda t,v:fog(.1+.803*t,.121+.763*v,.016),24,15,s<0)
 for v in [.213,.329,.446,.573]:path3('Gunmetal',lambda t:fog(t,v,.025),.146,.849,.005,12)
 path3('Steel',lambda t:fog(t,.814,.023),.082,.932,.01)
 path3('Lens',lambda t:fog(t,.705,.022),.193,.71,.014)
 group('Bonnet finishing')
 path3('Seal',lambda z:panel(-1,s*(.774+.096*sm(brow,belt,z)),z,.003),brow+.015,belt+.012,.003,48)
 if van:
  ribbon('Seal',lambda t,v:panel(-1,s*(.168+.355*t+.016*v),1.231+.035*v,.009),28,12,s<0,('Fascia',.005))
  for z in [1.243,1.255]:path3('Gunmetal',lambda u:panel(-1,s*u,z,.012),.197,.519,.003)
 for u in [.401,.645]:
  p=panel(-1,s*u,.561 if suv else .516,.007)
  oval('Fascia',p,(.014,.005,.014),12,6)
path3('Seal',lambda u:panel(-1,u,brow+.012+.003*abs(u),.004),-.776,.776,.0032,78)
for s in [-1,1]:
 for e in [-1,1]:
  top=(.337 if suv else .646) if e<0 else (.352 if suv else .441)
  ribbon('Fascia',lambda t,v:panel(e,s*(.948+.052*t),mix(base,top,v),.003+(.003*t)),9,45)
  path3('Fascia',lambda z:panel(e,s,z,.005),base,top,.007,35)
if van:
 for s in [-1,1]:
  for z in [1.237,1.244,1.251,1.258]:
   path3('Well',lambda u:panel(-1,s*u,z,.018),.184,.529,.004,26)
plate38(-1,.593 if suv else .483,.027)
