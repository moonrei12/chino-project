import os
exec(open(os.path.join(os.path.dirname(__file__), 'cage.py'),encoding='utf8').read())
for name,a in parts.items():
 print(name,sum(len(f)-2 for f in a[1]),flush=True)