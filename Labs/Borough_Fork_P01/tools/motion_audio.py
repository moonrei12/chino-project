# Build three continuous loop beds with a short equal-power overlap.
import math, wave,random,struct
from pathlib import Path
d=Path('assets/motion')
d.mkdir(exist_ok=True)
sr=24000
for layer in ('motor','rolling','strain'):
 rng=random.Random(906)
 samples=[]
 tau=math.tau
 lo=mid=prev=0.0
 phase=0.0
 for i in range(sr*5):
  t=i/sr
  a=rng.uniform(-1,1)
  lo+=.028*(a-lo)
  mid+=.24*(a-mid)
  if layer=='motor':
   phase+=tau*26.5/sr*(1+.012*math.sin(4*t)+lo*.026)
   pulse=(.5+.5*math.cos(phase))**4
   v=sum(math.sin(phase*(k+1)+k*k*.88)*gain for k,gain in enumerate([.06,.25,.15,.14,.10,.068,.035,.014,.05,.029,.022,.013]))
   v=v*(.87+.17*math.sin(phase*.5)+.1*lo)+lo*(.44+pulse*1.4)+mid*.1
  elif layer=='strain':
   phase+=tau*36.0/sr*(1+.022*lo+.013*math.sin(3.4*t))
   rumble=.26*math.sin(phase*2)+.18*math.sin(phase*3.5)+.125*math.sin(phase*5)
   impulse=(.5+.5*math.sin(phase))**7
   v=rumble*(.78+.12*math.sin(phase*.25))+impulse*(1.4*lo+.46*mid+.14*math.sin(phase*10))+lo*.41
  else:
   step=(t*14.3)%1.0
   hit=math.exp(-step*9)*(1+.3*math.cos(43*t))
   v=hit*(.29*math.sin(80*step)+.10*math.sin(357*step)+.08*math.sin(773*step)+mid*.9)+lo*1.05+.12*(mid-prev)
  prev=mid
  samples.append(math.tanh(v*1.32))
 for i in range(sr):
  f=i/sr*math.pi/2
  samples[i]=samples[4*sr+i]*math.cos(f)+samples[i]*math.sin(f)
 samples=samples[:4*sr]
 with wave.open(str(d/(layer+'.wav')),'wb') as w:
  w.setparams((1,2,sr,0,'NONE',''))
  w.writeframes(b''.join(struct.pack('<h',int(v*26000)) for v in samples))
