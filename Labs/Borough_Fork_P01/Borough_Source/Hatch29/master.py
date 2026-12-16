import os
for filename in ['panels','trim','assembly']:
 exec(open(os.path.join(os.path.dirname(__file__),filename+'.py'),encoding='utf8').read())
# Correspondence bake: generate master panel samples and tangent basis in the same
# charts as the control mesh. Vertex ID and UV are stable across cage revisions.
def norm(x):return x/np.maximum(1.e-12,np.linalg.norm(x,axis=-1,keepdims=True))
def unit(x,y):return (x*y).sum(axis=-1)
def interp(A,axis,n,spline=True):
 b=A.swapaxes(0,axis);z=np.linspace(0,len(b)-1,n);i=np.clip(z.astype(int),0,len(b)-2);t=(z-i).reshape(-1,1,1)
 p=b[i];q=b[i+1]
 if not spline:return (p+t*(q-p)).swapaxes(0,axis)
 l=b[np.maximum(i-1,0)];r=b[np.minimum(i+2,len(b)-1)]
 # Limited tangents keep the arch returns inside their very short transition cells.
 a=(q-l)*.5;d=(r-p)*.5
 h=np.linalg.norm(q-p,axis=-1,keepdims=True)*1.45
 a=norm(a)*np.minimum(np.linalg.norm(a,axis=-1,keepdims=True),h)
 d=norm(d)*np.minimum(np.linalg.norm(d,axis=-1,keepdims=True),h)
 return (p+(q-p)*(t*t*(3-2*t))+t*(1-t)*((1-t)*a-t*d)).swapaxes(0,axis)
def res(A,w,h,spline=True):return interp(interp(A,0,h,spline),1,w,spline)
def frame(p,sgn):
 u=norm(np.gradient(p,axis=1));v=norm(np.gradient(p,axis=0))
 n=sgn*norm(np.cross(u,v))
 return u,sgn*norm(np.cross(n,u)),n
def png(k,T):
 im=bpy.data.images.new(k,width=S,height=S,alpha=False,float_buffer=False)
 im.colorspace_settings.name='Non-Color'
 rgba=np.ones((S,S,4),np.float32);rgba[:,:,:3]=np.clip(T,0,1)
 im.pixels.foreach_set(rgba.ravel());im.filepath_raw=str(out/(k+'.png'));im.file_format='PNG';im.save()
 return im
C=np.zeros((S,S,3),np.float32);O=C.copy();N=C.copy();C[:]=.15;O[:]=[1,.53,0];N[:]=[.5,.5,1]
def rgb(k):
 return np.array([int(styles[k][1][i:i+2],16)/255 for i in (0,2,4)])
rng=np.random.default_rng(1301)
for k,(i,c,m,r) in styles.items():
 x,y,w,h=uvrect(k);a=np.s_[y-12:y+116,x-12:x+116]
 gr=rng.normal(size=(128,128,1))
 C[a]=rgb(k)*(1+gr*.022)
 O[a]=[1,r,m];O[a][:,:,1]+=gr[:,:,0]*.016
 if k in ['tyre','rubber','mesh','seat','leather']:
  yy,xx=np.mgrid[:128,:128]
  hh=.25*np.sin(xx*1.8)*np.sin(yy*1.8) if k=='mesh' else gr[:,:,0]*.054
  N[a]=norm(np.stack([-np.gradient(hh,axis=1),-np.gradient(hh,axis=0),np.ones_like(hh)],axis=-1))*.5+.5
def largegrid(name,P,rect,sgn):
 h,w=P.shape[:2];v=np.array(P,dtype=np.float32);v[:,:,1]*=-1
 x,y,r,b=rect;Y,X=np.mgrid[0:h,0:w];idx=np.arange(h*w).reshape(h,w)[:-1,:-1].reshape(-1,1)
 faces=idx+np.array([0,1,w+1,w] if sgn<0 else [w,w+1,1,0])
 if name in pockets:
  holes,nx,ny=pockets[name]
  ix=idx[:,0]
  active=~np.isin(((ix%w+.5)*nx/(w-1)).astype(int)+nx*((ix//w+.5)*ny/(h-1)).astype(int),[j*nx+i for i,j in holes])
  faces=faces[active]
 uv=np.stack(((x+8+X*(r-16)/(w-1))/S,(y+8+Y*(b-16)/(h-1))/S),axis=-1)
 mesh=bpy.data.meshes.new(name);mesh.vertices.add(w*h);mesh.vertices.foreach_set('co',v.ravel())
 mesh.loops.add(faces.size);mesh.loops.foreach_set('vertex_index',faces.astype(np.int32).ravel())
 mesh.polygons.add(len(faces));mesh.polygons.foreach_set('loop_start',np.arange(0,faces.size,4,dtype=np.int32))
 mesh.update(calc_edges=True)
 mesh.uv_layers.new(name='Baked').data.foreach_set('uv',np.array(uv.reshape(-1,2)[faces],np.float32).ravel())
 mesh.materials.append(mats['body']);obj=bpy.data.objects.new('HP.'+name,mesh);high.objects.link(obj)
 return len(faces)*2
count=0
for name,k,lo,(x,y,w,h),rev in charts:
 sign=1 if rev else -1;# Preserve every original grid boundary, concentrating samples on arches and lamp cuts.
 nx,ny=lo.shape[1]-1,lo.shape[0]-1
 step=4.6 if name in ['Crown','Bonnet'] else (2.95 if name in pockets else 3.38)
 W=nx*max(3,round(w/(nx*step)))+1;H=ny*max(3,round(h/(ny*step)))+1
 P=res(lo,W,H);u,v,no=frame(P,sign)
 yy,xx=np.mgrid[:H,:W];a=xx/(W-1);b=yy/(H-1)
 edge=np.minimum(np.minimum(a,1-a),np.minimum(b,1-b))
 distance=2*edge*min(W,H)
 bevel=-.0017*np.exp(-distance/2.)
 d=bevel.copy()
 if name=='Bonnet':
  d+=.00045*np.exp(-((abs(P[:,:,0])-.575)/.067)**2)*np.sin(b*pi)
 elif name=='Crown':
  d-=.0028*np.exp(-((abs(P[:,:,0])-.65)/.013)**2)
 elif 'Bumper' not in name:
  d+=.00038*np.exp(-((b-.59)/.063)**2)
 d*=np.clip(distance/1.4,0,1)
 P=P+d[:,:,None]*no
 count+=largegrid(name,P,(x,y,w,h),sign)
 _,_,hp=frame(P,sign)
 tu,tv,tn=frame(lo,sign)
 tn=norm(res(tn,W,H,False));tu=res(tu,W,H,False);tu=norm(tu-tn*unit(tu,tn)[:,:,None])
 tv=sign*norm(np.cross(tn,tu))
 tangent=norm(np.stack((unit(hp,tu),unit(hp,tv),np.maximum(.45,unit(hp,tn))),axis=-1))
 if name.startswith(('Wing','Quarter','FrontDoor','RearDoor','Bonnet')):
  # Preserve continuous panel normals over non-uniform wheel opening UVs.
  tangent[:,:,:2]*=.12
  tangent=norm(tangent)
 noise=rng.standard_normal((h,w));dust=res(rng.standard_normal((12,18,1)),w,h)[:,:,0]
 q=res(P,w,h);road=np.clip((.75-q[:,:,2])/.52,0,1)**2
 film=road*np.clip(.10+.05*dust+.085*noise,0,.41)+np.clip(noise-2.,0,1)*.052
 pat=np.clip(.0035*noise+.013*dust,-.065,.05)
 sl=np.s_[y:y+h,x:x+w]
 C[sl]=rgb('body')*(1+pat[:,:,None])*(1-film[:,:,None])+film[:,:,None]*np.array([.55,.49,.39])
 N[sl]=np.pad(res(tangent,w-16,h-16,False),((8,8),(8,8),(0,0)),mode='edge')*.5+.5
 O[sl]=np.stack((np.ones_like(film),.24+.024*dust+.013*noise+.73*film,.69-.62*film),axis=-1)
print('PROJECTED HIGH',count,'triangles, patches',len(charts),flush=True)
# Bake actual occlusion on the assembled linked high surfaces, with the cabin,
# hinges, handles, tyres and trims acting as occluders. Disable coincident cages.
master=bpy.data.images.new('Cavity rays',width=S,height=S,float_buffer=False)
master.colorspace_settings.name='Non-Color'
mat=mats['body'];img=mat.node_tree.nodes.new('ShaderNodeTexImage');img.image=master;mat.node_tree.nodes.active=img
bpy.ops.object.select_all(action='DESELECT')
# Avoid duplicate surfaces from the segmented cage while retaining the original trim.
for ob in edit.objects:
 if ob.name in [item[0] for item in charts] or ob.name.startswith('Pane.'):ob.hide_render=True
for ob in high.objects:ob.select_set(True)
bpy.context.view_layer.objects.active=high.objects[0]
scene.render.engine='CYCLES';scene.cycles.samples=8;scene.render.bake.margin=9
scene.render.bake.margin_type='EXTEND';scene.render.bake.use_clear=True
bpy.ops.object.bake(type='AO',use_selected_to_active=False)
px=np.empty(S*S*4,np.float32);master.pixels.foreach_get(px)
ao=px.reshape(S,S,4)[:,:,0]
for n,k,p,(x,y,w,h),flag in charts:
 sl=np.s_[y:y+h,x:x+w];A=ao[sl]
 for j in range(4):A=(A*4+sum(np.roll(A,d,i) for d in [-1,1] for i in [0,1]))*.125
 O[sl][:,:,0]=np.clip(.28+.72*A,.28,1.)
mat.node_tree.nodes.remove(img);bpy.data.images.remove(master)
print('BAKED AO',np.percentile(O[300:800,:,0],[5,50,95]),'normal std',N[300:800,:,:2].std(),flush=True)
for ob in edit.objects:ob.hide_render=False
# Give high panels a separate finish for isolated inspection.
for ob in high.objects:ob.data.materials[0]=mat.copy()
high.hide_render=True;high.hide_viewport=True
exec(open(os.path.join(os.path.dirname(__file__),'relief.py'),encoding='utf8').read())
maps=[png(k,t) for k,t in [('Wren_Color',C),('Wren_ORM',O),('Wren_Normal',N)]]
for im in maps:im.pack()
# Export two single-surface runtime meshes with stable vehicle-local coordinates.
for glass in [False,True]:
 z=[[],[],[],[],[]]
 for name,part in parts.items():
  if name.startswith('Pane.')!=glass:continue
  off=len(z[0]);z[0].extend(part[0]);z[1].extend([tuple(i+off for i in f) for f in part[1]])
  z[2].extend(part[2]);z[3].extend(['glass' if glass else 'body']*len(part[1]));z[4].extend(part[4])
 make('Wren_Glass' if glass else 'Wren_Body',z,game)
bpy.ops.object.select_all(action='DESELECT')
for ob in game.objects:ob.select_set(True)
bpy.context.view_layer.objects.active=game.objects[0]
import bmesh
for ob in game.objects:
 bm=bmesh.new();bm.from_mesh(ob.data)
 bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
 bm.to_mesh(ob.data);bm.free();ob.data.update();fair_normals(ob.data)
bpy.ops.export_scene.gltf(filepath=str(out/'Wren.glb'),export_format='GLB',use_selection=True,export_materials='NONE',export_yup=True,export_tangents=True,export_texcoords=True,export_normals=True)
game.hide_render=True;game.hide_viewport=True
# Use the same normal and ORM bake for the editable painted parts.
tree=mat.node_tree
def node(kind,x,y):
 o=tree.nodes.new(kind);o.location=(x,y);return o
bs=tree.nodes.get('Principled BSDF')
for i,im in enumerate(maps):
 tex=node('ShaderNodeTexImage',-985,240-i*330);tex.image=im
 if i==0:
  im.colorspace_settings.name='sRGB';tree.links.new(tex.outputs[0],bs.inputs['Base Color'])
 if i==1:
  sep=node('ShaderNodeSeparateColor',-570,-100);tree.links.new(tex.outputs[0],sep.inputs[0]);tree.links.new(sep.outputs[1],bs.inputs['Roughness']);tree.links.new(sep.outputs[2],bs.inputs['Metallic'])
 if i==2:
  no=node('ShaderNodeNormalMap',-560,-500);no.inputs[0].default_value=.77;tree.links.new(tex.outputs[0],no.inputs[1]);tree.links.new(no.outputs[0],bs.inputs['Normal'])

# Match runtime base roughness and apply clearcoat only to paint.
for nm in ['Coat Weight']:
 bs.inputs[nm].default_value=.24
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
 scene.render.filepath=str(qa/('p29_'+tag+'.png'));bpy.ops.render.render(write_still=True)
scene.render.resolution_x=1296;scene.render.resolution_y=792
scene.cycles.samples=13
def detail(label,where,target):
 cam.location=where;aim(cam,target)
 scene.render.filepath=str(qa/('p29_'+label+'.png'));bpy.ops.render.render(write_still=True)
render('front',(5.91,6.65,3.62))
render('rear',(-5.86,-6.84,4.11))
detail('optics',(-2.22,4.58,1.34),(0,1.93,.594))
detail('side',(8.55,-.34,2.86),(0,0,.8))
detail('hatch',(0,-6.65,2.61),(0,-1.97,.90))
cam.location=(5.91,6.65,3.62);aim(cam,(0,0,.747))
for a in bpy.context.screen.areas:
 if a.type=='VIEW_3D':
  r=a.spaces.active;r.region_3d.view_perspective='CAMERA';r.overlay.show_overlays=False;r.shading.color_type='MATERIAL'
bpy.ops.wm.save_as_mainfile(filepath=str(src/'Wren29.blend'),compress=True)
