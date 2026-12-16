import bpy, os, json
from pathlib import Path
from mathutils import Vector
src=Path(__file__).resolve().parent
bpy.ops.wm.open_mainfile(filepath=str(src/'Wren28.blend'))
result={}
for label in ('Wren_Body','Wren_Glass'):
 m=bpy.data.objects[label].data
 m.calc_loop_triangles()
 checks={'triangles':len(m.loop_triangles),'zero_area':sum(t.area<1.e-11 for t in m.loop_triangles),'custom_normals':m.has_custom_normals,'bad_normals':sum(not .98<n.vector.length<1.02 for n in m.corner_normals),'invalid':m.validate(clean_customdata=False)}
 print(label,checks)
 result[label]=checks
for n in ['Pane.FrontDoor','Pane.RearDoor','Pane.Sail','Wing','Quarter','FrontDoor','RearDoor','Mirror']:
 L=bpy.data.objects[n+'-1'].data;R=bpy.data.objects[n+'1'].data
 miss=max((Vector((-v.co.x,v.co.y,v.co.z))-w.co).length for v,w in zip(L.vertices,R.vertices))
 # trim tubes are generated using a travelling coordinate frame, compare the skin only.
 if n in ['Wing','Quarter','FrontDoor','RearDoor']:
  errors=[(Vector((-v.co.x,v.co.y,v.co.z))-w.co).length for v,w in zip(L.vertices,R.vertices)]
  print(n,'max skin mirror mm',max(errors[:88])*1000)
 elif n.startswith('Pane.'):print(n,'max glass mirror mm',miss*1000)
print('CHECK COMPLETE')