# Many random shovels: the errors of every filter, setting and sensor set.
#   python many_shovels.py <start number> <shovels> <output .npz>                  the test: quiet and rough signals
#   python many_shovels.py <start number> <shovels> <output .npz> other noise      the same shovels with three other noise levels, looked at only
# Saved: 'errors', the RMS error for every setting; 'fixed', the three numbers of force_error with every filter at its fixed setting.
# (The trial of 28 December was saved by an earlier version: all numbers in 'errors', without 'fixed'. choose_settings.py reads that form.)
# Four processes, about 0.7 s per shovel. DESIGN CALCULATION. The settings were chosen with trial shovels (choose_settings.py); the test uses new ones.
import json, os, sys, time
import digging_shovels as D
import numpy as np
from multiprocessing import Pool
SETTING = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'filter_settings.json')))
COLUMNS = [*D.rs.DRAWN, 'EA', 'largest force [N]', 'motions drawn', 'smallest rope force [N]', 'fastest rope [m/s]']


def at_fixed_settings(e, cases=D.NOISE):
    """The three numbers of force_error [signal, case, set, filter, 3], every filter at its fixed setting. The other noise levels use the settings for rough signals."""
    return np.stack([[[e[:, j, k, f, D.SETTINGS.index(SETTING[c if c in SETTING else 'rough'][s][name])] for f, name in enumerate(D.FILTERS)] for k, s in enumerate(D.SETS)] for j, c in enumerate(cases)]).transpose(3, 0, 1, 2, 4)


def job(a):
    start, i, other = a
    try:
        s = D.shovel(start, i); D.motor_forces([s]); o = s['o']; e = D.all_errors(s, D.OTHER_NOISE, first=len(D.NOISE)) if other else D.all_errors(s)
        w = [s['P'][k] for k in D.rs.DRAWN] + [s['P']['EA'], s['largest'], s['tries'], o['T'].min(), np.abs(o['vh']).max()]
        return i, (e[..., 0].astype(np.float32), at_fixed_settings(e, D.OTHER_NOISE if other else D.NOISE).astype(np.float32)), D.best_possible(s), np.array(w), ''
    except Exception as x:                                             # counted and reported, never hidden: it counts as not passed
        return i, None, None, None, f'shovel {i}: {x!r}'


if __name__ == '__main__':
    start, N, out, other = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3], sys.argv[4:] == ['other', 'noise']; t0 = time.time()
    with Pool(4) as p:
        R = p.map(job, [(start, i, other) for i in range(N)], chunksize=2)
    bad = [r[4] for r in R if r[1] is None]; R = [r for r in R if r[1] is not None]; W = np.stack([r[3] for r in R])
    np.savez_compressed(out, number=[r[0] for r in R], errors=np.stack([r[1][0] for r in R]), fixed=np.stack([r[1][1] for r in R]), best_possible=np.stack([r[2] for r in R]), shovels=W, columns=COLUMNS,
                        cases=list(D.OTHER_NOISE if other else D.NOISE), drawn=N, failed=np.array(bad, str))
    print(f'start {start}: {len(R)} shovels, {len(np.unique(W, axis=0))} different ones, failed {len(bad)} {bad[:3]}, {time.time() - t0:.0f} s')
