# Random shovels that are calibrated with a known weight and then dig, with hits. Which filter and which sensors read the digging force?
# Shared by all scripts of this folder. DESIGN CALCULATION in Python, not an experiment and not a result. Plan: ../test_plan.md.
# Imported and not edited, all audited: the shovel (M2/experiments/09_rope_rack_plant), its motors (M5/experiments/01_which_motor_signals), the calibration
# (M5/experiments/02_which_calibration), the encoders, the handle sensors and three of the filters (M4/experiments/sensor_comparison_test).
# New here: hits while digging, one more Kalman filter, and an average that waits for later readings. Units: metre, kilogram, newton, radian, second.
import os, sys
os.environ.setdefault('OMP_NUM_THREADS', '1')
from pathlib import Path
import numpy as np
from scipy import signal
from scipy.integrate import solve_ivp
from scipy.linalg import solve_discrete_are
from scipy.optimize import brentq
TOP = Path(__file__).resolve().parents[4]
sys.path[:0] = [str(TOP/p) for p in ('M5/experiments/02_which_calibration/design', 'M4/experiments/sensor_comparison_test/design')]
import random_shovels_calibrated as rc                                 # noqa: E402  the calibration test
from calibration import SIGNALS, calibrate, cm, join, known_sizes      # noqa: E402
from motor_and_drive import read                                       # noqa: E402
import sensor_models_and_filters as m                                  # noqa: E402  the sensor comparison test
rm, rs, g = rc.rm, rc.rs, cm.g
assert m.g is g
FS, TS = m.FS, m.TS                                                    # 30 readings per second
FROM, TO, END = 24.0, 72.0, 74.0                                       # judged: one full period of the motion; 2 s more, for the average that waits
CALIBRATION, DATA = '4. steel weight', 'rough'                         # the answer of the calibration test for a shovel whose sizes are only roughly known
HITS, FINE = 6, 100.0                                                  # hits in 48 s; points per second of the load table
SHARE = (.1, .5)                                                       # size of a hit, share of the smooth part of the digging force


# ------------------------------------------------------------------ one shovel: calibrated, then it digs
def draw_motion(r):
    """Motions as in the calibration test: angle inside -40 to 0 degrees, crowd travel 7.0 to 8.5 m, any phase; crowd below 0.7 m/s, handle below 0.19 rad/s."""
    while True:
        qa, da, kq, kd = r.uniform(12, 20), r.uniform(.5, .75), int(r.integers(1, 4)), int(r.integers(2, 6))
        mm = (r.uniform(-40 + qa, -qa), qa, kq, r.uniform(0, 2*np.pi), r.uniform(7 + da, 8.5 - da), da, kd, r.uniform(0, 2*np.pi)); z = cm.motion(mm, FINE)
        if kq != kd and np.abs(z['dd']).max() < .7 and np.abs(z['qd']).max() < .19:
            return mm, z


def reference(t, mm):
    """The motion mm as the drives are told to follow it, with the audited soft start."""
    qm, qa, kq, pq, dm, da, kd, pd = mm; qm, qa = np.radians(qm), np.radians(qa); a, ad = g.ramp(t); u, v = kq*g.W0*t + pq, kd*g.W0*t + pd
    return qm + a*qa*np.sin(u), ad*qa*np.sin(u) + a*qa*kq*g.W0*np.cos(u), dm + a*da*np.sin(v), ad*da*np.sin(v) + a*da*kd*g.W0*np.cos(v)


def load_with_hits(r, z, share=SHARE):
    """Digging force at the tooth tip that always resists the motion, plus hits in the same direction. Largest force 200 to 600 kN; hits: edges of 0.05 to
    0.5 s, 0.3 to 2 s long. Returns the table (Fx, Fy) over 48 s, the largest force and the times at which a hit starts or ends."""
    largest, part = r.uniform(200e3, 600e3), r.uniform(*share); x, y = cm.digging_load(z['q'], z['qd'], z['d'], z['dd'], 1., np.abs(z['qd']).max()); size, t, extra, edges = np.hypot(x, y), z['t'], 0*z['t'], []
    for t0 in r.choice(t[size > .5], HITS):
        e, hold = r.uniform(.05, .5), r.uniform(.3, 2.); a = (t - t0) % g.TP; u, d = np.clip(a/e, 0, 1), np.clip((a - e - hold)/e, 0, 1)
        extra = np.maximum(extra, .5*(np.cos(np.pi*d) - np.cos(np.pi*u))); edges += [t0, t0 + e + hold]
    f = 1 + part*extra; k = largest/(size*f).max(); return (x*f*k, y*f*k), largest, FROM + (np.array(edges) - FROM) % g.TP


def dig(P, mm, table, tol=1e-7):
    """The audited shovel, its rope stretches, follows the motion mm against the load table from 0 to 74 s. Read 30 times per second."""
    keep = g.load, g.reference; g.load = lambda t, name: tuple(g.ramp(t)[0]*cm.from_table(t, f) for f in table); g.reference = reference
    try:
        S = g.plant_setup(P, mm); rhs, parts = g.make_rhs(P, S, mm, 'digging', 'tip'); t = np.arange(int(round(END*FS)))/FS
        s = solve_ivp(rhs, (0, END), [S['q0'], 0., S['d0'], 0., 0., 0., 0., 0.], method='LSODA', t_eval=t, rtol=tol, atol=tol, max_step=.02); assert s.success, s.message
        X = s.y; p = np.array([parts(a, X[:, i]) for i, a in enumerate(t)]).T
    finally:
        g.load, g.reference = keep
    return with_crowd(dict(t=t, q=X[0], qd=X[1], d=X[2], dd=X[3], xh=X[4], vh=X[5], T=p[5], Fh=p[6], Fm=p[7], Fx=p[9], Fy=p[10], setup=S), P)


def with_crowd(o, P):
    S = o['setup']; return dict(o, xc=o['d'] - P['Rp']*o['q'] - (S['d0'] - P['Rp']*S['q0']), vc=o['dd'] - P['Rp']*o['qd'])


def shovel(start, i, share=SHARE, tables=False):
    """Shovel number i, drawn and calibrated with the code of the calibration test, then one digging run with hits.
    P: the shovel on the day of digging; Q: what we believe about it after the calibration; o: its signals; wrong: error of the two gear factors.
    tables: also the wanted motion and the table of the digging force, for MATLAB."""
    s = rc.draw(start, i, 'normal'); rc.read_motors([s]); r = np.random.default_rng([start, i, 2]); tilt, change = rc.WORLDS['normal']
    for _ in range(2):                                                 # the same random numbers as in rc.draw; the second round is the day of digging
        P = dict(s['P'], tilt=np.radians(tilt)*r.normal())
        for k in rc.FRICTION:
            P[k] *= float(np.exp(change*r.normal()))
        hot = {k: r.uniform(.8, 1.2) for k in rm.DRIVES}
    E = known_sizes(s['P'], s['e'], DATA); wrong = {k: float(np.exp(rc.GEAR[DATA]*s['gear'][k])) for k in rm.DRIVES}; Q = {}
    for name in SIGNALS:
        part = lambda key, n=None: join([a['o'] for a in s['items'][key][:n]], [{k: a['F'][name][k]*wrong[k] for k in rm.DRIVES} for a in s['items'][key][:n]])
        Q[name] = calibrate(CALIBRATION, E, DATA, {0.: part(('calibration', 0.), 3), rc.LIGHT: part(('calibration', rc.LIGHT))})
    r = np.random.default_rng([start, i, 7]); P['EA'] = float(np.exp(r.uniform(np.log(1.4e8), np.log(5.4e8)))); tries = 0
    while True:                                                        # drawn again if the rope would go slack or a drive would pass its stall force
        tries += 1; mm, z = draw_motion(r); table, largest, edges = load_with_hits(r, z, share); f = cm.forces(z, P, *table, z['d'] + 1.5 + cm.TIP[0], cm.TIP[1])
        if f['T'].min() > 0 and f['Fh'].max() < 1.54e6 and np.abs(f['Fm']).max() < 745e3:
            o = dig(P, mm, table)
            if o['T'].min() > 0 and o['Fh'].max() < 1.54e6 and np.abs(o['Fm']).max() < 745e3:
                break
    return dict(P=P, Q=Q, o=o, M=s['M'], K=s['K'], hot=hot, wrong=wrong, largest=largest, edges=edges, tries=tries, noise=[start, i, 8], **(dict(motion=mm, table=table) if tables else {}))


def motor_forces(shovels):
    """Adds F[signal][drive]: hoist and crowd force read from the two motor signals [N], without random noise (added per noise case)."""
    every = [dict(s, digging=s['o']) for s in shovels]; keep = rs.FS; rs.FS = FS
    try:
        rm.all_drives(every, 'digging'); rm.all_drives(every, 'digging', corrected=True)
    finally:
        rs.FS = keep
    for s, a in zip(shovels, every):
        n = len(s['o']['t']); R = {k: read(a['digging signals'][k], a['digging corrected'][k]['inside'], np.zeros(n), s['K'][k], s['hot'][k], np.zeros((4, n)), TS) for k in rm.DRIVES}
        s['F'] = {name: {k: R[k][way]*s['wrong'][k] for k in rm.DRIVES} for name, way in SIGNALS.items()}


# ------------------------------------------------------------------ what the sensors read
# gyro: scatter of the handle speed [rad/s]; hoist, crowd: extra scatter of the motor speeds [rad/s of the handle; m/s]; force: scatter of both drive forces,
# below 1 as a share of the rated force, otherwise [N].  quiet: data sheets of today.  rough: scatter read from the only published record of a working rope
# shovel (WK-35, Hu et al. 2025, Figure 14). Nobody has published the scatter of a hoist motor; "rough" gives it the scatter of the handle, the worst case.
NOISE = {'quiet': dict(gyro=.77e-3, hoist=0., crowd=0., force=.005), 'rough': dict(gyro=2.2e-3, hoist=2.2e-3, crowd=1.4e-3, force=20e3)}
OTHER_NOISE = {'half of the rough scatter': dict(gyro=1.1e-3, hoist=1.1e-3, crowd=.7e-3, force=10e3), 'rough, but a quiet hoist motor': dict(NOISE['rough'], hoist=0.),
               'twice the rough scatter': dict(gyro=4.4e-3, hoist=4.4e-3, crowd=2.8e-3, force=40e3)}                                           # looked at only
SETS = ('motors only', 'motors and a gyro on the handle', 'gyro and laser on the handle', 'motors only, rope stretch corrected')
ANGLE = np.radians(.5)                                                 # constant error of the angle sensor on the handle, one standard deviation


def drive_forces(s, name, noise, r):
    """Hoist and crowd force as recorded, with the random noise of the case."""
    n, c = len(s['o']['t']), noise['force']; return {k: s['F'][name][k] + r.standard_normal(n)*(c if c >= 1 else c*s['K'][k]['FN']*s['wrong'][k]) for k in rm.DRIVES}


def gentle(x, band=10.):
    b, a = signal.butter(1, band/np.pi*TS); return signal.lfilter(b, a, x, axis=0, zi=signal.lfilter_zi(b, a)[:, None]*x[:1])[0]


def motion_read(s, which, noise, r, E, Fh, zero=None):
    """Motion of the handle and of the drives as a sensor set reads it, worked out with the shovel sizes E. Fh: hoist force as read [N]."""
    o = {k: (v[:, None] if isinstance(v, np.ndarray) else v) for k, v in s['o'].items()}; n = len(o['t']); w = lambda sd: sd*r.standard_normal((n, 1)); S = dict(o['setup'])
    f = 4096/r.choice((1024, 2048, 4096, 8192)); zero = r.uniform(-.1, .1) if zero is None else zero; S['x00'] = g.rope_travel(S['q0'], S['d0'], E); c = S['d0'] - E['Rp']*S['q0']
    xh = m.steps(o['xh'], f*m.STEP_H, r.random((1, 1))) + S['T0']/S['K'] + zero; xc = m.steps(o['xc'], f*m.STEP_C, r.random((1, 1)))      # zero set on a slack rope
    vh = m.difference(xh) + g.rope(o['q'], o['d'], E)[4]*w(noise['hoist']); vc = m.difference(xc) + w(noise['crowd']); a, b, u, v = r.standard_normal(), r.standard_normal(), w(noise['gyro']), r.random((1, 1))
    if which.startswith('motors only'):
        pull = vh
        if 'stretch' in which:                                         # from the hoist force and a rope stiffness that is known to 30 %
            e = gentle(Fh - E['muh']*np.abs(Fh)*np.tanh(vh/.05))/(S['K']*np.exp(.3*b)); xh = xh - e; pull = vh - m.difference(e)
        q, d = m.handle_from_motors(xh, xc, E, S); Jq, Jd = g.rope(q, d, E)[4:]; qd = (pull - Jd*vc)/(Jq + Jd*E['Rp']); dd = vc + E['Rp']*qd
    else:
        q, qd = o['q'] + ANGLE*a, o['qd'] + u
        if which.startswith('motors and'):
            d, dd = xc + c + E['Rp']*q, vc + E['Rp']*qd
        else:                                                          # nothing from the motors but their force: the motor speeds follow from the handle
            d = m.steps(o['d'], 1e-3, v); dd = m.difference(d); Jq, Jd = g.rope(q, d, E)[4:]; vh, vc = Jq*qd + Jd*dd, dd - E['Rp']*qd
    return dict(q=q, qd=qd, d=d, dd=dd, vh=vh, vc=vc)


# ------------------------------------------------------------------ from the readings to the digging force
FILTERS = ('observer', 'low-pass', 'Kalman, steady load', 'Kalman, steady slope', 'average that waits')
AT_ONCE = FILTERS[:4]
SETTINGS = (2., 3., 4., 5., 6., 7.5, 10., 12.5, 15., 20., 25., 30., 40., 50.)      # -3 dB point [rad/s]; it means the same for all filters
_keep = {}


def balances(z, Fh, Fm, E, tilt=0.):
    """Momentum and known force of the two audited balances. The house is tilted by an angle that nobody knows."""
    (p3, k3), (p4, k4) = m.balance(z, Fh, Fm, E); W, h, a, q = E['Md']*g.G, E['hM'], z['d'] + E['c'], z['q']
    return (p3, k3 - W*((a*np.cos(q - tilt) - h*np.sin(q - tilt)) - (a*np.cos(q) - h*np.sin(q)))), (p4, k4 - W*(np.sin(q - tilt) - np.sin(q)))


def kalman_steady_load(band):
    """Kalman filter with two states, momentum and load; the load is expected to stay as it is. Fixed gain, -3 dB point at 'band'."""
    F, H = np.array([[1, TS], [0, 1.]]), np.array([[1., 0]])

    def pair(lam):
        P = solve_discrete_are(F.T, H.T, np.diag([0, (lam*TS)**2]), np.eye(1)); K = (P @ H.T/(P[0, 0] + 1)).ravel(); M = np.eye(2) - np.outer(K, [1, 0]); A, B = M @ F, np.c_[K, M @ [TS, 0]]
        n, a = signal.ss2tf(A, B[:, :1], [[0, 1]] @ A, [[0, 1]] @ B[:, :1]); k, _ = signal.ss2tf(A, B[:, 1:], [[0, 1]] @ A, [[0, 1]] @ B[:, 1:]); return (n[0], a), (np.convolve(k[0], [.5, .5]), a)
    f = lambda x: abs(signal.freqz(*pair(np.exp(x))[0], worN=[band*TS])[1][0]/band) - np.sqrt(.5); return pair(np.exp(brentq(f, np.log((band/10)**2), np.log((band*5)**2))))


def bell(band):
    """Weights of the average that waits: a smooth bell over earlier and later readings, -3 dB point at 'band'. The time to wait is half its length."""
    def w(L):
        x = np.arange(-int(np.ceil(L)), int(np.ceil(L)) + 1); u = np.where(np.abs(x) < L, np.cos(np.pi*x/2/L)**2, 0.); return u/u.sum()
    f = lambda L: (lambda u: (u*np.cos(band*TS*(np.arange(len(u)) - len(u)//2))).sum())(w(L)) - np.sqrt(.5); return w(brentq(f, 1.01, 2000.))


def prepared(name, band):
    if (name, band) not in _keep:
        _keep[name, band] = bell(band) if name == FILTERS[4] else kalman_steady_load(band) if name == FILTERS[2] else m.filter_pair({FILTERS[3]: 'Kalman'}.get(name, name), band)
    return _keep[name, band]


def smoothed(name, band, p, k):
    """The load that belongs to one balance: d(momentum)/dt - known force, smoothed. All filters work on the same two signals."""
    c = prepared(name, band)
    if name != FILTERS[4]:
        return m.run_filter(c, p, k)
    raw = np.empty_like(p); raw[1:] = np.diff(p, axis=0)/TS - .5*(k[1:] + k[:-1]); raw[0] = raw[1]; L = len(c)//2
    y = np.apply_along_axis(lambda u: np.convolve(np.pad(u, L, mode='edge'), c, 'valid'), 0, raw); return np.r_[.5*(y[1:] + y[:-1]), y[-1:]]      # raw belongs half a reading earlier


def force_error(s, z, both, name, band):
    """RMS error of the digging force in % of the largest one: while the shovel digs, and in the second after a hit starts or ends.
    Third number: by how much the largest force of the whole time is read too high (+) or too low (-) [%]."""
    o = s['o']; x, y = g.joint_to_load(*(smoothed(name, band, *b) for b in both), z['d'] + 1.5 + cm.TIP[0], cm.TIP[1], z['q']); x, y = x[:, 0], y[:, 0]
    t = o['t']; judged = (t >= FROM - 1e-9) & (t < TO - 1e-9); size = np.hypot(o['Fx'], o['Fy']); e2 = (x - o['Fx'])**2 + (y - o['Fy'])**2
    on = judged & (size > .1*s['largest']); hit = on & np.any([(t >= a) & (t < a + 1) for a in s['edges']], 0) if len(s['edges']) else on & False
    return [100*np.sqrt(np.mean(e2[k]))/s['largest'] if k.any() else np.nan for k in (on, hit)] + [100*(np.hypot(x, y)[judged].max()/size[judged].max() - 1)]


def all_errors(s, cases=NOISE, first=0, filters=FILTERS, settings=SETTINGS):
    """Numbers of force_error for every motor signal, noise case, sensor set, filter and setting. The same noise for every set and filter.
    first: number of the first noise case, so that other cases get other random numbers."""
    out = np.full((len(SIGNALS), len(cases), len(SETS), len(filters), len(settings), 3), np.nan)
    for (i, name), (j, noise) in ((a, b) for a in enumerate(SIGNALS) for b in enumerate(cases.values())):
        r = np.random.default_rng([*s['noise'], first + j]); F = drive_forces(s, name, noise, r); E = s['Q'][name]; Fh, Fm = F['hoist'][:, None]*E['kh'], F['crowd'][:, None]*E['kc']; seed = int(r.integers(1 << 62))
        for k, which in enumerate(SETS):
            z = motion_read(s, which, noise, np.random.default_rng(seed), E, Fh); both = balances(z, Fh, Fm, E, s['P']['tilt'])
            out[i, j, k] = [[force_error(s, z, both, f, w) for w in settings] for f in filters]
    return out


def best_possible(s):
    """The same reading with the true motion, no noise and hardly any smoothing: what the motor signals and the calibrated shovel model cost by themselves."""
    z = m.exact({k: (v[:, None] if isinstance(v, np.ndarray) else v) for k, v in s['o'].items()}); out = []
    for name, E in s['Q'].items():
        F = s['F'][name]; out.append(force_error(s, z, balances(z, F['hoist'][:, None]*E['kh'], F['crowd'][:, None]*E['kc'], E, s['P']['tilt']), FILTERS[4], 50.))
    return np.array(out)
