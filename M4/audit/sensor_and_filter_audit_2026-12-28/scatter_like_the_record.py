# Audit, part 3b (diagnostic, not planned, not quotable): is the scatter of the WK-35 record new at every reading, as the test assumes? And what if the scatter of the test had the rhythm of the record?
#   python scatter_like_the_record.py <file with the drawn shovels> <traced_curves_10Hz.csv>
# The curves were read from a printed figure (Hu et al. 2025, Fig. 14) and are not in the repository; only their statistics are printed here.
import pickle, sys
import numpy as np
from multiprocessing import Pool
from scipy import signal
import diagnostics as A
from diagnostics import D
WINDOWS = ((5, 2), (7, 2), (9, 3), (11, 3)); CURVES = {'crowd speed': 1, 'handle speed': 2, 'hoist force': 5, 'crowd force': 6}; FREQ = (0., 1., 1.5, 2., 2.5, 3.); TAU = .2; KINDER = {'as rough as in the test': {}, 'hoist motor scatter 0.5 instead of 2.2 mrad/s': dict(hoist=.5e-3), 'everything half as rough': {k: A.ROUGH[k]/2 for k in ('hoist', 'crowd', 'gyro', 'force')}, 'everything quiet': None}; AVERAGE = (5., 4., 3., 2.5); AGAIN = (3., 4., 5., 6., 7.5, 10., 12.5, 15., 20.)


def left_over(w, o): c = -signal.savgol_coeffs(w, o); c[w//2] += 1; return np.correlate(c, c, 'full')


def expected(rho):
    """How alike neighbours 0.1, 0.2 and 0.3 s apart must be after the smooth curve is taken away, for scatter with the autocorrelation rho(t)."""
    out = []
    for w, o in WINDOWS: a = left_over(w, o); R = [sum(a[i + w - 1]*rho(abs(k - i)*.1) for i in range(1 - w, w)) for k in range(4)]; out.append(np.array(R[1:])/R[0])
    return np.array(out)


def measured(x):
    out = []
    for w, o in WINDOWS:
        r = (x - signal.savgol_filter(x, w, o))[w:-w]; m = np.median(r); r = np.where(np.abs(r - m) < 4*1.4826*np.median(np.abs(r - m)), r, 0); out.append([(r[k:]*r[:-k]).sum()/(r**2).sum() for k in (1, 2, 3)])
    return np.array(out)


def rho_matrix(rho, n): c = np.array([rho(k*.1) for k in range(n)]); return c[np.abs(np.subtract.outer(np.arange(n), np.arange(n)))] + 1e-9*np.eye(n)


class Rhythm:
    """Random numbers of the test turned into scatter that swings with the frequency f [Hz] and forgets itself with the time tau [s]; same size."""
    def __init__(self, r, f, tau): self.r, self.a, self.extra = r, np.exp(-D.TS/tau + 2j*np.pi*f*D.TS), np.random.default_rng(int(r.bit_generator.state['state']['state'] % (1 << 62)))
    def __getattr__(self, n): return getattr(self.r, n)
    def standard_normal(self, size=None):
        x = self.r.standard_normal(size)
        if size is None or np.size(x) < 100: return x
        z = x + 1j*self.extra.standard_normal(size); y = z*np.sqrt(1 - abs(self.a)**2); y[0] = z[0]; return signal.lfilter([1], [1, -self.a], y, axis=0).real


def job(s):
    out = np.zeros((len(FREQ), 2, 2, 4 + len(AVERAGE) + 2*len(AGAIN)))
    for n, f in enumerate(FREQ):
        A.Slow = lambda r, tau, f=f: Rhythm(r, f, tau)
        for i in range(2):
            for k, which in enumerate(A.SETS):
                z, both = A.reading(s, i, dict(slow=TAU), which); w = A.SETTING['rough'][which]
                for m, (name, b) in enumerate([(g, w[g]) for g in D.FILTERS[:4]] + [(D.FILTERS[4], b) for b in AVERAGE] + [(g, b) for g in D.FILTERS[1:3] for b in AGAIN]): out[n, i, k, m] = D.force_error(s, z, both, name, b)[0]
    return out


def kinder(s):
    A.Slow = lambda r, tau: Rhythm(r, 2., tau); out = np.zeros((len(KINDER), 2, 2, 5))
    for n, c in enumerate(KINDER.values()):
        for i in range(2):
            for k, which in enumerate(A.SETS):
                z, both = A.reading(s, i, dict(slow=TAU, case=0, noise=D.NOISE['quiet']) if c is None else dict(slow=TAU, noise=dict(A.ROUGH, **c)), which); w = A.SETTING['quiet' if c is None else 'rough'][which]
                for f, g in enumerate(D.FILTERS): out[n, i, k, f] = D.force_error(s, z, both, g, w[g])[0]
    return out


if __name__ == '__main__':
    T = np.genfromtxt(sys.argv[2], delimiter=',')[3:-2]; white = expected(lambda t: float(t == 0)); M = {n: measured(T[:, c]) for n, c in CURVES.items()}; r = np.random.default_rng(0)
    print(f'1. The record: {len(T)} readings, 0.1 s apart. How alike are neighbours (0.1 s apart) once a smooth curve of 0.7 s is taken away?')
    X = r.standard_normal((4000, len(T))); Y = (X - signal.savgol_filter(X, 7, 2, axis=1))[:, 7:-7]; q = (Y[:, 1:]*Y[:, :-1]).sum(1)/(Y**2).sum(1)
    print(f'     scatter new at every reading would give {white[1, 0]:.2f}, in 999 of 1,000 records below {np.quantile(q, .999):.2f}; measured: ' + ', '.join(f'{n} {m[1, 0]:.2f}' for n, m in M.items()))
    G = [(f, t) for f in np.arange(0, 4.6, .5) for t in (.03, .05, .1, .2, .3, .5, 1.)]; E = [expected(lambda x: np.exp(-x/t)*np.cos(2*np.pi*f*x)) for f, t in G]
    for n, m in list(M.items()) + [('all four together', np.mean(list(M.values()), 0))]:
        d = [np.sqrt(np.mean((e - m)**2)) for e in E]; b = int(np.argmin(d)); print(f'     {n:18s} closest: rhythm of {G[b][0]:g} Hz that forgets itself in {G[b][1]:g} s (misfit {d[b]:.2f}; scatter new at every reading: misfit {np.sqrt(np.mean((white - m)**2)):.2f})')
    print('     does the record fit? Share of 1,000 made-up records of each kind that lie at least as far from their own expected values as the measured one (small = does not fit)')
    for f, t in ((0, None), (0, .1), (0, .2), (0, .3), (0, 1.), (1., .2), (1.5, .2), (2., .2), (2.5, .2)):
        rho = (lambda x: float(x == 0)) if t is None else (lambda x: np.exp(-x/t)*np.cos(2*np.pi*f*x)); e = expected(rho); L = np.linalg.cholesky(rho_matrix(rho, len(T))); far = [np.sqrt(np.mean((measured(L @ r.standard_normal(len(T))) - e)**2)) for _ in range(1000)]
        print(f"       {'new at every reading' if t is None else f'slow, {t:g} s' if not f else f'rhythm {f:g} Hz, {t:g} s':22s}" + ', '.join(f'{n} {np.mean(np.array(far) >= np.sqrt(np.mean((m - e)**2))):.3f}' for n, m in M.items()))
    h = np.arange(-5, 6); X = np.vander(h[h != 0], 3); c = np.zeros(11); c[h != 0] = -np.linalg.pinv(X)[2]; c[5] = 1; size = lambda rho: np.sqrt(sum(c[i]*c[j]*rho(abs(i - j)*.1) for i in range(11) for j in range(11))/(c @ c))
    print(f'     the size of the scatter (2.2 mrad/s) was read with a smooth curve through 1 s; for a rhythm of 2 Hz that reading is {size(lambda t: np.exp(-t/TAU)*np.cos(4*np.pi*t)):.2f} times the true size, for 1.5 Hz {size(lambda t: np.exp(-t/TAU)*np.cos(3*np.pi*t)):.2f} times')
    S = pickle.load(open(sys.argv[1], 'rb'))
    with Pool(4) as p: R = np.array(p.map(job, S, chunksize=4)); Q = np.array(p.map(kinder, S, chunksize=4))
    np.savez_compressed(A.os.path.join(A.HERE, 'scatter_like_the_record.npz'), errors=R.astype(np.float32), kinder=Q.astype(np.float32))
    print(f'\n2. Rough signals, same size of the scatter, but swinging with a rhythm that forgets itself in {TAU} s. Shovels that pass, of {len(S)}, electric power / torque value')
    for k, w in enumerate(A.SETS):
        print(f'  {w}\n' + ' '*24 + ''.join(f'{x:>22s}' for x in list(D.FILTERS[:4]) + [f'average, waits {len(D.bell(b))//2*D.TS:.2f} s' for b in AVERAGE]))
        for n, f in enumerate(FREQ): print(f"     {f'{f:g} Hz' if f else 'no rhythm, only slow':19s}" + ''.join(f"{' / '.join(f'{x:4d}' for x in (R[:, n, :, k, m] <= 10).sum(0)):>22s}" for m in range(4 + len(AVERAGE))))
    print('\n3. The same, but the filter at once may get a new setting for this scatter (best of ' + ', '.join(f'{b:g}' for b in AGAIN) + ' rad/s, chosen afterwards): weaker signal')
    K = (R[..., 4 + len(AVERAGE):] <= 10).sum(0).min(1).reshape(len(FREQ), 2, 2, len(AGAIN))
    for k, w in enumerate(A.SETS):
        for g in range(2): print(f'     {w:34s}{D.FILTERS[g + 1]:21s}' + ', '.join(f"{f'{f:g} Hz' if f else 'no rhythm'}: {K[n, k, g].max()} ({AGAIN[int(K[n, k, g].argmax())]:g})" for n, f in enumerate(FREQ)))
    print('\n4. Rhythm of 2 Hz, other sizes of the scatter, settings of the test\n' + ' '*58 + ''.join(f'{x:>22s}' for x in D.FILTERS))
    for k, w in enumerate(A.SETS):
        print(f'  {w}')
        for n, c in enumerate(KINDER): print(f'     {c:53s}' + ''.join(f"{' / '.join(f'{x:4d}' for x in (Q[:, n, :, k, f] <= 10).sum(0)):>22s}" for f in range(5)))
