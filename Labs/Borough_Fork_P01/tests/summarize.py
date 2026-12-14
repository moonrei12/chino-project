import csv,math,statistics as st,sys
from pathlib import Path
for path in sorted(Path('_qa').glob('*.csv')):
 if '_course' not in path.stem and '_loop' not in path.stem and path.stem.split('_')[-1] not in ['on','off','night','stress','packed','rush']:continue
 rows=list(csv.reader(path.open()))
 if len(rows)<2 or rows[0][0]!='wall_ms':continue
 cols=list(zip(*[list(map(float,x)) for x in rows[1:]]))
 ts=cols[0]
 print(path.stem,'n',len(ts),'fps,low,ms,cpu,gpu,physics,draw,static,video,ai_min,max,peak_ms',*[round(x,2) for x in [1000/st.mean(ts),1000/st.mean(sorted(ts,reverse=True)[:math.ceil(.01*len(ts))]),*[st.mean(col) for col in cols[:5]],max(cols[5]),max(cols[6]),min(cols[7]),max(cols[7]),max(ts)]])