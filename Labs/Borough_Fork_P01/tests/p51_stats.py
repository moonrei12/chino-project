import csv,statistics as s,math,glob
from pathlib import Path
import os
os.chdir(Path(__file__).resolve().parents[1])
for k in "probe prime staged debris full a1 b1".split():
 def rows(suf):return list(csv.DictReader(open('_qa/p51_'+k+'.'+suf)))
 try:t=rows('timing'); c=rows('counts')
 except FileNotFoundError:continue
 if len(t)!=len(c) or len(t)<2:raise RuntimeError("Incomplete capture "+k)
 # The first delta starts before begin() and includes saving the initial PNG.
 if k in ("a1","b1"):t,c=t[1:],c[1:]
 def x(i,j):return int(float(c[i][j]))
 def ms(i):return (int(t[i]['time_us'])-int(t[0]['time_us']))/1e6
 w=[float(v['wall']) for v in t]
 top=sorted(w,reverse=True)
 print(k,len(w), 'fps,low,max,p99,n>16.67,gpu,cpu,focus',round(1000/s.mean(w),2),round(1000/s.mean(top[:math.ceil(len(w)*.01)]),2),top[0],top[int(len(w)*.01)],sum(v>16.67 for v in w),*[round(s.mean(float(a[j]) for a in t),3) for j in ('gpu','cpu','focus')])
 print('draw,surf',[(x(0,j),x(-1,j)) for j in ['draw','surface']])
 for i in [max([i for i in range(1,len(t)) if 24.0<ms(i)<24.8],key=lambda i:x(i,'calls')-x(i-1,'calls'))]:
  print(i,round(ms(i),3),*[round(float(t[i][j]),2) for j in ['wall','physics_span','draw_span','gpu']],round(float(t[min(i+2,len(t)-1)]['cpu']),2),[x(i,j)-x(i-1,j) for j in ['surface','draw','special','node','calls']])
