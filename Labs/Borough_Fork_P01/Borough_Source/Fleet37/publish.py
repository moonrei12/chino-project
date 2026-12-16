# Independent delivery copy. Reuse only components of this project's vehicle art.
from pathlib import Path
import sys
folder=Path(__file__).resolve().parent
for module in ('common.py','body_final.py','finishing.py','commercial.py','details.py'):
    path=folder/module
    exec(compile(path.read_text(encoding='utf-8'), str(path),'exec'),globals())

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
# Convert lettering in the new scene into independent editable outlines.
bpy.ops.object.select_all(action='DESELECT')
for ob in list(bpy.context.scene.objects):
    if ob.type=='FONT':
        bpy.context.view_layer.objects.active=ob
        ob.select_set(True)
        bpy.ops.object.convert(target='CURVE')
        bpy.ops.object.select_all(action='DESELECT')
D=folder/'Masters'
D.mkdir(exist_ok=True)
stage=(folder/'studio.py').read_text(encoding='utf-8')
exec(compile(stage.replace('bpy.ops.file.pack_all()',"""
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
