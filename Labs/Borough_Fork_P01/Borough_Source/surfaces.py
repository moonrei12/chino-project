"""Borough apex / periodic masonry, roof and section-profile maps. No photo inputs."""
from pathlib import Path
import numpy as np, zlib, struct
out=Path(__file__).resolve().parents[1]/"assets"/"borough"
rng=np.random.default_rng(3352)
def png(path,arr):
    a=np.clip(arr+.5,0,255).astype('uint8')
    def chunk(t,s):
        return struct.pack(">I",len(s))+t+s+struct.pack(">I",zlib.crc32(t+s))
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack(">IIBBBBB",N,N,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(b'\0'+r.tobytes() for r in a),4))+chunk(b'IEND',b''))
def field(w,h):
    a=rng.normal(size=(h,w)).astype('f')
    x=np.arange(N)*w/N
    y=np.arange(N)*h/N
    u=x.astype(int)
    v=y.astype(int)
    x=(x-u).astype('f')
    y=(y-v).astype('f')[:,None]
    a=a[:,u]*(1-x)+a[:,(u+1)%w]*x
    return a[v]*(1-y)+a[(v+1)%h]*y
def randtile(i,j,w,h):
    return rng.normal(size=(h,w)).astype('f')[j.astype(int)%h,i.astype(int)%w]
def sat(t):return np.clip(t,0.,1.)
def bake(name,n):
    global N
    N=n
    y,x=np.indices((N,N),dtype='f')/N
    g=field(N,N)
    fleck=field(N//3,N//3)
    stain=field(11,8)*.65+field(41,42)*.45+field(190,160)*.26
    rain=field(110,6)*.44+field(32,3)*.52
    if name in ('Stock','Slate'):
        brick=name=='Stock'
        w,h=(13,32) if brick else (12,16)
        v=y*h+.017*fleck+.02*stain if brick else y*h+.004*fleck
        j=np.floor(v)
        u=x*w+.5*(j%2)+(.012*fleck+.028*stain if brick else .02*rain)
        i=np.floor(u)
        shade=randtile(i,j,w,h)
        t=randtile(i+57,j+9,w,h)
        dx=abs((u%1)-.5)
        dy=abs((v%1)-.5)
        if brick:
            mask=sat((.487-dx)*60)*sat((.456-dy)*23)
            c=np.stack([152+13*t,114+7*t,73+5*t],axis=2)
            c+=(shade*19+stain*14+fleck*11+g*8+rain*5)[:,:,None]
            c=c*mask[:,:,None]+(1-mask[:,:,None])*np.stack([174+g*11,156+g*11,130+g*11],2)
            height=mask*(2.4+.32*shade+.25*stain+.135*fleck)+.056*g
            rough=.86+.046*fleck
            occl=.79+.21*mask
        else:
            f=v%1
            mask=sat((.495-dx)*95)*sat((.491-dy)*90)
            base=shade*10+fleck*3.5+stain*8+rain*4+g*4+f*12+10*sat((f-.926)*25)
            c=(np.stack([65+3*t,64+2*t,68+t],2)+base[:,:,None])*(.47+.53*mask[:,:,None])
            height=mask*(1.6+2.*f+.16*shade)+.07*fleck+.03*g
            rough=.58+.09*shade+.03*rain
            occl=.58+.42*mask
    else:
        # The vertical profile is sampled across the last eighth of the trim sheet.
        t=sat((y-.875)*8)
        shape=np.interp(t,[0,.04,.09,.16,.22,.30,.36,.45,.55,.61,.67,.73,.78,.88,.94,1.],[0,4,4,2,2,0,2,4,7,7,6,2,2,5,5,0]).astype('f')
        joints=sat((abs((x*4)%1-.5)-.493)*220)
        base=stain*9+rain*7+g*5+fleck*4-joints*24
        c=np.stack([208+base,190+base,162+base],2)
        height=shape+.06*fleck+.03*g-.8*joints
        rough=.77+.04*fleck+.02*stain
        occl=1.-.21*joints-.15*sat((3-shape)*.5)*(y>.875)
    png(out/(name+'.png'),c)
    a,b=np.gradient(height)
    norm=np.stack([-b,a,np.ones_like(a)],2)
    norm/=np.linalg.norm(norm,axis=2)[:,:,None]
    png(out/(name+'_n.png'),127.5*(1+norm))
    png(out/(name+'_orm.png'),255*np.stack([occl,rough,np.zeros_like(a)],2))
    print(name,n)
for k,n in [('Stock',1024),('Slate',1024),('Portland',2048)]:bake(k,n)
