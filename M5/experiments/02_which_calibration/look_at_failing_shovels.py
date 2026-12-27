# Looked at only, written after the answers were known, changes no answer: why do some shovels fail, whatever the calibration?
#   python look_at_failing_shovels.py [random_shovels....npz start]
# The same 400 shovels again. This time the shovel model gets the true sizes, the true friction and the true tilt of the day of digging, so the only
# error left is that of the motor signals. A shovel that fails here cannot be saved by any calibration.
import os, sys
os.environ.setdefault('OMP_NUM_THREADS', '1')
from multiprocessing import Pool                                       # noqa: E402
import numpy as np                                                     # noqa: E402
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, 'design')]
import random_shovels_calibrated as rc                                 # noqa: E402
from compare_with_predictions import DATA, LIMIT, ORDER, SIGNALS, START   # noqa: E402
FILE, NUMBER = (sys.argv[1], int(sys.argv[2])) if len(sys.argv) > 2 else (os.path.join(HERE, 'results', f'random_shovels_start{START}.npz'), START)


def true_day(start, i, P):
    """Friction and tilt of the day of digging, drawn exactly as in random_shovels_calibrated.draw."""
    r = np.random.default_rng([start, i, 2]); tilt, change = rc.WORLDS['normal']
    for _ in range(2):
        D = dict(P, tilt=np.radians(tilt)*r.normal())
        for k in rc.FRICTION:
            D[k] *= float(np.exp(change*r.normal()))
        for _ in rc.rm.DRIVES:
            r.uniform(.8, 1.2)
    return D


def job(a):
    first, n = a; shovels = [rc.draw(NUMBER, i, 'normal') for i in range(first, first + n)]; rc.read_motors(shovels); out = []
    for i, s in zip(range(first, first + n), shovels):
        Q = dict(true_day(NUMBER, i, s['P']), kh=1., kc=1.); d = s['items']['digging'][0]; o = d['o']
        exact = rc.load_error(o, {'hoist': o['Fh'], 'crowd': o['Fm']}, Q, s['true'], s['on'], s['peak'])
        out.append([exact] + [rc.load_error(o, d['F'][k], Q, s['true'], s['on'], s['peak']) for k in SIGNALS])
    return np.array(out)


if __name__ == '__main__':
    A = np.load(FILE)['results'][..., 0]; N = len(A)
    with Pool(4) as p:
        E = np.concatenate(p.map(job, [(i, min(5, N - i)) for i in range(0, N, 5)], chunksize=1))
    print(f'Test of this script: true drive forces and true sizes give the true digging force, largest error {E[:, 0].max():.1e} %')
    for b, k in enumerate(SIGNALS):
        alone = E[:, 1 + b] > LIMIT; print(f'\n{k}: with a perfect shovel model {int((~alone).sum())} of {N} pass, middle error {np.median(E[:, 1 + b]):.1f} %')
        for c, data in enumerate(DATA):
            for j, n in enumerate(ORDER):
                bad = A[:, c, b, j] > LIMIT; print(f'  {data:6s}{n:36s}{int(bad.sum()):4d} fail, {int((bad & alone).sum()):3d} of them also with a perfect shovel model; pass although the perfect model fails: {int((~bad & alone).sum())}')
        both = A[:, 1, b, 3] <= LIMIT, A[:, 1, b, 2] <= LIMIT; print(f'  rough data, the same shovels: {int((both[0] & ~both[1]).sum())} pass with number 4 and not with 3, {int((both[1] & ~both[0]).sum())} the other way')
        both = A[:, 0, b, 3] <= LIMIT, A[:, 0, b, 2] <= LIMIT; print(f'  good data, the same shovels: {int((both[0] & ~both[1]).sum())} pass with number 4 and not with 3, {int((both[1] & ~both[0]).sum())} the other way')
