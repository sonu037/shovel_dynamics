# Known-weight test, design model (Python 3, numpy, scipy). DESIGN CALCULATION, not an experiment and not a result.
# The shovel is the rope- and rack-driven model of 09_rope_rack_plant (rope_rack_shovel_model.py), used unchanged.
# New here: the known weight is a real mass that moves with the dipper, new motions, and Rasuli's own form of the
# fit (thesis eq. 88 to 90) and of the weighing (eq. 95 and 96).
import math
import os
import sys
import numpy as np
from scipy.integrate import solve_ivp
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '09_rope_rack_plant', 'design'))
import rope_rack_shovel_model as g   # noqa: E402

G = g.G
KNOWN = 8420.0            # Rasuli's known load [kg]
FULL = 35000.0            # dipper capacity that Rasuli names [kg]
FIELD = dict(datum=1.5, LBS=9.21, boom=math.radians(45.0), Rs=0.0, Rp=0.0, hb=0.0, hM=0.0, Mh=0.0, Mc=0.0, muh=0.0, muc=0.0)


# Three new motions, 48 s each: q3 middle, half [deg], cycles in 48 s; d4 middle, half [m], cycles in 48 s.
MOTIONS = {'calibration': (-20.0, 20.0, 1, 7.75, 0.75, 3), 'check': (-17.0, 15.0, 3, 7.85, 0.65, 2), 'work': (-22.0, 17.0, 2, 7.65, 0.60, 5)}
g.MOTIONS.update(MOTIONS)


def better_sheave_point(P):
    """The same model with the sheave replaced by its outermost point instead of its centre."""
    return {**FIELD, **g.rim_point(P)}


def with_payload(P, m, ahead=0.0, height=None):
    """Handle, dipper and a payload m [kg] that is fixed to the dipper, as one rigid body. The payload sits `ahead`
    of the bail along the handle and `height` above the line through the shaft (default: at the bail)."""
    if m == 0:
        return dict(P)
    h2 = P['hb'] if height is None else height
    M, c1, h1, c2 = P['Md'], P['c'], P['hM'], P['datum'] + ahead
    T = M + m; c, h = (M*c1 + m*c2)/T, (M*h1 + m*h2)/T
    return dict(P, Md=T, c=c, hM=h, Izz=P['Izz'] + M*((c1 - c)**2 + (h1 - h)**2) + m*((c2 - c)**2 + (h2 - h)**2))


def simulate_quickly(P, m, ln, where='bail', Tend=72.0, tw=24.0, fs=50.0, tol=1e-8):
    """Same shovel and same equations as g.simulate, with a faster solver and 50 samples a second (random shovels)."""
    S = g.plant_setup(P, m); rhs, parts = g.make_rhs(P, S, m, ln, where)
    t = tw + np.arange(int(round((Tend - tw)*fs)))/fs
    sol = solve_ivp(rhs, (0, Tend), [S['q0'], 0.0, S['d0'], 0.0, 0.0, 0.0, 0.0, 0.0], method='LSODA', t_eval=t, rtol=tol, atol=tol, max_step=0.1)
    assert sol.success, sol.message
    X = sol.y; p = np.array([parts(a, X[:, i]) for i, a in enumerate(t)]).T
    return dict(t=t, q=X[0], qd=X[1], d=X[2], dd=X[3], xh=X[4], vh=X[5], qdd=p[0], ddd=p[1], ah=p[2],
                T=p[5], Fh=p[6], Fm=p[7], Fr=p[8], Fx=p[9], Fy=p[10], sp=p[11], hp=p[12], setup=S, P=P)


# ---------------------------------------------------------------- Rasuli's standard model, his form
def weight_column(o):
    """Generalised force of 1 kg at the bail, eq. (95): moment row, force row. d4 of the thesis is the bail station s."""
    q, w, a, s, v, b = o['q'], o['qd'], o['qdd'], o['d'] + 1.5, o['dd'], o['ddd']
    return G*np.cos(q)*s + s*s*a + 2*s*v*w, G*np.sin(q) + b - s*w*w


def regressor(o, E):
    """Columns of eq. (88), written for  forces of the drives - forces of the machine = known load.
    Order: Md, Md L (L = shaft side positive, centre of mass at s - L), Izz + Md L^2, frictions (4), K_H, K_C."""
    q, w, a, s, v, b = o['q'], o['qd'], o['qdd'], o['d'] + 1.5, o['dd'], o['ddd']
    eps = 1e-3; z = np.zeros_like(q)
    m1, m2 = weight_column(o)
    _, _, _, _, Jq, Jd = g.rope(q, o['d'], E)          # with Rs = hb = 0: d4 sin(gamma3) and cos(gamma3)
    R1 = [-m1, G*np.cos(q) + 2*s*a + 2*v*w, -a, -w, -np.tanh(w/eps), z, z, Jq*o['Fh'], z]
    R2 = [-m2, -w*w, z, z, z, -v, -np.tanh(v/eps), Jd*o['Fh'], o['Fm']]
    return np.column_stack(R1), np.column_stack(R2)


def fit(empty, loaded, E, balanced=False, m=KNOWN):
    """Eq. (89), (90): one least-squares fit of both runs. balanced=True divides the moment rows by s first."""
    A, y = [], []
    for o, load in ((empty, 0.0), (loaded, m)):
        R1, R2 = regressor(o, E); a1, a2 = weight_column(o)
        k = 1/(o['d'] + 1.5) if balanced else 1.0
        A += [(R1.T*k).T, R2]; y += [load*a1*k, load*a2]
    A, y = np.vstack(A), np.concatenate(y); sc = np.linalg.norm(A, axis=0)
    p = np.linalg.lstsq(A/sc, y, rcond=None)[0]/sc
    r = y - A @ p
    return dict(p=p, E=E, cond=np.linalg.cond(A/sc), rho2=(r @ r)/(y @ y))


def leftover(o, c):
    """What the calibrated model leaves over for the load: moment about the shaft [N m], force along the handle [N].
    Positive like a load; the left side of eq. (87) is counted downwards, hence the minus signs."""
    R1, R2 = regressor(o, c['E'])
    return -R1 @ c['p'], -R2 @ c['p']


def weigh(o, c, balanced=False):
    """Eq. (96): the payload in kg."""
    y1, y2 = leftover(o, c); a1, a2 = weight_column(o)
    k = 1/(o['d'] + 1.5) if balanced else 1.0
    a, y = np.concatenate([a1*k, a2]), -np.concatenate([y1*k, y2])
    return (a @ y)/(a @ a)


def as_force(o, c, ahead=0.0, height=0.0):
    """The same left-over read as a force (Fx, Fy) at a point of the handle."""
    y1, y2 = leftover(o, c)
    return g.joint_to_load(y1, y2, o['d'] + 1.5 + ahead, height, o['q'])


def mean_vertical(o, c):
    """The other way to weigh: the mean of the vertical force, in kg."""
    return -as_force(o, c)[1].mean()/G


def force_error(o, c, payload=0.0, ahead=0.0, height=0.0):
    """Estimated minus true force at the bail or at the point given [N]. A payload counts as its weight and inertia."""
    a1, a2 = weight_column(o)
    y1, y2 = leftover(o, c)
    if payload:                      # what is left after the known payload is taken off should be zero
        return g.joint_to_load(y1 + payload*a1, y2 + payload*a2, o['d'] + 1.5 + ahead, height, o['q'])
    Fx, Fy = g.joint_to_load(y1, y2, o['d'] + 1.5 + ahead, height, o['q'])
    return Fx - o['Fx'], Fy - o['Fy']


def length(e):
    """RMS length of a force vector [kN]."""
    return float(np.sqrt(np.mean(e[0]**2 + e[1]**2)))/1e3


def show(c):
    p = c['p']; L = p[1]/p[0]
    return (f"Md {p[0]:.0f} kg, L_COG {L:+.2f} m, Izz {p[2]-p[0]*L*L:+.3g}, friction {p[3]:.3g} {p[4]:.3g} {p[5]:.3g} {p[6]:.3g}, "
            f"K_H {p[7]:.4f}, K_C {p[8]:.4f}, scaled condition number {c['cond']:.0f}")
