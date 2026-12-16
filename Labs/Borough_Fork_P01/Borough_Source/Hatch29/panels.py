# Southwark / Wren five-door. Working coordinates across, aft, up in metres.
import bpy, numpy as np, math, os, sys, time, json
from math import sin,cos,pi,sqrt,exp,atan2
from mathutils import Vector as V, Matrix
from pathlib import Path
root=Path(__file__).resolve().parents[2]
src=Path(__file__).resolve().parent
out=src/'ready'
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
 if uv is None and smooth:
  # A single connected parameterization for smooth strips and glazing.
  pts=np.array(vertices);ext=np.ptp(pts,axis=0);axis=np.argsort(ext)[-2:]
  xy=(pts[:,axis]-pts[:,axis].min(axis=0))/np.maximum(1e-7,ext[axis])
  uv=[((x+w*u)/S,(y+h*v)/S) for u,v in xy]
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
 N=min(N,4)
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
 if n.startswith('Seat') or n=='RHD':N,M=6,3
 elif n.startswith('Mirror'):N,M=8,4
 else:N,M=6,3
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
 if r<.024:return ring(n,k,p,axis,[(0,r),(.0003,.0001)],5)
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
  tube('Wheel surround','trim',seq,.015,3)
  grid('Wheel wells','rubber',lambda s,t:(sg*(side(s,low(s))-.30*t),s,low(s)-.004),arch(c),1,(0,0,-1))
 for y in (.035,1.003):
  n=('FrontDoor' if y<.5 else 'RearDoor')+str(sg);z=belt(y)-.125;x=sg*(side(y,z)+.002)
  orb(n,'slate',(x,y,z),(.013,.092,.029),10,4)
  tube(n,'body',[(x,y-.097,z),(x+sg*.036,y-.07,z+.004),(x+sg*.036,y+.074,z+.008),(x,y+.096,z+.01)],.016,7)
  rod(n,'chrome',(x+sg*.05,y-.069,z+.009),(x+sg*.05,y+.072,z+.013),.005,5)
 line('Sill','trim',lambda t:(sg*.91,-1.02+2.04*t,.218),.031,6)
 line('Sill','edge',lambda t:(sg*.933,-1.02+2.04*t,.237),.006,5)
# Tapered hood
U=[i/7 for i in range(-7,8)]
hood=[lerp(-2.26,-.922,t) for t in samples(13)]
grid('Bonnet','body',lambda u,s:top(s,u),U,hood,(0,0,1),(0,896,640,512))
for sg in [-1,1]:
 line('Bonnet','trim',lambda t:top(-2.192+1.27*t,sg*(.806+.068*t)),.004,12)
line('Bonnet','trim',lambda t:top(-2.192,(t*2-1)*.806),.004,12)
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
 stations=[q for i,q in enumerate(Q) if i not in [1,7,9,12,14,17,19,22]]
 us=[-q for q in reversed(stations[1:])]+stations
 TS=T if f<0 else T[:8]+[.448+.137*r for r in (.11,.22,.28,.315,.47,.54,.61,.894,.964)]+T[9:]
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
# Packed detail charts occupy unused atlas space. Pixel positions use bottom-left origin.
tiles={'main':(0,1536,512,160),'tailLED':(512,1536,512,160),
       'fog':(1024,1536,256,160),'reflect':(1280,1536,256,160),
       'lower':(0,1696,768,256),'upper':(0,1952,768,96),
       'plateF':(768,1696,512,144),'plateR':(768,1840,512,144),
       'rotor':(1280,896,512,512),'cap':(1792,896,224,224)}
def atlas(tile,s,t):
 x,y,w,h=tiles[tile]
 return ((x+9+(w-18)*s)/S,(y+9+(h-18)*t)/S)
def patch(n,tile,fn,cols,rows,normal):
 pts=[fn(u,v) for v in rows for u in cols]
 uv=[atlas(tile,u,v) for v in rows for u in cols]
 vs=[];nx=len(cols)
 for j in range(len(rows)-1):
  for i in range(nx-1):
   a=j*nx+i
   quad=[a,a+1,a+1+nx,a+nx]
   if (V(pts[a+1])-V(pts[a])).cross(V(pts[a+nx])-V(pts[a])).dot(V(normal))>0:quad.reverse()
   vs.append(quad)
 geo(n,'body',pts,vs,True,uv)
def medallion(n,tile,p,s,r,N):
 pts=[p];uv=[atlas(tile,.5,.5)]
 for i in range(N):
  a=2*pi*i/N
  pts.append(p+V((0,r*cos(a),r*sin(a))))
  uv.append(atlas(tile,.5+.5*cos(a),.5+.5*sin(a)))
 geo(n,'body',pts,[[0,1+(i+1)%N,1+i] if s==1 else [0,1+i,1+(i+1)%N] for i in range(N)],False,uv)
