from collections import defaultdict
import bmesh
# Single opaque atlas, glass in two groups for deliberate transparency.
def glazing(name,tint,alpha):
 m=bpy.data.materials.new(name);m.use_nodes=True
 p=m.node_tree.nodes['Principled BSDF'].inputs
 p['Base Color'].default_value=col(tint);p['Roughness'].default_value=.126;p['Metallic'].default_value=.22
 p['Alpha'].default_value=alpha;m.diffuse_color=(*col(tint)[:3],alpha)
 m.surface_render_method='BLENDED';m.use_backface_culling=True
 return m
windowmat=glazing('Solar glass','182933',.55);covermat=glazing('Clear optics','6b8794',.093)
bags=defaultdict(lambda:[[],[],[],[]])
def collect():
 for (g,m,smooth,bev),(vs,fs) in geo.items():
  if not fs:continue
  role='Windows' if m=='Glass' else 'LampGlass' if m=='Cover' else g if g in ('Bonnet','EngineBay','Advert') else 'Shell'
  verts,faces,uv,flags=bags[role];base=len(verts);verts.extend(vs)
  key=m[1:] if m.startswith('@') else 'c'+m
  if role in ('Windows','LampGlass','Advert'):rect=(0,0,N,N)
  else:rect=tiles[key]
  coords=uvbank[g,m,smooth,bev]
  if m.startswith('@'):assert len(coords)==len(vs),(m,g)
  for f in fs:
   if len(f)<3:continue
   faces.append(tuple(idx+base for idx in f));flags.append(bool(smooth and len(f)<5))
   for j,i in enumerate(f):
    if coords:t,v=coords[i]
    else:
     # Single projection for constant swatches to keep vertex indices shared.
     x0,y0,z0=vs[i]
     t=.5+.33*x0/W+.207*y0/L-.116*(z0/H-.5)
     v=.5+.16*x0/W-.272*y0/L+.265*(z0/H-.5)
    uv.extend(((rect[0]+rect[2]*t)/N,(rect[1]+rect[3]*v)/N))
collect()
for o in list(root.children):
 if o.type=='EMPTY':bpy.data.objects.remove(o,do_unlink=True)
members=[]
def child(name,me,center):
 ob=bpy.data.objects.new(name,me);sc.collection.objects.link(ob);ob.parent=root;ob.location=center;members.append(ob)
 return ob
for role,(vs,fs,uv,smooth) in bags.items():
 me=bpy.data.meshes.new(role)
 pivot=hinge if role=='Bonnet' else V((0,0,0))
 me.from_pydata([V(p)-pivot for p in vs],[],fs);me.update()
 me.polygons.foreach_set('use_smooth',smooth)
 me.uv_layers.new(name='Atlas').data.foreach_set('uv',np.asarray(uv,'f'))
 mat0={'Windows':windowmat,'LampGlass':covermat}.get(role,bodyMat)
 if role=='Advert':mat0=poster
 me.materials.append(mat0)
 bm=bmesh.new();bm.from_mesh(me)
 bmesh.ops.dissolve_degenerate(bm,edges=list(bm.edges),dist=.000001)
 bmesh.ops.triangulate(bm,faces=[p for p in bm.faces if len(p.verts)>4])
 bm.to_mesh(me);bm.free();me.update()
 assert all(math.isfinite(p) for vert in me.vertices for p in vert.co)
 ob=child(role,me,pivot);ob['surface_role']=role
 if role=='Bonnet':
  lid=ob;lid['open_angle']=-1.067;lid['hinge_axis']='local X'
 if role=='EngineBay':engine=ob
# Low polygon rolling profiles; compact rings at the shoulder, lip and hub.
exe(src('Curve40/wheeltex').replace('layer(S(.082-np.abs(x-.352))','layer(0*S(.082-np.abs(x-.352))'),'wheeltex')
wheelmat=maps(kind)
wd=src('Curve40/wheels').split('def run(kind)')[0];wd=wd[wd.index('def wheeldat'):]
wd=splice(wd,' ring([(-1.34',' if dual:',""" ring([(-1.34,.72),(-1.29,.92),(-1.08,.988),(-.66,1),(.62,1),(.89,.981),(1.045,.831),(.971,.635),(1.018,.588),(.799,.49),(.947,hub),(1.014,.135),(1+.028/b,.081)])
""")
exe(wd.replace('n=40','n=24'),'rolling')
wc={}
for s in [-1,1]:
 for y in [-ax,ax]:
  dual=heavy and y>0;x=s*sp['visual']['hub_x']
  if (s,dual) not in wc:wc[s,dual]=wheeldat(kind,s,r,w-abs(x)+.034,dual,wheelmat)
  ob=child('Wheel_'+('F' if y<0 else 'R')+('L' if s>0 else 'R'),wc[s,dual],(x,y,r));ob['surface_role']='wheel'
if sp['front_sign']<0:root.rotation_euler.z=pi
root['stage']='RT41'
bpy.context.view_layer.update()
if not heavy:
 # Audit actual shell clearance with transformed vertices over the complete swing.
 from mathutils.bvhtree import BVHTree
 def bvh(obj):return BVHTree.FromPolygons([obj.matrix_world@v.co for v in obj.data.vertices],[p.vertices[:] for p in obj.data.polygons])
 bay=bvh(engine);windows=bvh(bpy.data.objects['Windows'])
 clearance=[]
 for step in range(13):
  lid.rotation_euler.x=-step*1.067/12
  bpy.context.view_layer.update();t=bvh(lid)
  crossed=bay.overlap(t)
  if step==0:print('CROSS',[(i,j,tuple(round(c,3) for c in engine.data.polygons[i].center)) for i,j in crossed[:12]],flush=True)
  clearance.append([len(crossed),len(windows.overlap(t))])
 lid.rotation_euler.x=0
else:clearance=[]
bpy.context.view_layer.update()
stats={o.name:sum(len(p.vertices)-2 for p in o.data.polygons) for o in members}
print('MESH',stats,sum(stats.values()),clearance,flush=True)
(D/(kind+'.json')).write_text(json.dumps(dict(counts=stats,total=sum(stats.values()),contacts=clearance),indent=1))
bpy.ops.object.select_all(action='DESELECT')
for ob in [root]+members:ob.select_set(True)
bpy.context.view_layer.objects.active=root
bpy.ops.export_scene.gltf(filepath=str(D/(kind+'.glb')),export_format='GLB',use_selection=True,export_extras=True,export_tangents=True,export_animations=False,export_yup=True)
stage=src('studio')
exe(stage[stage.index('stage=bpy.data.collections'):stage.index('sc.cycles.samples=15')],'studio')
sc.cycles.samples=18;sc.render.resolution_x=1152;sc.render.resolution_y=768
view(False)
bpy.context.preferences.filepaths.save_version=0
for a in bpy.context.screen.areas:
 if a.type=='VIEW_3D':a.spaces.active.region_3d.view_perspective='CAMERA';a.spaces.active.overlay.show_overlays=False
bpy.ops.wm.save_as_mainfile(filepath=str(D/(kind+'.blend')),compress=True)
def shot(kind2,point,offset,focal):
 global target
 target=root.matrix_world@V(point);cam.data.lens=focal
 aim(cam,target+root.matrix_world.to_3x3()@V(offset))
 sc.render.filepath=str(D/(kind+'_'+kind2+'.png'));bpy.ops.render.render(write_still=True)
shot('front',(0,-L*.084,H*.485),V((.671,-.81,.348)).normalized()*L*2.19,62)
shot('rear',(0,L*.07,H*.48),V((-.83,.72,.36)).normalized()*L*2.21,60)
if not heavy:
 shot('mask',(0,-l+.13,.793),(.816,-3.5,.83),57)
 lid.rotation_euler.x=-1.067
 shot('open',(0,(yfront+yback)*.5,1.148),(.922,-2.44,2.074),49)
elif truck:shot('mask',(0,-l,.937),(1.089,-4.326,1.086),57)
else:shot('side',(0,-.13,2.13),(17.86,-5.143,1.961),54)
