"""Regenerate the local handling report from fixed-tick gameplay telemetry."""
from pathlib import Path
import csv,json
series=[{} for _ in range(4)]
for filename in ['v09','v10']:
 with open('_qa/'+filename+'.csv',encoding='utf-8') as src:
  for row in csv.DictReader(src):
   ratio=float(row['load_ratio'])
   if filename=='v09' and ratio!=1.: continue
   ix=0 if filename=='v09' else [0,.8,1,1.5].index(ratio)
   key=row['phase']
   if key=='pivot' and filename=='v09': continue # different input duration
   if key in ['solid','pivot']: value=float(row['pitch_deg' if key=='solid' else 'yaw_deg'])
   elif key in ['brake','release']: value=38-float(row['z'])
   else: value=float(row['measured_kmh'])
   series[ix].setdefault(key,[]).append(round(value,4))
assert all('start' in d and 'brake' in d and 'car' in d for d in series)
page="""<!doctype html><html lang="ko"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>\uc8fc\ud589 \ube44\uad50 \u00b7 London Tank Lab 10</title>
<style>
*{box-sizing:border-box}
body{margin:0;background:#101619;color:#f2f4f4;font:16px/1.6 "Malgun Gothic",system-ui,sans-serif}
main{max-width:1080px;margin:auto;padding:40px 20px}
h1{font-size:clamp(23px,4vw,36px);margin:8px 0}
h2{font-size:20px;margin:28px 0 8px}p{color:#c4cdd0;margin:6px 0 20px}small{font:bold 13px monospace;letter-spacing:2px;color:#efb86c}button{border:1px solid #48585b;border-radius:6px;color:#f0f5fa;background:#1d272d;padding:9px 15px;font-size:15px;cursor:pointer}button.active{background:#f8c276;color:#14191b;border-color:transparent;font-weight:bold}
nav,#legend{display:flex;flex-wrap:wrap;gap:8px}
#legend{justify-content:space-between;margin:20px 0 10px;font-variant-numeric:tabular-nums}svg,video{display:block;width:100%;background:#192329;border-radius:8px}input{width:100%;accent-color:#f8c276}
table{width:100%;text-align:right;border-collapse:collapse;font-variant-numeric:tabular-nums}td,th{padding:9px 6px;border-bottom:1px solid #30424c}td:first-child,th:first-child{text-align:left}.focus{color:#ffc275}
#phase{min-height:3.2em;margin:10px 0 0}
#time{font-weight:bold}a{color:#a5e1ef}section{overflow:auto}</style>
<main><small>BLACKFRIARS  /  PHYSICS 10</small><h1>\ucc28\uccb4 \uc9c8\ub7c9\uacfc \uc8fc\ud589 \ubc18\uc751</h1>
<p>\uae30\ubcf8\uac12\uc740 \uac8c\uc784\uc6a9 50\ud1a4\uc785\ub2c8\ub2e4. v09\uc5d0\uc11c\ub294 \uc0c1\ub300 \ud558\uc911\ub9cc \uc9c0\uc815\ud588\uace0 v10\uc5d0\uc11c\ub294 \uc9c8\ub7c9\uc744 \ubc14\uafd4 \uac19\uc740 \ucf54\uc2a4\ub97c \uc8fc\ud589\ud588\uc2b5\ub2c8\ub2e4.</p>
<nav id="tabs"></nav><p id="phase"></p><div id="legend"></div>
<svg viewBox="0 0 960 350" id="graph" role="img" aria-label="\ubb3c\ub9ac \ud2f1\uc5d0 \ub530\ub978 \uc8fc\ud589 \uce21\uc815\uac12"></svg>
<input id="bar" type="range" min="1" value="120" aria-label="\uc2dc\uc810 \uc774\ub3d9"><div id="time"></div>
<h2>\uce21\uc815 \uc694\uc57d</h2><section><table><thead><tr><th>\uc124\uc815</th><th>0\u219236 km/h</th><th>\uc81c\ub3d9 \uac70\ub9ac</th><th>\uac00\uc18d \ud574\uc81c \uac70\ub9ac</th><th>\uc2b9\uc6a9\ucc28 \ud1b5\uacfc \ucd5c\uc800</th></tr></thead><tbody id="table"></tbody></table></section>
<p>\uc18d\ub3c4\uc640 \uac70\ub9ac\ub294 \uac8c\uc784 \uc88c\ud45c\uc5d0\uc11c \uacc4\uc0b0\ud588\uc2b5\ub2c8\ub2e4. \uc9e7\uc740 \uc2dc\ud5d8\uc774 \ub05d\ub09c \ub4a4\uc5d0\ub294 \uadf8 \uc120\uc744 \uc5f0\uc7a5\ud558\uc9c0 \uc54a\uc2b5\ub2c8\ub2e4. \uce21\uc815\uac12\uc740 \uc2e4\uc81c \ucc28\ub7c9 \uc0ac\uc591\uc744 \ub73b\ud558\uc9c0 \uc54a\uc2b5\ub2c8\ub2e4.</p>
<h2>50\ud1a4 \uc124\uc815\uc73c\ub85c \uc815\uc9c0 \ucd9c\ubc1c</h2><p>\uc2b9\uc6a9\ucc28 \ud1b5\uacfc\uc640 \ubc84\uc2a4 \ubc00\ub9bc\uacfc \ud6c4\uc9c4\uc744 \ucc28\ub840\ub85c \ub2f4\uc558\uc2b5\ub2c8\ub2e4. \uc704 \uc218\uce58\uc758 \uc815\uc18d \uc9c4\uc785 \uc2dc\ud5d8\uacfc \ubcc4\ub3c4\ub85c \ub179\ud654\ud588\uc2b5\ub2c8\ub2e4.</p>
<video controls playsinline preload="metadata" src="_qa/v10_contact.mp4"></video>
</main><script>
const data=__DATA__, names=['v09 \uae30\uc900','40 t','50 t \uae30\ubcf8','75 t'],colors=['#ccced3','#83dff2','#ffbc62','#d599fc'];
const options={start:['\ucd9c\ubc1c','km/h',0,40,'\uc815\uc9c0 \uc0c1\ud0dc\uc5d0\uc11c W\ub97c \ub204\ub974\uace0 \ucd5c\uace0 \uc18d\ub3c4\uc5d0 \ub3c4\ub2ec\ud560 \ub54c\uae4c\uc9c0 \uce21\uc815\ud588\uc2b5\ub2c8\ub2e4.'],brake:['\uc81c\ub3d9','m',0,20,'36km/h\uc5d0\uc11c Space\ub97c \ub20c\ub800\uc744 \ub54c \uc815\uc9c0\ud560 \ub54c\uae4c\uc9c0 \uc774\ub3d9\ud55c \uac70\ub9ac\uc785\ub2c8\ub2e4.'],release:['\uac00\uc18d \ud574\uc81c','m',0,45,'36km/h\uc5d0\uc11c \uac00\uc18d\uc744 \uba48\ucd94\uace0 \uc81c\ub3d9 \ud0a4\ub97c \ub204\ub974\uc9c0 \uc54a\uc558\uc744 \ub54c\uc758 \uc774\ub3d9 \uac70\ub9ac\uc785\ub2c8\ub2e4.'],pivot:['\uc81c\uc790\ub9ac \uc120\ud68c','\u00b0',0,45,'1.6\ucd08 \ub3d9\uc548 \uc120\ud68c\ud55c \ub4a4 \ud0a4\ub97c \ub193\uc558\uc2b5\ub2c8\ub2e4. \uc785\ub825 \uae38\uc774\uac00 \ub2ec\ub790\ub358 v09\ub294 \uc81c\uc678\ud588\uc2b5\ub2c8\ub2e4.'],car:['\uc2b9\uc6a9\ucc28','km/h',30,37,'36km/h\ub85c \uc9c4\uc785\ud574 \uc2b9\uc6a9\ucc28\ub97c \ud1b5\uacfc\ud558\uace0 \ub2e4\uc2dc \uc18d\ub3c4\ub97c \ud68c\ubcf5\ud558\ub294 \uacfc\uc815\uc785\ub2c8\ub2e4.'],solid:['\ubc84\uc2a4 \ucda9\ub3cc','\u00b0',-4,1,'\ubc84\uc2a4\uac00 \uc774\ub3d9\uc744 \ub9c9\uc558\uc744 \ub54c \ucc28\uccb4\uac00 \uc55e\ucabd\uc73c\ub85c \uae30\uc6b8\uc5c8\ub2e4\uac00 \ub3cc\uc544\uc624\ub294 \uac01\ub3c4\uc785\ub2c8\ub2e4.']};
const $=id=>document.getElementById(id);
let key,unit,x,y;
function show(k){
 key=k;
const [label,u,lo,hi,desc]=options[k];unit=u;
 $('phase').textContent=desc;
 $('tabs').innerHTML=Object.keys(options).map(t=>'<button data-mode="'+t+'" class="'+(t===k?'active':'')+'">'+options[t][0]+'</button>').join('');
 const max=Math.max(...data.map(d=>d[k]?.length||0));$('bar').max=max;$('bar').value=k==='solid'?22:Math.round(max*.51);
 x=i=>60+i/max*867;y=n=>305-275*(n-lo)/(hi-lo);
 let svg='';
 for(let i=0;i<=5;i++){const v=lo+i*(hi-lo)/5;svg+='<path stroke="#40525c" d="M60 '+y(v)+'H927"/><text fill="#bac7cf" x="10" y="'+(y(v)+6)+'">'+Number(v.toFixed(1))+'</text><text text-anchor="middle" x="'+x(max*i/5)+'" y="333" fill="#bac7cf">'+(max*i/300).toFixed(2)+'s</text>'}
 data.forEach((d,j)=>{if(d[k]) svg+='<polyline fill="none" stroke="'+colors[j]+'" stroke-width="'+(j===2?4:2.5)+'" stroke-dasharray="'+(j===0?'7 5':'none')+'" points="'+d[k].map((n,i)=>x(i+1)+','+y(n)).join(' ')+'"/>'});
 $('graph').innerHTML=svg+'<g id="marks"></g>';move()
}
function move(){
 let n=+$('bar').value,pts='<path d="M'+x(n)+' 19V305" stroke="#fff" opacity=".65"/>';
 $('legend').innerHTML=data.map((d,i)=>{if(!d[key])return '';
const a=d[key],v=a[n-1];if(v!==undefined)pts+='<circle cx="'+x(n)+'" cy="'+y(v)+'" r="5" fill="'+colors[i]+'"/>';return '<b style="color:'+colors[i]+'">'+names[i]+'\u3000'+(v===undefined?'\uce21\uc815 \uc885\ub8cc':v.toFixed(2)+' '+unit)+'</b>'}).join('');
 $('marks').innerHTML=pts;$('time').textContent=(n/60).toFixed(2)+'\ucd08 \u00b7 '+n+'\ud2f1'
}
$('tabs').onclick=e=>{if(e.target.dataset.mode)show(e.target.dataset.mode)};
$('bar').oninput=move;$('table').innerHTML=data.map((d,i)=>'<tr class="'+(i===2?'focus':'')+'"><td>'+names[i]+'</td><td>'+(d.start.length/60).toFixed(2)+'\ucd08</td><td>'+d.brake.at(-1).toFixed(2)+' m</td><td>'+d.release.at(-1).toFixed(2)+' m</td><td>'+Math.min(...d.car).toFixed(2)+' km/h</td></tr>').join('');
show('start')
</script></html>"""
Path('MASS_KO.html').write_text(page.replace('__DATA__',json.dumps(series,separators=(',',':'))),encoding='utf8')
print('report ready',[(len(d['start']),d['brake'][-1]) for d in series])
