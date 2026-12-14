"""Independent numerical check of benchmark lane layout (not a Godot test)."""
from math import isclose
z=28.0
speed=10.0
dt=1/60
barriers=[13.5-i*1.10 for i in range(30)]
hit=set()
ticks=0
while z>-23.0 and ticks<600:
    nxt=z-speed*dt
    for i,b in enumerate(barriers):
        if nxt-2.975-0.395 <= b <= z+2.975+0.395:
            hit.add(i)
    assert isclose((z-nxt)/dt,speed,abs_tol=1e-8)
    z=nxt
    ticks+=1
assert len(hit)==30 and ticks<=600
from pathlib import Path
import math,json
cfg=json.loads((Path(__file__).resolve().parents[1]/"systems/southwark/southwark.json").read_text())
for x,_,yaw,kind in cfg['cars']:
    w,l={'bus':(2.53,10.6),'van':(2.12,5.54)}.get(kind,(1.91,4.57))
    extent=(w*abs(math.cos(yaw))+l*abs(math.sin(yaw)))/2
    assert abs(x)>1.825+extent,kind
print(f'Layout math: {len(hit)}/30, {ticks} ticks, {ticks/60:.2f}s; car clearance OK')
