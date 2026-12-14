"""Offline seamless fracture field. R mineral value, G open seams, BA normal XZ."""
from pathlib import Path
import numpy as np,struct,zlib
rng=np.random.default_rng(7994)
N=1024
def grid(n):return rng.random((n,n),dtype=np.float32)
z,x=np.indices((N,N),dtype='f')/N
def smooth(n):
 a=grid(n)
 u=x*n;v=z*n
 i=u.astype(int);j=v.astype(int)
 f=u-i;h=v-j
 f=f*f*(3-2*f);h=h*h*(3-2*h)
 return ((1-h)*((1-f)*a[j,i]+f*a[j,(i+1)%n])+h*((1-f)*a[(j+1)%n,i]+f*a[(j+1)%n,(i+1)%n])).astype('f')-.5
def cell(n,t):
 u=x*n+t*(smooth(n*3)*.18+smooth(n*9)*.083+smooth(min(N,n*24))*.045)
 v=z*n+t*(smooth(n*3)*.18+smooth(n*9)*.083+smooth(min(N,n*24))*.045)
 i=np.floor(u).astype('i');j=np.floor(v).astype('i')
 a,b,c=grid(n),grid(n),grid(n)
 d=np.full_like(x,9);e=d.copy();v0=x.copy()
 for dx in (-1,0,1):
  for dz in (-1,0,1):
   ix=(i+dx)%n;iz=(j+dz)%n
   q=(u-i-dx-.1-a[iz,ix]*.8)**2+(v-j-dz-.1-b[iz,ix]*.8)**2
   v0=np.where(q<d,c[iz,ix],v0)
   e=np.minimum(e,np.maximum(d,q))
   d=np.minimum(d,q)
 gap=np.sqrt(e)-np.sqrt(d)
 return gap,v0
gap,v=cell(8,1.)
joint=np.clip(1.-gap*8,0,1)**.62
joint*=np.clip(.99+smooth(6)*1.55+smooth(17)*.6,.06,1)
a,b=cell(34,.67)
f,k=cell(83,.34)
grain=grid(N)-.5
face=np.clip(a*5,0,1)
shard=np.clip(f*4.8,0,1)
tone=np.clip(.09+.43*b*face+.19*face+.22*shard*k+.135*shard+.25*grain+.13*smooth(170)+.13*(v-.5),0,1)
h=2*face*(.35+b)+.86*k*shard+.56*grain+.6*shard+.4*smooth(260)-2.9*joint
nx=np.roll(h,1,1)-np.roll(h,-1,1)
ny=np.roll(h,1,0)-np.roll(h,-1,0)
l=.5/np.sqrt(1.3+nx*nx+ny*ny)
data=np.stack((tone,joint,.5+nx*l,.5+ny*l),2)
out=Path(__file__).resolve().parents[1]/'assets'/'borough'/'Fracture.png'
def chunk(t,s):return struct.pack(">I",len(s))+t+s+struct.pack(">I",zlib.crc32(t+s))
out.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack(">IIBBBBB",N,N,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(b'\0'+row.tobytes() for row in (data*255).astype('uint8'))))+chunk(b'IEND',b''))
print('packed map',out.stat().st_size)
