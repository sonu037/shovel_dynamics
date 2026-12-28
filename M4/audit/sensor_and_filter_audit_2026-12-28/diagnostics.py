# Audit, part 3 (diagnostic, not planned, not quotable): the same shovels, one assumption changed at a time. Uses the locked code and the fixed filter settings.
#   python diagnostics.py <file for the drawn shovels, outside the repository>          1,000 shovels; draws them first if the file is not there (about 11 min)
#   python diagnostics.py <file> hits                                                    300 shovels with no hits and with larger hits (about 8 min)
# Every variant gets the random numbers of the test, so differences come from the changed assumption alone.
import json, os, pickle, sys
import numpy as np
from multiprocessing import Pool
from scipy import signal
HERE = os.path.dirname(os.path.abspath(__file__)); T = os.path.join(HERE, '..', '..', 'experiments', 'sensor_and_filter_choice'); sys.path.insert(0, os.path.join(T, 'design'))
import digging_shovels as D                                            # noqa: E402  locked
START, N = 202612280707, 1000; SETTING = json.load(open(os.path.join(T, 'design', 'filter_settings.json'))); ROUGH = D.NOISE['rough']; SETS = D.SETS[:2]


class Slow:
    """Random numbers whose scatter is not new at every reading but changes slowly (correlation time tau [s]); same size of the scatter."""
    def __init__(self, r, tau): self.r, self.f = r, np.exp(-D.TS/tau)
    def __getattr__(self, n): return getattr(self.r, n)
    def standard_normal(self, size=None):
        x = self.r.standard_normal(size)
        if size is None or np.size(x) < 100: return x
        y = np.array(x, float); a = np.sqrt(1 - self.f**2); y = signal.lfilter([a], [1, -self.f], y, axis=0); return y + (self.f**np.arange(1, len(y) + 1)).reshape(-1, *[1]*(y.ndim - 1))*x[:1]


def late(x, tau): b = 1 - np.exp(-D.TS/tau); return signal.lfilter([b], [1, b - 1], x, zi=[(1 - b)*x[0]])[0]


V = {'as in the test, quiet': dict(case=0, noise=D.NOISE['quiet']), 'as in the test, rough': dict()}
V |= {f'hoist scatter {x:g} instead of 2.2 mrad/s': dict(noise=dict(ROUGH, hoist=x*1e-3)) for x in (0, .5, 1, 1.5)}
V |= {'gyro as in its data sheet (0.77 mrad/s)': dict(noise=dict(ROUGH, gyro=.77e-3)), 'drive forces quiet, speeds rough': dict(noise=dict(ROUGH, force=.005)), 'speeds quiet, drive forces rough': dict(noise=dict(D.NOISE['quiet'], force=20e3)),
      'scatter changes slowly, 0.1 s': dict(slow=.1), 'scatter changes slowly, 0.3 s': dict(slow=.3), 'quiet, scatter changes slowly, 0.1 s': dict(case=0, noise=D.NOISE['quiet'], slow=.1),
      'force signals 0.1 s later than the speeds': dict(shift=3), 'drive smooths its signals, 0.1 s': dict(drive=.1), 'drive smooths its signals, 0.25 s': dict(drive=.25), 'drive smooths its signals, 0.5 s': dict(drive=.5)}


def reading(s, i, v, which):
    """Motion as read and the two balances of one variant, made as in D.all_errors."""
    name, j = list(D.SIGNALS)[i], v.get('case', 1); noise = v.get('noise', ROUGH); r = np.random.default_rng([*s['noise'], j]); wrap = (lambda q: Slow(q, v['slow'])) if 'slow' in v else (lambda q: q); E = s['Q'][name]; F0 = s['F'][name]
    if 'shift' in v: F0 = {k: np.r_[np.full(v['shift'], x[0]), x[:-v['shift']]] for k, x in F0.items()}
    if 'drive' in v: F0 = {k: late(x, v['drive']) for k, x in F0.items()}
    F = D.drive_forces(dict(s, F={name: F0}), name, noise, wrap(r)); Fh, Fm = F['hoist'][:, None]*E['kh'], F['crowd'][:, None]*E['kc']; seed = int(r.integers(1 << 62))
    z = D.motion_read(s, which, noise, wrap(np.random.default_rng(seed)), E, Fh); return z, D.balances(z, Fh, Fm, E, s['P']['tilt'])


def force(s, z, both, name, band):
    x, y = D.g.joint_to_load(*(D.smoothed(name, band, *b) for b in both), z['d'] + 1.5 + D.cm.TIP[0], D.cm.TIP[1], z['q']); return x[:, 0], y[:, 0]


DELAYS = np.arange(15); BANDS = [3., 4., 5., 6., 7.5, 10., 12.5, 15., 20., 25., 30.]


def job(s):
    o, t = s['o'], s['o']['t']; size = np.hypot(o['Fx'], o['Fy']); on = np.flatnonzero((t >= D.FROM - 1e-9) & (t < D.TO - 1e-9) & (size > .1*s['largest'])); A = np.zeros((len(V), 2, 2, 5)); B = np.zeros((2, 3, len(BANDS), len(DELAYS))); C = np.zeros((2, 5, 2))
    for i in range(2):
        for k, which in enumerate(SETS):
            for n, v in enumerate(V.values()):
                z, both = reading(s, i, v, which); w = SETTING[('quiet', 'rough')[v.get('case', 1)]][which]
                for f, name in enumerate(D.FILTERS):
                    x, y = force(s, z, both, name, w[name]); e = np.hypot(x - o['Fx'], y - o['Fy'])[on]; A[n, i, k, f] = 100*np.sqrt(np.mean(e**2))/s['largest']
                    if n == 1 and k == 0: C[i, f] = 100*e.max()/s['largest'], 100*np.sqrt(np.mean(e**2))/size[on].mean()
        z, both = reading(s, i, V['as in the test, rough'], SETS[0])
        for f, name in enumerate(D.FILTERS[:3]):
            for b, band in enumerate(BANDS):
                x, y = force(s, z, both, name, band)
                for d in DELAYS: B[i, f, b, d] = 100*np.sqrt(np.mean((x[on + d] - o['Fx'][on])**2 + (y[on + d] - o['Fy'][on])**2))/s['largest']
    v = np.abs(o['vh'])/s['M']['hoist']['vN']; return A, B, C, np.mean(v[on] < 1/25.4)


def draw(a):
    s = D.shovel(START, a[0], *a[1:]); D.motor_forces([s]); return s


def hits(a):
    s = draw(a); return [[[D.force_error(s, *reading(s, i, {'noise': D.NOISE[c], 'case': j}, w), f, SETTING[c][w][f])[0] for f in D.FILTERS] for w in SETS] for j, c in enumerate(('quiet', 'rough')) for i in range(2)]


if __name__ == '__main__':
    S0 = np.load(os.path.join(T, 'results', 'random_shovels.npz'))['fixed'][..., 0]; two = lambda e: ' / '.join(f'{n:4d}' for n in (e <= 10).sum(0)); head = ''.join(f'{f:>24s}' for f in D.FILTERS)
    if sys.argv[2:] == ['hits']:
        with Pool(4) as p: H = {str(q): np.array(p.map(hits, [(i, q) for i in range(300)], chunksize=2)).reshape(300, 2, 2, 2, 5) for q in ((0., 0.), (.1, .5), (.5, 1.))}
        assert np.abs(H['(0.1, 0.5)'] - S0[:300].transpose(0, 2, 1, 3, 4)[:, :, :, :2]).max() < 1e-4; np.savez_compressed(os.path.join(HERE, 'diagnostics_hits.npz'), **{k: v.astype(np.float32) for k, v in H.items()})
        print('Shovels that pass, of the first 300, electric power / torque value. Size of the hits: share of the smooth part of the digging force\n' + ' '*65 + head)
        for j, c in enumerate(('quiet', 'rough')):
            for k, w in enumerate(SETS):
                for q, e in H.items(): print(f'  {c} {w:34s}hits {q:18s}' + ''.join(f'{two(e[:, j, :, k, f]):>24s}' for f in range(5)))
        sys.exit()
    if not os.path.exists(sys.argv[1]):
        with Pool(4) as p: pickle.dump(p.map(draw, [(i,) for i in range(N)], chunksize=4), open(sys.argv[1], 'wb'))
    with Pool(4) as p: A, B, C, slow = (np.array(x) for x in zip(*p.map(job, pickle.load(open(sys.argv[1], 'rb')), chunksize=4)))
    for n, j in ((0, 0), (1, 1)): print(f"the test again, {('quiet', 'rough')[j]}: largest difference {np.abs(A[:, n] - S0[:, :, j, :2]).max():.1e} %")
    np.savez_compressed(os.path.join(HERE, 'diagnostics.npz'), errors=A.astype(np.float32), delayed=B.astype(np.float32), moments=C.astype(np.float32), slow_hoist=slow, names=list(V))
    print('\n1. Shovels that pass, of 1,000, electric power / torque value\n' + ' '*54 + head)
    for k, w in enumerate(SETS):
        print(f'  {w}')
        for n, v in enumerate(V): print(f'     {v:49s}' + ''.join(f'{two(A[:, n, :, k, f]):>24s}' for f in range(5)))
    print('\n2. Is it the waiting or the kind of filter? Rough signals, motors only. A filter at once may give its force later too: shovels that pass (weaker signal) with the best setting for each delay [s]\n' + ' '*26 + ''.join(f'{d*D.TS:12.2f}' for d in DELAYS[::2]))
    K = (B <= 10).sum(0).min(0)
    for f, name in enumerate(D.FILTERS[:3]): print(f'     {name:21s}' + ''.join(f'{K[f, :, d].max():5d} ({BANDS[int(K[f, :, d].argmax())]:4g})' for d in DELAYS[::2]))
    E = np.load(os.path.join(T, 'results', 'random_shovels.npz'))['errors'][:, :, 1, 0, 4]; print('     average that waits, by its waiting time: ' + ', '.join(f'{len(D.bell(w))//2*D.TS:.2f} s: {(E[:, :, D.SETTINGS.index(w)] <= 10).sum(0).min()}' for w in (5., 6., 7.5, 10., 12.5, 15., 20., 30.)))
    print('\n3. Single moments, rough signals, motors only, shovels that pass: largest error at one moment, % of the largest force (middle, 90 % below, worst); average error in % of the average force (middle)')
    for i, name in enumerate(D.SIGNALS):
        for f in (1, 2, 4): ok = A[:, 1, i, 0, f] <= 10; m = C[ok, i, f]; print(f'     {name:40s}{D.FILTERS[f]:21s}{np.median(m[:, 0]):6.1f}{np.quantile(m[:, 0], .9):6.1f}{m[:, 0].max():6.1f}   {np.median(m[:, 1]):5.1f}')
    print('\n4. Why shovels fail: hoist motor below 1 Hz for more than a tenth of the digging time (rough, motors only)'); b = slow > .1
    for f in (1, 4):
        for i, name in enumerate(D.SIGNALS): x = A[:, 1, i, 0, f] > 10; print(f'     {D.FILTERS[f]:21s}{name:40s} fail: {int((x & b).sum())} of {int(b.sum())} slow ones, {int((x & ~b).sum())} of {int((~b).sum())} others')
