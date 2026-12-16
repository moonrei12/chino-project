from pathlib import Path
import csv, math, statistics
qa=Path(__file__).resolve().parent
for size,versions in (('1920×1080',('prefhd','finalfhd','gi2fhd')), ('2560×1351',('prebig','finalbig'))):
    for section,title in [('junction','파손 전'),('night','파손 후 야간'),('damage','파손 후 주간'),('drive','파손 후 주행')]:
        for i,version in enumerate(versions):
            stem='p24_'+version+'_'+section
            path=qa/(stem+'.csv')
            with path.open() as f:
                rows=list(csv.DictReader(f))
            with path.with_suffix('.timing').open() as f:
                for sample in csv.DictReader(f):
                    if sample['mode']!='0' or sample['visible']!='1' or sample['w']+'×'+sample['h']!=size:
                        raise ValueError('window state or size changed '+stem)
            def column(name):
                return [float(r[name]) for r in rows]
            mean=statistics.mean
            wall=sorted(column('wall_ms'), reverse=True)
            values=[1000/mean(wall),1000/mean(wall[:math.ceil(len(wall)*.01)]),mean(column('render_cpu_ms')),mean(column('render_gpu_ms')),mean(column('physics_ms')),wall[0],max(column('video_mib')),mean(column('draw_calls'))]
            assert max(column('active_ai'))==0
            label=['P23','기본','고급'][i]
            print(f'|{size} {title}|[{label}](_qa/{path.name})|'+('|'.join(f'{x:.2f}' for x in values))+'|')
