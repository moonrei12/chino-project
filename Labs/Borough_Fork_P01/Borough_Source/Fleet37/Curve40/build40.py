from pathlib import Path
folder=Path(__file__).resolve().parent
def original(name):
 return (folder.parent/(name+'.py')).read_text(encoding='utf8')
def run(src,name):
 exec(compile(src,name,'exec'),globals())
run(original('common').replace('lab=D.parent.parent','lab=D.parent.parent.parent'),'common')
assert kind in ['truck','bus']
# Additional samples for bowed cab glass and the body seams on the nose.
profile=original('body_final').split('\nif suv:')[0].replace('  if steps and i',"""  if i==3:
   for j in range(1,52):pts.append(((X-R)*(j/26-1),F))
  if steps and i""")
run(profile,'commercial profile')
if bus:
 run((folder/'london.py').read_text(encoding='utf8'),'London')
else:
 source=(folder.parent/'Curve39'/'commercial.py').read_text(encoding='utf8')
 run(source[:source.index("  box('Indigo',(s*1.201")]+source[source.index('  for y in [-1.985'):],'coachwork')
if truck:
 body_text=original('commercial')
 def section(src,a,b,new):
  p=src.index(a);q=src.index(b,p)
  return src[:p]+new+src[q:]
 body_text=section(body_text," face(-l,1.414)","  handle(s,-1.888"," truck_front()\n for s in [-1,1]:\n")
 body_text=section(body_text," group('Wind deflector')"," group('Load box')"," fairing()\n")
 body_text=section(body_text," group('Cab')"," for s in [1,-1]:"," bus_front()\n")
 body_text=section(body_text,"  box('Seal',(s*1.198,-2.074"," cabin(-3.686","")
 run(body_text,'commercial assembly')
 detail=original('details')
 detail=section(detail,'  for i in range(5):\n   x=s*','  for z in [1.092','')
 detail=section(detail,"  line('Piano',[(s*.84","elif suv or van:","")
 detail=section(detail,"  for j in range(3):box('Fascia',(s*1.19,-2.186","  for z in [1.092","")
 run(detail,'trim')
 group('Cockpit')
 rod('Fascia',(x,y,z),(x,y-.288,z-.141),.054,16)
 box('Piano',(x,y-.229,z-.104),(.37,.181,.126),.038)
 if van:
     box('Fascia',(0,-1.969,1.183),(1.776,.421,.135),.056)
     for s in [-1,1]:
         for e in [-1,1]:
             box('Fascia',(s*1.046,e*2.328,.372),(.061,.221,.257),.017)
             box('Seal',(s*1.048,e*2.302,.958),(.018,.12,.024),.008)
 if suv:
     for s in [-1,1]:
         for e in [-1,1]:
             box('Fascia',(s*.995,e*2.089,.341),(.063,.211,.198),.02)
 if truck:
     box('Fascia',(0,-2.41,1.471),(1.98,.54,.084),.032)
 if bus:
     for s in [-1,1]:
         for z in [1.13,2.77]:
             rod('Steel',(s*1.05,-4.82,z+.546),(s*1.05,4.716,z+.546),.016)
             box('Fascia',(s*.899,0,z+.111),(.322,9.366,.21),.041)
 
 # Roll the front surfaces as a single family. Wheel centres and load box are unchanged.
 def swept(pt):
  x,y,z=pt
  if y>-l+.704:return pt
  q=min(1,abs(x)/w)
  sweep=sm(.704,.296,l+y)
  if bus:
   bow=.103*(1-q**2.62)
   bow+=.022*sm(1.267,.78,z)-.05*sm(2.75,4.26,z)
   bow=bow*(1-sm(2.129,2.305,z)*sm(2.829,2.649,z))+.093*(1-sm(.985,1.265,abs(x)))*sm(2.129,2.305,z)*sm(2.829,2.649,z)
  else:
   bow=(.108-.04*sm(1.494,2.62,z))*(1-q*q)
   bow+=.024*sm(1.353,.966,z)*sm(.505,.749,z)
  return (x,y-sweep*bow,z)
 for (grp,ma,smooth,bevel),(verts,faces) in geo.items():
  if 'wheel' in grp.lower() or grp in ['Frame','Registration','Mirror 1','Mirror -1']:continue
  verts[:]=[swept(p) for p in verts]
 for ob in list(sc.objects):
  if ob.type=='FONT' and ob.location.y < -l and ob.data.body==plate:
   ob.location.y-=.127 if bus else .108
bpy.ops.object.select_all(action='DESELECT')
for ob in list(bpy.context.scene.objects):
    if ob.type=='FONT':
        bpy.context.view_layer.objects.active=ob
        ob.select_set(True)
        bpy.ops.object.convert(target='CURVE')
        bpy.ops.object.select_all(action='DESELECT')
D=folder
D.mkdir(exist_ok=True)
stage=(folder.parent/'studio.py').read_text(encoding='utf-8')
stage=stage.replace("sc.cycles.samples=15","sc.cycles.samples=28")
exec(compile(stage.replace('bpy.ops.file.pack_all()',"""
if truck:run((folder/'maps.py').read_text(encoding='utf8'),'mapped finish')
for child in list(parts.values()):
 if 'pivot' in child:
  pos=V(child['pivot'])
  for detail in child.children:detail.location-=pos
  child.location=pos
for ob in root.children_recursive:
 if ob.type=='MESH':
  ob['surface_role']='glass' if ob.data.materials[0].name=='Glass' else 'body'
  assert all(math.isfinite(k) for v in ob.data.vertices for k in v.co)
assert len([p for p in parts.values() if 'pivot' in p])==4
assert not any(o.type=='FONT' for o in sc.objects)
bpy.context.view_layer.update()
"""),'review_stage','exec'),globals())

# Additional view
cam.data.lens=66
# Curved sweep beyond floor for a continuous studio backdrop.
back=bpy.data.meshes.new('Backdrop')
u=V((.465,-1,0)).normalized();x=V((-u.y,u.x,0))
arc=[(6+6*sin(a),6-6*cos(a)) for a in seq(0,pi/2,56)]+[(12,35)]
back.from_pydata([root.matrix_world@(x*sidepos-u*dist+V((0,0,z-.003))) for dist,z in arc for sidepos in [-42,42]],[],[(j,j+1,j+3,j+2) for j in range(0,len(arc)*2-2,2)])
back.materials.append(mats['Ground']);back.update()
for p in back.polygons:p.use_smooth=True
stage_obj('Sweep',back)
target=V((0,0,H*.455))
aim(cam,root.matrix_world@(target+V((.82,-.67,.039) if bus else (.51,-1,.143)).normalized()*L*(2.06 if bus else 1.842)))
sc.render.filepath=str(D/('SE1_'+kind+'_low.png'))
sc.render.resolution_x=1440;sc.render.resolution_y=960
bpy.context.view_layer.update()
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector
from itertools import islice
points=[world_to_camera_view(sc,cam,o.matrix_world@p.co) for o in root.children_recursive if o.type=='MESH' for p in islice(o.data.vertices,0,None,9)]
cx=(min(p.x for p in points)+max(p.x for p in points))*.5
cy=(min(p.y for p in points)+max(p.y for p in points))*.5
cam.data.shift_x=cx-.5
cam.data.shift_y=(cy-.5)*sc.render.resolution_y/sc.render.resolution_x
bpy.ops.render.render(write_still=True)
if truck:
 target=root.matrix_world@V((1.2,-2.522,1.048))
 cam.data.shift_x=0;cam.data.shift_y=0
 aim(cam,target+root.matrix_world.to_3x3()@V((4.394,-1.271,.794)))
 sc.render.filepath=str(D/'Cab_detail.png')
 bpy.ops.render.render(write_still=True)
