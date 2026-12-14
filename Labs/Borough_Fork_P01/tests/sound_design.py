"""Generate the original stereo vehicle sound cue. No third-party samples."""
import math,random,wave,struct
from pathlib import Path
from math import exp, sin, pi, tanh
hz=48000
n=int(3.15*hz)
rng=random.Random(4598)
def filt(data,f):
    k=1-exp(-2*pi*f/hz)
    s=0.
    out=[]
    for x in data:
        s+=k*(x-s)
        out.append(s)
    return out
def layer(lo,hi):
    src=[rng.gauss(0.,1.) for _ in range(n)]
    low=filt(src,lo)
    band=filt(filt([a-b for a,b in zip(src,low)],hi),hi)
    norm=math.sqrt(sum(x*x for x in band)/n)
    return [x/norm for x in band]
zipper=layer(1400,7700)
snap=layer(290,3300)
chest=layer(52,195)
air=layer(145,690)
base=layer(31,82)
direct=[]
for i in range(n):
    t=i/hz
    sub=sin(2*pi*(42*t+2.7*(1-exp(-29*t))))*.57+sin(2*pi*(74*t+.65*(1-exp(-46*t))))*.31
    front=(.54*zipper[i]*exp(-128*t)+.43*snap[i]*exp(-35*t))
    crack=front+.27*air[i]*exp(-11*t)+.49*chest[i]*exp(-9*t)
    body=(sub*exp(-9*t)+.32*base[i]*exp(-6*t))*(1-exp(-380*t))
    direct.append(tanh(1.25*(crack+body))*(1-exp(-2600*t)))
echo=filt(direct,1450)
sides=[]
for ch in range(2):
    tail=layer(65,340)
    whoosh=layer(320,1380)
    s=direct.copy()
    for start,level in [(.051,.21),(.092,.20),(.146,.154),(.202,.124),(.287,.127),(.361,.09),(.498,.064),(.635,.043),(.817,.035),(1.1,.014)]:
        shift=int(hz*(start+rng.uniform(-.013,.013)))
        for j in range(min(n-shift,hz)):
            s[j+shift]+=level*echo[j]
    for i in range(n):
        t=i/hz
        s[i]+=(1-exp(-17*t))*(.105*tail[i]*exp(-2.83*t)+.038*whoosh[i]*exp(-3.25*t)+.117*base[i]*exp(-2.58*t))
        s[i]+=.054*sin(2*pi*940*t)*exp(-15*t)+.029*sin(2*pi*1420.1*t)*exp(-9*t)
    low=filt(s,29)
    sides.append([tanh(1.43*(a-b))*min(1,(n-i)/6000) for i,(a,b) in enumerate(zip(s,low))])
peak=max(abs(x) for channel in sides for x in channel)
with wave.open(str(Path(__file__).resolve().parents[1]/'assets/motion/heavy_report.wav'),'wb') as f:
    f.setparams((2,2,hz,0,'NONE','none'))
    f.writeframes(b''.join(struct.pack('<hh',int(a*31000/peak),int(b*31000/peak)) for a,b in zip(*sides)))
