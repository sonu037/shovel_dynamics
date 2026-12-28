# Audit, part 3c (diagnostic, not planned, not quotable): a drive that smooths its force signals spoils the reading. Does it help to smooth the speeds in the same way?
#   python smooth_the_speeds_too.py <file with the drawn shovels>          first 300 shovels, motors only, rough signals
import pickle, sys
import numpy as np
from multiprocessing import Pool
import diagnostics as A
from diagnostics import D
TAUS = (.1, .25, .5); FILTER = (1, 2, 4); NAMES = ('drive smooths, speeds as before', 'speeds smoothed in the same way', 'the same, force given later by that time')


def alike(x, tau): return np.apply_along_axis(lambda u: A.late(u, tau), 0, x)


def job(s):
    out = np.zeros((len(TAUS), 3, 2, len(FILTER))); o, t = s['o'], s['o']['t']; size = np.hypot(o['Fx'], o['Fy']); on = np.flatnonzero((t >= D.FROM - 1e-9) & (t < D.TO - 1e-9) & (size > .1*s['largest'])); w = A.SETTING['rough'][A.SETS[0]]
    for n, tau in enumerate(TAUS):
        for i, name in enumerate(D.SIGNALS):
            E = s['Q'][name]; z, both = A.reading(s, i, dict(drive=tau), A.SETS[0]); zero = np.zeros((len(t), 1)); still = D.balances(z, zero, zero, E, s['P']['tilt'])
            same = [(alike(p, tau), alike(k0, tau) + (k - k0)) for (p, k), (_, k0) in zip(both, still)]; lag = int(round(tau/D.TS))
            for f, g in enumerate(FILTER):
                for v, (b, d) in enumerate(((both, 0), (same, 0), (same, lag))):
                    x, y = A.force(s, z, b, D.FILTERS[g], w[D.FILTERS[g]]); out[n, v, i, f] = 100*np.sqrt(np.mean((x[on + d] - o['Fx'][on])**2 + (y[on + d] - o['Fy'][on])**2))/s['largest']
    return out


if __name__ == '__main__':
    S = pickle.load(open(sys.argv[1], 'rb'))[:300]
    with Pool(4) as p: R = np.array(p.map(job, S, chunksize=4))
    print(f'Shovels that pass, of the first {len(S)}, electric power / torque value; motors only, rough signals\n' + ' '*62 + ''.join(f'{D.FILTERS[g]:>24s}' for g in FILTER))
    for n, tau in enumerate(TAUS):
        for v, name in enumerate(NAMES): print(f'     drive smooths {tau:4.2f} s: {name:41s}' + ''.join(f"{' / '.join(f'{x:4d}' for x in (R[:, n, v, :, f] <= 10).sum(0)):>24s}" for f in range(len(FILTER))))
