# Looked at only, no rule: what could be checked on a real machine after a calibration, and does it tell a good calibration from a bad one?
#   python look_at_checks.py [random_shovels....npz]
# Two checks on the day of digging, not used in the calibration: the force that the model reads at the teeth of an empty dipper that touches nothing,
# and the reading of a second weight of 15 t (reading with the weight less reading without it).
import os, sys
import numpy as np
from scipy.stats import spearmanr
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from compare_with_predictions import DATA, LIMIT, ORDER, SIGNALS, START, TEXTBOOK   # noqa: E402
A = np.load(sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'results', f'random_shovels_start{START}.npz'))['results']; names = ORDER + [TEXTBOOK]
print('Both motor signals together. Error of the digging force [%]; force left over with the empty dipper [kN]; second weight, error of the reading [%]; rank correlation of each check with the error of the digging force')
for c, data in enumerate(DATA):
    print(f'\n{data} machine data\n  {"":42s}{"digging force":>16s}{"left over":>12s}{"2nd weight":>12s}{"corr. left over":>18s}{"corr. weight":>14s}{"weight right (3 %), force wrong":>34s}')
    for j, n in enumerate(names):
        e, left, w = (A[:, c, :, j, k].ravel() for k in (0, 1, 3)); ok = np.isfinite(e); e, left, w = e[ok], left[ok], np.abs(w[ok]); right = w <= 3
        print(f'  {n:42s}{np.median(e):14.1f} %{np.median(left):9.1f} kN{np.median(w):10.1f} %{spearmanr(e, left)[0]:18.2f}{spearmanr(e, w)[0]:14.2f}{int(np.sum(right & (e > LIMIT))):20d} of {int(right.sum()):4d}')
