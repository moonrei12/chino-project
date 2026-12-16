import json,struct,math,pathlib
D=pathlib.Path(__file__).resolve().parent
coll={}
for k in ['suv','van','truck','bus']:
 data=(D/(k+'.glb')).read_bytes()
 magic,ver,n,size,kind=struct.unpack_from('<4sIIII',data)
 assert magic==b'glTF' and n==len(data)
 f=json.loads(data[20:20+size])
 report=json.loads((D/(k+'.json')).read_text())
 master=json.loads((D.parent/'Curve40'/('SE1_'+k+'_wheel.json')).read_text())
 b=master['mesh_triangles']
 tris=0;vc=0;calls=0;maps=0;targets=[]
 for node in f['nodes']:
  if 'mesh' not in node:continue
  for prim in f['meshes'][node['mesh']]['primitives']:
   att=prim['attributes']
   mat=f['materials'][prim['material']]
   access=f['accessors'][att['POSITION']]
   assert all(math.isfinite(val) for val in access['max']+access['min'])
   vc+=access['count'];tris+=f['accessors'][prim['indices']]['count']//3
   calls+=1
   if 'normalTexture' in mat:
    assert 'TEXCOORD_0' in att and 'TANGENT' in att
    assert 'metallicRoughnessTexture' in mat['pbrMetallicRoughness']
    maps+=1
   if node['name'].startswith('Wheel_'):targets.append(node['name'])
 assert len(targets)==4
 assert all('bufferView' in img for img in f['images'])
 assert maps>=5
 assert not any(any(step) for step in report['contacts'])
 coll[k]=dict(master=b,blender=report['total'],glb=tris,vertices=vc,surfaces=calls,normal_surfaces=maps,embedded_images=len(f['images']),reduction=round(100*(1-tris/b),2))
 print(k,coll[k],flush=True)
(D/'verified.json').write_text(json.dumps(coll,indent=1))
