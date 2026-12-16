from pathlib import Path
import sys
folder=Path(__file__).resolve().parent
for module in ('common.py','panels.py','finishing.py','commercial.py','stage.py'):
    path=folder/module
    exec(compile(path.read_text(encoding='utf-8'), str(path),'exec'),globals())
