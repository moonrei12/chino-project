from pathlib import Path
import csv,math,statistics
qa=Path(__file__).resolve().parent
for mode in [0,1]:
    files=sorted(qa.glob('p23_cross_?_'+str(mode)+'.csv'))
    assert len(files)==4
    samples=[]
    for file in files:
        with file.open() as f:samples+=list(csv.DictReader(f))
    wall=sorted([float(r['wall_ms']) for r in samples],reverse=True)
    print(len(samples),round(1000/statistics.mean(wall),2),round(1000/statistics.mean(wall[:math.ceil(len(wall)/100)]),2),*[round(statistics.mean(float(r[k]) for r in samples),3) for k in ['render_cpu_ms','render_gpu_ms','physics_ms','draw_calls']])
