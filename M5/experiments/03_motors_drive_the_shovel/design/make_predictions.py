# Predictions from the trial shovels: the range of shovels that pass, of 1,000. Trial share plus and minus three standard deviations, both samples counted.
#   python make_predictions.py        reads trial/*.npz, writes predictions.json
import json, os
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); out = {}
for f in ('smooth', 'hard', 'smooth_october', 'hard_october', 'stuck'):
    z = np.load(os.path.join(HERE, 'trial', f'{f}.npz')); e = z['errors']; n = int(z['drawn']); out[f] = {}
    for i, w in enumerate(z['ways']):
        out[f][str(w)] = {}
        for j, c in enumerate(z['cases'][1:], 1):
            k = int((e[:, i, j, 0] <= 10).sum()); q = (k + 1)/(n + 2); s = 3*np.sqrt(q*(1 - q)*(1/n + 1/1000)); out[f][str(w)][str(c)] = dict(low=int(max(0, np.floor(1000*(k/n - s)))), high=int(min(1000, np.ceil(1000*(k/n + s)))), middle=round(float(np.median(e[:, i, j, 0])), 2))
json.dump({'trial shovels': n, 'start number': int(z['start']), 'shovels that pass, of 1000': out}, open(os.path.join(HERE, 'predictions.json'), 'w'), indent=1)
for f, a in out.items():
    for w, b in a.items(): print(f'{f:15s}{w:39s}' + '   '.join(f"{c} {v['low']} to {v['high']}, middle error {v['middle']} %" for c, v in b.items()))
