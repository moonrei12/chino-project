from pathlib import Path
import csv,math,statistics
qa=Path(__file__).resolve().parent
for size,kind in [('1920×1080','fhd'),('2560×1351','big')]:
    for sec,label in [('junction','파손 전'),('night','파손 후 야간'),('damage','파손 후 주간'),('drive','파손 후 주행')]:
        for ver,name in [('pre','이전'),('final','수정')]:
            rows=[]
            for run in ([ver,('earlier' if ver=='pre' else 'later')] if kind=='big' else [ver]):
                stem='p22_'+run+kind+'_'+sec
                with (qa/(stem+'.csv')).open() as f:rows.extend(csv.DictReader(f))
                with (qa/(stem+'.timing')).open() as f:
                    for r in csv.DictReader(f):
                        assert r['mode']=='0' and r['visible']=='1' and r['w']+'×'+r['h']==size and r['vsync']=='0'
                log=(qa/('p22_'+run+kind+'.log')).read_text(encoding='utf-8')
                assert 'DONE failures=0' in log and 'BAYS 29' in log and 'overlap=0 hits=0 ticks=628' in log and 'ERROR:' not in log
            def vals(key):return [float(r[key]) for r in rows]
            assert max(vals('active_ai'))==0
            m=statistics.mean
            t=sorted(vals('wall_ms'),reverse=True)
            metrics=[1000/m(t),1000/m(t[:math.ceil(len(t)*.01)]),m(vals('render_cpu_ms')),m(vals('render_gpu_ms')),m(vals('physics_ms')),max(t),max(vals('video_mib')),m(vals('draw_calls'))]
            print(f'|{size} {label}|{name}|'+('|'.join(f'{x:.2f}' for x in metrics))+'|')