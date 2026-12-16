import bpy, math, sys, json, os
from pathlib import Path
from math import sin,cos,pi,sqrt,atan2
from mathutils import Vector as V, Matrix
from collections import defaultdict
D=Path(__file__).resolve().parent
lab=D.parent.parent
spec=json.loads((lab/'scripts/vehicles.json').read_text())
args=sys.argv[sys.argv.index('--')+1:]
kind=args[0]
suv=kind=='suv'; van=kind=='van'; bus=kind=='bus'; truck=kind=='truck'; heavy=truck or bus
W,L,H,colour,plate={'suv':(2.03,4.90,1.88,'284e4b','LF22  YRO'),'van':(2.12,5.54,2.53,'d9dcd8','VR19  PEV'),'truck':(2.4,7.38,3.13,'b74822','HJ68  AWC'),'bus':(2.53,10.6,4.32,'a41621','LW17  XFE')}[kind]
w=W/2;l=L/2;sp=spec[kind];ax=sp['axle_z'];r=sp['visual']['tyre_radius']
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.unit_settings.system='METRIC'
sc.render.engine='CYCLES';sc.cycles.samples=9;sc.cycles.max_bounces=5;sc.cycles.use_denoising=True
try:
 pref=bpy.context.preferences.addons['cycles'].preferences
 pref.compute_device_type='OPTIX';pref.get_devices()
 if any(d.type=='OPTIX' for d in pref.devices):
  for d in pref.devices:d.use=d.type=='OPTIX'
  sc.cycles.device='GPU'
except Exception as e:print(e)
sc.render.resolution_x=1200;sc.render.resolution_y=800;sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG';sc.render.film_transparent=False
sc.view_settings.view_transform='AgX';sc.view_settings.look='AgX - Medium High Contrast'
sc.render.use_persistent_data=True
root=bpy.data.objects.new(kind.upper()+'  /  SE1 series',None);sc.collection.objects.link(root)
root['contract']=json.dumps(sp);root['nominal_m']=[W,H,L];root['mass_kg']=sp['contact']['moving_kg'];root['fire_duration']=10.;root['front_sign']=sp['front_sign'];root['stage']='master / unbaked'
parts={};mats={};geo=defaultdict(lambda:[[],[]])
def col(h):return tuple(((int(h[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4))+(1.,)
def mat(n,h,mt=.0,ro=.37,coat=0,glass=0,glow=0):
 m=bpy.data.materials.new(n);m.use_nodes=True;m.diffuse_color=col(h);mats[n]=m
 ns=m.node_tree.nodes;links=m.node_tree.links;b=ns.get('Principled BSDF');p=b.inputs
 p['Base Color'].default_value=col(h);p['Roughness'].default_value=ro;p['Metallic'].default_value=mt;p['Coat Weight'].default_value=coat;p['Coat Roughness'].default_value=.14
 if glass:
  p['IOR'].default_value=1.45;p['Transmission Weight'].default_value=glass
 if glow:p['Emission Color'].default_value=col(h);p['Emission Strength'].default_value=glow
 if n in ['Paint','Porcelain','Tyre','Fascia','Cargo']:
  tx=ns.new('ShaderNodeTexNoise');tx.location=(-580,180);tx.inputs['Scale'].default_value=22 if n=='Tyre' else 7;tx.inputs['Detail'].default_value=5
  mix=ns.new('ShaderNodeMapRange');mix.location=(-310,220);mix.inputs[3].default_value=ro-.08;mix.inputs[4].default_value=ro+.13
  links.new(tx.outputs['Fac'],mix.inputs[0]);links.new(mix.outputs[0],p['Roughness'])
mat('Paint',colour,.41 if suv else .22,.255,.48)
mat('Cargo','c8cecc',.27,.34,.18);mat('Glass','243741',.28,.115,.44,.20);mat('Visor','121c23',.25,.155,.42)
mat('Seal','101317',.08,.35);mat('Fascia','23272b',.13,.43)
mat('Tyre','1b1d20',0,.54);mat('Steel','70787d',.75,.31);mat('Alloy','b7bdc2',.78,.235)
mat('Edge','dde0e0',.9,.175);mat('Piano','101318',.38,.215,.28)
mat('Well','090b0c',0,.67);mat('Red','b20e11',.23,.19,.48);mat('Tail','ff2220',.18,.16,.32,0,.48)
mat('Orange','e68524',.24,.21,.31);mat('Lens','d5e8f0',.40,.14,.65,0,.22)
mat('Lamp','eff9ff',.22,.17,.26,0,1.35);mat('Yellow','faca3d',.06,.30)
mat('Ink','121519');mat('Ivory','e9ece7',.09,.29);mat('Seat','323c44',0,.74)
mat('Slate','263f50',.36,.29);mat('Gold','ffb635',.08,.3,0,0,.87)
mat('Ground','80878b',.03,.78)
def group(id):
 global G
 G=id
 if G not in parts:
  q=bpy.data.objects.new(G,None);sc.collection.objects.link(q);q.parent=root;q.empty_display_size=.07;parts[G]=q
def mesh(m,v,f,sm=False,bev=0):
 a,b=geo[G,m,sm,bev];n=len(a);a.extend(tuple(p) for p in v);b.extend(tuple(n+k for k in face) for face in f)
def box(m,c,size,b=.0,rot=None):
 x,y,z=[i/2 for i in size];v=[(X,Y,Z) for Z in [-z,z] for X,Y in [(-x,-y),(x,-y),(x,y),(-x,y)]]
 if rot is not None:v=[rot@V(q) for q in v]
 mesh(m,[V(c)+V(q) for q in v],[(3,2,1,0),(4,5,6,7)]+[(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)],False,b)
def grid(m,rs,loop=False,cap=False,sm=True,bev=0):
 n=len(rs[0]);f=[]
 for j in range(len(rs)-1):
  for i in range(n if loop else n-1):
   a=j*n+i;b=j*n+(i+1)%n;f.append((a,b,b+n,a+n))
 if cap:f.extend([list(range(n-1,-1,-1)),list(range(n*(len(rs)-1),n*len(rs)))])
 mesh(m,[p for row in rs for p in row],f,sm,bev)
def rod(m,a,b,R,N=10):
 a=V(a);b=V(b);d=(b-a).normalized();u=d.orthogonal().normalized()*R;v=d.cross(u)
 ring=[u*cos(i*2*pi/N)+v*sin(i*2*pi/N) for i in range(N)]
 grid(m,[[c+p for p in ring] for c in [a,b]],True,True,True)
def line(m,pts,R,N=8):
 for a,b in zip(pts,pts[1:]):
  if (V(a)-V(b)).length>1e-5:rod(m,a,b,R,N)
def inset(m,pts,b=.0):
 mesh(m,pts,[tuple(range(len(pts)))],False,b)
def label(txt,m,x,y,z,size,face=-1):
 cu=bpy.data.curves.new(txt,'FONT');cu.body=txt;cu.size=size;cu.align_x='CENTER';cu.align_y='CENTER';cu.extrude=.0008;cu.bevel_depth=.00025;cu.materials.append(mats[m])
 ft=Path('C:/Windows/Fonts/arialbd.ttf')
 if ft.exists():cu.font=bpy.data.fonts.load(str(ft),check_existing=True)
 ob=bpy.data.objects.new('Lettering '+txt,cu);sc.collection.objects.link(ob);ob.parent=parts[G];ob.location=(x,y,z)
 ob.rotation_euler=(pi/2,0,0 if face==-1 else pi if face==1 else pi/2 if face==2 else -pi/2)
def rim(m,x,y,z,seq,N=48):
 grid(m,[[(x+a,y+b*cos(i*2*pi/N),z+b*sin(i*2*pi/N)) for i in range(N)] for a,b in seq],True,False,True)
def disk(m,x,y,z,R,th=.014,n=28):
 rod(m,(x-th/2,y,z),(x+th/2,y,z),R,n)
def wheels():
 for s in [-1,1]:
  for y in [-ax,ax]:
   x=s*sp['visual']['hub_x'];b=w-abs(x)+.034;z=r
   group(('Front' if y<0 else 'Rear')+' wheel '+('L' if s>0 else 'R'))
   parts[G]['pivot']=[x,y,z]
   def profile(m,seq):rim(m,x,y,z,[(s*dx*b,rad*r) for dx,rad in seq])
   profile('Tyre',[(-1.35,.56),(-1.38,.84),(-1.28,.943),(-1.08,.991),(-.78,1),(.59,1),(.83,.982),(.95,.934),(1.05,.81),(1.02,.705),(.97,.63),(.77,.56),(-1.35,.56)])
   for v in [.67,.88,.917]:profile('Fascia',[(.98 if v>.88 else 1.02,v-.011),(1 if v>.88 else 1.047,v),(1 if v>.88 else 1.025,v+.008)])
   for k in range(52):
    a=k*2*pi/52
    box('Tyre',(x-.15*b*s,y+cos(a)*r*.992,z+sin(a)*r*.992),(b*1.77,.009,.031),.002,Matrix.Rotation(a,3,'X'))
   profile('Alloy',[(.55,.61),(.98,.61),(1.025,.59),(1.02,.554),(.85,.54),(.24,.54)])
   disk('Well',x+s*b*.23,y,z,r*.58,.045)
   disk('Steel',x+s*b*.53,y,z,r*.46,.021)
   if suv:
    box('Red',(x+s*b*.67,y+.123,z),(.043,.075,.159),.016)
    for k in range(5):
     for j in [-1,1]:
      a=k*2*pi/5
      vv=[]
      for t in [.78,1.02]:
       for ang,rad in [(.018,.13),(.065,.55),(.188,.56),(.27,.18)]:
        ang=a+j*ang
        vv.append((x+s*b*t,y+cos(ang)*rad*r,z+sin(ang)*rad*r))
      mesh('Alloy' if j==1 else 'Steel',vv,[(0,1,2,3),(4,5,6,7)]+[(i,(i+1)%4,4+(i+1)%4,4+i) for i in range(4)],False,.004)
   else:
    disk('Alloy',x+s*b*.87,y,z,r*.536,.024,48)
    for i in range(10 if heavy else 14):
     a=2*pi*i/(10 if heavy else 14);disk('Well',x+s*(b*.87+.013),y+r*.428*cos(a),z+r*.428*sin(a),r*(.075 if heavy else .057),.004,14)
   disk('Steel',x+s*b,y,z,r*(.28 if heavy else .185),.052)
   disk('Piano' if suv else 'Alloy',x+s*(b+.031),y,z,r*.11,.024)
   for j in range(8 if heavy else 5):
    a=j*2*pi/(8 if heavy else 5);rr=r*(.208 if heavy else .139)
    disk('Edge',x+s*(b+.034),y+rr*cos(a),z+rr*sin(a),.016 if heavy else .010,.012,6)
   if heavy and y>0:disk('Tyre',x-s*b*2.03,y,z,r*.995,.19,48)
group('Frame')
box('Well',(0,0,.29),(W-.49,L-.39,.186),.05)
wheels()

# Horizontal belt sections. Dense samples kept for primary reflection and wheel cuts.
def ringpts(X,F,B,R,n=8,steps=0):
 pts=[]
 for i,(u,v) in enumerate([(X-R,F+R),(X-R,B-R),(-X+R,B-R),(-X+R,F+R)]):
  for k in range(n+1):
   a=(i-1)*pi/2+pi*k/(2*n)
   pts.append((u+R*cos(a),v+R*sin(a)))
  if steps and i in [0,2]:
   for k in range(1,steps):pts.append((X if i==0 else -X,F+R+(B-F-2*R)*(k/steps if i==0 else 1-k/steps)))
 return pts
def loft(m,levels,R=.17,b=0,cap=True):
 grid(m,[[(x,y,z) for x,y in ringpts(X,F,B,min(R,X*.48,(B-F)*.43))] for z,X,F,B in levels],True,cap,True,b)
def panel(m,e,z1,z2,x0,x1,y,rad=.04,inset=.0):
 # radiused lens surround, laid into the end cap
 R=min(rad,(z2-z1)*.445,(x1-x0)*.41)
 pts=ringpts((x1-x0)*.5,z1,z2,R,5)
 rows=[[(x+(x0+x1)/2,y+e*d,z) for x,z in pts] for d in [-.015,.0]]
 grid(m,rows,True,True,False,.003)
def fascia(m,e,x,z,a,h,y,b=.018):
 panel(m,e,z-h/2,z+h/2,x-a/2,x+a/2,y,b)
def plate_at(e,y,z):
 fascia('Seal',e,0,z,.563,.142,y,.021)
 fascia('Ivory' if e<0 else 'Yellow',e,0,z,.521,.112,y+e*.01,.009)
 label(plate,'Ink',0,y+e*.014,z,.105,e)
def glassbar(s,a,b,rad=.012,m='Seal'):
 line(m,[(s*x,y,z) for x,y,z in (a,b)],rad)
def sidepane(s,m,poly):
 pts=[(s*x,y,z) for x,y,z in poly]
 inset(m,pts);line('Seal',pts+[pts[0]],.012)
def mirrors(y,z,span):
 for s in [-1,1]:
  group('Mirror '+str(s))
  line('Piano',[(s*(w-.065),y,z),(s*(w+.077),y,z+.048),(s*(w+span),y+.041,z+.082)],.028)
  h=.39 if heavy else .227 if van else .148;X=s*(w+span)
  box('Fascia' if not suv else 'Paint',(X,y+.035,z+.118),(.163 if heavy else .216,.148,h),.052)
  box('Seal',(X,y+.095,z+.118),(.153 if heavy else .209,.061,h*.94),.024)
  box('Steel',(X,y+.128,z+.118),(.13 if heavy else .182,.014,h*.83),.006)
  if heavy:line('Seal',[(X,y,z+.205),(X,y,z+.45),(s*(w-.05),y+.09,z+.45)],.018)
  else:box('Lens',(X,y-.041,z+.102),(.145,.008,.014),.003)
def wipe(F,Z,rake,X):
 group('Screen hardware')
 for s in [-1,1]:
  a=s*X*.44
  rod('Fascia',(a,F-.025,Z+.014),(a+.18,F+.088*rake-.029,Z+.088),.014)
  line('Seal',[(a-X*.31,F+.117*rake-.027,Z+.117),(a+.14,F+.086*rake-.035,Z+.086),(a+X*.46,F+.064*rake-.027,Z+.064)],.015)
def body(m,F,B,belt,sill,R):
 rows=[]
 for k,t in enumerate([0,.035,.11,.32,.67,.82,.855,.89,.97,1.]):
  strip=[]
  for x,y in ringpts(w,F,B,R,10,230):
   d=min(abs(y-ax),abs(y+ax));rr=r+.062
   base=sill
   if d<rr:
    arch=r+sqrt(max(0,rr*rr-d*d))
    base=max(sill,arch)
   elif d<rr+.04:base=max(sill,r-(r-sill)*(d-rr)/.04)
   z=base+(belt-base)*t
   f=(.038,.015,.005,0.,.008,.005,.0,.003,.016,.038)[k] if suv else (.026,.011,.002,0.,.003,.003,.001,.001,.004,.012)[k]
   # Long side panels have a continuous shoulder independent of wheel opening.
   if d<rr+.065 and abs(x)>w-.025:f*=.25
   strip.append((x*(1-f/w),y,z))
  rows.append(strip)
 grid(m,rows,True,False,True)
 inset(m,rows[-1])
 for s in [-1,1]:
  for cy in [-ax,ax]:
   if cy<F or cy>B:continue
   rr=r+.062
   def path(R,X):
    return [(s*X,cy+R,sill)]+[(s*X,cy+R*cos(i*pi/38),r+R*sin(i*pi/38)) for i in range(39)]+[(s*X,cy-R,sill)]
   grid('Fascia',[path(rr+.043,w-.011),path(rr+.039,w+.006),path(rr+.028,w+.014),path(rr-.006,w+.011),path(rr-.01,w-.012),path(rr-.01,w-.27)],False,False,True)
   inset('Well',path(rr-.01,w-.26))
   if heavy or van:box('Fascia',(s*(w-.123),cy+rr+.03,.24),(.258,.031,.34),.01)
def seam(s,y,a,b,width=.006):
 line('Seal',[(s*(w-.013),y,a),(s*(w+.003),y,a+.078),(s*(w+.002),y,b-.048),(s*(w-.009),y,b)],width)
def handle(s,y,z):
 box('Seal',(s*(w+.001),y,z),(.024,.248,.067),.012)
 box('Alloy' if suv else 'Fascia',(s*(w+.027),y,z+.009),(.038,.187,.033),.013)
def lamps(e,Y,z):
 for s in [-1,1]:
  x=s*(w-.381);h=.148 if suv else .213
  fascia('Seal',e,x,z,.509,h+.04,Y,.057)
  fascia('Piano' if e<0 else 'Red',e,x,z,.49,h+.018,Y+e*.009,.049)
  for k in [-1,1]:
   u=x+k*.092
   if e<0:
    for j,(m,a) in enumerate([('Steel',.056),('Piano',.043),('Lens',.032)]):
     rod(m,(u,Y-.016-j*.004,z-.01),(u,Y-.023-j*.004,z-.01),a,24)
   else:fascia('Tail',e,u,z-.023,.167,.021,Y+.017,.006)
  fascia('Lamp' if e<0 else 'Tail',e,x,z+h*.31,.432,.019,Y+e*.029,.006)
  fascia('Orange' if e<0 else 'Lens',e,x+s*.185,z-.038,.072,.023,Y+e*.028,.008)
def face(y,base):
 group('Bumper front')
 fascia('Fascia',-1,0,.405,2*w-.17,.335,y-.014,.10)
 fascia('Well',-1,0,.46,w*1.02,.26,y-.028,.073)
 for i in range(4):fascia('Fascia',-1,0,.379+i*.046,w*.95,.014,y-.037,.005)
 for s in [-1,1]:
  x=s*(w-.253)
  fascia('Piano',-1,x,.43,.231,.165,y-.023,.057)
  fascia('Steel',-1,x,.43,.145,.068,y-.03,.027)
  fascia('Lens',-1,x,.432,.12,.039,y-.036,.017)
 fascia('Steel',-1,0,.272,w*1.32,.055,y-.023,.024)
 if not heavy:
  group('Optics front')
  lamps(-1,y-.013,base-.15)
  a=2*w-1.28
  fascia('Steel',-1,0,base-.155,a+.035,.252,y-.012,.055)
  fascia('Well',-1,0,base-.155,a,.227,y-.019,.044)
  for j in range(12):
   fascia('Fascia',-1,(j/11-.5)*(a-.058),base-.154,.018,.17,y-.03,.006)
  fascia('Alloy',-1,0,base-.092,a-.02,.02,y-.038,.007)
 plate_at(-1,y-.057,.497 if not truck else .429)
def cabin(F,B,Z,top,topF,topB,X,T,pillars,R=.14):
 group('Glasshouse')
 loft('Glass',[(Z,X,F,B),(top,T,topF,topB)],R)
 group('Upper frame')
 loft('Paint',[(top-.008,T+.014,topF-.016,topB+.016),(top+.039,T+.006,topF-.004,topB+.009),(top+.064,T-.034,topF+.037,topB-.028),(top+.078,T-.145,topF+.145,topB-.114)],R,.004)
 for s in [-1,1]:
  for j,(a,b,d) in enumerate(pillars):
   mat='Paint' if j in [0,len(pillars)-1] else 'Piano'
   p0=[(s*(X+.009),a-d*.5,Z-.008),(s*(X+.009),a+d*.5,Z-.008),(s*(T+.012),b+d*.5,top+.008),(s*(T+.012),b-d*.5,top+.008)]
   inset(mat,p0)
   for k in [0,1]:line('Seal',[p0[k],p0[3-k]],.008)
  for f,tf,sign in [(F,topF,1),(B,topB,-1)]:
   for k in range(8):
    pts=[]
    for z,x,y in [(Z,X,f),(top,T,tf)]:
     pts.append([(s*(x-R+(R+.012)*sin(i*pi/16)),y+sign*(R-(R+.012)*cos(i*pi/16)),z) for i in (k,k+1)])
    grid('Paint',pts)
  line('Alloy' if suv else 'Seal',[(s*X,F+R,Z),(s*X,B-R,Z)],.019)
  line('Seal',[(s*T,topF+R,top),(s*T,topB-R,top)],.011)
 box('Fascia',(0,F+.22,Z+.008),(X*1.77,.36,.069),.03)
 for s in [-1,1]:
  box('Seat',(s*.428,topF+.38,Z+.08),(.45,.15,.54),.067)
  box('Seat',(s*.428,topF+.406,Z+.42),(.29,.141,.205),.052)
 wipe(F,Z,(topF-F)/(top-Z),X)
if suv:
 group('Lower panels')
 body('Paint',-l,l,1.081,.234,.177)
 face(-l,1.04)
 group('Bonnet')
 loft('Paint',[(1.079,.973,-l+.005,-1.02),(1.106,.931,-l+.055,-1.021),(1.142,.754,-l+.22,-1.06)],.16,.012)
 for s in [-1,1]:
  line('Seal',[(s*.698,-2.377,1.111),(s*.736,-2.214,1.143),(s*.769,-1.118,1.14)],.006)
 cabin(-1.205,2.356,1.09,1.752,-.489,1.948,.957,.796,[(-.825,-.331,.135),(.233,.255,.125),(1.263,1.217,.132),(2.042,1.734,.371)],.163)
 group('Roof')
 for s in [-1,1]:
  line('Steel',[(s*.707,-.331,1.804),(s*.707,-.22,1.861),(s*.707,1.65,1.861),(s*.707,1.791,1.808)],.022,12)
 box('Piano',(0,.42,1.832),(1.19,1.316,.014),.006)
 group('Tailgate')
 box('Paint',(0,1.989,1.759),(1.596,.259,.085),.041)
 box('Tail',(0,2.12,1.75),(.744,.018,.019),.007)
 loft('Paint',[(1.077,.97,2.006,2.444),(1.137,.934,2.053,2.398)],.113,.016)
 lamps(1,l+.012,.938)
 fascia('Piano',1,0,.93,.83,.105,l+.02,.03)
 fascia('Red',1,0,.966,.83,.023,l+.029,.01)
 line('Seal',[(.025,2.353,1.155),(.135,2.317,1.191),(.61,2.304,1.212)],.018)
 mirrors(-.875,1.11,.098)

if suv or van:
 group('Side panels')
 for s in [-1,1]:
  for y in ([-.88,.233,1.179] if suv else [-1.24,-.132,1.419]):
   seam(s,y,.295,1.075 if suv else 1.213)
  for y in ([.059,1.026] if suv else [-.31,.077]):handle(s,y,.962 if suv else 1.085)
  box('Fascia',(s*(w-.022),0,.25),(.077,2*ax-2*r-.12,.144),.026)
  box('Alloy',(s*(w+.016),0,.281),(.012,2*ax-2*r-.28,.028),.005)
 group('Rear bumper')
 fascia('Fascia',1,0,.344,W-.174,.278,l+.013,.093)
 for s in [-1,1]:
  fascia('Red',1,s*(w-.286),.339,.199,.054,l+.021,.015)
  for j in [.32,.71]:rod('Seal',(s*j,l+.011,.422),(s*j,l+.024,.422),.016,14)
 fascia('Steel',1,0,.242,W-.704,.079,l+.022,.032)
 if suv:
  fascia('Fascia',1,0,.708,.711,.208,l+.008,.069)
  plate_at(1,l+.026,.7)
  for s in [-1,1]:line('Seal',[(s*.812,l+.008,.846),(s*.685,l+.008,.541),(s*.62,l+.011,.513),(0,l+.011,.513)],.008)

if van:
 group('Lower panels')
 body('Paint',-l,l,1.184,.238,.165)
 face(-l,1.085)
 group('Cabin')
 # Separate windscreen and cab doors ahead of the steel load space.
 loft('Glass',[(1.176,1.031,-2.308,.06),(2.085,.948,-1.706,.06)],.157)
 loft('Paint',[(1.182,1.046,-.146,2.758),(1.41,1.033,-.146,2.751),(2.102,.96,-.151,2.727),(2.398,.932,-.165,2.691)],.136,.009)
 loft('Paint',[(2.075,.964,-1.712,.26),(2.279,.948,-1.587,.26),(2.415,.922,-1.411,.26)],.142,.014)
 group('Bonnet')
 loft('Paint',[(1.18,1.035,-2.77,-2.24),(1.203,.992,-2.71,-2.25),(1.25,.942,-2.27,-2.23)],.13,.008)
 group('High roof')
 loft('Paint',[(2.362,.945,-1.529,2.707),(2.465,.924,-1.37,2.633),(2.506,.837,-1.266,2.545)],.195,.02)
 for i in range(-3,4):box('Cargo',(i*.22,.68,2.511),(.102,3.385,.026),.012)
 for s in [-1,1]:
  group('Cab door '+str(s))
  for k in range(9):
   strip=[]
   for z,X,F in [(1.18,1.031,-2.308),(2.091,.948,-1.706)]:
    strip.append([(s*(X-.157+.17*sin(i*pi/18)),F+.157-.17*cos(i*pi/18),z) for i in [k,k+1]])
   grid('Paint',strip)
  sidepane(s,'Paint',[(1.043,-2.16,1.183),(1.043,-1.918,1.183),(.962,-1.431,2.085),(.962,-1.557,2.085)])
  line('Seal',[(s*1.042,-1.51,1.18),(s*.96,-1.223,2.071)],.018)
  line('Seal',[(s*1.026,-.156,1.191),(s*.962,-.154,2.09)],.021)
  group('Sliding door '+str(s))
  def vx(z):return 1.053-.084*(z-1.182)
  def flank(m,poly):inset(m,[(s*vx(z),y,z) for y,z in poly])
  for a,b in [(-.025,1.365),(1.483,2.481)]:
   pts=[(a,1.41),(a+.047,1.364),(b-.062,1.364),(b,1.426),(b,2.026),(b-.06,2.093),(a+.068,2.093),(a,2.026)]
   line('Cargo',[(s*vx(z),y,z) for y,z in pts+[pts[0]]],.018)
  line('Seal',[(s*vx(z),y,z) for y,z in [(1.422,1.186),(1.422,2.162),(1.367,2.197),(-.107,2.197),(-.142,2.17),(-.142,2.1)]],.006)
  box('Fascia',(s*1.058,1.93,1.22),(.022,1.294,.065),.01)
  box('Steel',(s*1.069,1.93,1.22),(.012,1.268,.018),.005)
  for a,b in [(-1.192,1.272),(2.185,2.612)]:box('Fascia',(s*1.065,(a+b)/2,.521),(.035,b-a,.164),.016)
  for y in [-1.19,2.343]:box('Orange',(s*1.083,y,.527),(.02,.116,.046),.009)
  line('Seal',[(s*.955,-1.496,2.342),(s*.948,2.53,2.342)],.018)
  box('Seat',(s*.51,-.543,1.45),(.45,.21,.67),.076)
 group('Cargo doors')
 for s in [-1,1]:
  fascia('Red',1,s*.844,1.261,.14,.828,l+.008,.052)
  for j,m in enumerate(['Tail','Lens','Orange','Tail']):fascia(m,1,s*.844,1.016+j*.174,.107,.103,l+.019,.014)
  line('Seal',[(s*.744,2.785,.518),(s*.737,2.77,1.03),(s*.703,2.737,2.023),(s*.69,2.71,2.28),(0,2.706,2.302)],.011)
  for z in [.778,1.856]:box('Steel',(s*.733,2.786 if z<1. else 2.749,z),(.12,.033,.082),.012)
 line('Seal',[(0,2.783,.51),(0,2.769,1.183),(0,2.71,2.302)],.009)
 fascia('Seal',1,-.111,1.104,.177,.073,l+.018,.02)
 fascia('Tail',1,0,2.382,.467,.045,2.72)
 fascia('Fascia',1,0,.678,.635,.187,l+.013)
 plate_at(1,l+.025,.675)
 wipe(-2.308,1.176,.662,1.)
 mirrors(-1.813,1.315,.123)
if truck:
 group('Cab lower')
 body('Paint',-l,-1.612,1.477,.326,.161)
 face(-l,1.414)
 group('Engine grille')
 fascia('Fascia',-1,0,.942,1.528,.928,-l-.012,.137)
 fascia('Well',-1,0,.991,1.418,.738,-l-.018,.103)
 for i in range(7):fascia('Steel' if i in (4,6) else 'Fascia',-1,0,.678+i*.098,1.328,.049,-l-.042,.018)
 for s in [-1,1]:
  fascia('Piano',-1,s*.895,.859,.243,.552,-l-.024,.051)
  for j,m in enumerate(['Lens','Steel','Lens','Orange']):fascia(m,-1,s*.895,.693+.118*j,.19,.09,-l-.032,.011)
  handle(s,-1.888,1.328)
  seam(s,-1.745,.541,1.45)
  seam(s,-3.362,.497,1.45)
  for z in [.336,.547]:
   box('Fascia',(s*1.169,-3.134,z),(.15,.536,.133),.022)
   box('Steel',(s*1.191,-3.134,z+.054),(.158,.497,.035),.012)
  box('Seal',(s*1.198,-2.074,1.107),(.026,.48,.054),.012)
 cabin(-3.686,-1.666,1.465,2.461,-3.489,-1.711,1.179,1.13,[(-3.436,-3.237,.17),(-1.914,-1.948,.27)],.173)
 mirrors(-3.28,1.599,.165)
 group('Wind deflector')
 loft('Paint',[(2.511,1.059,-3.396,-1.782),(2.666,1.039,-3.082,-1.758),(2.93,1.035,-2.571,-1.716),(3.086,1.076,-1.88,-1.599)],.103,.023)
 group('Load box')
 box('Cargo',(0,1.055,1.992),(2.332,5.215,2.193),.055)
 for z in [.9,3.075]:box('Alloy',(0,1.051,z),(2.399,5.266,.105),.024)
 box('Fascia',(0,1.36,.704),(1.442,4.376,.264),.041)
 for s in [-1,1]:
  for i in range(24):
   y=-1.452+i*.218
   box('Cargo',(s*1.166,y,1.993),(.025,.036,2.081),.009)
  for y in [-1.517,3.616]:box('Alloy',(s*1.18,y,1.977),(.04,.092,2.226),.014)
  box('Slate',(s*1.184,1.048,1.357),(.012,5.109,.57),.005)
  for j in range(3):
   y=j*.163-.885
   inset('Orange',[(s*1.196,y+d+.42*(z-1.),z) for d,z in [(0.,1.075),(.088,1.075),(.088,1.643),(0.,1.643)]])
  label('BOROUGH   /   FREIGHT','Ivory',s*1.196,1.364 if s>0 else 1.36,1.356,.245,2*s)
  for y in [-1.377,-.065,1.442,2.885,3.553]:box('Orange',(s*1.207,y,.894),(.027,.115,.061),.012)
  box('Fascia',(s*.788,-.587,.556),(.523,1.112,.46),.054)
  box('Steel',(s*.862,.808,.553),(.45,1.195,.457),.06)
  for y in [.424,1.267]:box('Seal',(s*.874,y,.561),(.457,.049,.459),.019)
  for z in [.374,.635]:box('Alloy',(s*1.13,.147,z),(.053,2.996,.077),.014)
  for y in [-1.13,1.47]:box('Fascia',(s*1.101,y,.653),(.072,.076,.559),.011)
  grid('Fascia',[[(s*X,ax+.491*cos(i*pi/32),r+.491*sin(i*pi/32)) for i in range(33)] for X in [.733,1.203]])
  box('Tyre',(s*.976,ax+.501,.362),(.43,.033,.533),.01)
 group('Roller door')
 for i in range(22):box('Cargo',(0,l-.008,1.013+.091*i),(2.069,.065,.088),.009)
 for s in [-1,1]:
  box('Steel',(s*1.094,l-.013,2.034),(.13,.115,2.15),.012)
  box('Red',(s*.77,l+.025,.737),(.562,.081,.173),.02)
  for j,m in enumerate(['Orange','Lens','Tail']):box(m,(s*(.608+j*.16),l+.071,.743),(.137,.017,.096),.008)
  box('Seal',(s*.729,l-.291,.511),(.133,.492,.455),.021)
 box('Steel',(0,l-.041,.383),(2.14,.2,.143),.023)
 fascia('Piano',1,0,1.211,.4,.085,l+.044)
 plate_at(1,l+.062,.733)

# Material-wise batches preserve editable semantic groups.
for (grp,m,sm,bev),(vs,fs) in geo.items():
 data=bpy.data.meshes.new(grp+' | '+m)
 data.from_pydata(vs,[],fs);data.update();data.materials.append(mats[m])
 ob=bpy.data.objects.new(data.name,data);sc.collection.objects.link(ob);ob.parent=parts[grp]
 if sm:data.polygons.foreach_set('use_smooth',[True]*len(fs))
 if bev>0:
  be=ob.modifiers.new('Edge radius','BEVEL');be.width=bev;be.segments=3;be.limit_method='ANGLE';be.angle_limit=.41;be.harden_normals=True
  ob.modifiers.new('Face weighting','WEIGHTED_NORMAL')
# Match the existing mesh import convention, Blender -Y is Godot +Z.
if sp['front_sign']<0:root.rotation_euler.z=pi
bpy.context.view_layer.update()
stage=bpy.data.collections.new('STUDIO - exclude on export');sc.collection.children.link(stage)
def stage_obj(n,data):
 o=bpy.data.objects.new(n,data);stage.objects.link(o);return o
floor=bpy.data.meshes.new('Floor');floor.from_pydata([(-200,-200,-.003),(200,-200,-.003),(200,200,-.003),(-200,200,-.003)],[],[(0,1,2,3)])
floor.materials.append(mats['Ground']);stage_obj('Floor',floor)
world=bpy.data.worlds.new('Softbox');sc.world=world;world.use_nodes=True
bg=world.node_tree.nodes['Background'];bg.inputs[0].default_value=(.52,.62,.78,1);bg.inputs[1].default_value=.47
target=V((0,0,H*.48))
def aim(ob,pos):
 ob.location=V(pos);ob.rotation_euler=(target-ob.location).to_track_quat('-Z','Y').to_euler()
scl=L/5
for i,(pos,power,A,B,c) in enumerate([((4,-4,6),650,5,3,(1,.91,.79)),((-4,1,5),890,5,2,(.82,.91,1)),((0,6,4),480,5,1,(1,.96,.88)),((4,2,2.8),320,4,1,(.8,.9,1)),((-1,-5,2),170,4,1,(1,.98,.96))]):
 light=bpy.data.lights.new('Strip '+str(i),'AREA');light.energy=power*scl**2;light.shape='RECTANGLE';light.size=A*scl;light.size_y=B*scl;light.color=c
 ob=stage_obj(light.name,light);aim(ob,root.matrix_world@(V(pos)*scl))
cam=stage_obj('Model review',bpy.data.cameras.new('Review 65mm'));cam.data.lens=64;sc.camera=cam
def view(rear):
 direction=V((-.79 if rear else .85,.67 if rear else -.64,.396 if suv else .324)).normalized()
 aim(cam,root.matrix_world@(target+direction*L*(2.32 if not bus else 2.16)))
view(False)
bpy.context.view_layer.update()
for a in bpy.context.screen.areas:
 if a.type=='VIEW_3D':
  a.spaces.active.region_3d.view_perspective='CAMERA';a.spaces.active.overlay.show_overlays=False;a.spaces.active.shading.color_type='MATERIAL'
sc.render.filepath=str(D/(kind+'_front.png'))
bpy.context.preferences.filepaths.save_version=0
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(D/(kind+'.blend')),compress=True)
dp=bpy.context.evaluated_depsgraph_get()
tri=0
for obj in root.children_recursive:
 if obj.type=='MESH':
  m=obj.evaluated_get(dp).data
  tri+=sum(len(p.vertices)-2 for p in m.polygons)
(D/(kind+'.json')).write_text(json.dumps(dict(type=kind,dimensions=[W,L,H],groups=list(parts.keys()),evaluated_mesh_triangles=tri,profile=sp),indent=2))
for rear in [False,True]:
 view(rear);sc.render.filepath=str(D/(kind+('_rear' if rear else '_front')+'.png'))
 bpy.ops.render.render(write_still=True)
