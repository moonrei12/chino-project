from pathlib import Path
import json,bpy,math
from mathutils import Vector
d=Path(__file__).parent
summ={}
for k in ['suv','van','truck','bus']:
 file=d/('SE1_'+k+'.blend')
 bpy.ops.wm.open_mainfile(filepath=str(file),load_ui=False)
 scene=bpy.context.scene
 root=next(o for o in scene.objects if 'contract' in o)
 meshes=[o for o in root.children_recursive if o.type=='MESH']
 wheels=[p for p in root.children if 'pivot' in p]
 assert len(wheels)==4 and all((Vector(p['pivot'])-p.location).length<.0001 for p in wheels)
 assert all(not(o.type=='FONT') for o in scene.objects)
 assert all(o.data.materials for o in meshes)
 assert any(o['surface_role']=='glass' for o in meshes)
 assert not any(ft.users and ft.filepath!='<builtin>' for ft in bpy.data.fonts)
 pts=[o.matrix_world@Vector(v) for o in meshes for v in o.bound_box]
 low=[min(q[i] for q in pts) for i in range(3)]
 high=[max(q[i] for q in pts) for i in range(3)]
 assert abs(low[2])<.012
 spec=json.loads(root['contract'])
 assert all(abs(abs(w.location.y)-spec['axle_z'])<.001 for w in wheels)
 summ[k]={'meshes':len(meshes),'wheels':len(wheels),'envelope_xyz_m':[round(h-l,3) for h,l in zip(high,low)],'front_godot':root['front_sign'],'letters':sum(o.type=='CURVE' for o in root.children_recursive),'ground_m':round(low[2],4)}
 print('PASS',k,summ[k])
(d/'verified.json').write_text(json.dumps(summ,indent=2))
