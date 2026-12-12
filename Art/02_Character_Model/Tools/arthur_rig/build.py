import bpy, bmesh, math, sys
from mathutils import Vector, Matrix, Quaternion, kdtree
SRC='/mnt/user-data/uploads/character-model_3D/30a167b0-e054-4444-b921-1dbbbacd69c5/'
OUT='/home/user/rig/out/'
import os; os.makedirs(OUT,exist_ok=True)
H=1.75; TARGET_TRIS=4800
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=SRC+'30a167b0-e054-4444-b921-1dbbbacd69c5.fbx')
me=[x for x in bpy.data.objects if x.type=='MESH'][0]
me.name='CM_ArthurBell_Body'; me.data.name='CM_ArthurBell_Body'
bpy.context.view_layer.objects.active=me; me.select_set(True)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
zs=[v.co.z for v in me.data.vertices]; s=H/(max(zs)-min(zs))
xs=[v.co.x for v in me.data.vertices]; ys=[v.co.y for v in me.data.vertices]
# origin: floor between feet
fx=sum(v.co.x for v in me.data.vertices if v.co.z<min(zs)+0.03)/max(1,sum(1 for v in me.data.vertices if v.co.z<min(zs)+0.03))
fy=sum(v.co.y for v in me.data.vertices if v.co.z<min(zs)+0.03)/max(1,sum(1 for v in me.data.vertices if v.co.z<min(zs)+0.03))
for v in me.data.vertices:
    v.co=Vector(((v.co.x-fx)*s,(v.co.y-fy)*s,(v.co.z-min(zs))*s))
me.data.update()
HEAD_SCALE=0.88; NECK_Z=1.46; BLEND=0.04
hv=[v.co for v in me.data.vertices if v.co.z>NECK_Z+0.06]
piv=Vector((sum(c.x for c in hv)/len(hv),sum(c.y for c in hv)/len(hv),NECK_Z))
for v in me.data.vertices:
    t=min(1,max(0,(v.co.z-(NECK_Z-BLEND))/(2*BLEND)))
    if t>0:
        f=1+(HEAD_SCALE-1)*t
        v.co=piv+(v.co-piv)*f
zs2=[v.co.z for v in me.data.vertices]; s2=H/max(zs2)
for v in me.data.vertices: v.co*=s2
me.data.update()
# merge duplicate verts then decimate
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.remove_doubles(threshold=0.0005); bpy.ops.mesh.quads_convert_to_tris()
bpy.ops.object.mode_set(mode='OBJECT')
tris0=len(me.data.polygons)
mod=me.modifiers.new('dec','DECIMATE'); mod.ratio=TARGET_TRIS/tris0; mod.use_collapse_triangulate=True
bpy.ops.object.modifier_apply(modifier='dec')
print('TRIS',tris0,'->',len(me.data.polygons))
# texture 1024
from PIL import Image
os.makedirs(OUT+'tex',exist_ok=True)
Image.open(SRC+'30a167b0-e054-4444-b921-1dbbbacd69c5.fbm/30a167b0-e054-4444-b921-1dbbbacd69c5_basecolor.jpg').convert('RGB').resize((1024,1024),Image.LANCZOS).save(OUT+'tex/T_ArthurBell_Body_BaseColor.png')
mat=me.data.materials[0]; mat.name='M_ArthurBell_Body'
img=bpy.data.images.load(OUT+'tex/T_ArthurBell_Body_BaseColor.png')
for n in mat.node_tree.nodes:
    if n.type=='TEX_IMAGE': n.image=img
# ---- skeleton
kd=kdtree.KDTree(len(me.data.vertices))
for i,v in enumerate(me.data.vertices): kd.insert(v.co,i)
kd.balance()
def refine(p,r=0.06,keepz=True):
    p=Vector(p); vs=[v.co for v in me.data.vertices if abs(v.co.z-p.z)<0.025 and (Vector((v.co.x,v.co.y))-Vector((p.x,p.y))).length<r*2]
    if len(vs)<4: return p
    return Vector(((min(v.x for v in vs)+max(v.x for v in vs))/2,(min(v.y for v in vs)+max(v.y for v in vs))/2,p.z))
J={}
J['Hips']=refine((0,0,0.97),0.11); J['Spine']=refine((0,0,1.06),0.12); J['Chest']=refine((0,0,1.18),0.12)
J['UpperChest']=refine((0,0,1.30),0.12); J['Neck']=refine((0,0,1.47),0.06); J['Head']=refine((0,0,1.55),0.07)
J['HeadTop']=Vector((J['Head'].x,J['Head'].y,1.75))
for side,sx in (('Left',1),('Right',-1)):
    def R(p,r=0.06): return refine((p[0]*sx,p[1],p[2]),r)
    J[side+'Shoulder']=Vector((0.03*sx,J['UpperChest'].y,1.42))
    J[side+'UpperArm']=R((0.17,0,1.40),0.05)
    J[side+'LowerArm']=R((0.27,0,1.15),0.05)
    J[side+'Hand']=R((0.355,0,0.93),0.04)
    J[side+'HandEnd']=R((0.385,0,0.78),0.04)
    J[side+'UpperLeg']=R((0.10,0,0.93),0.07)
    J[side+'LowerLeg']=R((0.135,0,0.50),0.06)
    J[side+'Foot']=R((0.16,0,0.09),0.05)
    J[side+'Toes']=Vector((J[side+'Foot'].x+0.01*sx,J[side+'Foot'].y-0.12,0.025))
    J[side+'ToesEnd']=Vector((J[side+'Toes'].x,J[side+'Toes'].y-0.07,0.02))
for k,v in J.items(): print('J',k,tuple(round(c,3) for c in v))
arm_data=bpy.data.armatures.new('CM_Skeleton_Human'); arm=bpy.data.objects.new('CM_Skeleton_Human',arm_data)
bpy.context.collection.objects.link(arm)
bpy.context.view_layer.objects.active=arm; bpy.ops.object.mode_set(mode='EDIT')
eb=arm_data.edit_bones
def bone(name,head,tail,parent=None,deform=True,roll=0):
    b=eb.new(name); b.head=head; b.tail=tail; b.roll=roll
    if parent: b.parent=eb[parent]; 
    b.use_deform=deform; return b
bone('Root',Vector((0,0,0)),Vector((0,-0.15,0)),deform=False)
bone('Hips',J['Hips'],J['Spine'],'Root')
bone('Spine',J['Spine'],J['Chest'],'Hips'); eb['Spine'].use_connect=True
bone('Chest',J['Chest'],J['UpperChest'],'Spine'); eb['Chest'].use_connect=True
bone('UpperChest',J['UpperChest'],J['Neck'],'Chest'); eb['UpperChest'].use_connect=True
bone('Neck',J['Neck'],J['Head'],'UpperChest'); eb['Neck'].use_connect=True
bone('Head',J['Head'],J['HeadTop'],'Neck'); eb['Head'].use_connect=True
for side,sx in (('Left',1),('Right',-1)):
    S=side
    bone(S+'Shoulder',J[S+'Shoulder'],J[S+'UpperArm'],'UpperChest')
    bone(S+'UpperArm',J[S+'UpperArm'],J[S+'LowerArm'],S+'Shoulder'); eb[S+'UpperArm'].use_connect=True
    bone(S+'LowerArm',J[S+'LowerArm'],J[S+'Hand'],S+'UpperArm'); eb[S+'LowerArm'].use_connect=True
    bone(S+'Hand',J[S+'Hand'],J[S+'HandEnd'],S+'LowerArm'); eb[S+'Hand'].use_connect=True
    h=J[S+'Hand']; d=(J[S+'HandEnd']-h)
    tb=h+d*0.25+Vector((-0.015*sx,-0.025,0)); bone(S+'ThumbMetacarpal',tb,tb+Vector((-0.01*sx,-0.03,-0.03)),S+'Hand')
    ib=h+d*0.65+Vector((0,-0.01,0)); bone(S+'IndexProximal',ib,ib+d*0.35,S+'Hand')
    bone(S+'UpperLeg',J[S+'UpperLeg'],J[S+'LowerLeg'],'Hips')
    bone(S+'LowerLeg',J[S+'LowerLeg'],J[S+'Foot'],S+'UpperLeg'); eb[S+'LowerLeg'].use_connect=True
    bone(S+'Foot',J[S+'Foot'],J[S+'Toes'],S+'LowerLeg'); eb[S+'Foot'].use_connect=True
    bone(S+'Toes',J[S+'Toes'],J[S+'ToesEnd'],S+'Foot'); eb[S+'Toes'].use_connect=True
# sockets (non-deform)
for S,sx in (('R',-1),('L',1)):
    side='Right' if S=='R' else 'Left'
    h=J[side+'Hand']; d=J[side+'HandEnd']-h; p=h+d*0.5+Vector((0,-0.01,0))
    bone('WeaponSocket_'+S,p,p+Vector((0,-0.1,0)),side+'Hand',deform=False)
uc=J['UpperChest']; bone('BackSocket',Vector((0,uc.y+0.16,1.30)),Vector((0,uc.y+0.26,1.30)),'UpperChest',deform=False)
bone('HipSocket_R',Vector((-0.19,J['Hips'].y,0.92)),Vector((-0.19,J['Hips'].y,0.82)),'Hips',deform=False)
# roll: recalc so local Z faces forward-ish consistently
bpy.ops.armature.select_all(action='SELECT'); bpy.ops.armature.calculate_roll(type='GLOBAL_NEG_Y')
bpy.ops.object.mode_set(mode='OBJECT')
# final height
FINAL_H=1.78; k=FINAL_H/H
for v in me.data.vertices: v.co*=k
me.data.update()
bpy.context.view_layer.objects.active=arm; bpy.ops.object.mode_set(mode='EDIT')
for b in arm.data.edit_bones: b.head*=k; b.tail*=k
bpy.ops.object.mode_set(mode='OBJECT')
# skin
bpy.ops.object.select_all(action='DESELECT'); me.select_set(True); arm.select_set(True)
bpy.context.view_layer.objects.active=arm
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
vg={g.index:g.name for g in me.vertex_groups}
unw=[v.index for v in me.data.vertices if sum(g.weight for g in v.groups)<1e-4]

# fallback: unweighted verts -> nearest deform bone segment
import mathutils.geometry as mg
db=[b for b in arm.data.bones if b.use_deform]
for i in unw:
    co=me.data.vertices[i].co
    best=min(db,key=lambda b:(mg.intersect_point_line(co,b.head_local,b.tail_local)[0]-co).length if 0<=mg.intersect_point_line(co,b.head_local,b.tail_local)[1]<=1 else min((co-b.head_local).length,(co-b.tail_local).length))
    g=me.vertex_groups.get(best.name) or me.vertex_groups.new(name=best.name); g.add([i],1.0,'REPLACE')
# limit 4 + normalize
bpy.context.view_layer.objects.active=me; bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL',limit=4)
bpy.ops.object.vertex_group_normalize_all(group_select_mode='ALL',lock_active=False)
bpy.ops.object.mode_set(mode='OBJECT')
print('UNWEIGHTED',len(unw),'of',len(me.data.vertices))
print('FINAL_H',max(v.co.z for v in me.data.vertices))
bpy.ops.wm.save_as_mainfile(filepath=OUT+'stage_skin.blend')
