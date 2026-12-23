# G1 design checks: is the rope/rack model in rope_rack_shovel_model.py derived correctly? (22 Dec 2026)
# Usage, from the repository root: python -I M2/experiments/09_rope_rack_plant/design/check_model_equations.py
# Writes nothing. Each check uses a route that does not share the code it checks.
import math
import os
import sys
import numpy as np
import sympy as sp
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rope_rack_shovel_model as g   # noqa: E402

P = g.P0
rng = np.random.default_rng(20261222)
fails = []


def report(name, value, bound, unit):
    ok = value <= bound
    fails.extend([] if ok else [name])
    print(f"{name:72s} {value:10.2e} {unit:8s} bound {bound:.0e}  {'PASS' if ok else 'FAIL'}")


# --- K1. Rope geometry: length by brute force (shortest path over the sheave), no tangent formula
def rope_length_brute(q, d):
    s = d + P['datum']
    B = np.array([s*math.cos(q) - P['hb']*math.sin(q), s*math.sin(q) + P['hb']*math.cos(q)])
    S = np.array(g.sheave(P)); R = P['Rs']
    th_in = math.radians(135.0)            # fixed lead-in point on the drum side of the sheave
    # Length = arc on the sheave + straight part, with the straight part perpendicular to the radius
    # where the rope leaves the sheave. That point is found by bisection, not by the formula of rope_rack_shovel_model.
    f = lambda th: R*(th_in - th) + np.hypot(*(B - S - R*np.array([math.cos(th), math.sin(th)])))
    c = B - S; a0 = math.atan2(c[1], c[0])
    lo, hi = a0 + 0.02, a0 + math.pi/2 + 0.6
    def g0(th):
        m = np.array([math.cos(th), math.sin(th)])
        return float(np.dot(c - R*m, m))    # zero when B - point is perpendicular to the radius
    for _ in range(200):
        mid = 0.5*(lo + hi)
        lo, hi = (mid, hi) if g0(mid) > 0 else (lo, mid)
    return f(0.5*(lo + hi))


e1 = e2 = 0.0
for _ in range(200):
    q, d = rng.uniform(-0.75, 0.3), rng.uniform(5.0, 9.0)
    h = 1e-4
    Jq = -(rope_length_brute(q + h, d) - rope_length_brute(q - h, d))/(2*h)
    Jd = -(rope_length_brute(q, d + h) - rope_length_brute(q, d - h))/(2*h)
    _, _, _, _, a, b = g.rope(q, d, P)
    e1 = max(e1, abs(a - Jq), abs(b - Jd))
    e2 = max(e2, abs((g.rope_travel(q, d, P) - g.rope_travel(-0.2, 7.0, P))
                     + (rope_length_brute(q, d) - rope_length_brute(-0.2, 7.0))))
report('K1a rope force direction = derivative of a separately computed length', e1, 1e-6, 'm')
report('K1b rope travel = separately computed length (200 poses)', e2, 1e-9, 'm')

# --- K2. Handle + crowd + hoist by Lagrange (sympy), against handle_forces and the actuation map
t = sp.symbols('t')
M, I, h, c, Rp, Mc, gr = sp.symbols('M I h c Rp Mc g', positive=True)
q, d = sp.Function('q')(t), sp.Function('d')(t)
x = (d + c)*sp.cos(q) - h*sp.sin(q); y = (d + c)*sp.sin(q) + h*sp.cos(q)
L = M*(x.diff(t)**2 + y.diff(t)**2)/2 + I*q.diff(t)**2/2 + Mc*(d.diff(t) - Rp*q.diff(t))**2/2 - M*gr*y
Eq = [sp.simplify(L.diff(v.diff(t)).diff(t) - L.diff(v)) for v in (q, d)]
sy = sp.symbols('q0 q1 q2 d0 d1 d2')
sub = [(q.diff(t, 2), sy[2]), (d.diff(t, 2), sy[5]), (q.diff(t), sy[1]), (d.diff(t), sy[4]), (q, sy[0]), (d, sy[3])]
F = [sp.lambdify(sy + (M, I, h, c, Rp, Mc, gr), e.subs(sub)) for e in Eq]
Pn = {**P, 'fv3': 0.0, 'fc3': 0.0, 'fv4': 0.0, 'fc4': 0.0}
err = 0.0
for _ in range(500):
    z = [rng.uniform(-0.8, 0.8), rng.uniform(-.3, .3), rng.uniform(-1, 1), rng.uniform(4, 9), rng.uniform(-.7, .7), rng.uniform(-1, 1)]
    ref = [f(*z, P['Md'], P['Izz'], P['hM'], P['c'], P['Rp'], P['Mc'], g.G) for f in F]
    a = g.handle_forces(z[0], z[1], z[2], z[3], z[4], z[5], Pn)
    ac = z[5] - P['Rp']*z[2]                              # crowd-drive inertia force through the rack
    own = [a[0] - P['Rp']*P['Mc']*ac, a[1] + P['Mc']*ac]
    err = max(err, *(abs(u - v) for u, v in zip(ref, own)))
report('K2  inertia, gravity and rack coupling = Lagrange (sympy, 500 states)', err, 1e-6, 'N, N m')


# --- K3. Newton-Euler in maximal coordinates (handle x, y, angle; pinion angle; drum travel), with the
#         saddle reaction and the rack force as unknowns and the constraints differentiated numerically
def cross(a, b):
    return a[0]*b[1] - a[1]*b[0]


def newton_euler(q, qd, d, dd, T, Fr_drive, Fx, Fy, sp_, hp_):
    """Returns qdd, ddd. Fr_drive: crowd force at the pinion after drive losses."""
    M, I, hM, R = P['Md'], P['Izz'], P['hM'], P['Rp']
    Jp = P['Mc']*R*R
    uv = lambda th: (np.array([math.cos(th), math.sin(th)]), np.array([-math.sin(th), math.cos(th)]))
    u, n = uv(q); r = d + P['c']
    C = r*u + hM*n
    vC = dd*u + r*qd*n - hM*qd*u
    X = np.array([C[0], C[1], q, 0.0])
    def A(X):
        u, n = uv(X[2]); C = X[:2]
        pitch = R*n                                      # rack pitch point, above the shaft centre
        a1 = np.array([n[0], n[1], -float(C @ u), 0.0])  # d/dt[(C . n)] = 0: the handle slides in the saddle
        # no slip: (velocity of the handle material at the pitch point) . u = (velocity of the pinion rim) . u
        lever = pitch - C
        vrot = np.array([-lever[1], lever[0]])           # z x lever
        rim = np.array([-pitch[1], pitch[0]])            # z x pitch
        a2 = np.array([u[0], u[1], float(vrot @ u), -float(rim @ u)])
        return np.vstack([a1, a2])
    psid = -(dd - R*qd)/R                                # from no slip; checked by A V = 0 below
    V = np.array([vC[0], vC[1], qd, psid])
    assert np.abs(A(X) @ V).max() < 1e-9
    h = 1e-6
    Adot = (A(X + h*V) - A(X - h*V))/(2*h)
    B = (d + P['datum'])*u + P['hb']*n
    _, _, ex, ey, _, _ = g.rope(q, d, P)
    e = np.array([ex, ey]); W = np.array([0.0, -M*g.G]); FL = np.array([Fx, Fy]); pL = sp_*u + hp_*n
    fr = P['fv4']*dd + P['fc4']*math.tanh(dd/P['eps'])   # crowd slide friction, on the line through O3
    tf = P['fv3']*qd + P['fc3']*math.tanh(qd/P['eps'])
    force = T*e + W + FL - fr*u
    mom = cross(B - C, T*e) + cross(pL - C, FL) + cross(-C, -fr*u) - tf
    torque = -R*Fr_drive                                 # pinion torque that pushes the handle outward
    m = np.diag([M, M, I, Jp])
    KKT = np.block([[m, -A(X).T], [A(X), np.zeros((2, 2))]])
    sol = np.linalg.solve(KKT, np.concatenate([[force[0], force[1], mom, torque], -Adot @ V]))
    a, al = sol[:2], sol[2]
    ud, udd = qd*n, al*n - qd*qd*u
    return al, float(a @ u) + 2*float(vC @ ud) + float(C @ udd)


S = g.plant_setup(P, 'D'); _, parts = g.make_rhs(P, S, 'D', 'XY', 'tip')
err = 0.0
for _ in range(300):
    st = [rng.uniform(-.7, .1), rng.uniform(-.2, .2), rng.uniform(6.8, 8.6), rng.uniform(-.5, .5), 0.0, rng.uniform(-1, 1), 0.0, 0.0]
    st[4] = g.rope_travel(st[0], st[2], P) - S['x00'] + rng.uniform(-.01, .01)
    tt = rng.uniform(12, 50); p = parts(tt, st)
    ne = newton_euler(st[0], st[1], st[2], st[3], p[5], p[8], p[9], p[10], p[11], p[12])
    err = max(err, abs(ne[0] - p[0]), abs(ne[1] - p[1]))
report('K3  plant accelerations = Newton-Euler with reactions (300 states)', err, 1e-8, 'SI')

# --- K4. Energy balance over a full closed-loop run
o = g.simulate(P, 'D', 'XY', 'tip', tw=0.0, Tend=60.0)
r = o['d'] + P['c']
KE = 0.5*P['Md']*((o['dd'] - P['hM']*o['qd'])**2 + (r*o['qd'])**2) + 0.5*P['Izz']*o['qd']**2 \
    + 0.5*P['Mc']*(o['dd'] - P['Rp']*o['qd'])**2 + 0.5*P['Mh']*o['vh']**2
PE = P['Md']*g.G*(r*np.sin(o['q']) + P['hM']*np.cos(o['q']))
xr = g.rope_travel(o['q'], o['d'], P) - S['x00']
sig = o['xh'] - xr; _, _, _, _, Jq, Jd = g.rope(o['q'], o['d'], P); vr = Jq*o['qd'] + Jd*o['dd']
SE = S['T0']*sig + 0.5*S['K']*sig**2
vc = o['dd'] - P['Rp']*o['qd']
u, n = np.array([np.cos(o['q']), np.sin(o['q'])]), np.array([-np.sin(o['q']), np.cos(o['q'])])
vt = (o['dd'] - o['hp']*o['qd'])*u + (o['sp']*o['qd'])*n   # velocity of the handle material at the contact point
pw = o['Fh']*o['vh'] + o['Fm']*vc + o['Fx']*vt[0] + o['Fy']*vt[1] \
    - P['muh']*np.abs(o['Fh'])*np.tanh(o['vh']/P['eps'])*o['vh'] - P['muc']*np.abs(o['Fm'])*np.tanh(vc/P['eps'])*vc \
    - S['C']*(o['vh'] - vr)**2 - P['fv3']*o['qd']**2 - P['fc3']*np.abs(o['qd']*np.tanh(o['qd']/P['eps'])) \
    - P['fv4']*o['dd']**2 - P['fc4']*np.abs(o['dd']*np.tanh(o['dd']/P['eps']))
E = KE + PE + SE
from scipy.integrate import cumulative_simpson   # noqa: E402
W = np.concatenate([[0], cumulative_simpson(pw, x=o['t'])])
report('K4  energy in = energy stored + lost, D motion, 60 s (rel. to swing of E)', np.abs(E - E[0] - W).max()/np.ptp(E), 1e-5, '-')

# --- K5. Bridge to M1: with hM = 0 the handle needs exactly the M1 forces, whatever drives it
def m1(q, qd, qdd, d, dd, ddd):      # run_MS02P08B_simscape.m, local_model
    r = d - 1.32
    return ((287900 + 54300*r**2)*qdd + 2*54300*r*dd*qd + 54300*9.80665*r*np.cos(q) + 3800*qd + 340*np.tanh(qd/1e-3),
            54300*ddd - 54300*r*qd**2 + 54300*9.80665*np.sin(q) + 1473*dd + 480*np.tanh(dd/1e-3))
PB = {**P, 'hM': 0.0}
ob = g.simulate(PB, 'D', 'XY', 'bail')
a = m1(ob['q'], ob['qd'], ob['qdd'], ob['d'], ob['dd'], ob['ddd'])
_, _, _, _, Jq, Jd = g.rope(ob['q'], ob['d'], PB)
Qq, Qd = g.load_to_joint(ob['Fx'], ob['Fy'], ob['sp'], ob['hp'], ob['q'])
Fr = ob['Fr'] - P['Mc']*(ob['ddd'] - P['Rp']*ob['qdd'])
report('K5a M1 saddle torque = rope and rack torque + load (hM = 0)', np.abs(a[0] - (Jq*ob['T'] - P['Rp']*Fr + Qq)).max()/np.abs(a[0]).max(), 1e-9, 'rel')
report('K5b M1 crowd force  = rope and rack force + load (hM = 0)', np.abs(a[1] - (Jd*ob['T'] + Fr + Qd)).max()/np.abs(a[1]).max(), 1e-9, 'rel')

# --- K6. Contact point: force and moment algebra, by cross products
err = 0.0
for _ in range(500):
    q, sp_, hp_, Fx, Fy = rng.uniform(-1, 1), rng.uniform(6, 13), rng.uniform(-2, 1), *rng.uniform(-3e5, 3e5, 2)
    u = np.array([math.cos(q), math.sin(q)]); n = np.array([-u[1], u[0]]); p = sp_*u + hp_*n
    Qq, Qd = g.load_to_joint(Fx, Fy, sp_, hp_, q)
    bx, by = g.joint_to_load(Qq, Qd, sp_, hp_, q)
    err = max(err, abs(Qq - cross(p, [Fx, Fy])), abs(Qd - (Fx*u[0] + Fy*u[1])), abs(bx - Fx), abs(by - Fy))
report('K6  moment about O3 and force along the handle by cross products', err, 1e-6, 'N, N m')

# --- K7. Contact-point error formula: assumed point off by (ds, dh)
# e_perp = (dh F_along - ds F_perp)/(sp + ds), e_along = 0
err = 0.0
for _ in range(500):
    q, sp_, hp_, Fx, Fy, ds, dh = rng.uniform(-1, 1), rng.uniform(6, 13), rng.uniform(-2, 1), *rng.uniform(-3e5, 3e5, 2), *rng.uniform(-2, 2, 2)
    al, pe = Fx*math.cos(q) + Fy*math.sin(q), -Fx*math.sin(q) + Fy*math.cos(q)
    bx, by = g.joint_to_load(*g.load_to_joint(Fx, Fy, sp_, hp_, q), sp_ + ds, hp_ + dh, q)
    ep = (dh*al - ds*pe)/(sp_ + ds)
    err = max(err, abs(bx - Fx + ep*math.sin(q)), abs(by - Fy - ep*math.cos(q)))
report('K7  closed form for a wrong contact point', err, 1e-6, 'N')
print('DESIGN CHECKS:', 'ALL PASS' if not fails else 'FAILED ' + ', '.join(fails))
