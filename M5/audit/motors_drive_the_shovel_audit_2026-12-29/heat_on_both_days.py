# Audit, part 3: why does the plain torque value fail? The rotor has one temperature on the day of the calibration and another one on the day of digging. The saved
# table holds only the second one. The first one is drawn again from the start number, with the same random numbers; the second one must come out as saved.
#   python heat_on_both_days.py        No shovel digs here.
import os
import numpy as np
from scipy.stats import spearmanr
HERE = os.path.dirname(os.path.abspath(__file__)); T = os.path.join(HERE, '..', '..', 'experiments', '03_motors_drive_the_shovel'); START = 202612281626


def heats(i):
    r = np.random.default_rng([START, i, 2]); out = []
    for _ in range(2): r.normal(size=7); out.append([r.uniform(.8, 1.2) for _ in range(2)])      # tilt and six frictions, then the heat of hoist and crowd
    return out


H = np.array([heats(i) for i in range(1000)])                          # shovel, day (calibration, digging), motor (hoist, crowd)
for c in ('smooth', 'hard'):
    z = np.load(os.path.join(T, 'results', f'shovels_{c}.npz')); n = [str(x) for x in z['size_names']]; saved = z['shovels'][:, [n.index('heat, hoist'), n.index('heat, crowd')]]; assert np.abs(saved - H[:, 1]).max() < 1e-12
    e = z['errors'][:, :, 1:, 0]; ok = (e[:, 1] <= 10).all(1); dig = np.abs(H[:, 1] - 1); cal = np.abs(H[:, 0] - 1); change = np.abs(H[:, 1]/H[:, 0] - 1)
    print(f'{c}: rank correlation of the error of the plain torque value (rough signals) with, hoist / crowd: ' + ', '.join(f'{t} {spearmanr(x[:, 0], e[:, 1, 1])[0]:+.2f} / {spearmanr(x[:, 1], e[:, 1, 1])[0]:+.2f}' for t, x in (('rotor wrong while digging', dig), ('rotor wrong at the calibration', cal), ('change between the two days', change))))
    for t, x in (('hoist rotor wrong while digging', dig[:, 0]), ('hoist rotor changed since the calibration', change[:, 0]), ('hoist and crowd rotor changed since the calibration', change.max(1))):
        print(f'   {t:52s}' + ' | '.join(f'{100*a:g} to {100*b:g} %: {100*ok[(x >= a) & (x < b)].mean():.0f} % of {((x >= a) & (x < b)).sum()}' for a, b in ((0, .03), (.03, .06), (.06, .1), (.1, .15), (.15, .5)) if ((x >= a) & (x < b)).any()))
    k = (dig.max(1) < .05) & (cal.max(1) < .05); m = (change.max(1) < .05); q = (dig[:, 0] < .05) & (cal[:, 0] < .05); print(f'   both rotors right to 5 % on both days: {ok[k].sum()} of {k.sum()}; both rotors the same to 5 % on both days, right or wrong: {ok[m].sum()} of {m.sum()}; hoist rotor right to 5 % on both days: {ok[q].sum()} of {q.sum()}')
    k = (change[:, 0] < .05) & (dig[:, 0] > .1); print(f'   hoist rotor wrong by more than 10 % while digging, but the same (5 %) at the calibration: {ok[k].sum()} of {k.sum()}; hoist rotor right to 5 % while digging, but another one (more than 10 %) at the calibration: {ok[(dig[:, 0] < .05) & (change[:, 0] > .1)].sum()} of {((dig[:, 0] < .05) & (change[:, 0] > .1)).sum()}')
