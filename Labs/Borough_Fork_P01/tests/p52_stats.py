from pathlib import Path
import csv, math, statistics as st

root=Path(__file__).resolve().parents[1] / "_qa"

def read(name,suffix):
    with (root / ("p52_"+name+"."+suffix)).open() as f:
        return list(csv.DictReader(f))

def summarize(tag, data):
    w=sorted([float(row["wall"]) for row in data],reverse=True)
    print(tag,len(w),"fps,low,maximum,p99,>16.67,gpu,cpu,focus", round(1000/st.mean(w),2),
          round(1000/st.mean(w[:math.ceil(len(w)*.01)]),2),round(w[0],3),w[int(len(w)*.01)],
          sum(i>16.67 for i in w),*[round(st.mean(float(r[k]) for r in data),3) for k in ("gpu","cpu","focus")])

for name in ["prior","adjusted","optimized"]:
    with (root/("p52_"+name+".trace")).open() as f:
        ticks=[list(map(float,r)) for r in csv.reader(f)]
    # Trace entries are recorded at the end of each simulation step.
    hit=[i for i in range(1,len(ticks)) if ticks[i][9]>0]
    print(name,hit[0],hit[-1],"shape writes / changed / refresh",*[int(ticks[-1][j]-ticks[0][j]) for j in (4,5,6)])
    changed=[i for i in range(1,len(ticks)) if ticks[i][6]!=ticks[i-1][6]]
    for label,samples in [("refresh_us",[ticks[i][3]-ticks[i-1][3] for i in changed]),
                          ("crush_us",[ticks[i][2] for i in hit]),("tick_us",[ticks[i][1] for i in hit])]:
        print(label,len(samples),"mean,median,p95,max",round(st.mean(samples),2),st.median(samples),sorted(samples)[int(len(samples)*.95)],max(samples))

for prefix in ("base","new"):
    total=[]
    contact=[]
    px=[]
    for run in (1,2,3):
        tag=prefix+str(run)
        if not (root/("p52_"+tag+".timing")).exists():continue
        rows=read(tag,"timing")
        counts=read(tag,"counts")
        assert len(rows)==len(counts)
        total.extend(rows)
        contact.extend(r for r,c in zip(rows,counts) if int(c["wreck"])>0)
        px.extend(read(tag,"csv"))
        summarize(tag,rows)
        print("slow seconds",[(round((int(r["time_us"])-int(rows[0]["time_us"]))/1e6,3),r["wall"],c["wreck"]) for r,c in zip(rows,counts) if float(r["wall"])>16.67][:8])
    if total:
        summarize(prefix,total)
        summarize(prefix+" contact",contact)
        print("max calls,static MiB,video MiB",*[round(max(float(r[k]) for r in px),2) for k in ("draw_calls","static_mib","video_mib")])
