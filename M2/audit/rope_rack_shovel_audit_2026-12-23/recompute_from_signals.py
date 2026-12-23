# Audit of the rope- and rack-driven shovel experiment: recomputation from the saved Simscape signals.
# Imports nothing from the project. The handle equations are derived here from the Lagrangian (sympy). Rope and
# rack enter by virtual work: the rope force does work on the change of the rope path length, which is found by
# geometry (tangent point from the circle over the diameter bail-sheave centre) and differentiated numerically.
# Usage, from the repository root: python -I M2/audit/rope_rack_shovel_audit_2026-12-23/recompute_from_signals.py
import os
import numpy as np
import sympy as sp
from scipy.io import loadmat
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
DATA = os.path.join(ROOT, 'M2', 'experiments', '09_rope_rack_plant', 'rev1', 'results')
G = 9.80665
TRUE = dict(M=54300.0, c=-1.32, I=287900.0, bv=3800.0, bc=340.0, dv=1473.0, dc=480.0, h=0.304, hb=0.639,
            Rs=1.085, Rp=0.340, sx=9.21*np.sqrt(0.5), sy=9.21*np.sqrt(0.5), kh=1.0, kc=1.0)
LAYER = {'A': dict(Mh=1000.0, Mc=1000.0, lh=0.0, lc=0.0), 'B': dict(Mh=2*26.5*(32.4/.985)**2, Mc=14.8*(48.6/.34)**2, lh=.07, lc=.08)}
TIP = (2.318, -0.550)      # ahead of the bail; height above the line through the shaft
KNOWN = 8420*G


# ------------------------------------------------------------------ handle equations from the Lagrangian
def lagrange():
    t = sp.symbols('t'); q, d = sp.Function('q')(t), sp.Function('d')(t)
    M, c, I, h, g = sp.symbols('M c I h g')
    u, n = sp.Matrix([sp.cos(q), sp.sin(q)]), sp.Matrix([-sp.sin(q), sp.cos(q)])
    pos = (d + c)*u + h*n; vel = pos.diff(t)
    L = M*(vel.T*vel)[0]/2 + I*q.diff(t)**2/2 - M*g*pos[1]
    out = [sp.simplify(L.diff(x.diff(t)).diff(t) - L.diff(x)) for x in (q, d)]
    s = sp.symbols('q0 q1 q2 d0 d1 d2')
    back = [(q.diff(t, 2), s[2]), (d.diff(t, 2), s[5]), (q.diff(t), s[1]), (d.diff(t), s[4]), (q, s[0]), (d, s[3])]
    return sp.lambdify((*s, M, c, I, h, g), [e.subs(back) for e in out], 'numpy')


EOM = lagrange()


def load_run(name):
    f = [x for x in os.listdir(DATA) if x.startswith(f'run_{name}_')][0]
    m = loadmat(os.path.join(DATA, f), simplify_cells=True); S = m['signals']
    H, D, C, R, W = (np.asarray(S[k], float) for k in ('handle_motion', 'hoist_drive', 'crowd_drive', 'rope', 'load'))
    o = dict(t=np.asarray(S['t'], float), layer='B' if name[0] == 'B' else 'A', name=name,
             xh=D[:, 0], vh=D[:, 1], ah=D[:, 2], Fh=D[:, 3], xc=C[:, 0], vc=C[:, 1], ac=C[:, 2], Fc=C[:, 3],
             xd=R[:, 0], Tu=R[:, 2], Tn=R[:, 3], rack=np.asarray(S['rack_force'], float).ravel(),
             Fx=W[:, 0], Fy=W[:, 1], ahead=W[:, 3], above=W[:, 4])
    o.update(zip(('q', 'w', 'a', 'd', 'v', 'b'), H.T))
    return o


def window(o):
    k = (o['t'] > 24 - 1e-6) & (o['t'] < 72 - 1e-6)
    return {n: (x[k] if isinstance(x, np.ndarray) else x) for n, x in o.items()}


def rope_length(q, d, E):
    """Rope from the bail to a fixed point of the sheave: straight part plus the arc. Tangent point by Thales."""
    s = d + 1.5
    b = s*np.exp(1j*q) + 1j*E['hb']*np.exp(1j*q); c = E['sx'] + 1j*E['sy']
    D = np.abs(b - c); r = E['Rs']
    if r == 0:
        return D
    foot = c + (b - c)*r*r/D**2; half = r*np.sqrt(1 - (r/D)**2)
    side = 1j*(b - c)/D
    p = foot + half*side                                                # the tangent point from which the rope leaves clockwise
    return np.abs(b - p) + r*np.unwrap(np.angle((p - c)*1j))*(-1)       # going out, the contact point turns clockwise


def rope_arms(q, d, E, h=1e-5):
    a = -(rope_length(q + h, d, E) - rope_length(q - h, d, E))/(2*h)
    return a, -(rope_length(q, d + h, E) - rope_length(q, d - h, E))/(2*h)


def left_over(o, E, z=None):
    """Moment about the shaft and force along the handle that the drives cannot explain: the load."""
    z = z or o
    T = E['kh']*o['Fh'] - E['lh']*np.abs(o['Fh'])*np.tanh(o['vh']/1e-3) - E['Mh']*o['ah']
    R = E['kc']*o['Fc'] - E['lc']*np.abs(o['Fc'])*np.tanh(o['vc']/1e-3) - E['Mc']*o['ac']
    fq, fd = EOM(z['q'], z['w'], z['a'], z['d'], z['v'], z['b'], E['M'], E['c'], E['I'], E['h'], G)
    fq = fq + E['bv']*z['w'] + E['bc']*np.tanh(z['w']/1e-3); fd = fd + E['dv']*z['v'] + E['dc']*np.tanh(z['v']/1e-3)
    aq, ad = rope_arms(z['q'], z['d'], E)
    return fq - aq*T + E['Rp']*R, fd - ad*T - R


def to_xy(Mo, Fu, ahead, up, q, d):
    Fn = (Mo + up*Fu)/(d + 1.5 + ahead)
    z = (Fu + 1j*Fn)*np.exp(1j*q)
    return z.real, z.imag


def point(o, E, where, off=(0, 0)):
    if where == 'true':
        return o['ahead'], 0.639*(o['name'] != 'Z') + o['above']
    return {'bail': (0.0 + off[0], E['hb'] + off[1]), 'tip': (TIP[0] + off[0], TIP[1] + off[1])}[where]


def error(o, E, where, off=(0, 0), z=None):
    Mo, Fu = left_over(o, E, z); z = z or o
    x, y = to_xy(Mo, Fu, *point(o, E, where, off), z['q'], z['d'])
    return x - o['Fx'], y - o['Fy']


rms = lambda e: float(np.sqrt(np.mean(np.square(e))))/1e3
par = lambda layer, **kw: {**TRUE, **LAYER[layer], **kw}
STANDARD = dict(h=0.0, hb=0.0, Rs=0.0, Rp=0.0, Mh=0.0, Mc=0.0, lh=0.0, lc=0.0)
RIM = {**STANDARD, 'sx': TRUE['sx'] + 1.085}
NAMES = ('M', 'Mc_', 'J', 'bv', 'bc', 'dv', 'dc', 'kh', 'kc')


def columns(o, E, weigh=True):
    """The two force balances are linear in M, M c, I + M c^2, frictions and the two force scales. Each column is
    found by switching one parameter on in left_over(); nothing is written out by hand."""
    zero = {**E, **dict.fromkeys(('M', 'c', 'I', 'bv', 'bc', 'dv', 'dc', 'kh', 'kc'), 0.0)}
    f = lambda **k: np.array(left_over(o, {**zero, **k}))
    base = f()                                       # drive terms that are not fitted (zero in the standard model)
    m = f(M=1.0) - base
    cols = [m, None, f(I=1.0) - base, f(bv=1.0) - base, f(bc=1.0) - base, f(dv=1.0) - base, f(dc=1.0) - base, f(kh=1.0) - base, f(kc=1.0) - base]
    cols[1] = (f(M=1.0, c=1.0) - f(M=1.0, c=-1.0))/2                 # odd part in c: the M c column
    w = np.array([1/(o['d'] + 1.5) if weigh else np.ones_like(o['d']), np.ones_like(o['d'])])
    return np.array([x*w for x in cols]).reshape(9, -1).T, base*w, w


def fit(empty, loaded, E, weigh=True, free=NAMES, fixed=None):
    A, y = [], []
    for o, W in ((empty, 0.0), (loaded, KNOWN)):
        X, base, w = columns(o, E, weigh)
        Fu = -W*np.sin(o['q']); Fn = -W*np.cos(o['q'])
        Q = np.array([(o['d'] + 1.5)*Fn - E['hb']*Fu, Fu])*w - base
        A.append(X); y.append(Q.ravel())
    A, y = np.vstack(A), np.concatenate(y); fixed = fixed or {}
    keep = [i for i, n in enumerate(NAMES) if n not in fixed]
    y = y - sum(A[:, NAMES.index(n)]*v for n, v in fixed.items()) if fixed else y
    B = A[:, keep]; sc = np.linalg.norm(B, axis=0); p = np.linalg.lstsq(B/sc, y, rcond=None)[0]/sc
    v = dict(zip([NAMES[i] for i in keep], p), **fixed)
    c = v['Mc_']/v['M']
    return {**E, 'M': v['M'], 'c': c, 'I': v['J'] - v['M']*(c*c), 'bv': v['bv'], 'bc': v['bc'], 'dv': v['dv'], 'dc': v['dc'], 'kh': v['kh'], 'kc': v['kc']}


def fit_all(empty, loaded, E):
    """As fit(), with the mass height, both drive masses and both losses fitted too (the geometry stays given)."""
    A, y = [], []; none = {**E, 'h': 0.0, 'Mh': 0.0, 'Mc': 0.0, 'lh': 0.0, 'lc': 0.0}
    zero = {**none, **dict.fromkeys(('M', 'c', 'I', 'bv', 'bc', 'dv', 'dc', 'kh', 'kc'), 0.0)}
    for o, W in ((empty, 0.0), (loaded, KNOWN)):
        X, _, w = columns(o, none); f = lambda **k: (np.array(left_over(o, {**zero, **k}))*w).ravel()
        more = [(f(M=1.0, h=1.0) - f(M=1.0, h=-1.0))/2] + [f(**{k: 1.0}) for k in ('Mh', 'Mc', 'lh', 'lc')]
        Fu = -W*np.sin(o['q']); Fn = -W*np.cos(o['q'])
        A.append(np.column_stack([X, *more])); y.append((np.array([(o['d'] + 1.5)*Fn - E['hb']*Fu, Fu])*w).ravel())
    A, y = np.vstack(A), np.concatenate(y); sc = np.linalg.norm(A, axis=0); p = np.linalg.lstsq(A/sc, y, rcond=None)[0]/sc
    c, h = p[1]/p[0], p[9]/p[0]
    return dict(E, M=p[0], c=c, h=h, I=p[2] - p[0]*(c*c + h*h), bv=p[3], bc=p[4], dv=p[5], dc=p[6], kh=p[7], kc=p[8], Mh=p[10], Mc=p[11], lh=p[12], lc=p[13])


def encoders(o, E, zeroed=True):
    """q3 and d4 from drum and pinion travel through a rope that does not stretch."""
    q0, d0 = np.radians(-20.0), 7.75
    L0 = rope_length(np.array([q0]), np.array([d0]), E)[0]
    xc = o['xc'] + d0 - E['Rp']*q0; q = o['q'] + 0.0; goal = L0 - o['xh'] - (0.0 if zeroed else o['stretch0'])
    for _ in range(12):
        d = xc + E['Rp']*q; f = rope_length(q, d, E) - goal; aq, ad = rope_arms(q, d, E)
        q = q + f/(aq + E['Rp']*ad)
    d = xc + E['Rp']*q; aq, ad = rope_arms(q, d, E); D = aq + E['Rp']*ad
    w = (o['vh'] - ad*o['vc'])/D; v = o['vc'] + E['Rp']*w
    h = 1e-5; p, m = rope_arms(q + h*w, d + h*v, E), rope_arms(q - h*w, d - h*v, E)
    aqt, adt = (p[0] - m[0])/(2*h), (p[1] - m[1])/(2*h)
    a = (o['ah'] - aqt*w - adt*v - ad*o['ac'])/D
    return dict(q=q, w=w, a=a, d=d, v=v, b=o['ac'] + E['Rp']*a)


if __name__ == '__main__':
    runs = {n: load_run(n) for n in ('A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'B1', 'B2', 'B3', 'B4', 'B5', 'B6', 'Z')}
    W = {n: window(o) for n, o in runs.items()}
    print('A. Are the saved signals consistent with each other? Largest difference in the window, all 13 runs')
    c8 = np.array([1/280, -4/105, 1/5, -4/5, 0, 4/5, -1/5, 4/105, -1/280])
    der = lambda x: np.convolve(x, c8[::-1], 'valid')*300
    for a, b, u in (('q', 'w', 'rad/s'), ('w', 'a', 'rad/s2'), ('d', 'v', 'm/s'), ('v', 'b', 'm/s2'), ('xh', 'vh', 'm/s'), ('vh', 'ah', 'm/s2'), ('xc', 'vc', 'm/s'), ('vc', 'ac', 'm/s2')):
        e = [np.abs(der(o[a]) - o[b][4:-4]).max()/np.abs(o[b]).max() for o in W.values()]
        print(f'  d/dt {a:2s} against {b:2s}: {max(e):.1e} of the peak')
    print('B. Forces: rope force from the hoist drive against the pull logged at the bail; rack force; load left over')
    for n, o in W.items():
        E = par(o['layer'], **(dict(h=0.0, hb=0.0) if n == 'Z' else {}))
        T = o['Fh'] - E['lh']*abs(o['Fh'])*np.tanh(o['vh']/1e-3) - E['Mh']*o['ah']
        R = o['Fc'] - E['lc']*abs(o['Fc'])*np.tanh(o['vc']/1e-3) - E['Mc']*o['ac']
        Mo, Fu = left_over(o, E); tn = -o['Fx']*np.sin(o['q']) + o['Fy']*np.cos(o['q']); tu = o['Fx']*np.cos(o['q']) + o['Fy']*np.sin(o['q'])
        ah, up = point(o, E, 'true')
        print(f"  {n:2s} rope {np.abs(T - np.hypot(o['Tu'], o['Tn'])).max():6.2f} N, rack {np.abs(R - o['rack']).max():6.2f} N, F_along {np.abs(Fu - tu).max():5.2f} N, M_O {np.abs(Mo - (o['d'] + 1.5 + ah)*tn + up*tu).max():6.2f} N m")
    print('C. RMS errors, kN, F_x / F_y (bias in brackets) and largest F_y')
    A5, A6, B5 = W['A5'], W['A6'], W['B5']; a, b = par('A'), par('B')
    for txt, o, E, wh, off in (('A5 told the tip', A5, a, 'tip', (0, 0)), ('A5 told the bail', A5, a, 'bail', (0, 0)), ('A5 0.3 m too far out', A5, a, 'tip', (.3, 0)),
                               ('A5 0.3 m too high', A5, a, 'tip', (0, .3)), ('A6 told the tip', A6, a, 'tip', (0, 0)), ('A6 told the bail', A6, a, 'bail', (0, 0)), ('A6 told where it is', A6, a, 'true', (0, 0)),
                               ('sheave radius out', A5, {**a, 'Rs': 0.0}, 'tip', (0, 0)), ('offsets out', A5, {**a, 'h': 0.0, 'hb': 0.0}, 'tip', (0, 0)), ('rack moment out', A5, {**a, 'Rp': 0.0}, 'tip', (0, 0)),
                               ('losses out', B5, {**b, 'lh': 0.0, 'lc': 0.0}, 'tip', (0, 0)), ('crowd inertia out', B5, {**b, 'Mc': 0.0}, 'tip', (0, 0)), ('hoist inertia out', B5, {**b, 'Mh': 0.0}, 'tip', (0, 0))):
        x, y = error(o, E, wh, off); print(f'  {txt:22s} {rms(x):7.3f} ({x.mean()/1e3:+7.3f})  {rms(y):7.3f} ({y.mean()/1e3:+7.3f})  largest {np.abs(y).max()/1e3:6.2f}')
    print('D. Standard model, calibrated on runs 1 and 2')
    for lay, txt, S in (('A', 'sheave centre', STANDARD), ('A', 'sheave rim', RIM), ('B', 'sheave rim', RIM)):
        E = fit(W[lay + '1'], W[lay + '2'], par(lay, **S))
        print(f"  layer {lay}, {txt}: M {E['M']:.0f} kg, c {E['c']:+.3f} m, scales {E['kh']:.4f} hoist, {E['kc']:.4f} crowd")
        for n, wh in (('3', 'bail'), ('4', 'bail'), ('5', 'bail'), ('5', 'tip')):
            x, y = error(W[lay + n], E, wh); print(f'     run {lay}{n} told the {wh:4s} {rms(x):7.3f} / {rms(y):7.3f}')
        r = [to_xy(*left_over(W[lay + n], E), 0.0, 0.0, W[lay + n]['q'], W[lay + n]['d'])[1].mean()/1e3 for n in '12']
        print(f'     known weight {KNOWN/1e3:.1f} kN read as {r[0] - r[1]:.2f} kN (loaded minus empty, mean F_y)')
    E = fit_all(W['B1'], W['B2'], b); own = dict(E, Mh=E['Mh']/E['kh'], Mc=E['Mc']/E['kc'], lh=E['lh']/E['kh'], lc=E['lc']/E['kc'])
    print('  layer B, rope and rack in the model, fitted value against true [%]: ' + ', '.join(f'{k} {100*(own[k]/b[k] - 1):+.4f}' for k in ('M', 'c', 'h', 'Mh', 'Mc', 'lh', 'lc', 'kh', 'kc', 'I', 'bv', 'bc', 'dv', 'dc')))
    print('     largest RMS error, runs B3 to B6: ' + f"{max(rms(e) for n in '3456' for e in error(W['B' + n], E, 'true')):.4f} kN")
    print('E. Motor encoders only')
    for n in ('A3', 'A5', 'B5'):
        o = W[n]; E = par(n[0]); z = encoders(o, E); x, y = error(o, E, 'bail' if n == 'A3' else 'tip', z=z); e = 1e3*(z['w'] - o['w'])
        print(f"  {n} {rms(x):.3f} / {rms(y):.3f} kN, q3 {np.degrees(np.abs(z['q'] - o['q'])).max():.4f} deg, q3 rate {np.sqrt(np.mean(e*e)):.3f} RMS, {np.abs(e).max():.3f} largest, mrad/s")
