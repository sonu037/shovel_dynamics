# Load or machine condition: design model (Python 3, numpy, scipy). DESIGN CALCULATION, not an experiment and not a result.
# The shovel is the rope- and rack-driven model of 09_rope_rack_plant (rope_rack_shovel_model.py), used unchanged.
# New here: five changes of the machine, digging strokes with a load that resists the motion, the forces for a given motion
# without time stepping (for random shovels), and the fit that reads friction, losses and dead weight from a check motion.
import math
import os
import sys
import numpy as np
from scipy.integrate import solve_ivp
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '09_rope_rack_plant', 'design'))
import rope_rack_shovel_model as g   # noqa: E402  the audited model, not edited

G = g.G
# What the fit reads. One unit of each term; the first four are friction and losses, the last three can be mistaken for them.
TERMS = ['hoist loss', 'crowd loss', 'saddle friction', 'slide friction', 'hoist force reading', 'crowd force reading', 'dead weight']
UNIT = np.array([0.01, 0.01, 20e3, 5e3, 0.01, 0.01, 1000.0])      # 1 point, 1 point, 20 kN m, 5 kN, 1 %, 1 %, 1 t
# The five changes of the Simscape part, in units of UNIT: +6 points, +8 points, +40 kN m, +10 kN, 2 t of stuck rock
CHANGES = {'hoist loss': (0, 6.0), 'crowd loss': (1, 8.0), 'saddle friction': (2, 2.0), 'slide friction': (3, 2.0), 'dead weight': (6, 2.0)}
TIP = (2.318, -0.550)      # tooth tip: ahead of the bail, and normal to the handle [m]


def vector(name):
    x = np.zeros(7)
    if name in CHANGES:
        x[CHANGES[name][0]] = CHANGES[name][1]
    return x


def add_mass(P, m, along, height):
    """Handle, dipper and a mass m [kg] fixed at (d + along, height), as one rigid body."""
    if m == 0:
        return dict(P)
    M, c1, h1 = P['Md'], P['c'], P['hM']
    T = M + m; c, h = (M*c1 + m*along)/T, (M*h1 + m*height)/T
    return dict(P, Md=T, c=c, hM=h, Izz=P['Izz'] + M*((c1 - c)**2 + (h1 - h)**2) + m*((along - c)**2 + (height - h)**2))


def changed(P, x):
    """The shovel P with a change x. Stuck rock sits at the bail. Force readings are changed afterwards, in the signals."""
    Q = dict(P)
    Q['muh'] += x[0]*UNIT[0]; Q['muc'] += x[1]*UNIT[1]; Q['fc3'] += x[2]*UNIT[2]; Q['fc4'] += x[3]*UNIT[3]
    return add_mass(Q, x[6]*UNIT[6], P['datum'], P['hb'])


# ---------------------------------------------------------------- motions and digging loads
def motion(mm, fs=10.0, Tp=48.0):
    """Sine motion: q middle, half [deg], cycles, phase; d middle, half [m], cycles, phase."""
    t = np.arange(int(round(Tp*fs)))/fs; w = 2*np.pi/Tp
    qm, qa, kq, pq, dm, da, kd, pd = mm; qm, qa = np.radians(qm), np.radians(qa); a, b = kq*w*t + pq, kd*w*t + pd
    return dict(t=t, q=qm + qa*np.sin(a), qd=qa*kq*w*np.cos(a), qdd=-qa*(kq*w)**2*np.sin(a),
                d=dm + da*np.sin(b), dd=da*kd*w*np.cos(b), ddd=-da*(kd*w)**2*np.sin(b))


def digging_load(q, qd, d, dd, peak, fastest):
    """A load at the tooth tip that always resists: against the tip velocity, on only while the handle goes up."""
    sp, hp = d + 1.5 + TIP[0], TIP[1]; cq, sq = np.cos(q), np.sin(q)
    vx = dd*cq - qd*(sp*sq + hp*cq); vy = dd*sq + qd*(sp*cq - hp*sq); v = np.hypot(vx, vy) + 1e-9
    x = np.clip(qd/fastest, 0.0, 1.0); size = peak*x*x*(3 - 2*x)
    return -size*vx/v, -size*vy/v


def from_table(t, f):
    """A load table over one period of 48 s, read at time t: a smooth curve through its points (cubic, Catmull-Rom). Same rule as load_from_table.m."""
    n = len(f); p = (t % 48.0)*n/48.0; i = int(p); u = p - i
    a, b, c, e = f[(i - 1) % n], f[i % n], f[(i + 1) % n], f[(i + 2) % n]
    return b + 0.5*u*(c - a + u*(2*a - 5*b + 4*c - e + u*(3*(b - c) + e - a)))


# ---------------------------------------------------------------- signals
def solve(P, m, table=None, Tend=72.0, tw=24.0, fs=50.0, tol=1e-8):
    """Closed-loop run with the audited equations. table = (Fx, Fy) at the tooth tip, evenly spaced over one period of 48 s, or None."""
    S = g.plant_setup(P, m); old = g.load
    if table is not None:
        g.load = lambda t, name: tuple(g.ramp(t)[0]*from_table(t, f) for f in table)
    try:
        rhs, parts = g.make_rhs(P, S, m, 'none', 'tip')
        t = tw + np.arange(int(round((Tend - tw)*fs)))/fs
        s = solve_ivp(rhs, (0, Tend), [S['q0'], 0.0, S['d0'], 0.0, 0.0, 0.0, 0.0, 0.0], method='LSODA', t_eval=t, rtol=tol, atol=tol, max_step=0.02)
        assert s.success, s.message
        X = s.y; p = np.array([parts(a, X[:, i]) for i, a in enumerate(t)]).T
    finally:
        g.load = old
    vc, ac = X[3] - P['Rp']*X[1], p[1] - P['Rp']*p[0]
    return dict(t=t, q=X[0], qd=X[1], d=X[2], dd=X[3], qdd=p[0], ddd=p[1], vh=X[5], ah=p[2], vc=vc, ac=ac, T=p[5], Fh=p[6], Fm=p[7],
                Fx=p[9], Fy=p[10], sp=p[11], hp=p[12], sh=np.tanh(X[5]/P['eps']), sc=np.tanh(vc/P['eps']))


def forces(z, P, Fx=0.0, Fy=0.0, sp=None, hp=0.0):
    """Drive forces that shovel P needs for the motion z. The rope does not stretch here; everything else is exact."""
    q, qd, qdd, d, dd, ddd = (z[k] for k in ('q', 'qd', 'qdd', 'd', 'dd', 'ddd'))
    fq, fd = g.handle_forces(q, qd, qdd, d, dd, ddd, P)
    sp = d + P['datum'] if sp is None else sp
    Qq, Qd = g.load_to_joint(Fx, Fy, sp, hp, q)
    Jq, Jd = g.rope(q, d, P)[4:]; Jqt, Jdt = g.jac_rate(q, qd, d, dd, P)
    bq, bd = fq - Qq, fd - Qd
    T = (bq + P['Rp']*bd)/(Jq + Jd*P['Rp']); Fr = bd - Jd*T
    vh, ah = Jq*qd + Jd*dd, Jq*qdd + Jd*ddd + Jqt*qd + Jdt*dd
    vc, ac = dd - P['Rp']*qd, ddd - P['Rp']*qdd
    sh, sc = np.tanh(vh/P['eps']), np.tanh(vc/P['eps'])
    A, B = T + P['Mh']*ah, Fr + P['Mc']*ac
    return dict(z, T=T, Fh=A/(1 - P['muh']*sh*np.sign(A)), Fm=B/(1 - P['muc']*sc*np.sign(B)), vh=vh, ah=ah, vc=vc, ac=ac, sh=sh, sc=sc)


# ---------------------------------------------------------------- what the model of the healthy shovel leaves over
def left_over(o, E):
    """Moment about the shaft and force along the handle that model E cannot explain; a load reads the same way."""
    T = o['Fh'] - E['muh']*np.abs(o['Fh'])*o['sh'] - E['Mh']*o['ah']
    Fr = o['Fm'] - E['muc']*np.abs(o['Fm'])*o['sc'] - E['Mc']*o['ac']
    Jq, Jd = g.rope(o['q'], o['d'], E)[4:]
    fq, fd = g.handle_forces(*(o[k] for k in ('q', 'qd', 'qdd', 'd', 'dd', 'ddd')), E)
    return fq - (Jq*T - E['Rp']*Fr), fd - (Jd*T + Fr)


def columns(o, E):
    """What one unit of each term adds to the left-over. The moment rows are divided by the bail distance."""
    Fh, Fm, sh, sc, Rp = o['Fh'], o['Fm'], o['sh'], o['sc'], E['Rp']
    Jq, Jd = g.rope(o['q'], o['d'], E)[4:]
    s = o['d'] + 1.5; z = np.zeros_like(s); h = E['hb']; q, w, a, v, b = o['q'], o['qd'], o['qdd'], o['dd'], o['ddd']
    fric = lambda x: np.tanh(x/E['eps'])
    A1 = [-Jq*np.abs(Fh)*sh, Rp*np.abs(Fm)*sc, -fric(w), z, -Jq*Fh, Rp*Fm,
          -(G*(s*np.cos(q) - h*np.sin(q)) + (s*s + h*h)*a - h*b + 2*s*v*w)]
    A2 = [-Jd*np.abs(Fh)*sh, -np.abs(Fm)*sc, z, -fric(v), -Jd*Fh, -Fm, -(G*np.sin(q) + b - h*a - s*w*w)]
    return np.concatenate([np.column_stack(A1)/s[:, None], np.column_stack(A2)])*UNIT


def smooth(v, n=11):
    """Moving average over about one second. The forces in the columns are smoothed, or their noise makes the terms read low."""
    return np.convolve(np.pad(v, n//2, mode='edge'), np.ones(n)/n, 'valid')


def read_terms(runs, E, n=11, extra=None):
    """One least-squares fit to all check motions of a day (empty dipper, nothing touches the ground). Returns the seven terms."""
    N, b = np.zeros((7, 7)), np.zeros(7)
    for o in runs:
        y1, y2 = left_over(o, E); y = np.concatenate([y1/(o['d'] + 1.5), y2])
        if extra is not None:
            y = y + extra(len(y1))
        A = columns(dict(o, Fh=smooth(o['Fh'], n), Fm=smooth(o['Fm'], n)), E) if n > 1 else columns(o, E)
        N += A.T @ A; b += A.T @ y
    return np.linalg.solve(N, b)


def score(D, C):
    """How strongly each single term explains the difference D between two days, given the healthy spread C."""
    Ci = np.linalg.inv(C)
    return (np.atleast_2d(D) @ Ci)**2/np.diag(Ci)


def as_load(o, E, x=None, tip=TIP):
    """The left-over read as a force at the tooth tip, after taking off the terms x."""
    y1, y2 = left_over(o, E); s = o['d'] + 1.5
    if x is not None:
        c = columns(o, E) @ x; m = len(s); y1, y2 = y1 - c[:m]*s, y2 - c[m:]
    return g.joint_to_load(y1, y2, s + tip[0], tip[1], o['q'])


def length(ex, ey):
    return float(np.sqrt(np.mean(ex**2 + ey**2)))/1e3


def standard_model(P, where):
    """The standard model: no rack moment, no offsets, and the rope wheel as a point. where = 'centre', 'as drawn' (on the rim, 60 degrees
    above the horizontal, read from Figure 43 of the thesis) or 'outer edge' (on the rim, 0 degrees)."""
    radius, angle = {'centre': (0.0, 0.0), 'as drawn': (1.0, 60.0), 'outer edge': (1.0, 0.0)}[where]
    x, y = g.sheave(P); a = math.radians(angle); x += radius*P['Rs']*math.cos(a); y += radius*P['Rs']*math.sin(a)
    return {**P, 'Rs': 0.0, 'Rp': 0.0, 'hb': 0.0, 'hM': 0.0, 'LBS': math.hypot(x, y), 'boom': math.atan2(y, x)}
