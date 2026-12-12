import bpy, os
OUT='/home/user/rig/out/'; E=OUT+'export/'; os.makedirs(E,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=OUT+'CM_ArthurBell_v01.blend')
arm=bpy.data.objects['CM_Skeleton_Human']; me=bpy.data.objects['CM_ArthurBell_Body']
names=['idle','walk','run','pistol_aim','pistol_shoot','pistol_reload']
for pb in arm.pose.bones: pb.rotation_quaternion=(1,0,0,0); pb.location=(0,0,0)
arm.animation_data.action=None
def sel(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
sel([arm,me])
bpy.ops.export_scene.gltf(filepath=E+'crew_arthur_bell.glb',export_format='GLB',use_selection=True,export_animations=False,export_yup=True,export_skins=True)
for n in names:
    arm.animation_data.action=bpy.data.actions[n]
    sel([arm])
    bpy.ops.export_scene.gltf(filepath=E+f'anim_human_{n}.glb',export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='ACTIVE_ACTIONS',export_yup=True,export_skins=True)
arm.animation_data.action=None
# preview: all actions
for n in names:
    tr=arm.animation_data.nla_tracks.new(); tr.name=n; tr.strips.new(n,1,bpy.data.actions[n]); tr.mute=False
sel([arm,me])
bpy.ops.export_scene.gltf(filepath=E+'crew_arthur_bell_preview_anims.glb',export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_yup=True)
for f in sorted(os.listdir(E)): print(f, os.path.getsize(E+f))
