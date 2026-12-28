# Sensor comparison test: the two sensor cases, the load estimator at 30 Hz and the three filters.
# Used by the design, test and run scripts of this folder. Written 23 Dec 2026 for ../test_plan.md.
#
# The shovel is the audited rope and rack model (M2/experiments/09_rope_rack_plant). Its Python version is imported,
# not copied and not changed. New here: sudden load changes, the sensors, sampling at 30 Hz and the filters.
# Symbols as in rope_rack_shovel_model.py: q handle angle, d crowd position d4, xh and xc hoist and crowd travel
# at the motors, vh and vc their speeds, Fh and Fm the hoist and crowd drive forces.
import math
import sys
from pathlib import Path
import numpy as np
from scipy import signal
from scipy.optimize import brentq

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / 'M2/experiments/09_rope_rack_plant/design'))
import rope_rack_shovel_model as g   # noqa: E402

LOG, FS = 300.0, 30.0                 # rate of the saved signals and of the estimator [Hz]
TS = 1/FS
WINDOW = (24.0, 72.0)                 # one full 48 s period, as in the audited experiment
BAND = 20.0                           # -3 dB point shared by the filters [rad/s]
SHOVELS = {'geometry only': g.L1, 'with drives': g.L2}

# ------------------------------------------------------------------ load: slow sine, or the same with sudden changes
PULSE_START = (26.0, 34.0, 42.0, 50.0, 58.0, 66.0)   # [s]
PULSE_EDGE = (0.05, 0.5, 0.05, 0.5, 0.05, 0.5)       # rise and fall time [s]
PULSE_HOLD, PULSE_SIZE = 2.0, 50e3                   # [s], [N] in -x and in -y


def pulses(t):
    """Share 0 to 1 of the extra force (smooth edges: half cosine)."""
    y = np.zeros_like(np.asarray(t, float))
    for t0, e in zip(PULSE_START, PULSE_EDGE):
        up = np.clip((t - t0)/e, 0, 1); down = np.clip((t - t0 - e - PULSE_HOLD)/e, 0, 1)
        y = y + 0.5*(1 - np.cos(np.pi*up)) - 0.5*(1 - np.cos(np.pi*down))
    return y


def edge_seconds(t):
    """True in the first second after every start or end of a pulse edge."""
    k = np.zeros(len(t), bool)
    for t0, e in zip(PULSE_START, PULSE_EDGE):
        for a in (t0, t0 + e + PULSE_HOLD):
            k |= (t >= a) & (t < a + 1.0)
    return k


_slow = g.load


def _with_pulses(t, name):
    if name != 'XY and pulses':
        return _slow(t, name)
    Fx, Fy = _slow(t, 'XY'); p = float(pulses(t))
    return Fx - PULSE_SIZE*p, Fy - PULSE_SIZE*p


g.load = _with_pulses


def simulate(P, load='XY', where='tip', motion='D', max_step=None):
    """Python shovel, all samples from t = 0 at 300 Hz."""
    keep = g.solve_ivp
    if load == 'XY and pulses' or max_step:                 # small steps, so that no edge is stepped over
        g.solve_ivp = lambda *a, **k: keep(*a, **{**k, 'max_step': max_step or 0.01})
    try:
        return g.simulate(P, motion, load, where, tw=0.0)
    finally:
        g.solve_ivp = keep


# ------------------------------------------------------------------ sensors
INERTIAL = dict(gyro=5.5e-3,          # speed noise of the handle, rms [rad/s]
                angle=math.radians(0.5),   # constant angle error, one standard deviation [rad]
                laser=1e-3)           # step of the distance laser [m]
ENCODER = dict(counts=4096, hoist_ratio=32.4, drum=0.985, crowd_ratio=48.6, pinion=0.340)
STEP_H = 2*math.pi*ENCODER['drum']/ENCODER['hoist_ratio']/ENCODER['counts']       # one count as rope travel [m]
STEP_C = 2*math.pi*ENCODER['pinion']/ENCODER['crowd_ratio']/ENCODER['counts']     # one count as crowd travel [m]


def at_30Hz(o):
    k = slice(None, None, int(round(LOG/FS)))
    s = {a: o[a][k][:, None] for a in ('t', 'q', 'qd', 'd', 'dd', 'xh', 'vh', 'Fh', 'Fm', 'Fx', 'Fy', 'T')}
    P = o['P']
    s['xc'] = s['d'] - P['Rp']*s['q'] - (o['setup']['d0'] - P['Rp']*o['setup']['q0'])
    s['vc'] = s['dd'] - P['Rp']*s['qd']
    return s


def steps(x, size, phase=0.0):
    return x if not size else size*np.round(x/size + phase)


def difference(x):
    y = np.empty_like(x); y[1:] = np.diff(x, axis=0)/TS; y[0] = 0.0
    return y


def handle_sensors(s, P, rng, n, gyro=0.0, angle=0.0, laser=0.0, laser_speed=True, from_angle=0.0):
    """Inertial sensor on the saddle block and a laser on the handle; n records.
    from_angle > 0: the speed is not the gyro but the difference of the angle with this noise (rms, rad)."""
    N = len(s['t'])
    q = s['q'] + angle*rng.standard_normal((1, n))
    qd = s['qd'] + gyro*rng.standard_normal((N, n))
    if from_angle:
        q = q + from_angle*rng.standard_normal((N, n)); qd = difference(q)
    d = steps(s['d'] + np.zeros((1, n)), laser, rng.random((1, n)))
    d = d - (laser*(rng.random((1, n)) - 0.5) if laser else 0.0)
    dd = difference(d) if laser_speed else s['dd'] + np.zeros((1, n))
    _, _, _, _, Jq, Jd = g.rope(q, d, P)
    return dict(q=q, qd=qd, d=d, dd=dd, vh=Jq*qd + Jd*dd, vc=dd - P['Rp']*qd)


def motor_sensors(s, P, S, rng, n, step_h=0.0, step_c=0.0, slack_zero=False, zero_error=0.0, K=None, exact_speed=False):
    """Encoders on the hoist and crowd motors. Handle position from a rope that does not stretch, or (K given) from a
    rope of stiffness K whose stretch follows from the measured hoist force.
    slack_zero: the hoist encoder was set to zero on an unloaded rope, so the whole stretch T/K is unseen (audit of the rope
    and rack model, finding 9). Otherwise it was set with the empty dipper hanging on it, which hides T0/K.
    zero_error: further constant error of the zero [m], for example a rope that has become longer in use."""
    xh = steps(s['xh'] + np.zeros((1, n)), step_h, rng.random((1, n))) + (S['T0']/S['K'] if slack_zero else 0.0) + zero_error
    xc = steps(s['xc'] + np.zeros((1, n)), step_c, rng.random((1, n)))
    vh = s['vh'] + np.zeros((1, n)) if exact_speed else difference(xh)
    vc = s['vc'] + np.zeros((1, n)) if exact_speed else difference(xc)
    stretch = 0.0 if K is None else (rope_force(s['Fh'], vh, P) - (0.0 if slack_zero else S['T0']))/K
    q, d = handle_from_motors(xh - stretch, xc, P, S)
    if exact_speed and K is None:
        _, _, _, _, Jq, Jd = g.rope(q, d, P)
        qd = (vh - Jd*vc)/(Jq + Jd*P['Rp']); dd = vc + P['Rp']*qd
    else:
        qd, dd = difference(q), difference(d)
    return dict(q=q, qd=qd, d=d, dd=dd, vh=vh, vc=vc)


def handle_from_motors(xh, xc, P, S):
    c = S['d0'] - P['Rp']*S['q0']
    q = np.full(np.broadcast(xh, xc).shape, S['q0']); d = np.full(q.shape, S['d0'])
    for _ in range(12):
        d = xc + c + P['Rp']*q
        f = g.rope_travel(q, d, P) - S['x00'] - xh
        _, _, _, _, Jq, Jd = g.rope(q, d, P)
        q = q - f/(Jq + Jd*P['Rp'])
    return q, xc + c + P['Rp']*q


def rope_force(Fh, vh, P):
    return Fh - P['muh']*np.abs(Fh)*np.tanh(vh/P['eps'])


# ------------------------------------------------------------------ estimator: momentum balance, no accelerations
def balance(z, Fh, Fm, E):
    """Momenta and known forces of the two balances (moment about the shaft, force along the handle):
    load = d(momentum)/dt - known. Drive inertia is part of the momentum."""
    M, h, eps = E['Md'], E['hM'], E['eps']
    q, qd, d, dd, vh, vc = (z[k] for k in ('q', 'qd', 'd', 'dd', 'vh', 'vc'))
    r = d + E['c']
    _, _, _, _, Jq, Jd = g.rope(q, d, E)
    T = rope_force(Fh, vh, E); R = Fm - E['muc']*np.abs(Fm)*np.tanh(vc/eps)
    p3 = (E['Izz'] + M*(r*r + h*h))*qd - M*h*dd + Jq*E['Mh']*vh - E['Rp']*E['Mc']*vc
    p4 = M*dd - M*h*qd + Jd*E['Mh']*vh + E['Mc']*vc
    k3 = Jq*T - E['Rp']*R - M*g.G*(r*np.cos(q) - h*np.sin(q)) - E['fv3']*qd - E['fc3']*np.tanh(qd/eps) + difference(Jq)*E['Mh']*vh
    k4 = Jd*T + R - M*g.G*np.sin(q) + M*r*qd*qd - E['fv4']*dd - E['fc4']*np.tanh(dd/eps) + difference(Jd)*E['Mh']*vh
    return (p3, k3), (p4, k4)


F3 = np.array([[1, TS, TS**2/2], [0, 1, TS], [0, 0, 1]])


def kalman_gain(lam):
    from scipy.linalg import solve_discrete_are
    H = np.array([[1.0, 0, 0]])
    P = solve_discrete_are(F3.T, H.T, np.diag([0, 0, (lam*TS)**2]), np.eye(1))
    return (P @ H.T/(P[0, 0] + 1)).ravel()


def filter_pair(name, band=BAND):
    """Transfer functions (b, a) from momentum and from known force to the load. The three filters let a load of
    'band' rad/s pass with the same -3 dB; same filters and same rule as in M4/experiments/noise_p08b."""
    if name == 'observer':
        phi = math.exp(-band*TS); b1 = (1 - (1 - phi)/(band*TS))/band; b0 = (1 - phi)/band - b1
        return ([band*(1 - b1*band), -band*(phi + b0*band)], [1, -phi]), ([-band*b1, -band*b0], [1, -phi])
    if name in ('none', 'low-pass'):
        b, a = ([1.0], [1.0]) if name == 'none' else signal.butter(2, band/math.pi*TS)
        return (np.convolve(b, [1/TS, -1/TS]), a), (np.convolve(b, [-0.5, -0.5]), a)
    lam = kalman_setting(band)
    return _kalman_pair(lam)


def _kalman_pair(lam):
    K = kalman_gain(lam); M = np.eye(3) - np.outer(K, [1, 0, 0]); A, B = M @ F3, np.c_[K, M @ [TS, 0, 0]]
    n, a = signal.ss2tf(A, B[:, :1], [[0, 1, 0]] @ A, [[0, 1, 0]] @ B[:, :1])
    m, _ = signal.ss2tf(A, B[:, 1:], [[0, 1, 0]] @ A, [[0, 1, 0]] @ B[:, 1:])
    return (n[0], a), (np.convolve(m[0], [0.5, 0.5]), a)


_setting = {}


def kalman_setting(band):
    if band not in _setting:
        f = lambda x: abs(signal.freqz(*_kalman_pair(math.exp(x))[0], worN=[band*TS])[1][0]/band) - math.sqrt(0.5)
        _setting[band] = math.exp(brentq(f, math.log((band/10)**3), math.log((band*3)**3)))
    return _setting[band]


FILTERS = ('observer', 'low-pass', 'Kalman')


def run_filter(pair, p, k):
    """Starts at rest: the first sample is the static balance, so p(0) is taken off and the known force is held."""
    (bp, ap), (bk, ak) = pair
    zi = signal.lfilter_zi(bk, ak).reshape(-1, 1)*k[:1]
    return signal.lfilter(bp, ap, p - p[:1], axis=0) + signal.lfilter(bk, ak, k, axis=0, zi=zi)[0]


def estimate(z, Fh, Fm, E, name='low-pass', band=BAND, where='tip'):
    """Fx, Fy at the assumed contact point."""
    pair = filter_pair(name, band)
    m3, m4 = (run_filter(pair, *b) for b in balance(z, Fh, Fm, E))
    sp, hp = g.contact(0.0, where, z['d'], E)
    return g.joint_to_load(m3, m4, sp, hp, z['q'])


def force_error(s, z, E, name='low-pass', band=BAND, where='tip', Fh=None, Fm=None, only=None):
    """RMS length [kN] of the difference between estimated and true force vector, one value per record."""
    Fx, Fy = estimate(z, s['Fh'] if Fh is None else Fh, s['Fm'] if Fm is None else Fm, E, name, band, where)
    t = s['t'][:, 0]; k = (t >= WINDOW[0] - 1e-9) & (t < WINDOW[1] - 1e-9)
    if only is not None:
        k &= only(t)
    return np.sqrt(np.mean((Fx - s['Fx'])[k]**2 + (Fy - s['Fy'])[k]**2, axis=0))/1e3


def exact(s):
    return {a: s[a] for a in ('q', 'qd', 'd', 'dd', 'vh', 'vc')}


# ------------------------------------------------------------------ the two sensor cases as they are compared
def sensors_on_the_handle(s, P, rng, n, gyro=INERTIAL['gyro'], angle=INERTIAL['angle'], laser=INERTIAL['laser'], **k):
    return handle_sensors(s, P, rng, n, gyro=gyro, angle=angle, laser=laser, **k)


def sensors_on_the_motors(s, P, S, rng, n, counts=ENCODER['counts'], slack_zero=True, **k):
    f = ENCODER['counts']/counts
    return motor_sensors(s, P, S, rng, n, f*STEP_H, f*STEP_C, slack_zero=slack_zero, **k)


def read_simscape_run(path, P, motion='D'):
    """One saved Simscape run (300 Hz, from t = 0) in the same form as simulate() returns it."""
    from scipy.io import loadmat
    S = loadmat(path, simplify_cells=True)['signals']
    H, D, C, W, R = (np.asarray(S[k], float) for k in ('handle_motion', 'hoist_drive', 'crowd_drive', 'load', 'rope'))
    return dict(t=np.asarray(S['t'], float).ravel(), q=H[:, 0], qd=H[:, 1], d=H[:, 3], dd=H[:, 4], xh=D[:, 0], vh=D[:, 1], Fh=D[:, 3],
                Fm=C[:, 3], Fx=W[:, 0], Fy=W[:, 1], T=np.hypot(R[:, 2], R[:, 3]), setup=g.plant_setup(P, motion), P=P,
                crowd_travel=C[:, 0], crowd_speed=C[:, 1])
