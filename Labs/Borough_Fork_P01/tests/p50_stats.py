import csv, math, statistics as stats
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "_qa"

def rows(stage, ext):
    with (root / ("p50_" + stage + "." + ext)).open() as f:
        return list(csv.DictReader(f))

def compare(prefix, rounds):
    data = [row for i in rounds for row in rows(prefix + str(i), "timing")]
    walls = sorted((float(row["wall"]) for row in data), reverse=True)
    def mean(field):
        return stats.mean(float(r[field]) for r in data)
    print(prefix, rounds, "frames", len(walls), "fps", round(1000/stats.mean(walls),2),
          "1% low", round(1000/stats.mean(walls[:math.ceil(len(data)*.01)]),2),
          "worst", max(walls), "over_16.67", sum(w>16.67 for w in walls),
          "gpu", round(mean("gpu"),3), "cpu", round(mean("cpu"),3), "focus", round(mean("focus"),3),
          "p95",round(walls[int(len(walls)*.05)],3))
    if len(rounds)>1:
        for key in ("gap","physics_span","idle_span","draw_span"):
            print(key, round(mean(key),3), round(max(float(r[key]) for r in data),3))
        for row in sorted(data, key=lambda r:-float(r["wall"]))[:3]:
            print([float(row[k]) for k in ["wall","gap","physics_span","idle_span","draw_span","ticks","gpu"]])
        mem = [row for i in rounds for row in rows(prefix + str(i), "csv")]
        print("max calls / static MiB / video MiB",*[round(max(float(r[k]) for r in mem),2) for k in ("draw_calls","static_mib","video_mib")])

def script_costs(prefix):
    marks = []
    for i in [4,5]:
        with (root / ("p50_" + prefix + str(i) + ".trace")).open() as f:
            marks.extend([list(map(int,r)) for r in csv.reader(f)])
    print(prefix,"ticks",len(marks))
    for key,first,last in [("total",0,26),("cars",10,11),("support",12,14),("cover",23,24)]:
        d = sorted(q[last]-q[first] for q in marks)
        print(key,"mean / median / p95 us",round(stats.mean(d),2),stats.median(d),d[int(len(d)*.95)])

for name in ["old","new"]:
    for n in [1,2,3]:
        compare(name,[n])
    compare(name,[1,2,3])
    script_costs(name)
