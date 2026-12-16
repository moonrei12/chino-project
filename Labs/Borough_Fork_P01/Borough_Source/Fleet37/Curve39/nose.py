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
 # Rolled shoulder, a shallow arched upper edge and a dark reveal.
 x=2*t-1
 if suv:
  z=mix(.691-.013*x*x,.928-.028*x*x,v)
  h=.424+.057*v-.066*abs(2*v-1)**4
 else:
  z=mix(.589+.014*x*x,.983-.008*x*x,v)
  h=.551-.088*v-.048*abs(2*v-1)**5
 return panel(-1,x*h,z,d)
ribbon('Well',grille,60,38,False,('Fascia',.013))
if suv:
 # Offset diamond mesh fitted to the curvature of the grille
 for direction in (-1,1):
  for i in range(-4,21):
   lo=max(.05,-i/4);hi=min(.95,(17-i)/4)
   if hi-lo<.04:continue
   def strand(v):
    p=(i+4*v)/17
    return grille(.013+.974*(p if direction>0 else 1-p),v,.018+.002*direction)
   path3('Gunmetal',strand,lo,hi,.0039,12)
 path3('Alloy',lambda t:grille(t,.977,.024),.012,.988,.008,54)
 for t in [0,1]:
  path3('Steel',lambda v:grille(t,v,.023),.53,.973,.006)
else:
 # Two intake pockets separated by a painted cross rail.
 for t in seq(.044,.956,19):
  path3('Seal',lambda v:grille(t,v,.019),.035,.969,.0055,19)
 for v in [.154,.352,.69,.873]:
  ribbon('Fascia',lambda t,a:grille(.021+.958*t,v+.084*(a-.5),.022+.017*sin(a*pi*.89)),40,6)
  path3('Gunmetal',lambda t:grille(t,v+.028,.038),.022,.978,.004)
 ribbon('Paint',lambda t,a:grille(t,.482+.119*a,.026+.009*sin(a*pi)),54,9,False,('Seal',.004))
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
   a=.501+.017*v;b=.929+.049*v
   lo=.749+.042*t+.095*t**3;hi=.891+.043*t+.02*t*t
  else:
   a=.594-.059*v+.022*(1-v)**3;b=.907+.044*v
   lo=.792+.049*t+.028*t**2;hi=.988+.032*t+.079*t*t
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
 if suv:
  path3('Lamp',lambda t:lamp(t,.865-.148*sm(.61,.76,t),.026),.038,.938,.009,46)
  path3('Lamp',lambda v:lamp(.044,v,.026),.39,.862,.008,12)
  for t in [.719,.803,.887]:
   path3('Orange',lambda v:lamp(t+.049*(v-.5),v,.026),.223,.555,.006,10)
 else:
  path3('Lens',lambda t:lamp(t,.865,.025),.043,.896,.006)
  path3('Lamp',lambda t:lamp(t,.164+.042*t,.025),.056,.77,.01)
  path3('Lamp',lambda v:lamp(.758+.106*(v-.185),v,.025),.195,.712,.01,12)
  path3('Orange',lambda v:lamp(.839+.069*v,v,.025),.21,.78,.015,14)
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
 group('Scuttle')
 def vent(t,v,d=.011):
  u=(2*t-1)*(.466-clipped(v,.037,.25))
  return panel(-1,u,1.245+.031*v+.007*u*u,d)
 ribbon('Seal',vent,62,10,False,('Fascia',.004))
 for v in [.26,.53,.8]:path3('Well',lambda t:vent(t,v,.018),.025,.975,.004,42)
 for t in seq(.049,.951,18):path3('Fascia',lambda v:vent(t,v,.021),.084,.91,.003,6)
plate38(-1,.593 if suv else .483,.027)
