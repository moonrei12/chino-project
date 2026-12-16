import os
exec(open(os.path.join(os.path.dirname(__file__), "fair_shell.py"),encoding="utf8").read())
def link(n,data,p):
 ob=bpy.data.objects.new(n,data);studio.objects.link(ob);ob.location=p
 return ob
def aim(ob,c):ob.rotation_euler=(V(c)-ob.location).to_track_quat('-Z','Y').to_euler()
cam=link('Camera',bpy.data.cameras.new('Review'),(0,0,0));scene.camera=cam;cam.data.lens=55
scene.world=bpy.data.worlds.new('Soft grey');scene.world.use_nodes=True
scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.21,.245,.29,1)
for i,(p,w,h,power) in enumerate([((-3,3,6),5,2,485),((4,-2,4),5,1,285),((-2,-4,3),4,1,300),((2,4,3),3,.56,135)]):
 lamp=link('Studio strip',bpy.data.lights.new('Softbox','AREA'),p)
 lamp.data.shape='RECTANGLE';lamp.data.size=w;lamp.data.size_y=h;lamp.data.energy=power;aim(lamp,(0,0,.8))
for p in [(0,-6,1.64),(-5,0,1.78),(0,7,2.5)]:
 ob=link('Rim',bpy.data.lights.new('Kick','AREA'),p);ob.data.shape='RECTANGLE';ob.data.size=5;ob.data.size_y=.24;ob.data.energy=90;aim(ob,(0,0,.62))
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.001));floor=bpy.context.object;floor.name='Sweep';floor.data.materials.append(mats['disc'])
stage=mats['disc'].copy();floor.data.materials[0]=stage
bs=stage.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(.158,.173,.187,1);bs.inputs['Metallic'].default_value=0;bs.inputs['Roughness'].default_value=.81
scene.render.engine='CYCLES';scene.cycles.samples=10;scene.cycles.max_bounces=5;scene.cycles.use_denoising=True
scene.render.resolution_x=936;scene.render.resolution_y=564;scene.render.resolution_percentage=100
scene.view_settings.look='AgX - Medium High Contrast'
def render(tag,loc):
 cam.location=loc;aim(cam,(0,0,.747))
 scene.render.filepath=str(qa/('p28_'+tag+'.png'));bpy.ops.render.render(write_still=True)
def detail(label,where,target):
 cam.location=where;aim(cam,target)
 scene.render.filepath=str(qa/('p28_'+label+'.png'));bpy.ops.render.render(write_still=True)
detail('quarter',(-4.37,-3.44,2.48),(0,-1.22,.84))
detail('hood',(-3.54,4.02,2.66),(0,1.12,.78))
detail('profile',(8.55,-.34,2.86),(0,0,.8))