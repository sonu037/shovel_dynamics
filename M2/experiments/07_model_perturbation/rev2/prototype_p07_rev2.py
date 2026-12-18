"""MS02P07 rev2 Python prototype: prints every quantity in SPEC.md, P1-P7.

STATUS: written on the laptop on 18 December 2026 from SPEC.md and NOT RUN there
(no Python installed). See the note in prototype_p07lib.py.

Run from the repository root:
    python M2/experiments/07_model_perturbation/rev2/prototype_p07_rev2.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prototype_p07lib as L  # noqa: E402

p = L.params()
true = np.array([p["Md"], p["Izz"], p["fv3"], p["fv4"]])
cal = {k: L.load(f) for k, f in L.CAL.items()}
sets = {"CAL_W": [cal["W"]], "CAL_N": [cal["N"]], "CAL_W+CAL_N": [cal["W"], cal["N"]]}
val = [L.load(f) for f in L.VAL]
choices = [("S", 1.0), ("C", 1.0), ("J", 1.0), ("J", 3.0), ("J", 10.0)]

for dc in (0.0, 0.05, -0.05, 0.10, -0.10):
    for name, data in sets.items():
        for ch, ln in choices:
            c = p["c"] + dc
            th = L.identify(data, c, p, ch, ln)
            yb, yr, xb, xr = L.pooled(val, th, c, p)
            print("dc %+.2f %-11s %s Ln %4.1f | Md %+.6f %% Izz %.1f fv3 %.1f fv4 %.1f | max rel dev %.2e"
                  " | Fy bias %+.4f rms %.4f Fx bias %+.4f rms %.4f kN"
                  % (dc, name, ch, ln, 100*(th[0]/true[0] - 1), th[1], th[2], th[3],
                     np.max(np.abs(th/true - 1)), yb, yr, xb, xr))
k = L.control(sets["CAL_W+CAL_N"], p)
print("control: c %.9f m Md %.6f Izz %.6f fv3 %.6f fv4 %.6f" % (k["c"], k["Md"], k["Izz"], k["fv3"], k["fv4"]))
