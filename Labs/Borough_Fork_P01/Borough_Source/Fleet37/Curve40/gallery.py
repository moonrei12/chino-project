import bpy,math
from mathutils import Vector as V
from pathlib import Path
D=Path(__file__).resolve().parent
bpy.ops.wm.open_mainfile(filepath=str(D/'SE1_bus_wheel.blend'))
sc=bpy.context.scene;cam=sc.camera
root=next(o for o in sc.objects if 'contract' in o)
pref=bpy.context.preferences.addons['cycles'].preferences
pref.compute_device_type='OPTIX';pref.get_devices()
if any(d.type=='OPTIX' for d in pref.devices):
 for d in pref.devices:d.use=d.type=='OPTIX'
 sc.cycles.device='GPU'
back=bpy.data.meshes.new('Cyclorama')
u=V((.82,-.67,0)).normalized();x=V((-u.y,u.x,0))
arc=[(7+6*math.sin(j*math.pi/112),6-6*math.cos(j*math.pi/112)) for j in range(57)]+[(13,35)]
back.from_pydata([root.matrix_world@(x*side-u*dist+V((0,0,z-.003))) for dist,z in arc for side in [-42,42]],[],[(j,j+1,j+3,j+2) for j in range(0,len(arc)*2-2,2)])
back.materials.append(bpy.data.materials['Ground']);back.update()
for p in back.polygons:p.use_smooth=True
ob=bpy.data.objects.new('Sweep',back);sc.collection.objects.link(ob)
sc.cycles.samples=36
target=root.matrix_world@V((-.13,-.793,2.051))
cam.location=target+root.matrix_world.to_3x3()@V((16.98,-13.874,.842))
cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.lens=64
sc.render.resolution_x=1536;sc.render.resolution_y=904
sc.render.filepath=str(D/'SE1_bus_review.png');bpy.ops.render.render(write_still=True)
