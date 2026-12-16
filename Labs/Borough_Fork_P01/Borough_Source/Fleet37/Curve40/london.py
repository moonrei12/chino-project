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

# Coordinates run from the driver's right (-X) to the platform (+X).
mat('Maroon','881022',.34,.34)
mat('London','ce1926',.24,.262,.51)
mat('Enamel','0e1016',.38,.189,.34)
mat('Display','d7e4da',.04,.4,0,0,.41)
mat('Grip','cdaa48',.21,.4)
mat('Notice','246290',.12,.299)
mat('Moquette','5c3842',0,.79)
mat('Cap','babbaf',.28,.35)
tg=mats['Glass'].node_tree
tt=tg.nodes.new('ShaderNodeBsdfTransparent');tt.inputs[0].default_value=(.73,.77,.79,1)
gm=tg.nodes.new('ShaderNodeMixShader');gm.inputs[0].default_value= .424
tg.links.new(tg.nodes['Principled BSDF'].outputs[0],gm.inputs[1]);tg.links.new(tt.outputs[0],gm.inputs[2]);tg.links.new(gm.outputs[0],tg.nodes['Material Output'].inputs[0])
tg.nodes['Principled BSDF'].inputs['Base Color'].default_value=col('141d22')
def Wd(z):return w-.037*sm(.385,.176,z)-.024*sm(2.8,3.975,z)-.234*(1-sqrt(max(0.,1-sm(3.979,4.292,z)**1.74)))
def fx(z):return -l+.031*sm(.55,.18,z)+.061*sm(1.36,2.38,z)+.071*sm(2.776,4.1,z)+.43*(1-sqrt(max(0.,1-sm(3.915,4.292,z)**1.98)))
def bx(z):return l-.034*sm(.6,.166,z)-.745*(max(0,z-2.284)/2)**2-.623*(1-sqrt(max(0.,1-sm(3.764,4.292,z)**2.8)))
def xx(t):
 a=abs(t);b=max(0,(a-.754)/.246)
 return math.copysign(a+.246*b*b*(1-b),t)
def end(e,u,z,d=0):
 a=abs(u);c=sm(.773,1,a);radius=.115*a*a+.295*a**9
 return V((xx(u)*Wd(z)+math.copysign(d*c,u),(fx(z) if e<0 else bx(z))+e*(d*(1-c)-radius),z))
def front(u,z,d=0):return end(-1,u,z,d)
def back(u,z,d=0):return end(1,u,z,d)
def side(s,y,z,d=0):return V((s*(Wd(z)+d),y,z))
def A(z):return fx(z)+.41
def B(z):return bx(z)-.41
def fs(m,func,lo,hi,n=12,rev=False):
 surf(m,lambda u,v:func(u,mix(lo,hi,v)),seq(-1,1,96),seq(0,1,n),rev)
def span(m,s,lo,hi,a=A,b=B,n=12,d=.0):
 surf(m,lambda t,z:side(s,mix(a(z),b(z),t),z,d),seq(0,1,38),seq(lo,hi,n),s<0)
def stripe(e,z,m='Seal',R=.009):
 path3(m,lambda u:end(e,u,z,.006),-1,1,R,84)
def window(s,a,b,lo,hi):
 ribbon('Glass',lambda t,v:side(s,mix(a,b,t),mix(lo,hi,v)),18,14,s<0,('Seal',.015))
# Both windscreens, chrome headlamp cups and the swept lower paint edge.
group('Driver screen')
fs('Glass',front,.951,2.239,26)
fs('London',front,2.239,3.068,18)
fs('Glass',front,3.068,3.978,24)
for z in [.951,2.239,3.068,3.978]:stripe(-1,z,'Piano',.016)
for s in [-1,1]:
 for a,b in [(.95,2.248),(3.07,3.978)]:
  ribbon('Enamel',lambda t,v:front(s*(.867+.13*t),mix(a,b,v),.005),14,21,s<0)
  path3('Seal',lambda z:front(s*.868,z,.014),a,b,.015)
group('Swoop')
def slash(u):return .924-.703*sm(-1.25,1.09,u)
surf('London',lambda u,t:front(u,mix(.19,slash(u),t)),seq(-1,1,105),seq(0,1,16))
surf('Enamel',lambda u,t:front(u,mix(slash(u),.951,t)),seq(-1,1,105),seq(0,1,14))
path3('Maroon',lambda u:front(u,slash(u),.003),-1,1,.006,98)
stripe(-1,.197,'Fascia',.016)
def roundel(e,x,z,R,d,ma):
 def disc(t,v):
  a=pi*2*t
  return end(e,x+v*R*cos(a)/1.24,z-v*R*sin(a),d+.006*(1-v*v))
 ribbon(ma,lambda t,v:disc(t,.001+.999*v),46,7,e>0)
for s in [-1,1]:
 group('Round lamp '+str(s))
 for ma,R,d in [('Maroon',.172,.009),('Steel',.158,.018),('Seal',.143,.025),('Black Chrome',.128,.031),('Edge',.073,.041),('Optic',.063,.044),('Lens',.042,.051)]:
  roundel(-1,s*.729,.627,R,d,ma)
 for a in seq(0,2*pi,12)[:-1]:
  roundel(-1,s*.729+.086*cos(a),.627+.107*sin(a),.012,.044,'Lens')
 roundel(-1,s*.615,.304,.039,.016,'Alloy')
 group('Cab wipers')
 path3('Piano',lambda t:front(s*.78-t*.638,2.196-t*.078,.025),0,1,.012)
 path3('Seal',lambda t:front(s*.632-t*.312,2.22-.08*t,.034),0,1,.016)
group('Route')
ribbon('Enamel',lambda t,v:front((2*t-1)*(.805-clipped(v,.039,.125)),2.318+.49*v,.01),76,18,False,('Maroon',.012))
label('Trafalgar Square','Display',-.211,-l,2.555,.207)
label('15','Display',.732,-l,2.568,.437)
plate_at(-1,-l-.014,.331)
# Rear staircase window follows the bend around the back.
group('Staircase glazing')
def rl(u):return .212+.66*sm(.985,.44,u)+2.214*sm(.71,-.984,u)
def rh(u):return 2.226+1.717*sm(.92,-1.24,u)
for m,bot,top in [('London',lambda u:.19,rl),('Glass',rl,rh),('London',rh,lambda u:3.978)]:
 surf(m,lambda u,v:back(u,mix(bot(u),top(u),v)),seq(-1,1,108),seq(0,1,58),True)
for f in [rl,rh]:path3('Piano',lambda u:back(u,f(u),.007),-1,1,.024,96)
surf('Enamel',lambda u,v:back(u,mix(rl(u),max(rl(u)+.0005,1.104),v),.006),seq(.4,1,48),seq(0,1,10),True)
path3('Seal',lambda u:back(u,2.241,.018),-.40,.995,.028,54)
for s in [-1,1]:
 for i,ma in enumerate(['Lens','Tail','Orange']):
  roundel(1,s*.754,.435+.186*i,.082,.012,'Maroon')
  roundel(1,s*.754,.435+.186*i,.06,.024,ma)
for i in range(21):
 z=2.516+.041*i
 path3('Maroon',lambda u:back(u,z,.009),.784-.014*i,.861,.013,14)
stripe(1,.206)
plate_at(1,l+.015,.377)
group('Skirts')
rr=r+.078
for s in [-1,1]:
 for a,b in [(A,lambda z:-ax-rr),(lambda z:-ax+rr,lambda z:ax-rr),(lambda z:ax+rr,B)]:
  if s<0:span('London',s,.19,1.166,a,b,18)
  elif a(1)>-4.4 and b(1)<4.4:
   span('London',s,.19,1.166,a,lambda z:-.5,18)
   span('London',s,.19,1.166,lambda z:.75,b,18)
 for cy in [-ax,ax]:
  surf('London',lambda a,t:side(s,cy-rr*cos(a),mix(r+rr*sin(a),1.166,t)),seq(0,pi,54),seq(0,1,11),s<0)
  def arch(R,d):return [side(s,cy-R,.19,d)]+[side(s,cy-R*cos(a),r+R*sin(a),d) for a in seq(0,pi,54)]+[side(s,cy+R,.19,d)]
  grid('London',[arch(rr+.039,0)[::s],arch(rr+.02,.017)[::s],arch(rr,.013)[::s],arch(rr,-.023)[::s]])
  grid('Well',[arch(rr,-.024),arch(rr,-.297)])
  inset('Well',arch(rr,-.295))
 for y in [-2.847,-1.227,1.387,2.726]:
  box('Maroon',(s*(w+.002),y,.657),(.008,.006,.903),.002)
  box('Orange',(s*(w+.01),y,.608),(.019,.071,.036),.006)
 path3('Maroon',lambda y:side(s,y,1.126,.004),-3.97,4.284,.005)
 for y in [-2.831,2.898]:
  for z in [.902,1.071]:disk('Steel',s*(w+.012),y,z,.014,.02)
# Continuous side glazing and offside diagonal strip.
for s in [-1,1]:
 group('Belt '+str(s))
 if s==-1:span('Glass',s,1.166,2.239)
 else:
  for y0,y1 in [(-4.114,-.493),(.741,4.119)]:span('Glass',s,1.166,2.239,lambda z:y0,lambda z:y1)
 span('London',s,2.239,3.068)
 span('Glass',s,3.068,3.978,n=32)
 for z in [1.166,2.239,3.068,3.978]:
  path3('Piano',lambda y:side(s,y,z,.004),A(z),B(z),.012)
 for y in [-3.574,-2.281,-.986,.311,1.603,2.894]:
  path3('Enamel',lambda z:side(s,y,z,.002),3.078,3.97,.021)
 for y in [-3.881,-2.674,-1.41,-.568,.866,2.053,3.279]:
  path3('Enamel',lambda z:side(s,y,z,.002),1.173,2.235,.029)
 a=-3.225 if s>0 else -1.283
 b=3.745
 for z in [2.344,2.959]:
  path3('London',lambda y:side(s,y,z,.015),a,b,.016)
 for y in [a,b]:path3('London',lambda z:side(s,y,z,.015),2.348,2.962,.016)
 for i in range(15):
  z=2.416+.032*i
  path3('Maroon',lambda y:side(s,y,z,.011),4.063,4.539-.005*i,.011)
 span('London',s,3.068,3.978,lambda z:B(z)-.327-.067*sm(3.615,3.978,z),B,38,.008) if s>0 else None
 if s<0:
  ribbon('Enamel',lambda t,v:side(s,-3.198+.998*v+t*.811,1.19+v*2.774,.019),17,38,True,('Maroon',.022))
  ribbon('Glass',lambda t,v:side(s,-3.165+.998*v+t*.739,1.226+v*2.709,.023),17,36,True)
  for i in range(14):path3('Maroon',lambda z:side(s,4.149+.036*i,z,.01),.493,1.103,.012)
for s in [-1,1]:
 if s<0:span('Enamel',s,.91,1.166,A,lambda z:-4.105,18,.004)
group('Canopy')
fs('London',front,3.978,4.292,46)
fs('London',back,3.978,4.292,46,True)
for s in [-1,1]:span('London',s,3.978,4.292,n=46)
surf('London',lambda u,t:V((xx(u)*Wd(4.292),mix(front(u,4.292).y,back(u,4.292).y,t),4.292+.028*(1-u*u)*sin(t*pi))),seq(-1,1,96),seq(0,1,76))
for y in [-2.346,1.086]:
 box('Cap',(0,y,4.321),(.866,.813,.051),.025)
 box('Ivory',(0,y,4.351),(.758,.705,.046),.021)
for y in [-3.996,2.85]:
 for s in [-1,1]:box('Maroon',(s*.74,y,4.316),(.024,.671,.009),.004)

run((folder/'layout.py').read_text(encoding='utf8'),'fittings')
