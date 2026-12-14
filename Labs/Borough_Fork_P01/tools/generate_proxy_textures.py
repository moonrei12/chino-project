import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from pathlib import Path
p=Path(__file__).resolve().parents[1] / 'textures'; p.mkdir(exist_ok=True); n=512
rng=np.random.default_rng(182)
y,x=np.mgrid[:n,:n]
def noise(s):
    a=gaussian_filter(rng.normal(size=(n,n)),s,mode='wrap'); return a/(a.std()+1e-6)
def save(name, rgb, h, rough):
    rgb=np.broadcast_to(rgb,(n,n,3)).clip(0,255).astype('uint8'); Image.fromarray(rgb).save(p/(name+'_albedo.png'))
    gx=(np.roll(h,-1,1)-np.roll(h,1,1))*.65; gy=(np.roll(h,-1,0)-np.roll(h,1,0))*.65
    normals=np.stack([-gx,gy,np.ones_like(h)],-1); normals/=np.linalg.norm(normals,axis=-1,keepdims=True)
    Image.fromarray(((normals*.5+.5)*255).clip(0,255).astype('uint8')).save(p/(name+'_normal.png'))
    Image.fromarray(np.broadcast_to(rough,(n,n)).clip(0,255).astype('uint8')).save(p/(name+'_rough.png'))
a=noise(.6); b=noise(9); c=noise(32); h=a*.14+b*.045
save('asphalt',np.array([77,79,80])+ (a*8+b*5+c*6)[...,None],h,215+b*9)
# 8 rows, 4 columns, running bond; periodic mortar joints
row=y//64; bx=(x+(row%2)*64)%128; by=y%64
edge=np.minimum.reduce([bx,127-bx,by,63-by]); brick=np.clip((edge-1)/4,0,1)
cell=(x+(row%2)*64)//128%4; vals=rng.normal(size=(8,4)); shade=vals[row,cell]*8+noise(2)*5+noise(14)*4
rgb=np.array([153,139,124])*(1-brick[...,None])+(np.array([117,75,58])+shade[...,None])*brick[...,None]
save('brick',rgb,brick*.8+noise(1)*.07,220+shade*.3)
edge=np.minimum.reduce([x%128,127-x%128,y%128,127-y%128]); tile=np.clip(edge/4,0,1); vals=rng.normal(size=(4,4)); shade=vals[y//128,x//128]*8+noise(1)*4+noise(18)*4
rgb=np.array([83,83,78])*(1-tile[...,None])+(np.array([133,132,123])+shade[...,None])*tile[...,None]
save('paving',rgb,tile*.48+noise(1)*.06,221+shade*.25)
