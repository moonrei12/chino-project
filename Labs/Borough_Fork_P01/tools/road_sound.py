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
def mix(x,at,y):
    j=(np.arange(len(y))+int(at*sr))%len(x)
    x[j]+=y
def ease(t):
    return np.minimum(1,np.minimum(t,t[-1]-t)*450)
n=sr*8
t=np.arange(n)/sr
# Uneven groups of exhaust pulses with slow drift and broadband casing resonance.
for load,name in enumerate(['tour_idle','tour_load']):
    cycles=414+load*114
    phi=tau*(t*cycles/8+.094*band(n,.34,1.4)+.013*band(n,2,13))
    x=.31*np.sin(phi)+.12*np.sin(phi*.5)
    for i,a in enumerate([.24,.24,.16,.34,.09,.085,.04,.06,.04,.035,.020,.027,.024,.018,.018,.023],2):
        x+=a*(1+.23*band(n,.6,9))*np.sin(phi*i+rng.uniform(0,tau)+.16*band(n,.4,4))
    env=(.66+.32*np.sin(phi*2+.4)+.18*np.sin(phi*5)+.13*band(n,2,18))
    x+=.18*band(n,46,122)+.20*band(n,160,435)+env*(.20*band(n,415,990)+(.091+.064*load)*band(n,1010,3510)+.045*band(n,3400,5800))
    save(name,x,.253)
x=.44*band(n,36,91)+.30*band(n,109,265)+.17*band(n,540,1090)+.067*band(n,1300,4200)
save('road_grit',x*(1+.11*band(n,.8,9)),.22)
for s in range(2):
    pan=(2*s-1)*.51
    x=np.zeros(n)
    for i in range(158):
        track=(i+.44*s+rng.uniform(-.055,.055))*8/158
        u=np.arange(3800)/sr
        step=np.zeros_like(u)
        for f,a,d in [(151,.46,.034),(243,.43,.022),(389,.32,.032),(726,.23,.015),(1153,.11,.018),(2577,.079,.012),(4403,.083,.023)]:
            step+=a*np.sin(tau*f*rng.uniform(.955,1.045)*u)*np.exp(-u/d)
        step+=np.exp(-u/.013)*band(len(u),400,5600)*.66
        step*=ease(u)*rng.uniform(.54,1.2)
        mix(x,track,step)
        mix(x,track+rng.uniform(.009,.032),step*rng.uniform(.17,.53))
    save('track_roll'+str(s),x,.173,pan)
    # Each rub has two or three catches, irregular pitch bends and inharmonic partials.
    x=np.zeros(sr*(12+s))
    tm=.06
    while tm<len(x)/sr:
        f0=rng.uniform(1240,1870)
        for j in range(rng.integers(2,5)):
            dur=rng.uniform(.043,.153)
            n1=int(sr*dur)
            u=np.arange(n1)/sr
            v=u/dur
            env=np.sin(np.pi*v)**.78*(.74+.23*np.sin(tau*(rng.uniform(23,47)*u+.10*np.sin(134*u)))+.11*band(n1,38,146))
            freq=f0*(1+.07*np.sin(v*4+j)+.06*v+.017*band(n1,7,40)+.009*band(n1,70,210))
            phase=tau*np.cumsum(freq)/sr
            y=.25*np.sin(phase)+.18*np.sin(phase*1.93)+.125*np.sin(phase*2.78)+.12*np.sin(phase*.51)
            y+=.115*band(n1,1020,2820)+.23*band(n1,3650,4720)+.075*band(n1,4480,6200)
            mix(x,tm,y*env*rng.uniform(.67,1.14))
            tm+=dur*rng.uniform(.80,1.33)
            f0*=rng.uniform(.92,1.12)
        tm+=rng.uniform(.23,1.)
    save('track_rub'+str(s),x,.126,pan)
