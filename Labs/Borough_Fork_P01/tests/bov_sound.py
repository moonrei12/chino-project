"""Original seamless game audio. Deterministic, no recordings required."""
from pathlib import Path
import random, wave, math, array
from math import exp,sin,cos,pi,sqrt,tanh
dst=Path(__file__).resolve().parents[1]/'assets'/'motion'
rng=random.Random(301147)
rate=32000
T=pi*2
def low(data,f):
    k=1-exp(-T*f/rate)
    x=0
    result=[]
    for v in data:
        x+=k*(v-x)
        result.append(x)
    return result
def noise(n,lo,hi):
    s=[rng.gauss(0.,1.) for i in range(n)]
    s=low(low(s,hi),hi)
    s=[u-v for u,v in zip(s,low(low(s,lo),lo))]
    rms=sqrt(sum(v*v for v in s)/n)
    return [u/rms for u in s]
def save(name,data,rms,loop=False):
    if loop:
        cross=int(.31*rate)
        for i in range(cross):
            w=.5-.5*cos(pi*i/cross)
            data[i]=data[-cross+i]*(1.-w)+w*data[i]
        data=data[:-cross]
    gain=rms/sqrt(sum(s*s for s in data)/len(data))
    pcm=array.array('h',(int(31500*tanh(v*gain)) for v in data))
    with wave.open(str(dst/('bov_'+name+'.wav')),'wb') as w:
        w.setparams((1,2,rate,0,'NONE','none'))
        w.writeframes(pcm.tobytes())
# Coherent uneven pulse trains excite short damped resonances. Keep the
# broadband bed well below the resonances, especially in the cruising loop.
n=int(6.31*rate)
def resonator(x,f,decay):
    r=exp(-1/(rate*decay))
    k=2*r*cos(T*f/rate)
    k2=r*r
    a=b=0.
    buf=[]
    for v in x:
        b,a=a,k*a-k2*b+v
        buf.append(a)
    norm=sqrt(sum(v*v for v in buf)/len(buf)) or 1.
    return [v/norm for v in buf]
for loaded in [False,True]:
    pulse=[0.]*n
    t=0.
    j=0
    while t<6.31:
        idx=int(t*rate)
        strength=[1.,.44,.61,.75,.43,.56,.83,.39,.68,.57,.38,.51][j%12]*rng.uniform(.82,1.2)
        for k in range(min(112,n-idx)):
            pulse[idx+k]+=strength*(1-exp(-k*.58))*exp(-k*.065)
        t+=(1./(112 if loaded else 68))*(1+.012*sin(t*9)+.008*sin(t*19)+rng.uniform(-.036,.036)+(.054 if j%2 else -.054))
        j+=1
    pulse=[a-b for a,b in zip(pulse,low(pulse,30))]
    mix=[0.]*n
    for f,decay,weight in [(56,.018,.41),(86,.012,.32),(121,.012,.41),(195,.009,.28),(258,.006,.25),(361,.006,.21),(491,.005,.14),(745,.0035,.097),(1100,.003,.055)]:
        band=resonator(pulse,f,decay)
        for i,v in enumerate(band):mix[i]+=v*weight
    lowbed=noise(n,36,145)
    air=noise(n,150,800)
    rasp=noise(n,710,2800)
    env=low([abs(v) for v in pulse],180)
    buf=[]
    for i,v in enumerate(mix):
        t=i/rate
        whine=sin(T*(t*(431 if loaded else 243)+.18*sin(8*t)+.03*sin(t*93)))
        body=.78*v+.155*lowbed[i]+(.075+.28*env[i])*air[i]
        buf.append(tanh(body)+(.022+.07*env[i])*rasp[i]+(.046 if loaded else .016)*whine)
    save('pull' if loaded else 'idle',buf,.256 if loaded else .223,True)
lo=noise(n,47,145)
mid=noise(n,180,470)
hi=noise(n,800,2150)
save('roll',[.71*a+.29*b+.08*c+.18*sin(1720*i/rate) for i,(a,b,c) in enumerate(zip(lo,mid,hi))],.186,True)
for side in range(2):
    for j in range(5):
        samples=int(rate*.18)
        a=noise(samples,145,1020)
        b=noise(samples,900,5300)
        gap=rng.uniform(.001,.014)
        ring=[(f*rng.uniform(.91,1.1),gain,rng.uniform(34,74)) for f,gain in [(225,.38),(415,.25),(790,.19),(1610,.11),(2990,.09),(4250,.044)]]
        buf=[]
        for i in range(samples):
            t=max(0.,i/rate-gap)
            hit=exp(-153*t)+(.28*exp(-120*(t-.023)) if t>.023 else 0.)
            metal=sum(v*sin(T*f*t)*exp(-decay*t) for f,v,decay in ring)
            buf.append((1-exp(-1150*t))*(metal+(a[i]*.44+b[i]*.32)*hit)*min(1.,(samples-i)/270.))
        save('step_%d_%d'%(side,j),buf,[.042,.053,.029,.052,.035][j])
    for j in range(4):
        duration=rng.uniform(.074,.17)
        samples=int(rate*duration)
        b=noise(samples,1100,4400)
        bend=noise(samples,37,115)
        buf=[]
        f0=rng.uniform(1400,2100)
        phase=0.
        for i in range(samples):
            t=i/rate
            u=t/duration
            phase+=T*f0*(1.+.07*sin(4*u)+.02*sin(t*86)+.021*bend[i])/rate
            ring=.39*sin(phase)+.18*sin(phase*1.47)+.1*sin(phase*2.32)
            env=(sin(pi*u)**1.9)*(.64+.24*cos(111*t)+.11*sin(248*t))
            buf.append(env*(ring+.24*b[i]))
        save('rub_%d_%d'%(side,j),buf,.057)
# Short stereo game accents with a shared room, separate from the main boom.
for j in range(4):
    count=int(rate*.46)
    hiss=noise(count,1300,8800)
    body=noise(count,190,1450)
    low_end=noise(count,80,240)
    pcm=array.array('h')
    src=[]
    for i in range(count):
        t=i/rate
        tone=sin(T*((115+4*j)*t+1.38*(1-exp(-68*t))))
        snap=(hiss[i]*.7+body[i]*.46)*exp(-t*172)
        mid=(.42*body[i]+.21*low_end[i]+.3*tone)*exp(-t*27)
        clack=.25*sin(T*1090*t)*exp(-abs(t-.027)*170)
        src.append((snap+mid+clack)*(1-exp(-t*4800)))
        for channel in range(2):
            x=src[i]
            for ms,amp in [(19+channel*3,.18),(71-channel*9,.114),(116+channel*11,.073),(179-channel*18,.039)]:
                delay=int(rate*ms/1000)
                if i>delay:x+=amp*src[i-delay]
            x+=.074*body[i]*min(1.,t*90)*exp(-12*t)
            pcm.append(int(30500*tanh(x*1.95)*min(1.,(count-i)/960)))
    with wave.open(str(dst/('aux_accent_%d.wav'%j)),'wb') as w:
        w.setparams((2,2,rate,0,'NONE','none'))
        w.writeframes(pcm.tobytes())
