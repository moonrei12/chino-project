from pathlib import Path
import json,struct
for p in [*Path('assets/tanks/tiger').glob("*.glb"),*Path('assets/southwark/fleet').glob("*.glb"),*Path('assets/people').glob("*.glb")]:
 f=p.open("rb");f.seek(12);size=struct.unpack("<I",f.read(4))[0];f.read(4);j=json.loads(f.read(size));assert all(a.get('mode',4)==4 for m in j['meshes'] for a in m['primitives'])
 print(p.name,sum(j['accessors'][a['indices']]['count']//3 for n in j['nodes'] if 'mesh' in n for a in j['meshes'][n['mesh']]['primitives']),all('TEXCOORD_0' in a['attributes'] for m in j['meshes'] for a in m['primitives']))