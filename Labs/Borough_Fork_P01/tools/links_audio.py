# Procedural chain and buckle recordings. No external samples.
import math, struct, random, wave
from pathlib import Path
SR=32000
out=Path('assets/motion')
def save(name,samples,pan):
    a=math.sqrt((1-pan)*.5)
    b=math.sqrt((1+pan)*.5)
    pcm=[round(29200*math.tanh(s)) for s in samples]
    print(name, 'peak',max(abs(i) for i in pcm),'rms', round(math.sqrt(sum(i*i for i in pcm)/len(pcm))))
    with wave.open(str(out/(name+'.wav')),'wb') as w:
        w.setparams((2,2,SR,0,'NONE',''))
        w.writeframes(b''.join(struct.pack('<hh',int(a*v),int(b*v)) for v in pcm))
def ring(buf, at, gain, modes, noise_time):
    lo=hi=0
    tones=[(math.tau*f*rng.uniform(.957,1.045),g,d) for f,g,d in modes]
    for j in range(int(SR*.16)):
        t=j/SR
        z=rng.uniform(-1,1)
        lo+=.12*(z-lo)
        hi+=.55*(z-hi)
        v=(hi-lo)*.72*math.exp(-t/noise_time)
        v+=sum(a*math.sin(t*f)*math.exp(-t/d) for f,a,d in tones)
        pos=int(at*SR)+j
        if pos>=len(buf) and len(buf)<SR: break
        buf[pos%len(buf)]+=gain*v*min(1,j/9)*min(1,(.16-t)*120)
steel=[(118,.56,.033),(249,.25,.02),(463,.28,.032),(806,.23,.019),(1285,.17,.017),(2310,.09,.02)]
links=[(327,.29,.025),(754,.22,.018),(1429,.18,.032),(2640,.085,.019)]
for side in range(2):
    rng=random.Random(106+side)
    s=[0.]*(SR*5)
    for j in range(75):
        t=(j+.35*side+rng.uniform(.02,.09))/15
        g=(1 if j%5 else 1.45)*rng.uniform(.55,.92)
        ring(s,t,g,steel,.01)
        ring(s,t+rng.uniform(.012,.035),g*.7,links,.016)
    save('links_'+str(side),s,(2*side-1)*.53)
for heavy in [False,True]:
    s=[0.]*int(SR*(.91 if heavy else .61))
    for k in range(3 if heavy else 2):
        start=.011+k*.24
        ring(s,start,1.25,[(56,1,.052),(93,.53,.061),(159,.36,.041)],.051)
        for j in range(13):
            ring(s,start+rng.random()*.155,rng.uniform(.28,.59),steel if j%2 else links,.022)
        for j in range(17):
            ring(s,start+.066+rng.random()*.13,.19,[(rng.uniform(1800,3800),.76,.029),(4410,.33,.022)],.003)
    save('fold_bus' if heavy else 'fold_car',s,0)
