from pathlib import Path
import numpy as np,zlib,struct
N=1024
rng=np.random.default_rng(13545)
def noise(w,h):
    rnd=rng.standard_normal((h,w)).astype('f')
    u=np.arange(N)*w/N
    v=np.arange(N)*h/N
    a=u.astype(int);b=v.astype(int)
    s=(u-a).astype('f');t=(v-b).astype('f')[:,None]
    s=s*s*(3.-2.*s);t=t*t*(3.-2.*t)
    tmp=rnd[:,a]*(1.-s)+rnd[:,(a+1)%w]*s
    return tmp[b]*(1-t)+tmp[(b+1)%h]*t
def fbm(x,y):
    return sum(noise(min(x*2**i,N),min(y*2**i,N))*0.67**i for i in range(8))
fields=[fbm(5,5),fbm(32,3),fbm(120,142)*.65+noise(N,N)*.55]
rgb=np.clip(np.stack(fields,axis=2)*41+128,0,255).astype('uint8')
def chunk(t,s):return struct.pack(">I",len(s))+t+s+struct.pack(">I",zlib.crc32(t+s))
out=Path(__file__).resolve().parents[1]/'assets'/'borough'/'Variation.png'
out.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack(">IIBBBBB",N,N,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(b'\0'+row.tobytes() for row in rgb)))+chunk(b'IEND',b''))