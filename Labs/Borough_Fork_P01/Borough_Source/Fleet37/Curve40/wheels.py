import bpy,math,json,sys
from pathlib import Path
from mathutils import Vector as V
from math import pi,cos,sin
D=Path(__file__).resolve().parent
exec((D/'wheeltex.py').read_text(encoding='utf8'))
def wheeldat(kind,s,r,b,dual,material):
 n=40
 vs=[];fs=[];uvs=[]
 def ring(profile):
  start=len(vs)
  for x,rad in profile:
   for i in range(n):
    a=i*2*pi/n
    vs.append((s*x*b,rad*r*cos(a),rad*r*sin(a)))
  def radial(i,k):
   a=i*2*pi/n
   return (.5+.436*profile[k][1]*cos(a),.45+.436*profile[k][1]*sin(a))
  for k in range(len(profile)-1):
   tread=min(profile[k][1],profile[k+1][1])>=.977
   for i in range(n):
    j=(i+1)%n
    p=start+k*n+i;t=start+k*n+j
    fs.append((p,t,t+n,p+n)[::s])
    if tread:
     u0=i/5;u1=(i+1)/5
     v0=.91+.07*(k-2)/3;v1=v0+.07/3
     uv=[(u0,v0),(u1,v0),(u1,v1),(u0,v1)]
    else:uv=[radial(i,k),radial(j,k),radial(j,k+1),radial(i,k+1)]
    uvs.extend(uv[::s])
  for k,orient in [(0,-s),(len(profile)-1,s)]:
   center=len(vs);vs.append((s*profile[k][0]*b,0,0))
   for i in range(n):
    j=(i+1)%n
    fs.append((center,start+k*n+i,start+k*n+j)[::orient])
    uvs.extend([(.5,.45),radial(i,k),radial(j,k)][::orient])
 hub=.28 if kind in ('bus','truck') else .194
 ring([(-1.34,.66),(-1.343,.874),(-1.139,.98),(-.814,1),(.626,1),(.86,.98),(1.036,.881),(1.052,.774),(.97,.642),(.911,.618),(1.019,.602),(1.026,.561),(.825,.53),(.753,.433),(.901,hub+.04),(.984,hub),(1.03,hub-.028),(1.05,.129),(1+.031/b,.098),(1+.033/b,.077)])
 if dual:
  ring([(-1.37-.185/b,.66),(-1.37-.185/b,.89),(-1.37-.157/b,.987),(-1.37-.133/b,1),(-1.37-.052/b,1),(-1.37-.021/b,.987),(-1.37,.89),(-1.37,.659)])
 me=bpy.data.meshes.new(kind+' shared wheel '+str(s)+' '+str(dual))
 me.from_pydata(vs,[],fs);me.update()
 assert len(uvs)==len(me.loops) and not me.validate()
 layer=me.uv_layers.new(name='WheelUV')
 layer.data.foreach_set('uv',[a for uv in uvs for a in uv])
 me.materials.append(material)
 for p in me.polygons:p.use_smooth=len(p.vertices)==4
 me.calc_tangents(uvmap='WheelUV')
 assert min(l.tangent.length for l in me.loops)>.95
 me.free_tangents()
 return me
def run(kind):
 heavy=kind in ['bus','truck']
 name='SE1_'+kind
 src=(D if heavy else D.parent/'Curve39')/(name+'.blend')
 bpy.ops.wm.open_mainfile(filepath=str(src))
 sc=bpy.context.scene
 root=next(o for o in sc.objects if 'contract' in o)
 sp=json.loads(root['contract'])
 r=sp['visual']['tyre_radius'];w=root['nominal_m'][0]/2
 def measure(objs):
  dp=bpy.context.evaluated_depsgraph_get()
  return sum(len(p.vertices)-2 for o in objs if o.type=='MESH' for p in o.evaluated_get(dp).data.polygons)
 groups=[o for o in root.children if 'pivot' in o]
 assert len(groups)==4
 pos={g.name:list(g.location) for g in groups}
 before=measure([o for g in groups for o in g.children])
 mat=maps(kind)
 cache={}
 for group in groups:
  x,y,z=group.location
  assert abs(z-r)<.0001 and abs(abs(x)-sp['visual']['hub_x'])<.0001 and abs(abs(y)-sp['axle_z'])<.0001
  for o in list(group.children):
   assert o.type=='MESH'
   bpy.data.objects.remove(o,do_unlink=True)
  side=1 if x>0 else -1
  dual=heavy and y>0
  if (side,dual) not in cache:cache[side,dual]=wheeldat(kind,side,r,w-abs(x)+.034,dual,mat)
  ob=bpy.data.objects.new(group.name+' | PBR',cache[side,dual]);sc.collection.objects.link(ob);ob.parent=group
  ob['surface_role']='wheel'
  assert min(abs(v.co.z+z) for v in ob.data.vertices)<.0001
 root['stage']='wheel mapping study | body master'
 bpy.context.view_layer.update()
 after=measure([o for g in groups for o in g.children])
 assert before>after
 report=dict(model=kind,before=before,after=after,percent_saved=round((1-after/before)*100,1),wheel_centers=pos,mesh_triangles=measure(root.children_recursive))
 bpy.context.preferences.filepaths.save_version=0
 out=D/(name+'_wheel.blend')
 bpy.ops.wm.save_as_mainfile(filepath=str(out),compress=True)
 bpy.ops.wm.open_mainfile(filepath=str(out))
 sc=bpy.context.scene
 root=next(o for o in sc.objects if 'contract' in o)
 assert pos=={o.name:list(o.location) for o in root.children if 'pivot' in o}
 imgs=[node.image for node in bpy.data.materials['SE1 | '+kind+' wheel PBR'].node_tree.nodes if node.type=='TEX_IMAGE']
 assert len(imgs)==3 and all(im.packed_file and im.size[0]==512 for im in imgs)
 if kind=='truck':assert len([im for im in bpy.data.images if 'SE1_Cab_' in im.name and im.packed_file])==2
 (D/(name+'_wheel.json')).write_text(json.dumps(report,indent=2))
 print(report,flush=True)
 pref=bpy.context.preferences.addons['cycles'].preferences
 pref.compute_device_type='OPTIX';pref.get_devices()
 if any(d.type=='OPTIX' for d in pref.devices):
  for d in pref.devices:d.use=d.type=='OPTIX'
  sc.cycles.device='GPU'
 cam=sc.camera
 sc.cycles.samples=20
 def render(suffix,point,offset,res,lens):
  target=root.matrix_world@V(point)
  cam.location=target+root.matrix_world.to_3x3()@V(offset)
  cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
  cam.data.lens=lens
  sc.render.resolution_x,sc.render.resolution_y=res
  sc.render.filepath=str(D/(name+'_'+suffix+'.png'));bpy.ops.render.render(write_still=True)
 render('rim',(sp['visual']['hub_x'],-sp['axle_z'],r*1.055),(r*4.53,-r*1.77,r*.96),(720,540),54)
 if kind=='truck':render('mapped',(1.2,-2.522,.928),(4.394,-1.271,.794),(1200,800),66)
 if kind=='bus':
  render('mapped',(-.13,-.793,2.051),(16.98,-13.874,.842),(1440,960),64)
  render('stairs',(.085,.825,2.02),(-16.31,14.55,6.59),(1200,800),63)
for k in sys.argv[sys.argv.index('--')+1:]:
 for kind in (['suv','van','truck','bus'] if k=='fleet' else [k]):run(kind)
