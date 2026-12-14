"""Rebuild standalone procedural motion layers. No third party audio is embedded."""
import numpy as np, wave
from pathlib import Path
rng=np.random.default_rng(3364)
sr=32000
tau=2*np.pi
def band(n,lo,hi):
    f=np.fft.rfftfreq(n,1/sr)
    a=np.fft.rfft(rng.standard_normal(n))
    z=np.fft.irfft(a/(1+(f/hi)**6)/(1+(lo/(f+.01))**6),n)
    return z/max(np.std(z),.000001)
def save(key,x,rms,pan=0):
    x=x-x.mean()
    x=np.tanh(x*rms/x.std())
    if pan:x=np.stack([x*np.sqrt((1-pan)/2),x*np.sqrt((1+pan)/2)],1)
    x=np.round(x*30500).astype('<i2')
    with wave.open('assets/motion/'+key+'.wav','wb') as w:
        w.setparams((x.ndim,2,sr,0,'NONE',''))
        w.writeframes(x.tobytes())
    print(key,round(np.max(abs(x))/32768,3),np.round(x.astype('f').std()/32768,3))
# Independent synthesis. Reference bands only, no recording or sample input.
for side in range(2):
    pan=.56*(side*2-1)
    for v in range(5):
        n=int(sr*(.093+v*.006))
        t=np.arange(n)/sr
        s=np.zeros(n)
        for delay,g in [(0,1),(.012+rng.random()*.012,.38)]:
            u=np.maximum(t-delay,0)
            strike=np.minimum(u*1600,1)
            for f,a,decay in [(136,.75,38),(241,.83,44),(394,.65,49),(834,.52,32),(1264,.36,41),(2526,.26,54),(3185,.11,71)]:
                s+=g*strike*a*rng.uniform(.7,1.18)*np.exp(-u*decay)*np.sin(tau*f*rng.uniform(.96,1.04)*u)
            s+=g*strike*(band(n,480,3200)*.93*np.exp(-u*107)+band(n,100,620)*.6*np.exp(-u*62))
        save(f'step_{side}_{v}',s*np.minimum(1,(t[-1]-t)*400),.144,pan)
    for v in range(4):
        n=int(sr*rng.uniform(.18,.36))
        t=np.arange(n)/sr
        x=t/t[-1]
        s=np.zeros(n)
        for j in range(2+v%2):
            u=x-.04-j*.302
            env=np.sin(np.clip(u/(.33+rng.random()*.13),0,1)*np.pi)**1.35
            c=rng.choice([1255,1688,1730,1810])
            f=c*(1+.065*np.sin(tau*u*1.52)+.019*np.sin(2*np.pi*t*51)+.011*band(n,26,155))
            y=np.sin(tau*np.cumsum(f)/sr)+.41*np.sin(tau*np.cumsum(2890+.66*(f-c))/sr)
            grit=band(n,1150,4100)*.64+band(n,420,1420)*.55
            s+=env*(1+.16*band(n,35,81))*(.69*y+grit)
        save(f'squeak_{side}_{v}',s*np.minimum(1,(t[-1]-t)*200),.169,pan)
