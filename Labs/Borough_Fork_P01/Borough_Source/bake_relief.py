"""Physical relief models + Cycles selected-to-active texture bake for the Borough building."""
import bpy, numpy as np, zlib, struct, time, math
from pathlib import Path
bpy.ops.wm.read_factory_settings(use_empty=True)
folder=Path(__file__).resolve().parent
out=folder.parent/'assets'/'borough'
sc=bpy.context.scene
sc.render.engine='CYCLES'
cp=bpy.context.preferences.addons['cycles'].preferences
cp.compute_device_type='CUDA';cp.refresh_devices()
for dev in cp.devices:dev.use=dev.type=='CUDA'
sc.cycles.device='GPU' if any(d.use for d in cp.devices) else 'CPU'
sc.cycles.use_denoising=False
sc.render.bake.use_selected_to_active=True
sc.render.bake.cage_extrusion=.097
sc.render.bake.max_ray_distance=.2
sc.render.bake.margin=0
sc.render.bake.normal_space='TANGENT'
sc.world=bpy.data.worlds.new("Bake")
sc.world.light_settings.distance=.128
bpy.context.preferences.filepaths.save_version=0
def png(path,a):
    N=a.shape[0];arr=np.clip(a[::-1,:,:3]*255+.5,0,255).astype('uint8')
    def c(t,s):return struct.pack('>I',len(s))+t+s+struct.pack('>I',zlib.crc32(t+s))
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+c(b'IHDR',struct.pack('>IIBBBBB',N,N,8,2,0,0,0))+c(b'IDAT',zlib.compress(b''.join(b'\0'+r.tobytes() for r in arr),5))+c(b'IEND',b''))
def grid(n,kind,dim):
    r=np.random.default_rng(827)
    y,x=np.indices((n+1,n+1),dtype='f')/n
    def noise(w,h):
        a=r.standard_normal((h,w)).astype('f')
        u=x*w;v=y*h;i=u.astype(int);j=v.astype(int);f=u-i;g=v-j
        return ((a[j%h,i%w]*(1-f)+a[j%h,(i+1)%w]*f)*(1-g)+(a[(j+1)%h,i%w]*(1-f)+a[(j+1)%h,(i+1)%w]*f)*g).astype('f')
    grit=noise(212,179); stain=noise(38,42)
    if kind=='Portland':
        profile=np.interp(y*8,[0,.025,.05,.086,.107,.161,.196,.255,.276,.316,.363,.4,.485,.56,.6,.643,.68,.711,.75,.79,.828,.885,.915,.958,1.],[0,0,7,9,6,5,1,3,8,8,2,2,7,15,15,13,10,9,3,2,8,9,8,0,0])*.001
        joint=np.maximum(1.-np.minimum(x*4%1,1.-x*4%1)*91,0.)
        z=profile-.003*joint+.00052*grit+.00075*stain-.0035*np.maximum(-grit-1.6,0.)
    else:
        slate=kind=='Slate'
        w,h=(12,16) if slate else (13,32)
        v=(1-y)*h+grit*(.004 if slate else .016)
        j=np.floor(v);u=x*w+.5*(j%2)+stain*.009
        i=np.floor(u)
        a=r.standard_normal((h,w))[j.astype(int)%h,i.astype(int)%w]
        f=v%1
        dx=np.minimum(u%1,1.-u%1)*dim[0]/w
        dy=np.minimum(f,1-f)*dim[1]/h
        mask=np.clip((np.minimum(dx,dy)-(.0007 if slate else .003))/(.0048 if slate else .006),0,1)
        mask=mask*mask*(3.-2*mask)
        z=(.003+.008*f+a*.0008 if slate else .008+a*.0017)*mask+(.00039 if slate else .00074)*grit+.00047*stain
        if slate:z+=mask*.00097*np.sin((u%1)*3.14159)
    xyz=np.stack([x*dim[0],y*dim[1],z],-1).reshape(-1,3).astype('f')
    rows=(np.arange(n,dtype='i')[:,None]*(n+1)+np.arange(n,dtype='i')).reshape(-1)
    ids=(rows[:,None]+np.array([0,1,n+2,n+1],dtype='i')).ravel()
    m=bpy.data.meshes.new(kind+' relief')
    m.vertices.add(len(xyz));m.vertices.foreach_set('co',xyz.ravel())
    m.loops.add(len(ids));m.loops.foreach_set('vertex_index',ids)
    m.polygons.add(n*n);m.polygons.foreach_set('loop_start',np.arange(n*n,dtype='i')*4)
    m.polygons.foreach_set('use_smooth',np.ones(n*n,dtype=bool))
    m.update(calc_edges=True)
    return m
def build(kind,dim,res,n,offset):
    print('MODEL',kind,flush=True)
    hi=bpy.data.objects.new(kind+'_HIGH',grid(n,kind,dim))
    sc.collection.objects.link(hi)
    x,y=dim
    plane=bpy.data.meshes.new(kind+' receiver')
    plane.from_pydata([(0,0,0),(x,0,0),(x,y,0),(0,y,0)],[],[[0,1,2,3]])
    plane.uv_layers.new().data.foreach_set('uv',[0.,0.,1.,0.,1.,1.,0.,1.])
    lo=bpy.data.objects.new(kind+'_LOW',plane)
    sc.collection.objects.link(lo)
    lo.location.x=hi.location.x=offset
    mat=bpy.data.materials.new(kind+' tangent')
    if not mat.use_nodes:mat.use_nodes=True
    plane.materials.append(mat)
    nodes=mat.node_tree.nodes
    bpy.ops.object.select_all(action='DESELECT')
    lo.select_set(True);hi.select_set(True);bpy.context.view_layer.objects.active=lo
    for mode in ['NORMAL','AO']:
        img=bpy.data.images.new(kind+'_'+mode,width=res,height=res,alpha=False,float_buffer=True)
        img.colorspace_settings.name='Non-Color'
        tex=nodes.new('ShaderNodeTexImage');tex.image=img;nodes.active=tex
        sc.cycles.samples=1 if mode=='NORMAL' else 5
        print('BAKE',mode,kind,n*n*2,sc.cycles.device,flush=True)
        try:bpy.ops.object.bake(type=mode, use_selected_to_active=True, cage_extrusion=.097, max_ray_distance=.2, margin=0)
        except RuntimeError:
            sc.cycles.device='CPU';bpy.ops.object.bake(type=mode)
        px=np.empty(res*res*4,dtype='f');img.pixels.foreach_get(px);px=px.reshape(res,res,4)
        raw=px[:,:,2 if mode=='NORMAL' else 0]
        print('RANGE',mode,float(raw.min()),float(raw.max()),float(raw.mean()),flush=True)
        assert raw.mean()>.48
        if mode=='AO':
            p=raw.copy()
            p=(p*4+sum(np.roll(p,k,t) for k in (-1,1) for t in (0,1)))/8.
            px[:,:,0]=np.clip(p**1.5,.18,1.)
            px[:,:,1]={'Stock':.83,'Slate':.56,'Portland':.73}[kind]+np.clip((1.-p)*.19,0,.17)
            px[:,:,2]=0.
        dest=out/(kind+('_cast.png' if mode=='NORMAL' else '_packed.png'))
        png(dest,px)
        nodes.remove(tex);bpy.data.images.remove(img)
    lo.hide_render=True;lo.hide_set(True)
    print('FINISHED',kind,flush=True)
for p in [('Slate',(2.86,2.84),1024,672,0),('Portland',(3.24,1.84),2048,640,3.5),('Stock',(2.93,2.56),1024,704,7.5)]:build(*p)
bpy.ops.wm.save_as_mainfile(filepath=str(folder/'Borough_Relief.blend'))
