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
analytic={}
def signature(p):return tuple(round(float(c),5) for c in p)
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
 if chart and n.startswith(('Wing','FrontDoor','RearDoor','Quarter','Bonnet')):
  eps=.0001
  for x0,s0,z0 in pts:
   if n=='Bonnet':
    continue
   sg=1 if x0>0 else -1
   ds=(side(s0+eps,z0)-side(s0-eps,z0))/(2*eps)
   dz=(side(s0,z0+eps)-side(s0,z0-eps))/(2*eps)
   analytic[signature(cv((x0,s0,z0)))]=V((sg,ds,-dz)).normalized()
  if n=='Bonnet':
   for s in vs:
    for u in us:
     du=V(cv(fn(u+eps,s)))-V(cv(fn(u-eps,s)))
     dv=V(cv(fn(u,s+eps)))-V(cv(fn(u,s-eps)))
     analytic[signature(cv(fn(u,s)))]=dv.cross(du).normalized()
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
# Continuous shoulder contour. Stations above the arch follow the belt, not the tyre.
def ease(t):
 t=min(1,max(0,t));return t*t*(3-2*t)
def width(s):
 if s>1.9:
  r=(2.26-s)/.36
  return .766+.176*(1-(1-r)**2.5)
 if s< -1.895:
  r=(s+2.26)/.365
  return .71+.214*(1-(1-r)**2.24)
 return .924+.018*ease((s-.34)/1.1)+.013*exp(-((s+1.42)/.4)**2)*ease((s+1.895)/.32)
def belt(s):
 if s<-.922:
  t=(-s-.922)/1.338
  return .93-.052*t-.046*t*t-.103*t**4
 if s>1.56:
  t=(s-1.56)/.70
  return 1.051+.041*t-.052*t*t
 return .93+.039*(s+.922)+.024*ease((s-.4)/1.16)
def low(s):
 t=abs(abs(s)-1.42)
 return .342+sqrt(max(0,.391**2-t*t)) if t<=.391 else (.198 if abs(s)<2 else .223)
def side(s,z):
 d=belt(s)-z
 return width(s)-.046*exp(-(d/.071)**2)+.003*(exp(-((d-.109)/.053)**2)-exp(-(.109/.053)**2)*exp(-(d/.062)**2))-.019*exp(-((z-.344)/.138)**2)-.038*ease((.326-z)/.163)
def top(s,u):
 a=abs(u);h=ease((-s-.922)/1.338)
 # Crown and two shallow swages taper to zero at the cowl and the front shut.
 hood=.0055*exp(-((u*u-.46)/.185)**2)*4*h*(1-h)
 offset=.058*ease((s-1.9)/.36)-.077*ease((-s-1.895)/.365)
 return (u*(width(s)-.046),s-offset*a**2.8,belt(s)+.043*(1-a*a)+hood)
def bottom(s,v,sg):
 base=low(s);shoulder=belt(s)
 z=shoulder-v if v<=.12 else lerp(shoulder-.12,base,(v-.12)/.88)
 return (sg*side(s,z),s,z)
def arch(c):return [c-.392]+[c-.391*cos(pi*j/16) for j in range(17)]+[c+.392]
SS=[[-1.895]+arch(-1.42)+[-.922],[-.922,-.8,-.62,-.44,-.26,-.08,.065,.21],[.21,.39,.58,.75,.89,1.004]+arch(1.42)[:7],arch(1.42)[6:]+[1.90]]
V0=[1.,.835,.68,.47,.27,.12,.086,.061,.041,.022,0.]
for j,sg in enumerate([-1,1]):
 for i,U in enumerate(SS):
  n=['Wing','FrontDoor','RearDoor','Quarter'][i]+str(sg)
  grid(n,'body',lambda s,v:bottom(s,v,sg),U,V0,(sg,0,0),([0,352,608,864][i],256+j*320,[352,256,256,352][i],320))
  if i:
   tube(n,'trim',[V(bottom(U[0],v,sg))+V((sg*.001,0,0)) for v in V0],.0045,4)
 for c in (-1.42,1.42):
  seq=[bottom(s,1,sg) for s in arch(c)]
  tube('Wheel surround','trim',seq,.018,5)
  grid('Wheel wells','rubber',lambda s,t:(sg*(side(s,low(s))-.30*t),s,low(s)-.004),arch(c),1,(0,0,-1))
 for y in (.035,1.003):
  n=('FrontDoor' if y<.5 else 'RearDoor')+str(sg);z=belt(y)-.125;x=sg*(side(y,z)+.002)
  orb(n,'slate',(x,y,z),(.013,.092,.029),10,4)
  tube(n,'body',[(x,y-.097,z),(x+sg*.036,y-.07,z+.004),(x+sg*.036,y+.074,z+.008),(x,y+.096,z+.01)],.016,7)
  rod(n,'chrome',(x+sg*.05,y-.069,z+.009),(x+sg*.05,y+.072,z+.013),.005,5)
 line('Sill','trim',lambda t:(sg*.91,-1.02+2.04*t,.218),.031,6)
 line('Sill','edge',lambda t:(sg*.933,-1.02+2.04*t,.237),.006,5)
# Tapered hood
U=[i/10 for i in range(-10,11)]
hood=[lerp(-2.26,-.922,t) for t in samples(17)]
grid('Bonnet','body',lambda u,s:top(s,u),U,hood,(0,0,1),(0,896,640,512))
for sg in [-1,1]:
 line('Bonnet','trim',lambda t:top(-2.192+1.27*t,sg*(.806+.068*t)),.004,19)
line('Bonnet','trim',lambda t:top(-2.192,(t*2-1)*.806),.004,18)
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
 zd=(.984+.028*t if rear else .654+.082*t)-cut*.55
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
 # Blend the end cap into the adjacent side's actual elevation samples.
 seam=ease((q-1.094)/.106)
 base=[bottom(f*finish,v,1) for v in V0]
 spans=[T[i] for i in (0,2,4,6,8,9,10,11,13,15,16)]
 if rear:spans[1:5]=[T[7]]+[.448+.137*r for r in (.22,.47,.894)]
 else:spans[4]=.448
 z=lerp(z,lin(v,list(zip(spans,[p[2] for p in base]))),seam if v<1 else 0.)
 k0=max(0.,min(1.,(q-.945)/.239))
 x=lerp(x,side(f*y,z),k0*k0*(3-2*k0))
 x-=.022*exp(-((v-.08)/.13)**2)*min(1,q)*min(1,(1.2-q)*12)
 k=ease((v-T[13])/(1-T[13]))
 xx=lerp(x,abs(toppt[0]),k)
 yy=lerp(f*y,toppt[1],k)
 # No double shoulder offset on the terminal row.
 xx=lerp(xx,side(yy,z),ease((q-1.055)/.145)*(1-k))
 xx=lerp(xx,lin(v,list(zip(spans,[p[0] for p in base]))),seam if v<1 else 0.)
 if q==1.2:
  ds=(side(yy+.0001,z)-side(yy-.0001,z))/.0002
  dz=(side(yy,z+.0001)-side(yy,z-.0001))/.0002
  analytic[signature(cv((sg*xx,yy,z)))]=V((sg,ds,-dz)).normalized()
 return sg*xx,yy,z
for j,f in enumerate([-1,1]):
 name='Bumper'+str(j)
 us=[-q for q in reversed(Q[1:])]+Q
 TS=T if f<0 else T[:8]+[.448+.137*r for r in (.04,.11,.176,.22,.28,.315,.47,.54,.61,.894,.964)]+T[9:]
 grid(name,'body',lambda u,t:frame_surface(u,t,f),us,TS,(0,f,0),(1216,256+320*j,832,320))
 # The same missing faces are omitted on the dense bake target.
 a,b,c,d,e=parts[name];kept=[];uvs=[];holes=[];skins=[]
 for index,face in enumerate(b):
  col=index%(len(us)-1);row=index//(len(us)-1)
  q=abs((us[col]+us[col+1])*.5)
  if (.41<q<1.094 and T[9]<=TS[row]<T[13]) or (.554<q<.813 and 3<=row<7):
   holes.append((col,row));continue
  kept.append(face)
  if f==1 and row<7:
   skins.append('trim')
   x,y,w,h=uvrect('trim')
   uvs.extend([((x+i*w)/S,(y+j*h)/S) for i,j in [(0,0),(1,0),(1,1),(0,1)]])
  else:
   skins.append('body');uvs.extend(c[index*4:index*4+4])
 parts[name]=[a,kept,uvs,skins,[True]*len(kept)]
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
# Flush glazing. The visible aperture, ceramic border, rubber and pillar
# share points, including the short radii at the corners.
def glaze(name,form,norm,dims,cols,rows,ends,wind=False):
 l,r,b,t=dims
 def subdiv(n):return [0,.036]+[.113+.774*j/(n-4) for j in range(n-3)]+[.964,1]
 X=subdiv(cols);Y=subdiv(rows)
 def bounds(u,v,layer):
  if layer==3:return V(form(u,v if wind else .962*v))
  du=min(u,1-u);dv=min(v,1-v)
  corner=max(0,1-du/.091-dv/.11)**2
  edge=.012 if wind else .010
  x=lerp(l+(2-layer)*edge,r-(2-layer)*edge,u)+math.copysign((.015 if wind else .031)*corner,.5-u)
  ey=(2-layer)*(.017 if wind else .020)
  y=lerp(b+ey,t-ey,v)+math.copysign((.031 if wind else .036)*corner,.5-v)
  return V(form(x,y))+V(norm)*[-.004,-.002,.001][layer]
 # Only the perimeter carries the corner and border offsets.
 def inner(u,v):
  x=lerp(l+( .024 if wind else .020),r-(.024 if wind else .020),u)
  y=lerp(b+(.034 if wind else .040),t-(.034 if wind else .040),v)
  amount=max(0,1-min(u,1-u)/.091-min(v,1-v)/.11)**2
  x+=math.copysign((.015 if wind else .031)*amount,.5-u)
  y+=math.copysign((.031 if wind else .036)*amount,.5-v)
  return V(form(x,y))-V(norm)*.004
 grid(name,'glass',inner,X,Y,norm)
 for edge in range(4):
  def at(h,k):
   u,v=[(h,0),(1,h),(h,1),(0,h)][edge]
   return inner(u,v) if k==0 else bounds(u,v,k)
  for idx,mat in enumerate(['black','trim',ends[edge]]):
   grid(name,mat,lambda h,i:at(h,idx).lerp(at(h,idx+1),i),X if edge%2==0 else Y,1,norm)
for rear in [False,True]:
 name='Tailgate' if rear else 'Windscreen';sg=1 if rear else -1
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
 glaze(name,lambda u,v:screen(2*u-1,v), (0,-.51,.86),(.027,.973,.032,.973),16,9,['trim','body','body','body'],True)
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
 for k,(u0,u1,s0,s1) in enumerate([(-.922,.21,-.075,.21),(.21,1.42-.391*cos(5*pi/16),.21,1.062),(1.42-.391*cos(5*pi/16),2.26,1.062,1.56)]):
  name=['FrontDoor','RearDoor','Sail'][k]+str(sg)
  def sail(u,t):
   s=lerp(u0,u1,u);bot=top(s,sg);hi=roof(lerp(s0,s1,u),sg);a=sin(pi*t)
   return (lerp(bot[0],hi[0],t)+sg*.022*a,lerp(bot[1],hi[1],t),lerp(bot[2],hi[2],t)+.025*a)
  end=.612 if k==2 else 1.
  glaze(name,lambda u,t:sail(u*end,t),(sg,0,.35),
    ([.064,.957,.039,.945],[.052,.954,.039,.945],[.079,.953,.039,.945])[k],
    [9,9,7][k],7,['trim','body' if k==2 else 'black','body','body' if k==0 else 'black'])
  grid(name,'body',lambda u,t:sail(u*end,.962+.038*t),[0,.036,.113,.2678,.4226,.5774,.7322,.887,.964,1] if k<2 else [0,.036,.113,.371,.629,.887,.964,1],1,(sg,0,.4))
  if k==2:
   grid(name,'body',lambda u,t:sail(lerp(end,1,u),t),6,[0,.036,.113,.371,.629,.887,.964,1],(sg,0,.4))
   line('Tailgate','trim',lambda t:sail(1,t),.005,11)
  if k:line(name,'trim',lambda t:V(sail(0,t*.962))+V((sg*.002,0,0)),.004,10)
 line('Crown','black',lambda t:roof(lerp(-.075,1.56,t),sg*.934),.009,13)
 n='Mirror'+str(sg)
 rod(n,'trim',(sg*.863,-.688,.98),(sg*1.01,-.681,1.018),.035,8)
 orb(n,'body',(sg*1.018,-.695,1.041),(.119,.082,.07),10,5)
 orb(n,'mirror',(sg*1.021,-.652,1.04),(.102,.042,.056),8,4)
 rod(n,'pearl',(sg*1.045,-.772,1.032),(sg*1.125,-.717,1.033),.007,6)
# Spoiler and fin
def wingtip(u,t):
 return (u*(.683+.022*t),1.475+.257*t,roof(1.49,u)[2]+.004-.043*t+.017*sin(t*pi))
grid('Spoiler','body',wingtip,U,4,(0,0,1))
for sg in [-1,1]:
 grid('Spoiler','body',lambda t,v:V(wingtip(sg,t)).lerp(V(screen(sg,.995-.218*t,True)),v),4,1,(sg,0,0))
grid('Spoiler','trim',lambda u,t:V(wingtip(u,1)).lerp(V(screen(u,.794,True)),t),U,1,(0,1,-1))
line('Spoiler','black',lambda t:((2*t-1)*.705,1.73,roof(1.49,2*t-1)[2]-.043),.018,17)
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
 if f<0:grid('Valance','trim',skirt,us,1,(0,f,0))
 for sg in [-1,1]:
  line('Valance','slate',lambda t:skirt(sg*t*1.17,.997),.005,16)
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
# Fine lower edge, moulded ribs and a slim painted lip over the valance.
line('Valance','rubber',lambda u:V(frame_surface((2*u-1)*1.04,.167,1))+V((0,.003,0)),.007,22)
for q in [-.384,-.206,.206,.384]:
 grid('Valance','rubber',lambda u,v:V(frame_surface(q,.165*v,1))+V((.013*u,.011*(1-v),-.018*(1-v))),[-1,0,1],1,(0,1,0))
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

def fair_normals(mesh):
 per=[analytic.get(signature(v.co),(0,0,0)) for v in mesh.vertices]
 if any(x!=(0,0,0) for x in per):mesh.normals_split_custom_set_from_vertices(per)
def make(n,a,coll):
 vs,fs,uv,k,smooth=a;mesh=bpy.data.meshes.new(n);mesh.from_pydata(vs,[],fs);mesh.update()
 names=list(dict.fromkeys(k))
 for name in names:mesh.materials.append(mats[name])
 mesh.polygons.foreach_set('material_index',np.array([names.index(name) for name in k],np.int32))
 mesh.polygons.foreach_set('use_smooth',np.array(smooth,bool))
 mesh.uv_layers.new(name='Baked').data.foreach_set('uv',np.array(uv,np.float32).ravel())
 fair_normals(mesh)
 ob=bpy.data.objects.new(n,mesh);coll.objects.link(ob);return ob
for n,a in parts.items():make(n,a,edit)
print("LOW",len(parts),sum(len(f)-2 for a in parts.values() for f in a[1]),flush=True)

for name,k,pts,rect,rev in charts:
 if name.startswith(('Bumper','Wing','FrontDoor','Quarter','RearDoor')):
  dz=np.diff(pts[:,:,2],axis=0)
  assert dz.min()>0,(name,dz.min(),np.unravel_index(dz.argmin(),dz.shape))
for f in [-1,1]:
 cap=next(g[2] for g in charts if g[0]=='Bumper'+str(int(f>0)))
 for sg in [-1,1]:
  left=cap[:,0 if sg<0 else -1]
  right=np.array([bottom(1.90 if f>0 else -1.895,v,sg) for v in V0])
  miss=np.max([np.linalg.norm(left-p,axis=1).min() for p in right])
  print('Seam',sg,f,'max gap at panel anchors mm',round(miss*1000,5),flush=True)
  assert miss<.0002
