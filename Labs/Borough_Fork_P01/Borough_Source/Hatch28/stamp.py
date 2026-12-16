# Southwark / Wren five-door. Working coordinates across, aft, up in metres.
import bpy, numpy as np, math, os, sys, time, json
from math import sin,cos,pi,sqrt,exp,atan2
from mathutils import Vector as V, Matrix
from pathlib import Path
root=Path(__file__).resolve().parents[2]
src=Path(__file__).resolve().parent
out=root/'assets/borough/Hatch28'
qa=root/'_qa'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
def collection(n):
 c=bpy.data.collections.new(n);scene.collection.children.link(c);return c
edit=collection('01 | Panels - serviceable low cage')
high=collection('02 | Subdivision masters')
game=collection('03 | Runtime shells')
studio=collection('04 | Photographic stage')
def cv(p):return (p[0],-p[1],p[2])
def srgb(s):return tuple((int(s[j:j+2],16)/255)**2.2 for j in (0,2,4))
# material name, base colour, metallic, perceptual roughness
data="""body 245268 .69 .24
tyre 222427 0 .78
trim 14181c .03 .41
black 0b1015 .19 .28
chrome b8c1c6 .87 .22
alloy 858f98 .82 .31
disc 535457 .79 .43
slate 34393f .09 .47
red b81120 .32 .17
amber e98023 .29 .24
pearl dce4e4 .47 .18
plate e2b54a .12 .38
text 151518 .04 .5
cabin 24242a .03 .68
leather 65483c .03 .52
lens 526775 .48 .15
rubber 282c30 0 .73
mirror 96b1b8 .92 .095
mesh 101418 .26 .56
tail 60101e .42 .18
glass 223948 .18 .105
highlight e83b2b .3 .18
caliper 8d3829 .48 .46
seat 3b3536 .01 .79
edge 487385 .67 .27
crystal 344651 .07 .14"""
styles={};mats={}
for j,line in enumerate(data.splitlines()):
 k,c,m,r=line.split();styles[k]=(j,c,float(m),float(r))
 mat=bpy.data.materials.new(k);mat.use_nodes=True;mats[k]=mat
 bs=mat.node_tree.nodes.get('Principled BSDF');col=(*srgb(c),1.)
 mat.diffuse_color=col;bs.inputs['Base Color'].default_value=col;bs.inputs['Metallic'].default_value=float(m);bs.inputs['Roughness'].default_value=float(r)
 if k=='body':bs.inputs['Coat Weight'].default_value=.48;bs.inputs['Coat Roughness'].default_value=.12
 if k=='crystal':
  bs.inputs['Alpha'].default_value=.176;bs.inputs['Coat Weight'].default_value=.41
 if k=='glass':
  bs.inputs['Transmission Weight'].default_value=.68;bs.inputs['IOR'].default_value=1.38
  bs.inputs['Base Color'].default_value=(.075,.103,.131,1)
  bs.inputs['Metallic'].default_value=.07;bs.inputs['Alpha'].default_value=.57
# Keep the cage split at door shuts. No ratio decimation.
parts={};charts=[];S=2048
def uvrect(k):
 i=styles[k][0];return (i%16*128+12, (i//16)*128+12,104,104)
def group(n,k):
 name=n if k not in ['glass','crystal'] else 'Pane.'+n
 return parts.setdefault(name,[[],[],[],[],[]])
def geo(n,k,vertices,faces,smooth=False,uv=None):
 a,b,c,d,e=group(n,k);i=len(a);a.extend([cv(p) for p in vertices])
 x,y,w,h=uvrect(k)
 for f in faces:
  b.append(tuple(i+j for j in f));d.append(k);e.append(smooth)
  c.extend([uv[j] for j in f] if uv is not None else [((x+w*(j in (1,2)))/S,(y+h*(j>=2))/S) for j in range(len(f))])
def lerp(a,b,t):return a+(b-a)*t
def lin(t,kn):
 for (l,a),(r,b) in zip(kn,kn[1:]):
  if t<=r:return lerp(a,b,max(0,(t-l)/(r-l)))
 return kn[-1][1]
def samples(n):return [i/n for i in range(n+1)]
def grid(n,k,fn,us,vs,normal,chart=None):
 if isinstance(us,int):us=samples(us)
 if isinstance(vs,int):vs=samples(vs)
 pts=[fn(u,v) for v in vs for u in us];nx=len(us);ny=len(vs)
 ix=nx*(ny//2-1 if ny>2 else 0)+max(0,nx//2-1)
 a=V(pts[ix]);rev=(V(pts[ix+1])-a).cross(V(pts[ix+nx])-a).dot(V(normal))>0 # Blender reflects working Y
 fs=[]
 for r in range(ny-1):
  for j in range(nx-1):
   i=r*nx+j;f=[i,i+1,i+nx+1,i+nx];fs.append(f[::-1] if rev else f)
 uv=None
 if chart:
  x,y,w,h=chart
  uv=[((x+8+(w-16)*a)/S,(y+8+(h-16)*b)/S) for b in samples(ny-1) for a in samples(nx-1)]
  charts.append((n,k,np.array(pts).reshape(ny,nx,3),chart,rev))
 geo(n,k,pts,fs,True,uv)
def tube(n,k,seq,r,N=6,closed=False):
 if isinstance(r,float) and r<=.0125:N=3 if r<=.009 else 4
 ps=[V(t) for t in seq];v=[];f=[];b=None
 for i,p in enumerate(ps):
  t=(ps[(i+1)%len(ps) if closed else min(i+1,len(ps)-1)]-ps[(i-1)%len(ps) if closed else max(0,i-1)]).normalized()
  if b is None:b=t.orthogonal().normalized()
  a=t.cross(b).normalized();b=a.cross(t).normalized()
  rad=r[i] if type(r)==list else r
  for j in range(N):v.append(p+rad*(b*cos(2*pi*j/N)+a*sin(2*pi*j/N)))
  if i or closed:
   l=((i-1)%len(ps))*N;u=i*N
   for j in range(N):
    m=(j+1)%N;f.append((l+j,u+j,u+m,l+m))
 geo(n,k,v,f,True)
def rod(n,k,p,q,r,N=8):tube(n,k,[p,q],r,N)
def box(n,k,p,d,tilt=0,axis='X'):
 R=Matrix.Rotation(tilt,3,axis)
 v=[V(p)+R@V((a*d[0]*.5,b*d[1]*.5,c*d[2]*.5)) for c in [-1,1] for a,b in [(-1,-1),(1,-1),(1,1),(-1,1)]]
 geo(n,k,v,[(0,1,2,3),(7,6,5,4),(4,5,1,0),(5,6,2,1),(6,7,3,2),(7,4,0,3)])
def orb(n,k,p,d,N=10,M=6):
 if n.startswith('Seat') or n=='RHD':N,M=7,4
 def fn(u,v):
  a=2*pi*u;b=(v-.5)*3.139
  return p[0]+d[0]*cos(a)*cos(b),p[1]+d[1]*sin(a)*cos(b),p[2]+d[2]*sin(b)
 grid(n,k,fn,N,M,(-1,0,0))
def line(n,k,fn,r=.006,steps=12,N=5):
 if steps==9 and n.startswith(('Sail','RearDoor','FrontDoor')):steps=6
 tube(n,k,[fn(t) for t in samples(steps)],r,N)
def ring(n,k,p,axis,profile,N=20):
 axis=V(axis).normalized();a=axis.orthogonal().normalized();b=axis.cross(a)
 def fn(u,i):
  off,r=profile[i];return V(p)+axis*off+r*(a*cos(u*2*pi)+b*sin(u*2*pi))
 v=[fn(j/N,i) for i in range(len(profile)) for j in range(N)];fs=[]
 for i in range(len(profile)-1):
  for j in range(N):
   m=(j+1)%N;l=i*N;fs.append((l+j,l+j+N,l+m+N,l+m))
 geo(n,k,v,fs,True)
def disk(n,k,p,axis,r,N=16):
 if r<.013:return ring(n,k,p,axis,[(0,r),(.0003,.0001)],5)
 elif r<.066:N=min(10,N)
 ring(n,k,p,axis,[(-.009,r),(0,r),(.003,r*.91),(.003,.0003)],N)
# Beltline, arch lips and door skins
def width(s):return lin(s,[(-2.26,.71),(-2.17,.818),(-1.99,.893),(-1.75,.93),(-1.45,.948),(-.99,.931),(-.52,.927),(.42,.925),(1.05,.942),(1.47,.954),(1.95,.942),(2.13,.908),(2.23,.83),(2.26,.766)])
def belt(s):return lin(s,[(-2.26,.675),(-2.11,.773),(-1.78,.858),(-1.12,.913),(-.86,.934),(.02,.967),(.94,1.006),(1.56,1.054),(1.96,1.067),(2.26,1.012)])
def low(s):
 t=abs(abs(s)-1.42)
 return .342+sqrt(max(0,.391**2-t*t)) if t<=.391 else (.198 if abs(s)<2 else .223)
def side(s,z):
 a=(belt(s)-z)
 return width(s)-.046*exp(-(a/.053)**2)-.033*exp(-((z-.345)/.105)**2)-.038*max(0,(.262-z)/.07)+.014*exp(-((a-.107)/.032)**2)+.012*exp(-((abs(abs(s)-1.42)-.37)/.13)**2)
def top(s,u):
 a=abs(u)
 return (u*(width(s)-.046),s,belt(s)+.043*(1-a*a)+max(0,min(1,(-s-.922)/.42))*(.015*exp(-((a-.72)/.112)**2)-.005*exp(-((a-.61)/.1)**2)))
def bottom(u,v,sg):
 s=u;z=lerp(low(s),belt(s),v)
 return (sg*side(s,z),s,z)
def arch(c):return [c-.392]+[c-.391*cos(pi*j/16) for j in range(17)]+[c+.392]
SS=[[-1.895]+arch(-1.42)+[-.922],[-.922,-.8,-.62,-.44,-.26,-.08,.065,.21],[.21,.39,.58,.75,.89,1.004]+arch(1.42)[:6],arch(1.42)[5:]+[1.90]]
V0=[0,.14,.235,.35,.49,.63,.81,.885,.923,.96,1.]
for j,sg in enumerate([-1,1]):
 for i,U in enumerate(SS):
  n=['Wing','FrontDoor','RearDoor','Quarter'][i]+str(sg)
  grid(n,'body',lambda s,v:bottom(s,v,sg),U,V0,(sg,0,0),([0,352,608,864][i],256+j*320,[352,256,256,352][i],320))
  if i:
   line(n,'trim',lambda t:bottom(U[0],t,sg),.0055,13,5)
 for c in (-1.42,1.42):
  seq=[bottom(s,0,sg) for s in arch(c)]
  tube('Wheel surround','trim',seq,.018,5)
  grid('Wheel wells','rubber',lambda s,t:(sg*(side(s,low(s))-.30*t),s,low(s)-.004),arch(c),1,(0,0,-1))
 for y in (.035,1.028):
  n=('FrontDoor' if y<.5 else 'RearDoor')+str(sg);z=belt(y)-.125;x=sg*(side(y,z)+.002)
  orb(n,'slate',(x,y,z),(.013,.092,.029),10,4)
  tube(n,'body',[(x,y-.097,z),(x+sg*.036,y-.07,z+.004),(x+sg*.036,y+.074,z+.008),(x,y+.096,z+.01)],.016,7)
  rod(n,'chrome',(x+sg*.05,y-.069,z+.009),(x+sg*.05,y+.072,z+.013),.005,5)
 line('Sill','trim',lambda t:(sg*.91,-1.02+2.04*t,.218),.031,6)
 line('Sill','edge',lambda t:(sg*.933,-1.02+2.04*t,.237),.006,5)
# Tapered hood
U=[-1,-.956,-.821,-.765,-.716,-.661,-.61,-.51,-.25,-.125,0,.125,.25,.51,.61,.661,.716,.765,.821,.956,1]
hood=[s for s in SS[0] if abs(abs(s)-1.42)>.3921 or s in arch(-1.42)[1:-1:2]]+[-1.028,-.922]
hood=sorted(set(hood+[-2.26,-2.215,-2.17,-2.09,-1.99]))
grid('Bonnet','body',lambda u,s:top(s,u),U,hood,(0,0,1),(0,896,640,512))
for sg in [-1,1]:
 line('Bonnet','trim',lambda t:top(-2.236+1.30*t,sg*(.79+.084*t)),.005,17)
line('Bonnet','trim',lambda t:top(-2.192,t*2-1),.006)
# A continuous perimeter station table defines both painted cut-lines and lamps.
# Each hole is open; return flange, gasket and reflector sit behind the glazing.
pockets={}
Q=[0,.105,.208,.309,.38,.41,.446,.50,.554,.582,.625,.664,.689,.72,.744,.781,.813,.84,.87,.9,.935,.97,1.01,1.055,1.094,1.128,1.16,1.20]
T=[0,.055,.13,.195,.255,.315,.381,.448,.512,.585,.655,.725,.797,.86,.92,.958,1.]
# indices 3-7 lower, 9-13 upper
def frame_surface(u,v,f):
 q=abs(u);sg=1 if u>=0 else -1;rear=f>0
 finish=1.90 if rear else 1.895
 t0=.72 if rear else .664
 s=2.26 if q<=t0 else lerp(2.26,finish,(q-t0)/(1.20-t0))
 toppt=top(s*f,sg*min(1,q/t0))
 ztop=toppt[2]
 zlow=.223 if s>=2.0 else lerp(.198,.223,(s-finish)/(2.-finish))
 t=max(0,min(1,(q-.41)/.684))
 wing=max(0,min(1,(q-.554)/.259))
 za=.312+.02*wing if rear else .299+.017*wing
 zb=.378+.019*wing if rear else .467+.01*wing
 cut=.023*exp(-((q-.41)/.032)**2)+.031*exp(-((q-1.094)/.071)**2)
 zc=(.819+.11*t**1.7 if rear else .515+.144*t**1.65)+cut
 zd=(.984+.04*t if rear else .669+.097*t)-cut*.55
 z=lin(v,[(0,zlow),(T[3],za),(T[7],zb),(T[9],zc),(T[13],zd),(1,ztop)])
 # Smooth the cheek around the corner and close back onto the exact hood and wing.
 x=lin(q,[(0,0),(.5,.5),(.625,.625),(.72,.718),(.781,.771),(.84,.816),(.90,.851),(.97,.879),(1.055,.901),(1.128,.914),(1.20,side(f*finish,z))])
 y=lin(q,[(0,2.284),(.41,2.275),(.554,2.258),(.625,2.242),(.72,2.215),(.781,2.188),(.84,2.155),(.90,2.119),(.97,2.07),(1.055,2.005),(1.128,1.948),(1.2,finish)])
 y+=.006*sin(v*9)*max(0,1.-q/1.2)
 # Pressed number plate recess, tailgate shut ledge and bumper return.
 if rear:
  r=max(0,min(1,(v-.448)/.137))
  blend=max(0,min(1,(1.07-q)/.35))
  if v<.448:
   offset=lin(v,[(0,-.052),(.195,-.023),(.448,-.013)])
  elif v>.585:
   offset=lin(v,[(.585,.006),(.655,.014),(.797,.018),(.86,.011),(1,0)])*max(0,1-q/.46)
  else:
   well=lin(q,[(0,1),(.309,1),(.38,.58),(.41,.19),(.446,0)]) 
   recess=lin(r,[(0,0),(.47,0),(.54,.64),(.61,1),(.894,1),(.934,.91),(.964,0),(1,0)])
   offset=lin(r,[(0,-.013),(.04,.014),(.11,.025),(.176,.024),(.22,.014),(.257,-.036),(.28,-.063),(.315,-.056),(.47,-.021),(.54,-.011),(.61,-.009),(.894,-.004),(.934,-.003),(.964,.008),(1,.006)])
   offset-=.049*recess*well
   offset*=1.-.98*max(0,min(1,(q-.5)/.29))*max(0,min(1,(r-.11)/.17))
   z+=.012*max(0,min(1,(q-.309)/.26))*sin(pi*r)
  y+=blend*offset
 k0=max(0.,min(1.,(q-.97)/.23))
 x=lerp(x,side(f*y,z),k0*k0*(3-2*k0))
 x-=.022*exp(-((v-.08)/.13)**2)*min(1,q)*min(1,(1.2-q)*12)
 k=max(0,(v-T[13])/(1-T[13]))**1.45
 return (lerp(sg*x,toppt[0],k),lerp(f*y,toppt[1],k),z)
for j,f in enumerate([-1,1]):
 name='Bumper'+str(j)
 us=[-q for q in reversed(Q[1:])]+Q
 TS=T if f<0 else T[:8]+[.448+.137*r for r in (.04,.11,.176,.22,.257,.28,.315,.47,.54,.61,.894,.934,.964)]+T[9:]
 grid(name,'body',lambda u,t:frame_surface(u,t,f),us,TS,(0,f,0),(1216,256+320*j,832,320))
 # The same missing faces are omitted on the dense bake target.
 a,b,c,d,e=parts[name];kept=[];uvs=[];holes=[]
 for index,face in enumerate(b):
  col=index%(len(us)-1);row=index//(len(us)-1)
  q=abs((us[col]+us[col+1])*.5)
  if (.41<q<1.094 and T[9]<=TS[row]<T[13]) or (.554<q<.813 and 3<=row<7):
   holes.append((col,row));continue
  kept.append(face);uvs.extend(c[index*4:index*4+4])
 parts[name]=[a,kept,uvs,['body']*len(kept),[True]*len(kept)]
 pockets[name]=(holes,len(us)-1,len(TS)-1)
box('Floor','rubber',(0,0,.249),(1.46,4.25,.131))
# canopy ring; upper and lower stations share exact boundaries
def roof(s,u):
 a=abs(u);k=(s+.075)/1.635
 return (u*(.716+.016*sin(k*pi)-.029*k*k),s,1.481+.066*sin(k*pi)-.05*k*k-.052*a*a-.017*((1-k)*a**10+k*a*a))
R=[-.075,.005,.126,.21,.36,.53,.72,.91,1.09,1.25,1.38,1.48,1.56]
grid('Crown','body',lambda u,s:roof(s,u),U,R,(0,0,1),(640,896,640,640))
def screen(u,t,rear=False):
 bot=top(2.26 if rear else -.922,u);hi=roof(1.56 if rear else -.075,u)
 a=sin(t*pi)
 return (lerp(bot[0],hi[0],t)+u*.022*a,lerp(bot[1],hi[1],t)+(.029 if rear else -.041)*a*(1-u*u),lerp(bot[2],hi[2],t)+.025*a)
for rear in [False,True]:
 name='Tailgate' if rear else 'Windscreen';sg=1 if rear else -1
 x=.858 if rear else .91
 a,b=(.202,.881) if rear else (.073,.955)
 def piece(k,l,r,m,h,nu,nv):
  grid(name,k,lambda u,t:screen(lerp(l,r,u),lerp(m,h,t),rear),nu,nv,(0,sg,1))
 if rear:
  # Compound curvature, rounded lower corners and black ceramic frit.
  a,b=.153,.925
  def extent(t):
   d=max(0.,1-(t-a)/.212);h=max(0.,1-(b-t)/.116)
   return .914-.205*(1-sqrt(max(0,1-d*d)))-.091*(1-sqrt(max(0,1-h*h)))
  rows=[a+.212*(1-cos(i*pi/10)) for i in range(6)]+[.452,.558,.652,.74]+[b-.116*(1-cos(i*pi/8)) for i in reversed(range(5))]
  rear_cols=[i/8 for i in range(-8,9)]
  def plate(u,t,depth=0):
   return V(screen(u,t,True))+V((0,.51,.86))*depth
  grid(name,'glass',lambda u,t:plate(u*extent(t),t),rear_cols,rows,(0,1,1))
  for y,end in [(a,0),(b,1)]:
   w=extent(y)
   grid(name,'body',lambda u,v:plate(u,lerp(y,end,v)),[-1,-.965,-.93,-w]+[u*w for u in rear_cols[1:-1]]+[w,.93,.965,1],2,(0,1,1))
  for side0 in [-1,1]:
   grid(name,'body',lambda u,t:plate(side0*lerp(extent(t),1,u),t),[0,.47,1],rows,(0,1,1))
  def perimeter(inset):
   def pt(u,t):
    v=lerp(a+.038*inset,b-.05*inset,(t-a)/(b-a))
    return plate(u*(extent(t)-inset*.04),v,.003)
   return [pt(u,a) for u in rear_cols[:-1]]+[pt(1,t) for t in rows[:-1]]+[pt(u,b) for u in rear_cols[:0:-1]]+[pt(-1,t) for t in rows[:0:-1]]
  outer=perimeter(0);inner=perimeter(1);L=len(outer)
  geo(name,'black',outer+inner,[(i,(i+1)%L,L+(i+1)%L,L+i) for i in range(L)],True)
  tube(name,'trim',outer,.007,4,True)
  # Pivot, arm, one-sided resting blade
  disk(name,'trim',plate(0,.221,.023),(0,.51,.86),.038,12)
  tube(name,'trim',[plate(u,v,h) for u,v,h in [(0,.221,.03),(.094,.231,.035),(.256,.263,.028),(.384,.267,.022)]],[.024,.017,.012,.009],6)
  line(name,'black',lambda t:plate(.117+.588*t,.263-.018*t*t,.011),.010,9)
  test=np.array([[screen(u,t,True) for u in np.linspace(-.87,.87,41)] for t in rows])
  assert np.max(abs(test-test[:,::-1]*[-1,1,1]))<1e-6
  assert np.max(np.diff(test[:,:,2],2,axis=1))<0
  print('Rear curvature: symmetric, no inflections, verified',test.shape,flush=True)
  continue
 piece('glass',-x,x,a,b,12,7)
 piece('body',-1,1,0,a,12,2)
 piece('body',-1,1,b,1,12,2)
 for side0 in [-1,1]:
  piece('body',side0*x,side0*1,a,b,2,9)
  line(name,'trim',lambda t:screen(side0*x,lerp(a,b,t),rear),.012,9)
 for y in [a,b]:line(name,'black',lambda t:screen(x*(t*2-1),y,rear),.013,16)
 # Twin blades parked on separate arcs below the sight line.
 def fw(u,t,depth):
  return V(screen(u,t,False))+V((0,-.51,.86))*depth
 for side0 in [-1,1]:
  pivot=-.345 if side0<0 else .512
  start=-.837 if side0<0 else -.039
  reach=.722 if side0<0 else .853
  def blade(t):
   return fw(start+reach*t,.129+.023*t+.006*sin(pi*t),.009)
  disk(name,'trim',fw(pivot,.048,.016),(0,-.51,.86),.023,10)
  tube(name,'trim',[fw(pivot,.048,.02),fw(pivot-.045,.084,.022),fw(start+.5*reach,.128,.019),blade(.5)],[.013,.010,.009,.007],5)
  line(name,'black',blade,.008,10)
  line(name,'slate',lambda t:blade(.32+.36*t)+V((0,-.004,.006)),.006,4)
for j,sg in enumerate([-1,1]):
 for k,(u0,u1,s0,s1) in enumerate([(-.922,.21,-.075,.21),(.21,1.353,.21,1.062),(1.353,2.26,1.062,1.56)]):
  name=['FrontDoor','RearDoor','Sail'][k]+str(sg)
  def sail(u,t):
   s=lerp(u0,u1,u);bot=top(s,sg);hi=roof(lerp(s0,s1,u),sg);a=sin(pi*t)
   return (lerp(bot[0],hi[0],t)+sg*.022*a,lerp(bot[1],hi[1],t),lerp(bot[2],hi[2],t)+.025*a)
  def section(mat,l,r,b,h,nu=6,nv=4):
   grid(name,mat,lambda u,v:sail(lerp(l,r,u),lerp(b,h,v)),nu,nv,(sg,0,.3))
  m=.096 if k==0 else .062;q=[.898,.951,.541][k]
  section('glass',m,q,.066,.915)
  section('body',0,1,0,.066,8,1)
  section('body',0,1,.915,1,8,1)
  section('body' if k==0 else 'black',0,m,.066,.915,2,5)
  section('body' if k==2 else 'black',q,1,.066,.915,3,5)
  for t in [.066,.915]:
   line(name,'trim',lambda u:sail(u*(q+.015 if k==2 else 1),t),.014,9)
   line(name,'chrome',lambda u:sail(u*(q+.015 if k==2 else 1),t-.009 if t<.1 else t+.009),.006,9)
  for l in (m,q):line(name,'black',lambda t:sail(l,.066+.849*t),.013,5)
  if k:line(name,'trim',lambda t:sail(0,t),.006,6)
  if k==0:
   line(name,'trim',lambda t:sail(.045,t),.018,6)
  if k==2:line('Tailgate','trim',lambda t:sail(.94+.06*t,t),.006,7)
 line('Crown','black',lambda t:roof(lerp(-.075,1.56,t),sg*.934),.009,13)
 n='Mirror'+str(sg)
 rod(n,'trim',(sg*.863,-.688,.98),(sg*1.01,-.681,1.018),.035,8)
 orb(n,'body',(sg*1.018,-.695,1.041),(.119,.082,.07),10,5)
 orb(n,'mirror',(sg*1.021,-.652,1.04),(.102,.042,.056),8,4)
 rod(n,'pearl',(sg*1.045,-.772,1.032),(sg*1.125,-.717,1.033),.007,6)
# Spoiler and fin
grid('Spoiler','body',lambda u,t:(u*.716,1.475+.257*t,roof(1.49,u)[2]+.012-.045*t+.025*sin(t*pi)),[x for x in U],4,(0,0,1))
line('Spoiler','black',lambda t:((2*t-1)*.716,1.73,roof(1.49,2*t-1)[2]-.043),.018,17)
line('Spoiler','red',lambda t:((2*t-1)*.32,1.744,roof(1.49,(2*t-1)*.45)[2]-.041),.012,10)
orb('Aerial','black',(0,1.224,1.496),(.039,.124,.053))
def emboss(q,r,d=0):
 return V(frame_surface(q,.448+.137*r,1))+V((0,d,0))
for sg in [-1,1]:
 def edgepoint(t):
  q=lin(t,[(0,.468),(.055,.52),(.13,.545),(.32,.566),(.72,.62),(1,.646)])
  return emboss(sg*q,.28+.72*t,.0025)
 line('Tailgate','trim',edgepoint,.007,13)
 for q in [.283,.782]:
  p=emboss(sg*q,.118,.004)
  ax=(sg*(.48 if q>.5 else .035),1,0)
  ring('Park','trim',p,ax,[(-.004,.017),(.001,.016),(.001,.013)],8)
  disk('Park','body',p,ax,.0129,8)
line('Tailgate','black',lambda t:emboss(.936*(t-.5),.28,.004),.008,14)
line('Tailgate','trim',lambda t:emboss(.694*(t-.5),.95,.001),.009,12)
orb('Latch','trim',(0,2.293,.869),(.073,.012,.02),12,4)
disk('Latch','lens',(0,2.301,.866),(0,1,-.25),.008,6)
tube('Aerial','body',[(0,1.221,1.513),(0,1.293,1.592),(0,1.31,1.61)],[.035,.019,.006])
# Grille bands, air intakes and a rolled lower lip
def oval(n,k,cx,y,z,w,h,sg=-1,N=24,lip=0,taper=0):
 def fn(t):
  a=t*2*pi;u=cos(a);v=sin(a);v=math.copysign(abs(v)**.48,v);u=math.copysign(abs(u)**.53,u)
  return (cx+u*w*(1+taper*v),y,z+v*h)
 ps=[fn(i/N) for i in range(N)]
 geo(n,k,ps,[list(range(N)) if sg==1 else list(reversed(range(N)))])
 if lip:tube(n,'alloy',ps,lip,5,True)
oval('Grille','mesh',0,-2.296,.394,.504,.144,-1,24,.008,-.083)
oval('Grille','black',0,-2.295,.613,.397,.047,-1,26,.006,.1)
for k in range(6):
 z=.296+k*.039;w=.47-.014*k
 rod('Grille','slate',(-w,-2.301,z),(w,-2.301,z),.005,5)
# Lower trim and rim follow the painted bumper instead of floating beyond its corners.
for f in [-1,1]:
 def skirt(u,t):
  p=V(frame_surface(u,.03+t*(.424 if f>0 else .03),f))
  return p+V((.006*u,.008*f,-.013*(1-t)))
 grid('Valance','trim',skirt,us,3,(0,f,0))
 for sg in [-1,1]:
  line('Valance','slate',lambda t:skirt(sg*t*1.17,.915),.005,16)
line('Tailgate','alloy',lambda t:emboss((2*t-1)*.383,.977,.004),.005,12)
for sg in [-1,1]:
 ring('Diffuser','chrome',(sg*.53,2.247,.222),(0,1,0),[(-.122,.046),(.023,.046),(.024,.04),(-.016,.038)],12)
 disk('Diffuser','black',(sg*.53,2.25,.222),(0,1,0),.039,12)
# Both projector assemblies and lower lamps close against the perimeter stations.
for f in [-1,1]:
 rear=f>0
 for s in [-1,1]:
  for aux in [False,True]:
   n=('Reflector' if rear else 'Fog') if aux else ('TailLamp' if rear else 'HeadLamp')
   n+=str(s)
   Q0=Q[8:17] if aux else Q[5:25]
   T0=T[3:8] if aux else T[9:14]
   def pp(u,t,d=0):
    q=lerp(Q0[0],Q0[-1],u);v=lerp(T0[0],T0[-1],t)
    x,y,z=frame_surface(s*q,v,f)
    ang=lin(q,[(0,0),(.41,.06),(.625,.23),(.781,.49),(.90,.83),(1.055,1.29),(1.2,1.54)])
    return (x-s*sin(ang)*d,y-f*cos(ang)*d,z)
   # Keep stations on every break in the opening. Positive offsets point inward.
   U0=[(q-Q0[0])/(Q0[-1]-Q0[0]) for q in Q0];V1=[(t-T0[0])/(T0[-1]-T0[0]) for t in T0]
   normal=(s*.52,f,0)
   border=.048 if aux else .019
   def L(u,t,d):return pp(lerp(border,1-border,u),lerp(.061,.939,t),d)
   def lip(u,t,d):
    m=d/.014
    return pp(lerp(u,lerp(border,1-border,u),m),lerp(t,lerp(.061,.939,t),m),d)
   for i in [0.,1.]:
    grid(n,'trim',lambda u,v:lip(u,i,v*.014),U0,1,(0,0,1-i*2))
    grid(n,'trim',lambda u,v:lip(i,u,v*.014),V1,1,(s*(1-i*2),0,0))
    grid(n,'tail' if rear else 'black',lambda u,v:L(u,i,.014+v*.054),U0,1,(0,0,1-i*2))
    grid(n,'trim',lambda u,v:L(i,u,.014+v*.054),V1,1,(s*(1-i*2),0,0))
   grid(n,'tail' if rear else 'black',lambda u,v:L(u,v,.068),U0,2,normal)
   def strip(k,a,b,z,h,deep,steps=15):
    grid(n,k,lambda u,v:L(lerp(a,b,u),z(u)+h*(v-.5),deep),steps,1,normal)
   if rear:
    if aux:
     strip('red',.01,.99,lambda u:.5,.88,.019,8)
     strip('highlight',.06,.94,lambda u:.66,.19,.017,8)
    else:
     strip('red',.008,.995,lambda u:.51,.81,.036)
     strip('highlight',.04,.96,lambda u:.72+.102*sin(pi*u),.119,.021)
     strip('tail',.019,.954,lambda u:.42+.125*u,.166,.022)
     strip('pearl',.055,.402,lambda u:.33+.066*u,.094,.018,8)
     strip('amber',.68,.926,lambda u:.48+.086*u,.084,.017,6)
     strip('highlight',.08,.915,lambda u:.18+.221*u,.071,.019)
     for r in range(7):
      a=.457+r*.031
      strip('highlight',a,a+.008,lambda u:.364,.16,.018,1)
   else:
    if aux:
     for h in [.13,.31,.49,.67,.85]:strip('slate',.03,.97,lambda u:h,.061,.046,7)
    for u,r in ([(.48,.036)] if aux else [(.155,.044),(.362,.048)]):
     ax=V((s*(.28 if aux else (.125 if u<.18 else .26)),f,.02)).normalized()
     p=V(L(u,.453,.045))
     ring(n,'alloy',p,ax,[(-.023,r),(.012,r),(.015,r*.86),(.003,r*.74)],12)
     disk(n,'lens',p+ax*.005,ax,r*.738,16)
     disk(n,'mirror',p+ax*.011,ax,r*.425,12)
    if not aux:
     strip('pearl',.028,.936,lambda u:.852-.3*u**5,.079,.016)
     strip('alloy',.03,.889,lambda u:.096+.14*u*u,.056,.019)
     strip('amber',.655,.904,lambda u:.34+.12*u,.093,.018,8)
     for i in range(4):
      a=.54+i*.034
      strip('slate',a,a+.008,lambda u:.5,.51,.026,1)
   # Laminated cover inset under the rim. Material is kept with the pane batch.
   grid(n,'crystal',lambda u,t:pp(lerp(.002,.998,u),lerp(.006,.994,t),.003-.002*sin(u*pi)*sin(t*pi)),U0,V1,normal)
# Number plates and raised type
glyph={'W':'101101101111101','R':'110101110101101','N':'101111111111101','2':'111001111100111','8':'111101111101111','E':'111100110100111','C':'111100100100111'}
for f in [-1,1]:
 z=.683 if f==1 else .463
 delta=.066 if f>0 else 0
 box('Plinth','trim',(0,f*(2.299-delta),z),(.552,.043,.136))
 box('Plinth','plate' if f>0 else 'pearl',(0,f*(2.324-delta),z),(.524,.008,.108))
 for j,ch in enumerate('WR28 NEC'):
  if ch==' ':continue
  for i,b in enumerate(glyph[ch]):
   if b=='1':
    x=f*((j-3.5)*.057+(i%3-1)*.013);h=z+(.028-i//3*.014)
    geo('Type','text',[(x+dx,f*(2.33-delta),h+dy) for dx,dy in [(-.0067,-.007),(.0067,-.007),(.0067,.007),(-.0067,.007)]],[[0,1,2,3] if f==1 else [3,2,1,0]])
# UK right-hand cabin
for s in [-1,1]:
 for j,y in enumerate([-.11,.925]):
  n='Seat'+str(s)+'_'+str(j);x=s*.408
  orb(n,'seat',(x,y,.523),(.34,.373,.139),10,5)
  box(n,'seat',(x,y+.227,.807),(.502,.156,.542),-.164)
  for k in [-1,1]:
   orb(n,'leather',(x+k*.237,y+.169,.794),(.084,.107,.261),8,5)
   rod(n,'chrome',(x+.086*k,y+.265,1.0),(x+.086*k,y+.28,1.16),.012,5)
  orb(n,'cabin',(x,y+.287,1.145),(.176,.091,.105),10,5)
box('Dash','cabin',(0,-.815,.806),(1.626,.462,.204))
box('Console','slate',(0,-.31,.64),(.257,.85,.282))
box('Console','trim',(0,-.565,.93),(.31,.05,.166))
box('Console','lens',(0,-.535,.93),(.28,.015,.139))
tube('RHD','trim',[(.411+.181*cos(i*pi/12),-.465+.046*sin(i*pi/12),.926+.165*sin(i*pi/12)) for i in range(24)],.019,5,True)
for i in [0,pi,1.5*pi]:rod('RHD','slate',(.411,-.465,.926),(.411+.181*cos(i),-.465+.046*sin(i),.926+.165*sin(i)),.024,6)
orb('RHD','cabin',(.411,-.454,.926),(.087,.041,.064))
box('Shelf','cabin',(0,1.662,.96),(1.53,.634,.077))
# Five swept split spokes, vented rotors and rolled tyre sidewalls
for s in [-1,1]:
 for y in [-1.42,1.42]:
  c=V((s*.836,y,.343));ax=V((s,0,0));n='Wheel.'+str(s)+'_'+str(y)
  ring(n,'tyre',c,ax,[(-.098,.223),(-.109,.308),(-.089,.337),(-.063,.342),(.067,.342),(.089,.335),(.108,.31),(.114,.275),(.098,.229)],26)
  ring(n,'rubber',c,ax,[(.113,.267),(.116,.27),(.113,.273)],20)
  ring(n,'slate',c,ax,[(-.103,.231),(.099,.231),(.115,.218),(.056,.205)],20)
  ring(n,'chrome',c,ax,[(.108,.231),(.116,.227),(.116,.216),(.106,.213)],24)
  disk(n,'disc',c+ax*.059,ax,.186,24)
  disk(n,'alloy',c+ax*.12,ax,.058,16)
  disk(n,'trim',c+ax*.125,ax,.032,12)
  box(n,'caliper',c+ax*.079+V((0,-.143,.018)),(.048,.069,.145))
  for i in range(5):
   a=i*2*pi/5
   def pt(u,r,h):return c+ax*h+V((0,cos(a+u)*r,sin(a+u)*r))
   disk(n,'black',pt(0,.042,.128),ax,.008,5)
   for j in [-1,1]:
    v=[pt(aa*j*s,r,h) for h0 in (0,.026) for aa,r,h in [(-.09,.047,.086+h0),(.039,.216,.083+h0),(.178,.216,.084+h0),(.354,.047,.088+h0)]]
    fs=[(4,5,6,7),(0,1,5,4),(2,3,7,6),(1,2,6,5),(3,0,4,7)]
    geo(n,'alloy' if j>0 else 'chrome',v,[f[::-1] if j>0 else f for f in fs])

def make(n,a,coll):
 vs,fs,uv,k,smooth=a;mesh=bpy.data.meshes.new(n);mesh.from_pydata(vs,[],fs);mesh.update()
 names=list(dict.fromkeys(k))
 for name in names:mesh.materials.append(mats[name])
 mesh.polygons.foreach_set('material_index',np.array([names.index(name) for name in k],np.int32))
 mesh.polygons.foreach_set('use_smooth',np.array(smooth,bool))
 mesh.uv_layers.new(name='Baked').data.foreach_set('uv',np.array(uv,np.float32).ravel())
 ob=bpy.data.objects.new(n,mesh);coll.objects.link(ob);return ob
for n,a in parts.items():make(n,a,edit)
print("LOW",len(parts),sum(len(f)-2 for a in parts.values() for f in a[1]),flush=True)
def link(n,data,p):
 ob=bpy.data.objects.new(n,data);studio.objects.link(ob);ob.location=p
 return ob
def aim(ob,c):ob.rotation_euler=(V(c)-ob.location).to_track_quat('-Z','Y').to_euler()
cam=link('Camera',bpy.data.cameras.new('Review'),(0,0,0));scene.camera=cam;cam.data.lens=55
scene.world=bpy.data.worlds.new('Soft grey');scene.world.use_nodes=True
scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.21,.245,.29,1)
for i,(p,w,h,power) in enumerate([((-3,3,6),5,2,485),((4,-2,4),5,1,285),((-2,-4,3),4,1,300),((2,4,3),3,.56,135)]):
 lamp=link('Studio strip',bpy.data.lights.new('Softbox','AREA'),p)
 lamp.data.shape='RECTANGLE';lamp.data.size=w;lamp.data.size_y=h;lamp.data.energy=power;aim(lamp,(0,0,.8))
for p in [(0,-6,1.64),(-5,0,1.78),(0,7,2.5)]:
 ob=link('Rim',bpy.data.lights.new('Kick','AREA'),p);ob.data.shape='RECTANGLE';ob.data.size=5;ob.data.size_y=.24;ob.data.energy=90;aim(ob,(0,0,.62))
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.001));floor=bpy.context.object;floor.name='Sweep';floor.data.materials.append(mats['disc'])
stage=mats['disc'].copy();floor.data.materials[0]=stage
bs=stage.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(.158,.173,.187,1);bs.inputs['Metallic'].default_value=0;bs.inputs['Roughness'].default_value=.81
scene.render.engine='CYCLES';scene.cycles.samples=10;scene.cycles.max_bounces=5;scene.cycles.use_denoising=True
scene.render.resolution_x=936;scene.render.resolution_y=564;scene.render.resolution_percentage=100
scene.view_settings.look='AgX - Medium High Contrast'
def render(tag,loc):
 cam.location=loc;aim(cam,(0,0,.747))
 scene.render.filepath=str(qa/('p28_'+tag+'.png'));bpy.ops.render.render(write_still=True)
cam.location=(0,-6.65,2.61);aim(cam,(0,-1.97,.90));scene.render.filepath=str(qa/'p28_press.png');bpy.ops.render.render(write_still=True)
render("back4",(-4.65,-7.43,3.30))
render("front4",(2.9,6.86,4.63))