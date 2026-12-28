# Audit of the sensor comparison test: own shovel, own sensors, own filters. Imports nothing from the project.
# Written 23 Dec 2026 from the equations of motion (energies of handle, drives and rope) and from the words of test_plan.md.
# The shovel is integrated with fixed steps for speed (numba), so that all 400 random shovels can be simulated again.
# World: origin at the shipper shaft, x outward, y up. Handle direction u = (cos q, sin q), normal n = (-sin q, cos q).
# q, w handle angle and speed; d, v crowd position and speed; X, V hoist travel and speed at the motor.
import math
import numpy as np
from numba import njit

G, LOG, DT = 9.80665, 300, 1/30
PULSES = ((26.0, .05), (34.0, .5), (42.0, .05), (50.0, .5), (58.0, .05), (66.0, .5))     # start, edge time [s]; each held 2 s
# the machine of the plan: Rasuli's identified values, sheave and offsets of a WK-20, drives as placeholders
BASE = dict(M=54300.0, c=-1.32, I=287900.0, fvq=3800.0, fcq=340.0, fvd=1473.0, fcd=480.0, eps=1e-3,
            sx=9.21*math.cos(math.pi/4), sy=9.21*math.sin(math.pi/4), Rs=1.085, Rp=0.340, hb=0.639, h=0.304,
            Mh=2*26.5*(32.4/0.985)**2, Mc=14.8*(48.6/0.340)**2, lh=0.07, lc=0.08, EA=2.71e8, fixed_rope=14.5, zeta=0.035)
LIGHT = {**BASE, 'Mh': 1000.0, 'Mc': 1000.0, 'lh': 0.0, 'lc': 0.0}
SHOVEL = {'geometry only': LIGHT, 'with drives': BASE}
TIP = (1.5 + 2.318, -0.550)               # tooth tip: along the handle from d, and across it [m]
CHECK_MOTION, CALIBRATION_MOTION = (-20.0, 20.0, 2, 7.75, 0.75, 3), (-20.0, 20.0, 1, 7.75, 0.75, 4)
KEYS = list(BASE)


# ------------------------------------------------------------------------------------------------ rope
@njit(cache=True)
def wound(q, d, sx, sy, Rs, hb):
    """Length of rope wound in (any zero) and its slopes against q and d, for a rope over a round sheave."""
    cu, su = math.cos(q), math.sin(q); a = d + 1.5
    bx, by = a*cu - hb*su, a*su + hb*cu
    vx, vy = sx - bx, sy - by; D = math.hypot(vx, vy); free = math.sqrt(D*D - Rs*Rs)
    s = Rs/D; k = free/D                                   # sine and cosine of the angle between rope and line of centres
    ex, ey = (k*vx + s*vy)/D, (-s*vx + k*vy)/D              # pull direction: turned clockwise, the rope leaves on the outer side
    turn = math.atan2(ey, ex)
    if turn < -1.0:                                        # keeps the angle continuous (the rope always points up)
        turn += 2*math.pi
    return -free + Rs*turn, ex*(-a*su - hb*cu) + ey*(a*cu - hb*su), ex*cu + ey*su


def rope(q, d, S):
    """The same for arrays."""
    cu, su = np.cos(q), np.sin(q); a = d + 1.5
    vx, vy = S['sx'] - (a*cu - S['hb']*su), S['sy'] - (a*su + S['hb']*cu); D = np.hypot(vx, vy)
    free = np.sqrt(D*D - S['Rs']**2); s, k = S['Rs']/D, free/D
    ex, ey = (k*vx + s*vy)/D, (-s*vx + k*vy)/D; turn = np.arctan2(ey, ex); turn = np.where(turn < -1.0, turn + 2*np.pi, turn)
    return -free + S['Rs']*turn, ex*(-a*su - S['hb']*cu) + ey*(a*cu - S['hb']*su), ex*cu + ey*su


# ------------------------------------------------------------------------------------------------ simulation
@njit(cache=True)
def _ramp(t):
    x = min(max(t/10.0, 0.0), 1.0)
    return x**3*(10 - 15*x + 6*x*x), 3.0*x*x*(1 - x)**2


@njit(cache=True)
def _pulse(t):
    y = 0.0
    for t0, e in ((26.0, .05), (34.0, .5), (42.0, .05), (50.0, .5), (58.0, .05), (66.0, .5)):
        a, b = min(max((t - t0)/e, 0.0), 1.0), min(max((t - t0 - e - 2.0)/e, 0.0), 1.0)
        y += 0.5*(math.cos(math.pi*b) - math.cos(math.pi*a))
    return y


@njit(cache=True)
def _load(t, sine, pulse, kind):
    """kind 0: two sine waves and equal pulses in -x and -y (the plan). kind 1: digging, always pushing back and down.
    kind 2: a known weight of 'sine' newtons hanging on the bail (for a calibration)."""
    w = 2*math.pi/48; a = _ramp(t)[0]
    if kind == 2:
        return 0.0, -a*sine
    if kind == 0:
        return a*sine*math.cos(7*w*t) - pulse*_pulse(t), a*sine*math.sin(5*w*t) - pulse*_pulse(t)
    return -a*sine*0.5*(1 - math.cos(7*w*t)) - pulse*_pulse(t), -a*sine*0.5*(1 - math.cos(5*w*t)) - pulse*_pulse(t)


@njit(cache=True)
def _slopes(t, x, P, C, mo, sine, pulse, kind, out):
    M, c, I, fvq, fcq, fvd, fcd, eps, sx, sy, Rs, Rp, hb, h, Mh, Mc, lh, lc = P[:18]
    T0, R0, K, D, W0, kph, kdh, kih, kpc, kdc, kic = C
    q, w, d, v, X, V, ih, ic = x
    W, Jq, Jd = wound(q, d, sx, sy, Rs, hb); T = T0 + K*(X - (W - W0)) + D*(V - Jq*w - Jd*v)
    a, ad = _ramp(t); g0 = 2*math.pi/48; qa = math.radians(mo[1]); s1, c1 = math.sin(mo[2]*g0*t), math.cos(mo[2]*g0*t); s2, c2 = math.sin(mo[5]*g0*t), math.cos(mo[5]*g0*t)
    qr = math.radians(mo[0]) + a*qa*s1; wr = ad*qa*s1 + a*qa*mo[2]*g0*c1; dr = mo[3] + a*mo[4]*s2; vr = ad*mo[4]*s2 + a*mo[4]*mo[5]*g0*c2
    Wr, Jqr, Jdr = wound(qr, dr, sx, sy, Rs, hb)
    eh = Wr - W0 - X; ec = (dr - Rp*qr) - (d - Rp*q); vc = v - Rp*w
    Fh = T0 + kph*eh + kdh*(Jqr*wr + Jdr*vr - V) + kih*ih; Fm = R0 + kpc*ec + kdc*(vr - Rp*wr - vc) + kic*ic
    R = Fm - lc*abs(Fm)*math.tanh(vc/eps)
    Fx, Fy = _load(t, sine, pulse, kind); cu, su = math.cos(q), math.sin(q); al, pe = Fx*cu + Fy*su, Fy*cu - Fx*su
    r = d + c; ahead, up = (d + 1.5, hb) if kind == 2 else (d + 3.818, -0.550)      # where the load acts
    # Lagrange: handle (centre of mass at r along, h across), crowd drive moving with the rack, rope and load as forces
    m11 = I + M*(r*r + h*h) + Mc*Rp*Rp; m12 = -M*h - Mc*Rp; m22 = M + Mc
    b1 = -2*M*r*v*w - M*G*(r*cu - h*su) + Jq*T - Rp*R + ahead*pe - up*al - fvq*w - fcq*math.tanh(w/eps)
    b2 = M*r*w*w - M*G*su + Jd*T + R + al - fvd*v - fcd*math.tanh(v/eps); det = m11*m22 - m12*m12
    out[0] = w; out[1] = (m22*b1 - m12*b2)/det; out[2] = v; out[3] = (m11*b2 - m12*b1)/det
    out[4] = V; out[5] = (Fh - lh*abs(Fh)*math.tanh(V/eps) - T)/Mh; out[6] = eh; out[7] = ec
    return T, Fh, Fm, Fx, Fy


@njit(cache=True)
def _run(P, C, mo, sine, pulse, kind, seconds, sub, x):
    n = int(seconds*LOG) + 1; Y = np.empty((n, 12)); k1, k2, k3, k4 = np.empty(8), np.empty(8), np.empty(8), np.empty(8); h = 1.0/(LOG*sub)
    for i in range(n):
        t = i/LOG; f = _slopes(t, x, P, C, mo, sine, pulse, kind, k1); Y[i, :6] = x[:6]; Y[i, 6:11] = f; Y[i, 11] = t
        for j in range(sub):
            tj = t + j*h
            _slopes(tj, x, P, C, mo, sine, pulse, kind, k1); _slopes(tj + h/2, x + h/2*k1, P, C, mo, sine, pulse, kind, k2)
            _slopes(tj + h/2, x + h/2*k2, P, C, mo, sine, pulse, kind, k3); _slopes(tj + h, x + h*k3, P, C, mo, sine, pulse, kind, k4)
            x = x + h/6*(k1 + 2*k2 + 2*k3 + k4)
    return Y


def start(S, motion):
    """Rest position, static drive forces, rope stiffness and the settings of the position control (rule of the audited model)."""
    q, d = math.radians(motion[0]), motion[3]; W, Jq, Jd = wound(q, d, S['sx'], S['sy'], S['Rs'], S['hb'])
    r = d + S['c']; gq, gd = S['M']*G*(r*math.cos(q) - S['h']*math.sin(q)), S['M']*G*math.sin(q)
    T0 = (gq + S['Rp']*gd)/(Jq + S['Rp']*Jd); R0 = gd - Jd*T0
    cu, su = math.cos(q), math.sin(q); bx, by = (d + 1.5)*cu - S['hb']*su, (d + 1.5)*su + S['hb']*cu
    free = math.sqrt((S['sx'] - bx)**2 + (S['sy'] - by)**2 - S['Rs']**2); K = S['EA']/(free + S['fixed_rope'])
    felt = (S['I'] + S['M']*r*r)/Jq**2; D = 2*S['zeta']*math.sqrt(K*felt); mh, mc, w = S['Mh'] + felt, S['Mc'] + S['M'], 5.0
    return dict(T0=T0, R0=R0, K=K, D=D, W0=W, kph=mh*w*w, kdh=2*mh*w, kih=mh*w**3/4, kpc=mc*w*w, kdc=2*mc*w, kic=mc*w**3/4, q0=q, d0=d)


def simulate(S, motion=CHECK_MOTION, sine=100e3, pulse=50e3, kind=0, sub=None, seconds=72.0):
    """72 s at 300 Hz, given back at 30 Hz as columns (time, 1). Steps small enough for the very stiff friction in the hoist drive."""
    sub = sub or max(10, math.ceil(S['lh']*(7e5 + 3*(sine + pulse))/S['eps']/S['Mh']/600))
    C = start(S, motion); c = np.array([C[k] for k in ('T0', 'R0', 'K', 'D', 'W0', 'kph', 'kdh', 'kih', 'kpc', 'kdc', 'kic')])
    Y = _run(np.array([S[k] for k in KEYS], float), c, np.array(motion, float), float(sine), float(pulse), kind, seconds, sub, np.array([C['q0'], 0, C['d0'], 0, 0, 0, 0, 0.0]))
    return pack(Y[:, 0], Y[:, 1], Y[:, 2], Y[:, 3], Y[:, 4], Y[:, 5], Y[:, 7], Y[:, 8], Y[:, 9], Y[:, 10], Y[:, 6], Y[:, 11], S, C)


def pack(q, w, d, v, X, V, Fh, Fm, Fx, Fy, T, t, S, C):
    f = lambda a: np.asarray(a, float).ravel()[::LOG//30][:, None]
    s = dict(q=f(q), w=f(w), d=f(d), v=f(v), X=f(X), V=f(V), Fh=f(Fh), Fm=f(Fm), Fx=f(Fx), Fy=f(Fy), T=f(T), t=f(t), S=S, C=C)
    s['Y'] = s['d'] - S['Rp']*s['q'] - (C['d0'] - S['Rp']*C['q0']); s['U'] = s['v'] - S['Rp']*s['w']      # crowd travel and speed at the motor
    return s


# ------------------------------------------------------------------------------------------------ sensors
def rate(x):
    y = np.zeros_like(x); y[1:] = (x[1:] - x[:-1])/DT
    return y


def quantise(x, step, r, n):
    x = np.broadcast_to(x, (x.shape[0], n)) if x.shape[1] == 1 else x
    return x if not step else step*np.floor(x/step + r.random((1, n)))        # random place of the steps for every record


def on_handle(s, r, n=200, gyro=5.5e-3, tilt=math.radians(0.5), laser=1e-3, crowd_encoder=False, E=None):
    """Inertial sensor (constant tilt error, white speed noise) and distance laser. crowd_encoder: crowd motion from the crowd motor instead."""
    E = E or s['S']; q = s['q'] + tilt*r.normal(size=(1, n)); w = s['w'] + gyro*r.normal(size=(len(s['t']), n))
    if crowd_encoder:
        U = rate(quantise(s['Y'], STEP_CROWD, r, n)); d = quantise(s['Y'], STEP_CROWD, r, n) + s['C']['d0'] + E['Rp']*(q - s['C']['q0']); v = U + E['Rp']*w
    else:
        d = quantise(s['d'], laser, r, n) + (laser*r.uniform(-.5, .5, (1, n)) if laser else 0.0); v = rate(d); U = v - E['Rp']*w
    _, Jq, Jd = rope(q, d, E)
    return dict(q=q, w=w, d=d, v=v, V=Jq*w + Jd*v, U=U)


STEP_HOIST, STEP_CROWD = 2*math.pi*0.985/32.4/4096, 2*math.pi*0.340/48.6/4096      # one of 4096 steps as travel [m]


def handle_from_travel(X, Y, S, C, E):
    """Handle angle and crowd position from the two motor travels, for a rope that does not stretch and the shovel model E."""
    q = np.full(X.shape, C['q0']); W0 = float(rope(np.array(C['q0']), np.array(C['d0']), E)[0])
    for _ in range(20):
        d = Y + C['d0'] + E['Rp']*(q - C['q0']); W, Jq, Jd = rope(q, d, E); q = q - (W - W0 - X)/(Jq + E['Rp']*Jd)
    return q, Y + C['d0'] + E['Rp']*(q - C['q0'])


def on_motors(s, r, n=200, counts=4096, zero=0.0, correct=None, E=None, speed_noise=0.0):
    """Encoders on both motors, the hoist zero set on a slack rope: the whole stretch T/K is unseen.
    correct: function (s, X, V) that gives a stretch to take off."""
    S, C = s['S'], s['C']; E = E or S; f = 4096/counts if counts else 0.0
    X = quantise(s['X'], f*STEP_HOIST, r, n) + C['T0']/C['K'] + zero; Y = quantise(s['Y'], f*STEP_CROWD, r, n); V, U = rate(X), rate(Y)
    q, d = handle_from_travel(X - (correct(s, X, V) if correct else 0.0), Y, S, C, E); w, v = rate(q), rate(d)
    if speed_noise:
        e = speed_noise*r.normal(size=(len(s['t']), n)); _, Jq, Jd = rope(q, d, E); w, V, U = w + e, V + Jq*e, U - E['Rp']*e
    return dict(q=q, w=w, d=d, v=v, V=V, U=U)


def perfect(s):
    return {k: s[k] for k in ('q', 'w', 'd', 'v', 'V', 'U')}


# ------------------------------------------------------------------------------------------------ force from momentum
def balances(z, Fh, Fm, E):
    """Momentum and known force of the two coordinates. The derivative terms of the lever arms are taken along the motion."""
    q, w, d, v, V, U = (z[k] for k in 'qwdvVU'); r = d + E['c']; M, h = E['M'], E['h']; sg = lambda x: np.tanh(x/E['eps'])
    _, Jq, Jd = rope(q, d, E); T = Fh - E['lh']*np.abs(Fh)*sg(V); R = Fm - E['lc']*np.abs(Fm)*sg(U); a, b = v - h*w, r*w
    p1 = E['I']*w + M*(r*b - h*a) + E['Mh']*V*Jq - E['Mc']*U*E['Rp']; p2 = M*a + E['Mh']*V*Jd + E['Mc']*U
    k1 = Jq*T - E['Rp']*R - M*G*(r*np.cos(q) - h*np.sin(q)) - E['fvq']*w - E['fcq']*sg(w) + rate(Jq)*E['Mh']*V
    k2 = Jd*T + R - M*G*np.sin(q) + M*r*w*w - E['fvd']*v - E['fcd']*sg(v) + rate(Jd)*E['Mh']*V
    return (p1, k1), (p2, k2)


@njit(cache=True)
def _observer(p, k, a):
    f = math.exp(-a*DT); i1 = (1 - (1 - f)/(a*DT))/a; i0 = (1 - f)/a - i1; y = np.empty_like(p)
    for j in range(p.shape[1]):
        p0 = p[0, j]; z = -k[0, j]; y[0, j] = z
        for i in range(1, p.shape[0]):
            u0, u1 = k[i-1, j] + a*(p[i-1, j] - p0), k[i, j] + a*(p[i, j] - p0)
            z = f*z - a*(i0*u0 + i1*u1); y[i, j] = z + a*(p[i, j] - p0)
    return y


@njit(cache=True)
def _kalman(p, k, g):
    y = np.empty_like(p)
    for j in range(p.shape[1]):
        a, b, c = 0.0, -k[0, j], 0.0; y[0, j] = b
        for i in range(1, p.shape[0]):
            a = a + DT*b + DT*DT/2*c + DT*(k[i, j] + k[i-1, j])/2; b = b + DT*c; e = p[i, j] - p[0, j] - a
            a += g[0]*e; b += g[1]*e; c += g[2]*e; y[i, j] = b
    return y


def _gain(noise):
    F = np.array([[1, DT, DT*DT/2], [0, 1, DT], [0, 0, 1]]); C = np.eye(3)
    from scipy.linalg import solve_discrete_are
    C = solve_discrete_are(F.T, np.array([[1.0], [0], [0]]), np.diag([0, 0, noise**2]), np.eye(1)); return C[:, 0]/(C[0, 0] + 1), F


_gains = {}


def kalman_gain(band):
    """Constant gain whose answer to a load of frequency 'band' is 71 % (crossed from below by bisection)."""
    if band not in _gains:
        def passed(noise):
            g, F = _gain(noise); e = np.exp(1j*band*DT); A = (np.eye(3) - np.outer(g, [1, 0, 0]))@F
            return abs(np.linalg.solve(e*np.eye(3) - A, g*e)[1])/band
        lo, hi = math.log((band/10)**3), math.log((3*band)**3)
        for _ in range(60):
            mid = (lo + hi)/2; lo, hi = (mid, hi) if passed(math.exp(mid)*DT) < math.sqrt(.5) else (lo, mid)
        _gains[band] = _gain(math.exp(lo)*DT)[0]
    return _gains[band]


def filtered(p, k, how):
    p, k = (np.ascontiguousarray(np.broadcast_to(a, np.broadcast(p, k).shape)).copy() for a in (p, k))
    if how[0] == 'observer':
        return _observer(p, k, how[1])
    if how[0] == 'Kalman':
        return _kalman(p, k, kalman_gain(how[1]))
    y = raw(p, k)
    if how[0] == 'low-pass':
        from scipy.signal import butter, lfilter, lfilter_zi
        b, a = butter(2, how[1]*DT/math.pi); return lfilter(b, a, y, axis=0, zi=lfilter_zi(b, a)[:, None]*y[:1])[0]
    if how[0] == 'both ways':                             # no delay, but only possible afterwards
        from scipy.signal import butter, filtfilt
        b, a = butter(2, how[1]*DT/math.pi); return filtfilt(b, a, y, axis=0)
    return y


def raw(p, k):
    y = np.empty_like(p); y[1:] = (p[1:] - p[:-1])/DT - (k[1:] + k[:-1])/2; y[0] = -k[0]
    return y


def to_force(L1, L2, z, tip=TIP):
    across = (L1 + tip[1]*L2)/(z['d'] + tip[0]); c, s = np.cos(z['q']), np.sin(z['q'])
    return L2*c - across*s, L2*s + across*c


def window(s, first_second=False):
    t = s['t'][:, 0]; k = (t > 24 - 1e-6) & (t < 72 - 1e-6)
    if first_second:
        k &= np.any([(t > a - 1e-9) & (t < a + 1 - 1e-9) for b, e in PULSES for a in (b, b + e + 2)], axis=0)
    return k


def error(s, z, how, E=None, first_second=False, dFh=0.0, dFm=0.0):
    """RMS length of the force error [kN], one value per record."""
    F = to_force(*(filtered(p, k, how) for p, k in balances(z, s['Fh'] + dFh, s['Fm'] + dFm, E or s['S'])), z); k = window(s, first_second)
    return np.sqrt(np.mean((F[0] - s['Fx'])[k]**2 + (F[1] - s['Fy'])[k]**2, axis=0))/1e3


OWN = {'geometry only': dict(handle=('Kalman', 15.0), motors=('observer', 20.0)), 'with drives': dict(handle=('Kalman', 7.5), motors=('observer', 20.0))}


def read(path, S, motion=CHECK_MOTION):
    """One saved Simscape run."""
    from scipy.io import loadmat
    L = loadmat(path, simplify_cells=True)['signals']; H, D, Cr, F, R = (np.asarray(L[k], float) for k in ('handle_motion', 'hoist_drive', 'crowd_drive', 'load', 'rope'))
    return pack(H[:, 0], H[:, 1], H[:, 3], H[:, 4], D[:, 0], D[:, 1], D[:, 3], Cr[:, 3], F[:, 0], F[:, 1], np.hypot(R[:, 2], R[:, 3]), L['t'], S, start(S, motion))
