# Second route for finding 1 of AUDIT.md: the PROJECT's own calibrate(), with only the division of the moment
# rows by s = d4 + 1.5 m undone. Diagnostic: made after the run, not planned, not quotable.
# Run: python -I confirm_with_project_code.py
import sys, numpy as np
from pathlib import Path
R=str(Path(__file__).resolve().parents[2]/'experiments'/'09_rope_rack_plant')+'/'
sys.path[:0]=[R+'rev1', R+'design']
import compare_simscape_with_python as c
p,g=c.p,c.g
runs=c.read_runs(R+'rev1/results'); O={k:c.as_model(k,runs[k]) for k in ('A1','A2','A4','A5','B1','B2','B4','B5')}
rows0=p.rows
def rows_raw(o,E,W,ext):
    A,b=rows0(o,E,W,ext); n=len(o['q']); s=(o['d']+1.5); A=A.copy(); b=b.copy(); A[:n]*=s[:,None]; b[:n]*=s; return A,b
for tag,f in (('as run',rows0),('moment rows not divided',rows_raw)):
    p.rows=f
    for L in 'AB':
        P=O[L+'5']['P']; E={**P,**g.STANDARD,**g.rim_point(P)}
        cal=p.calibrate(O[L+'1'],O[L+'2'],E,False)
        v=[g.estimate(p.scaled(O[L+n],cal),p.unscale(cal),pt) for n,pt in (('4','bail'),('5','bail'),('5','tip'))]
        m=[(g.estimate(p.scaled(O[L+n],cal),p.unscale(cal),'bail')[1]+O[L+n]['Fy']).mean()/1e3 for n in '12']
        print(tag,L,f"scales {cal['kh']:.3f} {cal['kc']:.3f} | "+' | '.join(f'{g.stats(e[0])[1]:.2f}/{g.stats(e[1])[1]:.2f}' for e in v)+f" | known weight read {m[0]-m[1]:.2f} kN")
