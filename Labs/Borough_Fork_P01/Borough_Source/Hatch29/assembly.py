# Retain a rolled tyre silhouette, rim and split spokes with textured rotors and hub.
for s in [-1,1]:
 for y in [-1.42,1.42]:
  c=V((s*.836,y,.343));ax=V((s,0,0));n='Wheel.'+str(s)+'_'+str(y)
  ring(n,'tyre',c,ax,[(-.090,.225),(-.092,.332),(.062,.342),(.104,.32),(.114,.275),(.102,.226)],24)
  ring(n,'chrome',c,ax,[(.096,.229),(.116,.222),(.078,.207)],20)
  medallion(n,'rotor',c+ax*.077,s,.213,20)
  medallion(n,'cap',c+ax*.12,s,.056,12)
  ring(n,'alloy',c,ax,[(.086,.056),(.12,.056)],10)
  for i in range(5):
   a=i*2*pi/5
   def pt(u,r,h):return c+ax*h+V((0,cos(a+u)*r,sin(a+u)*r))
   for j in [-1,1]:
    v=[pt(aa*j*s,r,h) for h0 in (0,.021) for aa,r,h in [(-.09,.047,.088+h0),(.039,.216,.083+h0),(.178,.216,.084+h0),(.354,.047,.088+h0)]]
    fs=[(4,5,6,7),(0,1,5,4),(2,3,7,6)]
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
