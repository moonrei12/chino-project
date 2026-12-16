# Shared detailing for the SE1 commercial masters.
# Longitudinal sections controlled by (height, setback, slope) stations.
from math import exp
def seq(a,b,n):return [a+(b-a)*i/n for i in range(n+1)]
def mix(a,b,u):return a+(b-a)*u
def sm(a,b,x):
 t=max(0,min(1,(x-a)/(b-a)));return t*t*(3-2*t)
def g(x):return exp(-x*x)
def C(st,x):
 if x<=st[0][0]:return st[0][1]
 for (a,v,k),(b,y,m) in zip(st,st[1:]):
  if x<=b:
   t=(x-a)/(b-a)
   return mix(v,y,t*t*(3-2*t))+(b-a)*t*(1-t)*(k*(1-t)-m*t)
 return st[-1][1]
def surf(m,fun,us,vs,flip=False):
 grid(m,[[fun(u,v) for u in (us[::-1] if flip else us)] for v in vs])
def pipe(m,ps,rad,n=8):
 ps=[V(p) for p in ps];rings=[];old=None
 for i,p in enumerate(ps):
  axis=(ps[min(len(ps)-1,i+1)]-ps[max(0,i-1)]).normalized()
  if old is None:old=axis.orthogonal().normalized()
  u=(old-axis*old.dot(axis)).normalized();old=u;v=axis.cross(u)
  rings.append([p+rad*(u*cos(j*2*pi/n)+v*sin(j*2*pi/n)) for j in range(n)])
 grid(m,rings,True,True)
def oval(m,loc,dims,n=24,k=12):
 grid(m,[[V(loc)+V((dims[0]*cos(t)*cos(a),dims[1]*sin(t)*cos(a),dims[2]*sin(a))) for t in seq(0,2*pi,n)[:-1]] for a in seq(-1.569,1.569,k)],True,True)
def path3(m,f,a,b,R=.004,n=30):pipe(m,[f(t) for t in seq(a,b,n)],R)
def ribbon(m,f,nu=32,nv=12,flip=False,trim=None):
 surf(m,f,seq(0,1,nu),seq(0,1,nv),flip)
 if trim:
  ma,R=trim
  for a in (0,1):
   path3(ma,lambda t:f(t,a),0,1,R,nu);path3(ma,lambda t:f(a,t),0,1,R,nv)
def clipped(v,a,b):
 return a*((max(0,1-v/b))**3+(max(0,1-(1-v)/b))**3)

mat('Black Chrome','353e46',.76,.255,.35)
mat('Indigo','182f3e',.32,.26,.42)
mat('Pewter','8c969b',.72,.292)
mat('Optic','738ca0',.55,.115,.58)
mat('Ivory LED','ffeac5',.24,.27,.31,0,.98)
mat('Route Gold','d9ac58',.43,.33)
mat('Dark red','751416',.45,.29,.31)
def fp(x,z,d=.012):return V((x,-l-d,z))
def strip(m,a,b,height,depth,y,n=48):
 path3(m,lambda x:fp(x,height(x),depth),a,b,y,n)
def broad(m,x,z,width,H,d,rounding=.04):
 def surface(t,v):
  R=min(1,H/width)*rounding
  return fp(x+(2*t-1)*(width/2-clipped(v,R,.27)),z+(v-.5)*H,d)
 ribbon(m,surface,56,18)
def optic(x,z,R):
 for m,scale,ext in [('Black Chrome',1,.034),('Pewter',.862,.041),('Piano',.767,.045),('Optic',.645,.049),('Lens',.386,.054)]:
  ribbon(m,lambda u,v:fp(x+(2*u-1)*R*scale*sqrt(max(.00001,1-(2*v-1)**2)),z+(2*v-1)*R*scale,ext+.006*sin(pi*u)*sin(pi*v)),16,20)
 path3('Lamp',lambda a:fp(x+.55*R*cos(a),z+.55*R*sin(a),.058),.34,2.557,.0045,14)
def bus_front():
 group('Panoramic upper screen')
 # Surround for a single uninterrupted upper window and curved destination box
 for s in [-1,1]:
  for lo,hi in [(1.128,2.205),(2.717,3.97)]:
   ribbon('Piano',lambda t,v:fp(s*mix(.965-(.106*abs(2*v-1)**6),1.026,t),mix(lo,hi,v),.005-.019*t),12,30,s<0)
  path3('Paint',lambda v:fp(s*(1.011-.053*sm(.76,1,v)),mix(2.75,3.988,v),.003),0,1,.021)
  broad('Seal',s*.79,4.043,.245,.067,.013)
  broad('Orange',s*.79,4.043,.167,.025,.018)
 for k in [1.14,2.2,2.754,3.962]:strip('Piano',-.977,.977,lambda x:k,.005,.025)
 group('Cab')
 # Nearly flat destination sign aligns the lettering across both decks.
 ribbon('Piano',lambda u,v:fp((2*u-1)*(1.023-clipped(v,.079,.166)),2.196+.534*v,.023),64,34,False,('Seal',.016))
 label('WATERLOO','Gold',-.245,-l-.124,2.467,.296)
 label('63','Ivory LED',.688,-l-.124,2.468,.452)
 path3('Route Gold',lambda z:fp(.385,z,.033),2.291,2.643,.006,10)
 for s in [-1,1]:
  for y in [-4.847,-4.63,-4.413]:
   inset('Route Gold',[(s*(w+.009),y+a,z) for a,z in [(0,2.366),(.087,2.366),(.244,2.602),(.157,2.602)]])
  # Expandable colour band.
  box('Dark red',(s*(w+.005),4.212,2.484),(.014,1.059,.322),.006)
  label('S E   0 1','Ivory',s*(w+.017),4.208,2.485,.17,2*s)
 group('Lower mask')
 ribbon('Piano',lambda t,v:fp((2*t-1)*1.018,.973+.138*(2*t-1)**2+v*(.232-.138*(2*t-1)**2),.016),66,15)
 strip('Route Gold',-1.014,1.014,lambda x:.948+.125*x*x,.021,.009)
 for i in range(3):strip('Dark red',-.41,.41,lambda x:.745+.048*i+.083*x*x,.012,.01)
 for s in [-1,1]:
  group('Streamline lamp '+str(s))
  def unit(t,v,d=.017):
   x=.521+.106*(1-v)+(.468+.043*v)*t+clipped(v,.042,.211)*(1-2*t)
   return fp(s*x,.552+.06*t+.241*v+.036*t*v,d-.035*sm(.896,1.056,x))
  ribbon('Piano',unit,36,18,s<0,('Black Chrome',.011))
  ribbon('Black Chrome',lambda t,v:unit(.047+.868*t,.058+.784*v,.026),26,12,s<0)
  for j in range(2):optic(s*(.678+.154*j),.68+.029*j,.073)
  path3('Ivory LED',lambda t:unit(t,.897,.035),.083,.948,.013)
  path3('Orange',lambda v:unit(.853+.064*v,v,.036),.195,.779,.016,17)
  group('Pantograph wiper '+str(s))
  for dx in [0,.047]:
   rod('Seal',fp(s*(.622+dx),1.113,.041),fp(s*(.24+dx),1.601,.064),.014)
  path3('Piano',lambda v:fp(s*(.376-.251*v),1.217+v*.881,.059),0,1,.018)
  oval('Seal',fp(s*.649,1.105,.046),(.061,.03,.025))
 group('City bumper')
 ribbon('Fascia',lambda t,v:fp((2*t-1)*(1.092-clipped(v,.082,.276)),.231+.184*v+.056*(2*t-1)**6,.03-.037*abs(2*t-1)**8),64,18,False,('Seal',.009))
 strip('Steel',-.77,.77,lambda x:.316+.046*x*x,.046,.013)
 for s in [-1,1]:
  broad('Piano',s*.875,.356,.217,.088,.047)
  broad('Lens',s*.875,.362,.122,.029,.052)
 plate_at(-1,-l-.047,.515)
 mirrors(-4.989,1.697,.211)
def truck_front():
 group('Cab mask')
 def radiator(t,v,d=.016):
  a=t*2-1
  return fp(a*(.564+.206*sm(.04,.986,v)-clipped(v,.075,.142)),.553+.773*v+.045*(a*a)*v,d)
 ribbon('Piano',radiator,56,30,False,('Fascia',.019))
 for t in seq(.028,.972,26):path3('Seal',lambda v:radiator(t,v,.026),.036,.953,.006)
 for i in range(6):
  v=.103+i*.144
  ribbon('Fascia',lambda t,u:radiator(.024+.952*t,v+.078*(u-.5),.028+.032*sin(u*pi*.895)),48,6)
  path3('Pewter' if i in [3,5] else 'Black Chrome',lambda t:radiator(t,v+.013,.061),.033,.967,.009 if i in [3,5] else .006)
 for i in range(3):
  strip('Dark red',-.661,.661,lambda x:1.396+.023*i+.02*x*x,.012,.005)
 group('Impact bumper')
 ribbon('Fascia',lambda t,v:fp((2*t-1)*(1.152-clipped(v,.067,.275)),.265+.26*v+.043*(2*t-1)**4,.034-.053*(2*t-1)**12),62,16,False,('Seal',.01))
 broad('Well',0,.384,1.396,.175,.048)
 for z in [.332,.381,.43]:strip('Black Chrome',-.677,.677,lambda x:z,.065,.011)
 plate_at(-1,-l-.085,.404)
 for s in [-1,1]:
  group('Freight light '+str(s))
  def unit(t,v,d=.021):
   return fp(s*(.659+.155*v+t*(.396-.127*v)+clipped(v,.052,.174)*(1-2*t)),.611+.053*t+.522*v+.054*v*t,d-.012*t**5)
  ribbon('Indigo',unit,31,18,s<0,('Piano',.012))
  ribbon('Piano',lambda t,v:unit(.061+.841*t,.079+.598*v,.028),23,13,s<0)
  optic(s*.833,.774,.081)
  optic(s*.99,.794,.058)
  path3('Lamp',lambda t:unit(t,.673,.038),.126,.90,.014)
  path3('Lens',lambda v:unit(.893,v,.038),.212,.657,.012)
  path3('Orange',lambda t:unit(t,.838,.034),.136,.86,.02)
  broad('Piano',s*.921,.399,.28,.141,.052)
  broad('Lens',s*.921,.415,.159,.05,.055)
  for i in range(3):
   path3('Black Chrome',lambda t:fp(s*(.814+.198*t),1.29+.038*t+.038*i,.013),0,1,.008,12)
  # Side tread detail and door trim
  for z in [.336,.547]:
   for y in seq(-3.335,-2.931,11):box('Fascia',(s*1.208,y,z+.074),(.113,.016,.008),.002)
  box('Indigo',(s*1.201,-2.531,1.254),(.011,1.36,.106),.005)
  for j in range(3):
   y=-3.143+j*.084
   inset('Orange',[(s*1.21,y+a,z) for a,z in [(0,1.205),(.039,1.205),(.097,1.305),(.058,1.305)]])
  for y in [-1.985,-2.038]:rod('Seal',(s*1.208,y,1.48),(s*1.163,y+.009,2.465),.011)
 group('Cab clearance')
 for x in [-.806,-.672,0,.672,.806]:
  box('Seal',(x,-3.487,2.493),(.121,.058,.055),.018)
  box('Orange',(x,-3.513,2.498),(.091,.016,.026),.006)
def fairing():
 group('Wind deflector')
 def station(a):
  f=-3.469+1.696*a
  return (2.512+.582*(1-(1-a)**2.14),1.127-.049*sin(pi*a),f,-1.575)
 loft('Paint',[station(t) for t in seq(0,1,35)],.174)
 for s in [-1,1]:
  path3('Dark red',lambda t:(s*(station(t)[1]+.004),station(t)[2]+.186,station(t)[0]-.021),.063,.847,.008)
  for i in range(3):
   a=.115+i*.083
   box('Dark red',(s*(station(a)[1]+.002),-2.022,station(a)[0]),(.018,.423,.028),.008)
