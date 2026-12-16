"""Aggregate the visible-window runs. Only full interior GPU profile intervals."""
import csv
import math
import re
from pathlib import Path
from statistics import mean

ROOT = Path(__file__).resolve().parents[1] / "_qa"
KEYS = ["Render Opaque Pass", "Render Depth Pre-Pass", "Render Directional/SpotLight Shadows",
        "Process SSR", "Process SSIL", "Tonemap", "Glow", "Process SSAO", "Render 3D Transparent Pass"]

def rows(tag,ext):
    with (ROOT/f"p55_{tag}.{ext}").open() as f:
        return list(csv.DictReader(f))

def intervals(tag):
    text = (ROOT/f"p55_{tag}.log").read_text(encoding="utf-8")
    assert "DONE failures=0" in text and "overlap 0" in text and "ERROR:" not in text
    active = text.split("START p55_"+tag)[1].split("CLOCK "+tag)[0]
    # First bucket also includes warmup. End stops at the last completed bucket.
    blocks = active.split("GPU PROFILE (total ")[2:]
    data = [dict((name,float(v)) for name,v in re.findall(r"\t-(.+): ([0-9.]+)ms",b)) for b in blocks]
    assert len(data)>=5 and all(all(k in r for k in KEYS) for r in data)
    return data

def summarize(tag, frames, metrics, blocks):
    w=sorted((float(r["wall"]) for r in frames),reverse=True)
    print(tag,len(w), "fps/low/p99/max/over/gpu/cpu/focus",
          round(1000/mean(w),2),round(1000/mean(w[:math.ceil(len(w)*.01)]),2),
          w[int(len(w)*.01)],w[0],sum(t>16.67 for t in w),
          *[round(mean(float(r[k]) for r in frames),3) for k in ("gpu","cpu","focus")])
    print("average calls",round(mean(float(r["draw_calls"]) for r in metrics),2))
    print("calls/static/video", *[round(max(float(r[k]) for r in metrics),2) for k in ("draw_calls","static_mib","video_mib")])
    print(len(blocks),"buckets",*[round(mean(r[k] for r in blocks),4) for k in KEYS])

print("Pass order:",KEYS)
for side in ["base","new"]:
    total,metrics,profile=[],[],[]
    for i in range(1,4):
        tag = side+"_v"+str(i)
        frames, stats, blocks = rows(tag,"timing"),rows(tag,"csv"),intervals(tag)
        summarize(tag,frames,stats,blocks)
        total.extend(frames)
        metrics.extend(stats)
        profile.extend(blocks)
    summarize(side,total,metrics,profile)
