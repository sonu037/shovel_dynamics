# G1 design model: rope- and rack-driven shovel front (plant) and load estimators (Python 3, numpy, scipy).
# Read-only; imported by check_model_equations.py, check_rope_can_drive_motion.py and predict_load_errors.py in this folder.
# Written 22 Dec 2026 for ../rev1/SPEC.md. DESIGN CALCULATION, not an experiment and not a result.
#
# Frame: origin at the saddle pivot = shipper-shaft centre O3, x outward, y up.
# u = (cos q, sin q) along the handle, n = (-sin q, cos q) normal to it (up when q = 0).
#   q  handle angle, CCW from horizontal (q3 of the project)      [rad]
#   d  crowd coordinate d4, project datum                          [m]
#   s = d + 1.5   bail station along u (Rasuli's own d4)           [m]
#   r = d - 1.32  centre-of-mass station along u                   [m]
#   hb, hM, ht    normal offsets of bail, centre of mass, tooth tip from the line through O3 [m]
# Rack and pinion: rack pitch line at +Rp n above the shaft. No slip gives crowd travel xc = d - Rp q.
# Rope: from the bail B over the boom-point sheave (centre S, radius Rs) to the drum. Drum travel xh is
# the rope wound in, positive when hoisting. e = unit vector from the bail to the tangent point.
import math
import numpy as np
from scipy.integrate import solve_ivp

G = 9.80665
# --- Machine A: Rasuli 2012 thesis Table 6 / IEEE 2014 Table II (as every earlier M1-M4 experiment)
MACHINE_A = dict(Md=54300.0, c=-1.32, Izz=287900.0, fv3=3800.0, fc3=340.0, fv4=1473.0, fc4=480.0,
                 datum=1.5, LBS=9.21, boom=math.radians(45.0), eps=1e-3)
# --- Values Rasuli does not give. Donor machine: WK-20 (project CAD v05 and shovel_params_wk20.m).
# They are placeholders for Machine A, never its data (rule V28); sources and labels in SPEC.md section 6.
DONOR = dict(Rs=1.085, Rp=0.340, hb=0.639, hM=0.304, ht=-0.550, tip_ahead=2.318,
             Mh=2*26.5*(32.4/0.985)**2, Mc=14.8*(48.6/0.340)**2,
             EA=2.710e8, boom_span=14.5, zeta=0.035, muh=0.07, muc=0.08)
P0 = {**MACHINE_A, **DONOR}
# Two layers of the plant. L1 has the rope, sheave, rack and offsets, with drives that are almost massless
# (1,000 kg each: the solver needs some mass) and lossless. L2 adds the donor drive inertia and losses.
L1 = {**P0, 'Mh': 1000.0, 'Mc': 1000.0, 'muh': 0.0, 'muc': 0.0}
L2 = P0


def sheave(P):
    return P['LBS']*math.cos(P['boom']), P['LBS']*math.sin(P['boom'])


def rope(q, d, P, xp=np):
    """Rope geometry at (q, d). Returns lt (tangent length), th (sheave angle of the tangent point),
    ex, ey (unit vector bail -> tangent point), Jq, Jd (d xh/dq, d xh/dd at a rigid rope)."""
    cq, sq = xp.cos(q), xp.sin(q)
    s = d + P['datum']
    bx, by = s*cq - P['hb']*sq, s*sq + P['hb']*cq
    sx, sy = sheave(P)
    cx, cy = bx - sx, by - sy
    D2 = cx*cx + cy*cy
    lt = xp.sqrt(D2 - P['Rs']**2)
    at2 = np.arctan2 if xp is np else math.atan2
    th = at2(cy, cx) + at2(lt, P['Rs'])
    # payout direction at the tangent point is clockwise: (m_y, -m_x); e points the other way
    ex, ey = -xp.sin(th), xp.cos(th)
    eu, en = ex*cq + ey*sq, -ex*sq + ey*cq
    return lt, th, ex, ey, s*en - P['hb']*eu, eu


def rope_travel(q, d, P, xp=np):
    """xh(q, d) of a rigid rope, up to a constant: minus (tangent length + wrap term)."""
    lt, th = rope(q, d, P, xp)[:2]
    # paid-out length grows as the tangent point moves clockwise (th falls)
    return -(lt - P['Rs']*th)


def jac_rate(q, qd, d, dd, P, h=1e-6):
    """d/dt of (Jq, Jd) along the motion, central difference in time."""
    a = rope(q + h*qd, d + h*dd, P); b = rope(q - h*qd, d - h*dd, P)
    return (a[4] - b[4])/(2*h), (a[5] - b[5])/(2*h)


def handle_forces(q, qd, qdd, d, dd, ddd, P):
    """Generalised forces (about O3, along u) needed by the handle and dipper alone:
    inertia, gravity and the project's joint friction. With hM = 0 these are the M1 equations."""
    M, h = P['Md'], P['hM']
    r = d + P['c']
    fq = (P['Izz'] + M*(r*r + h*h))*qdd - M*h*ddd + 2*M*r*dd*qd \
        + M*G*(r*np.cos(q) - h*np.sin(q)) + P['fv3']*qd + P['fc3']*np.tanh(qd/P['eps'])
    fd = M*ddd - M*h*qdd - M*r*qd*qd + M*G*np.sin(q) + P['fv4']*dd + P['fc4']*np.tanh(dd/P['eps'])
    return fq, fd


def load_to_joint(Fx, Fy, sp, hp, q):
    """Generalised load of a world force (Fx, Fy) at handle point sp u + hp n."""
    al = Fx*np.cos(q) + Fy*np.sin(q)
    pe = -Fx*np.sin(q) + Fy*np.cos(q)
    return sp*pe - hp*al, al


def joint_to_load(Qq, Qd, sp, hp, q):
    """Inverse of load_to_joint for an assumed contact point."""
    pe = (Qq + hp*Qd)/sp
    return Qd*np.cos(q) - pe*np.sin(q), Qd*np.sin(q) + pe*np.cos(q)


# ---------------------------------------------------------------- motions and loads (common period 48 s)
TP = 48.0
W0 = 2*math.pi/TP
RAMP = 10.0
MOTIONS = {  # q mid, q half (deg), harmonic; d mid, d half (m), harmonic. Box = field range of Rasuli Figs 46-50
    'C': (-20.0, 20.0, 1, 7.75, 0.75, 4),      # calibration: the whole box on one path (q 48 s, d 12 s)
    'D': (-20.0, 20.0, 2, 7.75, 0.75, 3),      # held out: the same box on another path (q 24 s, d 16 s)
}
F0 = 100e3
PATH = (-1.0, 0.0)   # moving contact: slides this far (along, normal) from the tooth tip and back


def ramp(t):
    x = min(max(t/RAMP, 0.0), 1.0)
    return x*x*x*(10 - 15*x + 6*x*x), (30*x*x*(1 - x)**2)/RAMP


def reference(t, m):
    qm, qa, kq, dm, da, kd = MOTIONS[m]
    qm, qa = math.radians(qm), math.radians(qa)
    a, ad = ramp(t)
    sq, cq = math.sin(kq*W0*t), math.cos(kq*W0*t)
    sd, cd = math.sin(kd*W0*t), math.cos(kd*W0*t)
    return qm + a*qa*sq, ad*qa*sq + a*qa*kq*W0*cq, dm + a*da*sd, ad*da*sd + a*da*kd*W0*cd


def load(t, name):
    """World force (Fx, Fy) and contact-point rule of a load case."""
    if name == 'none':
        return 0.0, 0.0
    a = ramp(t)[0]
    if name == 'known':                       # Rasuli's known load, 8,420 kg, as a weight at the bail
        return 0.0, -a*8420.0*G
    return a*F0*math.sin(7*W0*t + math.pi/2), a*F0*math.sin(5*W0*t)


def contact(t, where, d, P):
    """Contact point (sp, hp) in the handle frame."""
    s = d + P['datum']
    if where == 'bail':
        return s, P['hb']
    if where == 'tip':
        return s + P['tip_ahead'], P['ht']
    if where == 'moving':                      # half-cosine slide, period 12 s, starts at the tip
        x = 0.5*(1 - np.cos(4*W0*t))
        return s + P['tip_ahead'] + PATH[0]*x, P['ht'] + PATH[1]*x
    raise ValueError(where)


# ---------------------------------------------------------------- plant
def plant_setup(P, m):
    q0, _, d0, _ = reference(0.0, m)
    lt, _, _, _, Jq, Jd = rope(q0, d0, P)
    r0 = d0 + P['c']
    # static balance: Gq = Jq T - Rp Fc, Gd = Jd T + Fc
    Gq = P['Md']*G*(r0*math.cos(q0) - P['hM']*math.sin(q0)); Gd = P['Md']*G*math.sin(q0)
    A = np.array([[Jq, -P['Rp']], [Jd, 1.0]])
    T0, Fc0 = np.linalg.solve(A, [Gq, Gd])
    K = P['EA']/(lt + P['boom_span'])
    ml = (P['Izz'] + P['Md']*r0**2)/Jq**2        # handle mass felt along the rope
    C = 2*P['zeta']*math.sqrt(K*ml)
    wc = 5.0
    mh, mc = P['Mh'] + ml, P['Mc'] + P['Md']
    g = dict(wc=wc, Kph=mh*wc**2, Kdh=2*mh*wc, Kih=mh*wc**3/4, Kpc=mc*wc**2, Kdc=2*mc*wc, Kic=mc*wc**3/4)
    return dict(q0=q0, d0=d0, T0=T0, Fc0=Fc0, K=K, C=C, ml=ml, x00=rope_travel(q0, d0, P), **g)


def make_rhs(P, S, m, ln, where):
    Md, h, Rp, Mh, Mc, mu, muc, eps = (P[k] for k in ('Md', 'hM', 'Rp', 'Mh', 'Mc', 'muh', 'muc', 'eps'))

    def parts(t, x):
        q, qd, d, dd, xh, vh, ih, ic = x
        lt, th, ex, ey, Jq, Jd = rope(q, d, P, math)
        xr = -(lt - P['Rs']*th) - S['x00']; vr = Jq*qd + Jd*dd
        T = S['T0'] + S['K']*(xh - xr) + S['C']*(vh - vr)
        qs, qsd, ds, dsd = reference(t, m)
        lts, ths, _, _, Jqs, Jds = rope(qs, ds, P, math)
        eh = -(lts - P['Rs']*ths) - S['x00'] - xh; edh = Jqs*qsd + Jds*dsd - vh
        xc, vc = d - Rp*q, dd - Rp*qd
        ec = ds - Rp*qs - xc; edc = dsd - Rp*qsd - vc
        Fh = S['T0'] + S['Kph']*eh + S['Kdh']*edh + S['Kih']*ih
        Fm = S['Fc0'] + S['Kpc']*ec + S['Kdc']*edc + S['Kic']*ic
        lh = mu*abs(Fh)*math.tanh(vh/eps); lc = muc*abs(Fm)*math.tanh(vc/eps)
        Fx, Fy = load(t, ln)
        sp, hp = contact(t, where, d, P)
        cq, sq = math.cos(q), math.sin(q)
        al, pe = Fx*cq + Fy*sq, -Fx*sq + Fy*cq
        r = d + P['c']; Fr = Fm - lc
        bq = Jq*T - Rp*Fr + sp*pe - hp*al - 2*Md*r*dd*qd - Md*G*(r*cq - h*sq) - P['fv3']*qd - P['fc3']*math.tanh(qd/eps)
        bd = Jd*T + Fr + al + Md*r*qd*qd - Md*G*sq - P['fv4']*dd - P['fc4']*math.tanh(dd/eps)
        a11 = P['Izz'] + Md*(r*r + h*h) + Mc*Rp*Rp; a12 = -Md*h - Mc*Rp; a22 = Md + Mc
        det = a11*a22 - a12*a12
        qdd, ddd = (a22*bq - a12*bd)/det, (a11*bd - a12*bq)/det
        ah = (Fh - lh - T)/Mh
        return qdd, ddd, ah, eh, ec, T, Fh, Fm, Fr, Fx, Fy, sp, hp

    def rhs(t, x):
        p = parts(t, x)
        return [x[1], p[0], x[3], p[1], x[5], p[2], p[3], p[4]]
    return rhs, parts


FS = 300.0


def simulate(P, m, ln, where='bail', Tend=72.0, tw=24.0, rtol=1e-9, atol=1e-9):
    """Closed-loop run; returns the signals on the window [tw, Tend) at 300 Hz (one 48 s period)."""
    S = plant_setup(P, m)
    rhs, parts = make_rhs(P, S, m, ln, where)
    x0 = [S['q0'], 0.0, S['d0'], 0.0, 0.0, 0.0, 0.0, 0.0]
    te = np.arange(int(round(Tend*FS)) + 1)/FS
    sol = solve_ivp(rhs, (0, Tend), x0, method='Radau', t_eval=te, rtol=rtol, atol=atol, max_step=0.02)
    assert sol.success, sol.message
    k = (te >= tw - 1e-9) & (te < Tend - 1e-9)
    X = sol.y[:, k]; t = te[k]
    p = np.array([parts(a, X[:, i]) for i, a in enumerate(t)]).T
    o = dict(t=t, q=X[0], qd=X[1], d=X[2], dd=X[3], xh=X[4], vh=X[5], qdd=p[0], ddd=p[1], ah=p[2],
             T=p[5], Fh=p[6], Fm=p[7], Fr=p[8], Fx=p[9], Fy=p[10], sp=p[11], hp=p[12],
             setup=S, P=P, all_t=sol.t, all_x=sol.y)
    return o


# ---------------------------------------------------------------- estimator
STANDARD = dict(Rs=0.0, Rp=0.0, hb=0.0, hM=0.0, Mh=0.0, Mc=0.0, muh=0.0, muc=0.0)   # sheave = point at its centre


def rim_point(P):
    """LBS and angle of the outermost point of the sheave: the best place for a point sheave."""
    x, y = sheave(P); x += P['Rs']
    return dict(LBS=math.hypot(x, y), boom=math.atan2(y, x))


TERMS = {  # structural terms that can be left out of the estimator, one at a time
    'sheave radius': dict(Rs=0.0), 'rack moment': dict(Rp=0.0), 'normal offsets': dict(hb=0.0, hM=0.0),
    'hoist drive inertia': dict(Mh=0.0), 'crowd drive inertia': dict(Mc=0.0), 'drive losses': dict(muh=0.0, muc=0.0)}


def drive_state(o):
    """What drive encoders alone give: q, d and rates from xh, xc through the RIGID-rope kinematics."""
    P, S = o['P'], o['setup']
    xc = o['d'] - P['Rp']*o['q']; vc = o['dd'] - P['Rp']*o['qd']; ac = o['ddd'] - P['Rp']*o['qdd']
    q, d = o['q'].copy(), o['d'].copy()
    for _ in range(8):
        f1 = rope_travel(q, d, P) - S['x00'] - o['xh']; f2 = d - P['Rp']*q - xc
        _, _, _, _, Jq, Jd = rope(q, d, P)
        dq = (f1 - Jd*f2)/(Jq + Jd*P['Rp'])
        q = q - dq; d = d - (f2 + P['Rp']*dq)
    _, _, _, _, Jq, Jd = rope(q, d, P)
    D = Jq + Jd*P['Rp']
    qd = (o['vh'] - Jd*vc)/D; dd = vc + P['Rp']*qd
    Jqt, Jdt = jac_rate(q, qd, d, dd, P)
    qdd = (o['ah'] - Jqt*qd - Jdt*dd - Jd*ac)/D; ddd = ac + P['Rp']*qdd
    return dict(q=q, qd=qd, qdd=qdd, d=d, dd=dd, ddd=ddd)


def residuals(o, E, sensors='joint', shift=None):
    """Load residuals (Rq, Rd) from drive-side forces, with estimator parameters E."""
    P = o['P']
    z = {k: o[k] for k in ('q', 'qd', 'qdd', 'd', 'dd', 'ddd')} if sensors == 'joint' else drive_state(o)
    vc = o['dd'] - P['Rp']*o['qd']; ac = o['ddd'] - P['Rp']*o['qdd']      # crowd encoder
    T = o['Fh'] - E['muh']*np.abs(o['Fh'])*np.tanh(o['vh']/P['eps']) - E['Mh']*o['ah']
    Fr = o['Fm'] - E['muc']*np.abs(o['Fm'])*np.tanh(vc/P['eps']) - E['Mc']*ac
    _, _, _, _, Jq, Jd = rope(z['q'], z['d'], E)
    fq, fd = handle_forces(z['q'], z['qd'], z['qdd'], z['d'], z['dd'], z['ddd'], E)
    return fq - (Jq*T - E['Rp']*Fr), fd - (Jd*T + Fr), z


def estimate(o, E, point='bail', sensors='joint', dpoint=(0.0, 0.0)):
    """World force error (Fx, Fy) and the errors of the two contact-free quantities."""
    Rq, Rd, z = residuals(o, E, sensors)
    sp, hp = contact(o['t'], point, z['d'], E)
    Fx, Fy = joint_to_load(Rq, Rd, sp + dpoint[0], hp + dpoint[1], z['q'])
    Qq, Qd = load_to_joint(o['Fx'], o['Fy'], o['sp'], o['hp'], o['q'])
    return Fx - o['Fx'], Fy - o['Fy'], Rd - Qd, Rq - Qq


def stats(e):
    return e.mean()/1e3, np.sqrt((e*e).mean())/1e3, np.abs(e).max()/1e3
