# Writes predictions.json from the trial draws and the Python solution of the eight Simscape runs, before the lock.
#   python make_predictions.py <file of the Python runs> <trial draw 1 .npz> [<trial draw 2 .npz> ...]
# Range of a count: the share of all trial shovels, plus and minus three standard deviations of the difference between 400 new shovels and the trials.
import json, os, sys
import numpy as np
from calibration import CALIBRATIONS, SIGNALS
from random_shovels_calibrated import CASES, LIMIT
A = np.concatenate([np.load(f)['results'][..., 0] for f in sys.argv[2:]]); n = len(A); P = {'trial shovels': n, 'random shovels': {}}
for a, c in enumerate(CASES):
    P['random shovels'][c] = {}
    for b, s in enumerate(SIGNALS):
        P['random shovels'][c][s] = {}
        for j, k in enumerate(CALIBRATIONS):
            e = A[:, a, b, j]; p = (np.sum(e <= LIMIT) + 1)/(n + 2); w = 3*np.sqrt(p*(1 - p)*(1/400 + 1/n)); P['random shovels'][c][s][k] = dict(low=max(0, int(np.floor(400*(p - w)))), high=min(400, int(np.ceil(400*(p + w)))), middle=round(float(np.median(e)), 2), ninety=round(float(np.quantile(e, .9)), 2))
P['simscape shovel'] = json.load(open(sys.argv[1]))['judged']
json.dump(P, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'predictions.json'), 'w'), indent=1)
for c, d in P['random shovels'].items():
    print(c); [print(f'  {k:42s}' + ''.join(f"{v['low']:6d} to {v['high']:3d}, middle {v['middle']:5.1f}" for v in (d[s][k] for s in SIGNALS))) for k in CALIBRATIONS]
