import bpy, math, os
from mathutils import Vector, Quaternion, Matrix, Euler
OUT='/home/user/rig/out/'
bpy.ops.wm.open_mainfile(filepath=OUT+'stage_skin.blend')
arm=bpy.data.objects['CM_Skeleton_Human']; me=bpy.data.objects['CM_ArthurBell_Body']
sc=bpy.context.scene; sc.render.fps=30
for pb in arm.pose.bones: pb.rotation_mode='QUATERNION'
D=math.radians
def Rw(*rots):
    """rots: ('X',deg),... applied in order (first applied first)"""
    q=Quaternion()
    for ax,deg in rots:
        v={'X':Vector((1,0,0)),'Y':Vector((0,1,0)),'Z':Vector((0,0,1))}[ax]
        q=Quaternion(v,D(deg))@q
    return q
def setpose(pose):
    for pb in arm.pose.bones:
        pb.rotation_quaternion=Quaternion(); pb.location=Vector()
    for name,val in pose.items():
        if name=='Hips_loc':
            continue
        pb=arm.pose.bones[name]; Rr=pb.bone.matrix_local.to_quaternion()
        if isinstance(val,tuple) and len(val)>0 and isinstance(val[0],str): val=[val]
        R=Rw(*val); pb.rotation_quaternion=Rr.inverted()@R@Rr
    if 'Hips_loc' in pose:
        pb=arm.pose.bones['Hips']; Rr=pb.bone.matrix_local.to_quaternion()
        pb.location=Rr.inverted()@Vector(pose['Hips_loc'])
def key(frame):
    for pb in arm.pose.bones:
        pb.keyframe_insert('rotation_quaternion',frame=frame)
        if pb.name=='Hips': pb.keyframe_insert('location',frame=frame)
ARMS_DOWN={'LeftUpperArm':[('Y',10)],'RightUpperArm':[('Y',-10)],'LeftLowerArm':[('X',-8)],'RightLowerArm':[('X',-8)]}
def merge(*ps):
    out={}
    for p in ps:
        for k,v in p.items():
            if k=='Hips_loc': out[k]=v; continue
            v=[v] if isinstance(v,tuple) else list(v)
            out[k]=out.get(k,[])+v
    return out
def make(name,frames,loop=True):
    act=bpy.data.actions.new(name); arm.animation_data_create(); arm.animation_data.action=act
    for f,p in frames: setpose(p); key(f)
    act.use_fake_user=True
    try: act.use_frame_range=True; act.frame_start=frames[0][0]; act.frame_end=frames[-1][0]; act.use_cyclic=loop
    except Exception as e: print(e)
    return act
acts=[]
# ---- idle (60f)
acts.append(make('idle',[
 (1, merge(ARMS_DOWN,{'Chest':[('X',0)],'Head':[('X',2)]})),
 (31,merge(ARMS_DOWN,{'Chest':[('X',-2)],'UpperChest':[('X',-1)],'Head':[('X',3)],'LeftUpperArm':[('Y',1)],'RightUpperArm':[('Y',-1)],'Hips_loc':(0,0,0.004)})),
 (61,merge(ARMS_DOWN,{'Chest':[('X',0)],'Head':[('X',2)]}))]))
# ---- walk / run generator
def cycle(N,thigh_f,thigh_b,knee_stance,knee_swing,bob,arm_sw,elbow,lean,twist,inward=0):
    fr=[]
    for i in range(5):
        f=1+i*N//4; ph=i/4.0  # 0 L contact,0.5 R contact
        def leg(phase):
            # phase 0 contact front, 0.5 toe off back
            import math
            sw=math.cos(2*math.pi*phase)  # 1 front, -1 back
            th=-(thigh_f if sw>0 else thigh_b)*sw
            swing = phase>0.5
            kn=knee_swing if abs(phase-0.75)<0.01 else knee_stance
            return th,kn
        lt,lk=leg(ph%1); rt,rk=leg((ph+0.5)%1)
        # passing frames (i odd) -> bob up
        z= bob if i%2==1 else -bob
        a=-math.cos(2*math.pi*ph)  # L leg front -> L arm back
        p=merge(ARMS_DOWN,{
         'LeftUpperLeg':[('X',lt)],'RightUpperLeg':[('X',rt)],
         'LeftLowerLeg':[('X',lk)],'RightLowerLeg':[('X',rk)],
         'LeftFoot':[('X',-(lt+lk)*0.6)],'RightFoot':[('X',-(rt+rk)*0.6)],
         'LeftUpperArm':[('X',-a*arm_sw)],'RightUpperArm':[('X',a*arm_sw)],
         'LeftLowerArm':[('X',-elbow-(max(0,a)*elbow*0.4))],'RightLowerArm':[('X',-elbow-(max(0,-a)*elbow*0.4))],
         'Hips':[('Z',twist*math.cos(2*math.pi*ph))],'Spine':[('X',lean),('Z',-twist*1.5*math.cos(2*math.pi*ph))],
         'Head':[('X',-lean*0.6)],
         'Hips_loc':(0,0,z)})
        p['LeftUpperArm']=[('Y',10+inward)]+p['LeftUpperArm'][1:]; p['RightUpperArm']=[('Y',-10-inward)]+p['RightUpperArm'][1:]
        fr.append((f,p))
    return fr
acts.append(make('walk',cycle(32,22,16,6,40,0.012,14,12,3,4)))
acts.append(make('run',cycle(20,38,26,22,95,0.03,30,70,10,6,inward=10)))
# ---- pistol
AIM={'RightUpperArm':[('Y',-22),('X',-82),('Z',14)],'RightLowerArm':[('X',-6)],'RightHand':[('X',0)],
     'LeftUpperArm':[('Y',22),('X',-72),('Z',-30)],'LeftLowerArm':[('X',-25),('Z',-15)],
     'UpperChest':[('Z',4)],'Head':[('X',4)],
     'LeftUpperLeg':[('X',-6),('Y',2)],'RightUpperLeg':[('X',5)],'LeftLowerLeg':[('X',6)],'RightLowerLeg':[('X',4)]}
acts.append(make('pistol_aim',[(1,AIM),(31,merge(AIM,{'Chest':[('X',-1)],'Hips_loc':(0,0,0.003)})),(61,AIM)]))
REC=merge(AIM,{'RightUpperArm':[('X',-6)],'RightLowerArm':[('X',-6)],'LeftUpperArm':[('X',-5)],'LeftLowerArm':[('X',-5)],'UpperChest':[('X',-3)],'Head':[('X',-2)]})
acts.append(make('pistol_shoot',[(1,AIM),(3,REC),(10,AIM)],loop=False))
DOWN={'RightUpperArm':[('Y',-22),('X',-40),('Z',20)],'RightLowerArm':[('X',-60),('Z',20)],
      'LeftUpperArm':[('Y',22),('X',-30),('Z',-25)],'LeftLowerArm':[('X',-70),('Z',-30)],'Head':[('X',18)],'UpperChest':[('X',4)]}
POUCH=merge(DOWN,{'LeftUpperArm':[('Y',22),('X',15),('Z',0)],'LeftLowerArm':[('X',-35)]})
POUCH={k:v for k,v in POUCH.items()}
POUCH['LeftUpperArm']=[('Y',12),('X',10)]; POUCH['LeftLowerArm']=[('X',-30)]
acts.append(make('pistol_reload',[(1,AIM),(8,DOWN),(16,POUCH),(24,POUCH),(32,DOWN),(38,DOWN),(46,AIM)],loop=False))
for a in acts: print('ACTION',a.name)
arm.animation_data.action=None
bpy.ops.wm.save_as_mainfile(filepath=OUT+'CM_ArthurBell_v01.blend')
