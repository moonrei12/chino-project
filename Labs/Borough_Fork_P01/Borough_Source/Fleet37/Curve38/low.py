import bpy,sys,math
from math import cos,sin,pi
from mathutils import Vector as V
from pathlib import Path
D=Path(__file__).resolve().parent
kind=sys.argv[-1];suv=kind=='suv'
bpy.ops.wm.open_mainfile(filepath=str(D/('SE1_'+kind+'.blend')),load_ui=False)
sc=bpy.context.scene;cam=sc.camera
root=next(o for o in sc.objects if 'contract' in o)
W,H,L=root['nominal_m']
stage=bpy.data.collections['STUDIO - exclude on export']
def stage_obj(n,data):
 o=bpy.data.objects.new(n,data);stage.objects.link(o);return o
def aim(ob,pos):
 ob.location=V(pos);ob.rotation_euler=(target-ob.location).to_track_quat('-Z','Y').to_euler()
def seq(a,b,n):return [a+(b-a)*i/n for i in range(n+1)]
mats=bpy.data.materials
pref=bpy.context.preferences.addons['cycles'].preferences
pref.compute_device_type='OPTIX';pref.get_devices()
for d in pref.devices:d.use=d.type=='OPTIX'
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
