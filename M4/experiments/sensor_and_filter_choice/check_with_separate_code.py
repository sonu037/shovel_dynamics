# Check with separate code: what the sensors read, the five filters and the way to the digging force, calculated a second time in another way.
#   python check_with_separate_code.py <start number> <shovels> <random_shovels.npz>                                  the shovels in Python
#   python check_with_separate_code.py matlab <matlab_shovels_30_per_second.mat> <matlab_against_python.npz>         the same shovels in Simscape
# The same shovels, calibrations, digging runs, motor signals and random numbers are drawn again with the code of the test (shovel, motors and calibration were
# checked and audited in their own tests). Written again here, from the drawing of the shovel instead of the project's equations: the rope geometry, the handle
# position from the motors, the momentum balance, all five filters (step by step in time instead of transfer functions), their -3 dB points, and the force at
# the tooth tip. Compared: every error at the fixed settings, and the shovels that pass.
import json, os, sys, time
from multiprocessing import Pool
os.environ.setdefault('OMP_NUM_THREADS', '1')
import numba as nb                                                     # noqa: E402
import numpy as np                                                     # noqa: E402
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'design'))
import digging_shovels as D                                            # noqa: E402  only for the draws and the motor signals
GRAVITY, DT, SETTING = 9.80665, 1/30, json.load(open(os.path.join(HERE, 'design', 'filter_settings.json')))
SETS, FILTERS = list(SETTING['quiet']), list(SETTING['quiet']['motors only'])
# typed from the plan: scatter of handle speed [rad/s], hoist speed [rad/s of the handle], crowd speed [m/s], drive forces [share of the rated force, or N]
SCATTER = {'quiet': (.00077, 0., 0., .005), 'rough': (.0022, .0022, .0014, 20000.)}
COUNT_H, COUNT_C = 2*np.pi*.985/32.4, 2*np.pi*.340/48.6                # rope and crowd travel per turn of the motor [m]


# ------------------------------------------------------------------ geometry from the drawing, complex numbers x + iy
def rope_length(q, d, S):
    """Rope from the bail to the wheel at the end of the boom, plus the part that lies on the wheel (up to a constant)."""
    bail = (d + S['datum'] + 1j*S['hb'])*np.exp(1j*q) - S['LBS']*np.exp(1j*S['boom']); D_ = np.abs(bail); return np.sqrt(D_*D_ - S['Rs']**2) - S['Rs']*(np.angle(bail) + np.arccos(S['Rs']/D_))


def levers(q, d, S, h=1e-5):
    """Rope taken in by a small turn and by a small slide of the handle."""
    return -(rope_length(q + h, d, S) - rope_length(q - h, d, S))/2/h, -(rope_length(q, d + h, S) - rope_length(q, d - h, S))/2/h


def angle_from_motors(taken, crowd, S, q0, d0):
    """Handle angle for which the rope is shorter by 'taken' and the pinion has moved the handle by 'crowd': halving an interval."""
    want = rope_length(q0, d0, S) - taken; lo, hi = np.full(len(taken), q0 - 1.2), np.full(len(taken), q0 + 1.2); at = lambda q: rope_length(q, d0 + crowd + S['Rp']*(q - q0), S)
    for _ in range(50):
        mid = (lo + hi)/2; long = at(mid) > want; lo = np.where(long, mid, lo); hi = np.where(long, hi, mid)
    q = (lo + hi)/2; return q, d0 + crowd + S['Rp']*(q - q0)


# ------------------------------------------------------------------ filters, step by step. p: momentum, k: known force; the load is dp/dt - k
@nb.njit(cache=True)
def observer(p, k, band, fine=60):
    """dL/dt = band (dp/dt - k - L), solved with small steps between two readings."""
    L = np.empty(len(p)); x = -k[0]; L[0] = x; h = DT/fine
    for n in range(1, len(p)):
        rise = (p[n] - p[n - 1])/DT
        for j in range(fine):
            known = k[n - 1] + (j + .5)/fine*(k[n] - k[n - 1]); x = (x*(1 - band*h/2) + band*h*(rise - known))/(1 + band*h/2)
        L[n] = x
    return L


@nb.njit(cache=True)
def low_pass(raw, band):
    """Two poles, written out by hand (Butterworth, bilinear transform)."""
    c = 1/np.tan(band*DT/2); s = 1 + np.sqrt(2.)*c + c*c; a1, a2 = 2*(1 - c*c)/s, (1 - np.sqrt(2.)*c + c*c)/s; y = np.empty(len(raw)); x1 = x2 = y1 = y2 = raw[0]
    for n in range(len(raw)):
        v = (raw[n] + 2*x1 + x2)/s - a1*y1 - a2*y2; x2 = x1; x1 = raw[n]; y2 = y1; y1 = v; y[n] = v
    return y


def gain(order, ratio):
    """Gain of the Kalman filter after it has settled: the covariance is stepped forward until it stays the same."""
    F = np.array([[1, DT, DT*DT/2], [0, 1, DT], [0, 0, 1.]])[:order, :order]; Q = np.zeros((order, order)); Q[-1, -1] = (ratio*DT)**2; P = np.eye(order)*max(1, ratio)**2
    for _ in range(200000):
        A = F @ P @ F.T + Q; K = A[:, 0]/(A[0, 0] + 1); N = A - np.outer(K, A[0]); N = (N + N.T)/2
        if np.abs(N - P).max() <= 1e-14*np.abs(N).max(): break
        P = N
    return F, K


def answer_to_a_wave(order, ratio, band):
    """Size of the load that the filter shows when the momentum is a wave of 'band' rad/s, against the true size."""
    F, K = gain(order, ratio); A = F - np.outer(K, F[0]); return abs(np.linalg.solve(np.eye(order) - A*np.exp(-1j*band*DT), K.astype(complex))[1])/band


_keep = {}


def kalman_gain(order, band):
    if (order, band) not in _keep:
        lo, hi = np.log(1e-3), np.log(1e9)
        for _ in range(60):
            mid = (lo + hi)/2; lo, hi = (mid, hi) if answer_to_a_wave(order, np.exp(mid), band) < np.sqrt(.5) else (lo, mid)
        _keep[order, band] = tuple(np.ascontiguousarray(x) for x in gain(order, np.exp((lo + hi)/2)))
    return _keep[order, band]


@nb.njit(cache=True)
def kalman(p, k, F, K):
    m = len(K); x = np.zeros(m); x[0] = p[0]; x[1] = -k[0]; L = np.empty(len(p)); L[0] = x[1]
    for n in range(1, len(p)):
        x = F @ x; x[0] += DT*(k[n] + k[n - 1])/2; x = x + K*(p[n] - x[0]); L[n] = x[1]
    return L


def half_length(band):
    """Half length [s] of a bell (1 + cos)/2 that shows a wave of 'band' rad/s with 0.7071 of its size: closed formula of the bell, corrected on the readings."""
    lo, hi = 1.01*DT, 60.

    def shown(T):
        t = np.arange(-int(T/DT) - 1, int(T/DT) + 2)*DT; w = np.where(np.abs(t) < T, 1 + np.cos(np.pi*t/T), 0.); return (w*np.cos(band*t)).sum()/w.sum()
    for _ in range(60):
        mid = (lo + hi)/2; lo, hi = (mid, hi) if shown(mid) > np.sqrt(.5) else (lo, mid)
    return (lo + hi)/2


@nb.njit(cache=True)
def average(raw, T):
    """The load at reading n from the values of dp/dt - k in the middle between two readings, before and after it. Outside the record the last value stays."""
    N = len(raw); m = int(T/DT) + 1; bell = np.array([1 + np.cos(np.pi*j*DT/T) if abs(j*DT) < T else 0. for j in range(-m, m + 1)]); bell /= bell.sum(); y = np.empty(N)
    for n in range(N):
        s = 0.
        for j in range(-m, m + 1): s += bell[j + m]*raw[min(max(n + j, 0), N - 1)]
        y[n] = s
    for n in range(N - 1): y[n] = (y[n] + y[n + 1])/2
    return y


def load(name, band, p, k):
    raw = np.empty(len(p)); raw[1:] = np.diff(p)/DT - (k[1:] + k[:-1])/2
    if name == 'low-pass': raw[0] = -k[0]; return low_pass(raw, band)
    if name == 'average that waits': raw[0] = raw[1]; return average(raw, _keep.setdefault(('bell', band), half_length(band)))
    return observer(p, k, band) if name == 'observer' else kalman(p, k, *kalman_gain(2 if 'load' in name else 3, band))


# ------------------------------------------------------------------ what is read, and the digging force
def slow(x, band=10.):
    """One pole, bilinear transform, starts at its first value."""
    c = 1/np.tan(band*DT/2); y = np.empty(len(x)); a, b = x[0], x[0]
    for n, v in enumerate(x): b = ((v + a) - (1 - c)*b)/(1 + c); a = v; y[n] = b
    return y


def back(x):
    y = np.zeros(len(x)); y[1:] = (x[1:] - x[:-1])/DT; return y


def errors(s):
    """Error of the digging force [%] for every motor signal, noise case, sensor set and filter at its fixed setting."""
    o, setup, out = s['o'], s['o']['setup'], np.empty((2, 2, len(SETS), len(FILTERS))); n = len(o['t']); d0, q0 = setup['d0'], setup['q0']; true = o['Fx'] + 1j*o['Fy']; t = np.arange(n)*DT
    on = (t > 24 - 1e-6) & (t < 72 - 1e-6) & (np.abs(true) > .1*s['largest'])
    for i, (signal, E) in enumerate(s['Q'].items()):
        for j, (case, (gyro, hoist, crowd, force)) in enumerate(SCATTER.items()):
            r = np.random.default_rng([*s['noise'], j]); F = {k: s['F'][signal][k] + r.standard_normal(n)*(force if force > 1 else force*s['K'][k]['FN']*s['wrong'][k]) for k in ('hoist', 'crowd')}; seed = int(r.integers(1 << 62))
            Fh, Fc = F['hoist']*E['kh'], F['crowd']*E['kc']
            for k, which in enumerate(SETS):
                r = np.random.default_rng(seed); counts = r.choice((1024, 2048, 4096, 8192)); zero = r.uniform(-.1, .1); ph, pc = r.random(), r.random(); nh, nc = r.standard_normal(n), r.standard_normal(n); a, b = r.standard_normal(), r.standard_normal(); ng = r.standard_normal(n); pl = r.random()
                ch, cc = COUNT_H/counts, COUNT_C/counts; hang = setup['T0']/setup['K']; xh = ch*np.rint(o['xh']/ch + ph) + hang + zero; xc = cc*np.rint(o['xc']/cc + pc); vh = back(xh) + levers(o['q'], o['d'], E)[0]*hoist*nh; vc = back(xc) + crowd*nc
                if which.startswith('motors only'):
                    if which.endswith('corrected'):
                        rope = slow(Fh - E['muh']*np.abs(Fh)*np.tanh(vh/.05))/(setup['K']*np.exp(.3*b)); xh, turn_speed = xh - rope, vh - back(rope)
                    else:
                        turn_speed = vh
                    q, d = angle_from_motors(xh, xc, E, q0, d0); la, lb = levers(q, d, E); w, u = np.linalg.solve(np.stack([np.stack([la, lb], -1), np.stack([np.full(n, -E['Rp']), np.ones(n)], -1)], -2), np.stack([turn_speed, vc], -1)[..., None])[..., 0].T
                else:
                    q, w = o['q'] + np.radians(.5)*a, o['qd'] + gyro*ng
                    if which.startswith('motors and'):
                        d = d0 + xc + E['Rp']*(q - q0); u = vc + E['Rp']*w; la, lb = levers(q, d, E)
                    else:
                        d = .001*np.rint(o['d']/.001 + pl); u = back(d); la, lb = levers(q, d, E); vh, vc = la*w + lb*u, u - E['Rp']*w
                # momentum of handle and dipper as one body, in the frame of the house; drives with their own speeds
                turn = np.exp(1j*q); arm = (d + E['c'] + 1j*E['hM'])*turn; speed = (u + 1j*w*(d + E['c'] + 1j*E['hM']))*turn; mv = E['Md']*speed; eps = E['eps']
                p1 = E['Izz']*w + (np.conj(arm)*mv).imag + la*E['Mh']*vh - E['Rp']*E['Mc']*vc; p2 = (np.conj(turn)*mv).real + lb*E['Mh']*vh + E['Mc']*vc
                # the shovel stood level when it dug; the ground tilt that nobody knows enters here, turned the other way
                rope, rack = Fh - E['muh']*np.abs(Fh)*np.tanh(vh/eps), Fc - E['muc']*np.abs(Fc)*np.tanh(vc/eps); weight = -1j*np.exp(1j*s['P']['tilt'])*E['Md']*GRAVITY
                k1 = la*rope - E['Rp']*rack + (np.conj(arm)*weight).imag - E['fv3']*w - E['fc3']*np.tanh(w/eps) + back(la)*E['Mh']*vh
                k2 = lb*rope + rack + (np.conj(turn)*weight).real + w*(np.conj(turn)*mv).imag - E['fv4']*u - E['fc4']*np.tanh(u/eps) + back(lb)*E['Mh']*vh
                tip = (d + 1.5 + 2.318 - .55j)*turn; A = np.stack([np.stack([-tip.imag, tip.real], -1), np.stack([turn.real, turn.imag], -1)], -2)
                for f, name in enumerate(FILTERS):
                    band = SETTING[case][which][name]; X = np.linalg.solve(A, np.stack([load(name, band, p1, k1), load(name, band, p2, k2)], -1)[..., None])[..., 0]; out[i, j, k, f] = 100*np.sqrt(np.mean(np.abs(X[:, 0] + 1j*X[:, 1] - true)[on]**2))/s['largest']
    return out


def job(a):
    start, i, S, names = a; s = D.shovel(start, i)
    if S is not None: s['o'].update({n: S[:len(s['o']['t']), names.index(n)].astype(float) for n in names if n != 't'})      # the digging run of Simscape instead of the one in Python
    D.motor_forces([s]); return errors(s)


if __name__ == '__main__':
    t0 = time.time(); z = np.load(sys.argv[3])
    if sys.argv[1] == 'matlab':
        from scipy.io import loadmat
        M = loadmat(sys.argv[2], simplify_cells=True); names = [str(x) for x in M['names']]; start = int(M['start']); number = z['number']; A = z['matlab'][..., 0]; todo = [(start, int(i), M['signals'][:, :, k], names) for k, i in enumerate(number)]
    else:
        start = int(sys.argv[1]); where = np.flatnonzero(z['number'] < int(sys.argv[2])); number = z['number'][where]; todo = [(start, int(i), None, None) for i in number]
        A = np.stack([[[[z['errors'][where, i, j, k, f, D.SETTINGS.index(SETTING[c][s][name])] for f, name in enumerate(FILTERS)] for k, s in enumerate(SETS)] for j, c in enumerate(SCATTER)] for i in range(2)]).transpose(4, 0, 1, 2, 3)
    with Pool(4) as p:
        B = np.array(p.map(job, todo, chunksize=2))
    gap = np.abs(A - B); print(f'{len(number)} shovels, {gap.size} errors: largest difference {gap.max():.4f}, 99 % below {np.quantile(gap, .99):.4f} (errors in % of the largest digging force)'); pa, pb = (A <= 10).sum(0), (B <= 10).sum(0)
    for f, name in enumerate(FILTERS): print(f'  {name:22s} largest difference {gap[..., f].max():.4f}, shovels that pass differ by at most {np.abs(pa - pb)[..., f].max()}')
    ok = np.quantile(gap, .99) <= .05 and np.abs(pa - pb).max() <= max(1, .002*len(number)); print(f"{'PASS' if ok else 'FAIL'}   {time.time() - t0:.0f} s"); sys.exit(0 if ok else 1)
