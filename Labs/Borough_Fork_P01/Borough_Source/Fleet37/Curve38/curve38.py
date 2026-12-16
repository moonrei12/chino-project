from pathlib import Path
folder=Path(__file__).resolve().parent
for module in ('common.py','hull.py','cab.py','nose.py','tail.py'):
    src=(folder.parent if module=='common.py' else folder)/module
    assert src.exists()
    exec(compile(src.read_text(encoding='utf-8').replace('lab=D.parent.parent','lab=D.parent.parent.parent'),str(src),'exec'),globals())
bpy.ops.object.select_all(action='DESELECT')
for ob in list(bpy.context.scene.objects):
    if ob.type=='FONT':
        bpy.context.view_layer.objects.active=ob
        ob.select_set(True)
        bpy.ops.object.convert(target='CURVE')
        bpy.ops.object.select_all(action='DESELECT')
D=folder
D.mkdir(exist_ok=True)
stage=(folder.parent/'studio.py').read_text(encoding='utf-8')
stage=stage.replace("sc.cycles.samples=15","sc.cycles.samples=28")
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

# Additional view
cam.data.lens=66
# Curved sweep beyond floor for a continuous studio backdrop.
back=bpy.data.meshes.new('Backdrop')
u=V((.465,-1,0)).normalized();x=V((-u.y,u.x,0))
arc=[(6+6*sin(a),6-6*cos(a)) for a in seq(0,pi/2,56)]+[(12,35)]
back.from_pydata([root.matrix_world@(x*sidepos-u*dist+V((0,0,z-.003))) for dist,z in arc for sidepos in [-42,42]],[],[(j,j+1,j+3,j+2) for j in range(0,len(arc)*2-2,2)])
back.materials.append(mats['Ground']);back.update()
for p in back.polygons:p.use_smooth=True
stage_obj('Sweep',back)
target=V((0,0,H*.455))
aim(cam,root.matrix_world@(target+V((.465,-1,.129)).normalized()*L*(1.783 if suv else 1.85)))
sc.render.filepath=str(D/('SE1_'+kind+'_low.png'))
sc.render.resolution_x=1440;sc.render.resolution_y=960
bpy.context.view_layer.update()
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector
from itertools import islice
points=[world_to_camera_view(sc,cam,o.matrix_world@p.co) for o in root.children_recursive if o.type=='MESH' for p in islice(o.data.vertices,0,None,9)]
cx=(min(p.x for p in points)+max(p.x for p in points))*.5
cy=(min(p.y for p in points)+max(p.y for p in points))*.5
cam.data.shift_x=cx-.5
cam.data.shift_y=(cy-.5)*sc.render.resolution_y/sc.render.resolution_x
bpy.ops.render.render(write_still=True)
