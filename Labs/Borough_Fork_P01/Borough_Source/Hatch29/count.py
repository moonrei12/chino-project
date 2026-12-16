import os
for filename in ['panels','trim','assembly']:
 exec(open(os.path.join(os.path.dirname(__file__),filename+'.py'),encoding='utf8').read())
for name,a in parts.items():
 print(name,sum(len(f)-2 for f in a[1]),flush=True)