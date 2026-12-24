# Code test before the lock: the Simulink model against the Python solution for a case that is not in the plan (digging, resistances 1.10, first 12 s).
#   python compare_trial_with_python.py <run_01_trial.mat> <folder with the saved runs of the first test>
import os, sys
import numpy as np
from scipy.io import loadmat
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'design'))
import four_runs as fr                                                 # noqa: E402
from motor_and_drive import solve, with_heat_correction                # noqa: E402

HEAT, T = 1.10, 12.0
o = fr.shovel_runs(sys.argv[2])['digging']; L = loadmat(sys.argv[1], simplify_cells=True)['signals']; m = int(T*300) + 1; k = int(T*1000) + 1; worst = 0.0
rows = [(d, c) for d in fr.MOTORS for c in (False, True)]; seen = [with_heat_correction(fr.MOTORS[d], HEAT, 1.03) if c else (fr.MOTORS[d], HEAT) for d, c in rows]
column = {'hoist': ('Fh', 'vh'), 'crowd': ('Fm', 'vc')}; need, speed = ([o[column[d][j]][:m]/fr.MOTORS[d][q] for d, _ in rows] for j, q in enumerate(('FN', 'vN')))
for (d, c), p in zip(rows, solve(o['t'][:m], need, speed, [M for M, _ in seen], [h for _, h in seen], [HEAT]*4)):
    u = L[d + ('_heat_corrected' if c else '')]; e = [np.abs(a - b[:k]).max() for a, b in ((u[:, 0] + 1j*u[:, 1], p['i_fixed']), (u[:, 2] + 1j*u[:, 3], p['v_fixed']), (u[:, 4], p['inside']), (u[:, 5], p['true']))]; worst = max(worst, *e)
    print(f"{d}, drive {'with' if c else 'without'} heat correction: largest difference of current {e[0]:.1e}, voltage {e[1]:.1e}, torque value of the drive {e[2]:.1e}, true torque {e[3]:.1e}")
print('CODE TEST:', 'PASS' if worst <= 0.005 else 'FAIL', f'(limit 0.005 of the rated value, worst {worst:.1e})'); sys.exit(0 if worst <= 0.005 else 1)
