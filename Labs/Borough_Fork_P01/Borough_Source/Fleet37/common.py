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
