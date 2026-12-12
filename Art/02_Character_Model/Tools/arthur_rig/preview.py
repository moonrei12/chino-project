import bpy, sys, math
from PIL import Image, ImageDraw
OUT='/home/user/rig/out/'
bpy.ops.wm.open_mainfile(filepath=OUT+'CM_ArthurBell_v01.blend')
arm=bpy.data.objects['CM_Skeleton_Human']; me=bpy.data.objects['CM_ArthurBell_Body']
tex=Image.open(OUT+'tex/T_ArthurBell_Body_BaseColor.png').convert('RGB'); TW,TH=tex.size
uvl=me.data.uv_layers.active.data
fcol=[]
for p in me.data.polygons:
    u=sum(uvl[i].uv.x for i in p.loop_indices)/len(p.loop_indices); v=sum(uvl[i].uv.y for i in p.loop_indices)/len(p.loop_indices)
    fcol.append(tex.getpixel((min(TW-1,max(0,int(u*TW))),min(TH-1,max(0,int((1-v)*TH))))))
faces=[list(p.vertices) for p in me.data.polygons]
def verts():
    dg=bpy.context.evaluated_depsgraph_get(); e=me.evaluated_get(dg); m=e.to_mesh()
    V=[v.co.copy() for v in m.vertices]; e.to_mesh_clear(); return V
S=260
def draw(V,mode):
    im=Image.new('RGB',(S,S),(170,170,175)); dr=ImageDraw.Draw(im); k=S/2.0
    if mode=='front': P=lambda p:(S/2+p.x*k,S*0.96-p.z*k); dep=lambda p:-p.y
    elif mode=='side': P=lambda p:(S/2+p.y*k*-1,S*0.96-p.z*k); dep=lambda p:p.x  # facing left
    else: P=lambda p:(S/2+p.x*k*1.6,S/2+p.y*k*1.6); dep=lambda p:p.z
    order=sorted(range(len(faces)),key=lambda i:sum(dep(V[j]) for j in faces[i]))
    for i in order:
        f=faces[i]; a,b,c=V[f[0]],V[f[1]],V[f[2]]
        n=(b-a).cross(c-a); 
        if n.length==0: continue
        n.normalize(); L=abs(n.dot((0.3,-0.8,0.5)))*0.6+0.45
        col=tuple(min(255,int(x*L)) for x in fcol[i])
        dr.polygon([P(V[j]) for j in f],fill=col)
    return im
rows=[('rest',[None]),('idle',[1,31]),('walk',[1,9,17,25]),('run',[1,6,11,16]),('pistol_aim',[1]),('pistol_shoot',[3]),('pistol_reload',[8,16,32])]
cells=[]
for name,frs in rows:
    for f in frs:
        if name=='rest': arm.animation_data.action=None; [setattr(pb,'rotation_quaternion',(1,0,0,0)) for pb in arm.pose.bones]
        else: arm.animation_data.action=bpy.data.actions[name]; bpy.context.scene.frame_set(f)
        V=verts(); cells.append((f'{name} {f or ""}',[draw(V,m) for m in ('front','side','top')]))
W=S*3; out=Image.new('RGB',(W*3,S*math.ceil(len(cells)/3)),(255,255,255)); dr=ImageDraw.Draw(out)
for i,(lab,ims) in enumerate(cells):
    x=(i%3)*W; y=(i//3)*S
    for j,im in enumerate(ims): out.paste(im,(x+j*S,y))
    dr.text((x+5,y+5),lab,fill=(0,0,0))
out.save(OUT+'anim_preview.png'); print('ok',out.size)
