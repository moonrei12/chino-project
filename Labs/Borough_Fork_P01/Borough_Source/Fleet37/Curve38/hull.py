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
base=.216 if suv else .196
belt=1.174 if suv else 1.294
edge=1.764 if suv else 2.405
brow=.966 if suv else 1.012
nose=[(.18,.111,-.8),(.29,.052,-.37),(.43,.012,-.06),(.55,.009,0),(.66,.037,.13),(.78,.066,.17),(.89,.088,.29),(.95,.117,.94),(.986,.19,3.5),(1.073,.54,4.7),(1.166,1.156,7.3),(1.182,1.234,2.05),(1.51,1.725,1.65),(1.727,2.146,2.53),(1.764,2.275,5)] if suv else [(.18,.098,-.54),(.31,.04,-.38),(.48,.012,0),(.58,.031,.31),(.68,.083,.22),(.96,.146,.28),(1.04,.193,1.06),(1.148,.402,2.51),(1.29,.838,3.23),(1.315,.893,.92),(1.92,1.356,.86),(2.224,1.655,1.14),(2.357,1.84,1.96),(2.405,1.965,3.8)]
tail=[(.18,.155,-.9),(.36,.021,-.2),(.45,.012,.08),(.54,.046,.68),(.582,.104,.055),(.84,.095,-.063),(1.108,.08,.03),(1.232,.139,.47),(1.66,.444,.98),(edge,.573,1.85)] if suv else [(.19,.085,-.5),(.305,.014,0),(.414,.026,.29),(.453,.095,.09),(.94,.078,0),(1.92,.087,.025),(2.303,.132,.17),(edge,.202,1.6)]
# Front crown and crown shoulder. Setback varies continuously across each bonnet rib.
def fy(u,z):
 a=abs(u);h=sm(brow+.002,brow+.084,z)*(1-sm(belt-.05,belt+.019,z))
 c=mix(.382,.242,sm(brow-.08,belt,z))
 ridge=((.062 if suv else .027)*g((a-(.44+.24*(z-brow)/(belt-brow)))/.087)-(.028 if suv else .011)*g((a-.794)/.11))*h
 return -l+C(nose,z)+c*(.46*a*a+.54*a**9)+ridge+.03*h*a*a
def by(u,z):return l-C(tail,z)-(.266 if suv else .20)*(.4*u*u+.60*u**10)
def A(z):return fy(1,z)
def B(z):return by(1,z)
def width(y,z):
 d=abs(y)-ax
 bulge=g(d/.565)*(.049 if suv else .032)*g((z-.69)/.42)
 accent=(.014*g((z-(.991+.038*y if suv else 1.08+.012*y))/.043)-.007*g((z-(.92+.036*y if suv else 1.0))/.057))*(1-sm(1.96,2.35,abs(y)))
 recess=.021*g((z-(.48+.039*y))/.115)*(1-sm(.72,1.22,abs(y)))
 taper=(.165 if suv else .142)*((max(0,z-belt+.065)/(edge-belt+.065))**1.44)
 return w-.043+bulge+accent-recess-taper-.044*sm(.48,.205,z)-.042*sm(l-.72,l,abs(y))-.033*sm(edge-.09,edge,z)+.019*g((z-.346)/.054)
def X(u):
 a=abs(u)
 return u if a<=.8 else math.copysign(.8+.2*((a-.8)*5+((a-.8)*5)**2*(1-(a-.8)*5)),u)
def panel(e,u,z,d=0):
 y=fy(u,z) if e<0 else by(u,z)
 a=sm(.78,1,abs(u));x=X(u)*width(y,z)
 return V((x+math.copysign(d*a,u),y+e*d*(1-a),z))
def side(s,y,z,d=0):return V((s*(width(y,z)+d),y,z))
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
def zs(a,b):
 stations=set([a,b]+[v[0] for v in nose+tail if a<v[0]<b])
 nodes=sorted(stations)
 return [p for u,v in zip(nodes,nodes[1:]) for p in seq(u,v,math.ceil((v-u)/(.006 if u>=brow-.05 and u<belt+.035 else .017)))[:-1]]+[b]
arch=r+.061
cut=r+arch+.035
for e in [-1,1]:
 start=base
 for end,ma,part in [((.337 if suv else .646) if e<0 else (.352 if suv else .441),'Fascia','Bumper'),(brow if e<0 else belt,'Paint','Apron'),(belt if e<0 else edge,'Paint','Bonnet' if e<0 else 'Tailgate'),(edge,'Paint','Cowl')]:
  if end<=start:continue
  group(part+(' front' if e<0 else ' rear'))
  surf(ma,lambda u,z:panel(e,u,z),seq(-1,1,96),zs(start,end),e>0);start=end
group('Flanks')
for s in [-1,1]:
 for lo,hi in [(None,-ax-arch),(-ax+arch,ax-arch),(ax+arch,None)]:
  surf('Paint',lambda t,z:side(s,mix(A(z) if lo==None else lo,B(z) if hi==None else hi,t),z),seq(0,1,36),zs(base,cut),s<0)
 for c in [-ax,ax]:
  surf('Paint',lambda a,t:side(s,c-arch*cos(a),mix(r+arch*sin(a),cut,t)),seq(0,pi,56),seq(0,1,19),s<0)
  def span(R):return [(c-R,base)]+[(c-R*cos(t),r+R*sin(t)) for t in seq(0,pi,56)]+[(c+R,base)]
  grid('Well',[[side(s,y,z,d) for y,z in span(arch)][::s] for d in [-.26,0]])
  grid('Fascia',[[side(s,y,z,d) for y,z in span(arch+off)][::s] for off,d in [(-.012,-.045),(-.011,.012),(-.004,.022),(.019,.024),(.047 if suv else .028,.014),(.05 if suv else .032,0)]])
  inset('Well',[(s*(w-.26),y,z) for y,z in span(arch)][::-s])
 surf('Paint',lambda t,z:side(s,mix(A(z),B(z),t),z),seq(0,1,122),zs(cut,edge),s<0)
 for c in [-1,1]:
  height=(.337 if suv else .646) if c==-1 else (.352 if suv else .441)
  surf('Fascia',lambda t,z:side(s,mix(A(z) if c<0 else B(z),c*(ax+arch+.001),t),z,.005),seq(0,1,16),zs(base,height),s*c>0)
 surf('Fascia',lambda t,z:side(s,t,z,.008),seq(-ax+arch,ax-arch,45),seq(base,.344 if suv else .317,10),s<0)
 if suv:pipe('Steel',[side(s,t,.307,.013) for t in seq(-1.045,1.045,36)],.012)
# Compound roof crown
group('Roof')
def roof(u,t):
 a=abs(u);b=abs(2*t-1)
 y=mix(fy(u,edge),by(u,edge),t)
 return V((X(u)*width(y,edge),y,edge+(.071 if suv else .124)*(1-a**5)**.62*(1-b**4)**.70))
surf('Paint',roof,seq(-1,1,96),seq(0,1,86))
if suv:
 surf('Glass',lambda u,t:roof(u,t)+V((0,0,.003)),seq(-.681,.681,48),seq(.112,.724,44))
 for t in [.112,.447,.724]:pipe('Seal',[roof(u,t)+V((0,0,.004)) for u in seq(-.68,.68,36)],.009)
 for s in [-1,1]:
  pipe('Alloy',[roof(s*.836,t)+V((0,0,.012+.045*sm(.035,.105,t)*sm(.964,.88,t))) for t in seq(.04,.96,62)],.018)
else:
 for u in seq(-.73,.73,9):
  surf('Paint',lambda a,t:roof(u+.035*a,t)+V((0,0,.015*(1-a*a)**2*sm(.06,.125,t)*sm(.96,.895,t)+.0004)),seq(-1,1,9),seq(.065,.955,56))
