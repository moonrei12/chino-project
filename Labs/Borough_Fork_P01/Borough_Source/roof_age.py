"""Local XZ roof stains. R grime, G old mineral runoff, B detritus, A contact occlusion."""
import numpy as np, struct,zlib
from pathlib import Path
rng=np.random.default_rng(9971)
W,H=1664,1344
v,u=np.indices((H,W),dtype=np.float32)
x=(u+.5)/64.-13.
z=(v+.5)/64.-2.5
def sat(a):return np.clip(a,0.,1.)
def noise(a,b=None):
    if b is None:a,b=x*a,z*a
    n=rng.random((293,293),dtype='f')
    i=np.floor(a).astype('i');j=np.floor(b).astype('i')
    q=a-i;r=b-j
    q=q*q*(3.-2.*q);r=r*r*(3.-2.*r)
    return ((1-r)*((1-q)*n[j%293,i%293]+q*n[j%293,(i+1)%293])+r*((1-q)*n[(j+1)%293,i%293]+q*n[(j+1)%293,(i+1)%293])-.5).astype('f')
s=np.abs(x)*.5+z*.8660254
d=np.where(s>0.,np.abs(x)*.8660254-z*.5,np.hypot(x,z))-2.12
s=np.where(s>0.,s,2.12*np.arctan2(np.abs(x),-z)-2.22)
big=noise(.72)+.55*noise(1.6)
small=noise(6.)+.64*noise(16.)+.53*noise(31.)
grain=rng.random(x.shape,dtype='f')-.5
q=np.sign(x)*(s+2.22)+.041*noise(2.)+.013*small
flow=noise(q*5,d*.63)+.81*noise(q*14,d*.88)+.57*noise(q*33,d*1.87)
occ=np.zeros_like(x)
trap=np.exp(-np.abs(d+.02)*7.)+.65*np.exp(-np.abs(d+1.95)*4.)
soot=np.zeros_like(x)
stain=np.zeros_like(x)
def near(r,k=1.):
    np.maximum(occ,k*np.exp(-np.maximum(0,r)*10.),out=occ)
    np.maximum(trap,k*np.exp(-np.maximum(0,r)*3.3),out=trap)
for side,locs in [(1,[4.04,11.9,18.25]),(-1,[3.98,10.62,15.46])]:
    side_s=np.where(x*side>0,s,-90)
    for i in range(7 if side>0 else 5):
        dx=np.abs(side_s-2.45-i*2.575)
        near(np.maximum(dx-.64,np.maximum(d+.17,-1.89-d)),.9)
        stain+=np.exp(-np.abs(dx-.66)*10.)*sat((d+1.8)*2)
    for loc in locs:
        dx=side_s-loc
        near(np.maximum(abs(dx)-.63,abs(d+1.96)-.36))
        soot+=np.exp(-((dx-.33*(d+2.))**2*1.3+(d+1.98)**2*.82))
        stain+=np.exp(-np.abs(np.abs(dx)-.61)*6.)*sat((d+2.)*4.)
for i in range(6):
    near(np.maximum(abs(x-(i-2.5)*2.32)-.94,abs(z-11.67)-1.39))
slope=sat((d+2.10)*7.)
runoff=sat(.28+.54*flow+.21*big+.26*small+.24*grain+.41*stain)
grime=sat(.13+.42*big+.19*small+.59*soot+.39*trap+.35*stain+slope*.6*sat(-flow-.06))
lime=sat((.11+.52*slope+.6*stain)*runoff**1.65+.28*sat(.75*small+grain+big-.64))
dust=sat((trap+.14+.21*big)*(.55+.92*small+.68*grain+.61*big)+.22*sat(grain+small-.3))
data=np.stack([grime,lime,dust,sat(occ)],2)
out=Path(__file__).resolve().parents[1]/'assets'/'borough'/'RoofAge.png'
def chunk(t,s):return struct.pack(">I",len(s))+t+s+struct.pack(">I",zlib.crc32(t+s))
out.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack(">IIBBBBB",W,H,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(b'\0'+row.tobytes() for row in (data*255).astype('uint8'))))+chunk(b'IEND',b''))
print('roof mask',out.stat().st_size)