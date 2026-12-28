# Audit of the horizontal load test: every reported number again, from the saved signals.
#
# Reads the results file, the log, the earlier vertical-only run and the two model files. Writes nothing.
# Imports nothing from the project: the equations of motion are derived here from the energies (Lagrange),
# the two-channel estimate is solved as a 2 x 2 system from the Jacobian of the bail point.
#
#   python -I M2/audit/horizontal_load_audit_2026-12-28/recompute_from_saved_signals.py
#   (from the repository root; Python 3 with numpy, scipy, h5py, sympy)
import hashlib
import os
import re
import xml.etree.ElementTree as ET
import zipfile

import h5py
import numpy as np
import sympy as sp
from scipy.integrate import cumulative_simpson

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
HL = os.path.join(ROOT, 'M2', 'experiments', '08_held_out', 'hload')
OLD = os.path.join(ROOT, 'M2', 'experiments', '08_held_out', 'rev2', 'P08B_addendum', 'MS02P08B_addendum_results.mat')
RUNS = ['E0_V', 'E0_XY', 'E0_X', 'E1_V', 'E1_XY', 'E1_X']
VALUES = ['none', 'Md', 'Izz', 'c', 'all']

# Machine values as written in the test plan
TRUE = dict(Md=54300.0, c=-1.32, Izz=287900.0, fv3=3800.0, fc3=340.0, fv4=1473.0, fc4=480.0, g=9.80665, eps=1e-3)
FV3_IN_MODEL = 66.322512*180/np.pi          # the model file stores the damping per degree, rounded


def values(which):
    p = dict(TRUE)
    if which in ('Md', 'all'):
        p['Md'] *= 1.05
    if which in ('Izz', 'all'):
        p['Izz'] *= 1.10
    if which in ('c', 'all'):
        p['c'] += 0.05
    return p


# ---------------------------------------------------------------- equations of motion from the energies
t = sp.symbols('t')
Md, c, Izz, g = sp.symbols('Md c Izz g')
q, d = sp.Function('q')(t), sp.Function('d')(t)
xg, yg = (d + c)*sp.cos(q), (d + c)*sp.sin(q)
L = Md*(sp.diff(xg, t)**2 + sp.diff(yg, t)**2)/2 + Izz*sp.diff(q, t)**2/2 - Md*g*yg
eq3 = sp.simplify(sp.diff(sp.diff(L, sp.diff(q, t)), t) - sp.diff(L, q))
eq4 = sp.simplify(sp.diff(sp.diff(L, sp.diff(d, t)), t) - sp.diff(L, d))
Q, Qd, Qdd, D, Dd, Ddd = sp.symbols('Q Qd Qdd D Dd Ddd')
back = [(sp.diff(q, t, 2), Qdd), (sp.diff(d, t, 2), Ddd), (sp.diff(q, t), Qd), (sp.diff(d, t), Dd), (q, Q), (d, D)]
rigid3 = sp.lambdify((Q, Qd, Qdd, D, Dd, Ddd, Md, c, Izz, g), eq3.subs(back), 'numpy')
rigid4 = sp.lambdify((Q, Qd, Qdd, D, Dd, Ddd, Md, c, Izz, g), eq4.subs(back), 'numpy')
xb, yb = (D + sp.Rational(3, 2))*sp.cos(Q), (D + sp.Rational(3, 2))*sp.sin(Q)      # bail point
J = sp.Matrix([[sp.diff(xb, Q), sp.diff(xb, D)], [sp.diff(yb, Q), sp.diff(yb, D)]])
jac = sp.lambdify((Q, D), J, 'numpy')


def efforts(p, s):
    a3 = rigid3(s['q'], s['qd'], s['qdd'], s['d'], s['dd'], s['ddd'], p['Md'], p['c'], p['Izz'], p['g'])
    a4 = rigid4(s['q'], s['qd'], s['qdd'], s['d'], s['dd'], s['ddd'], p['Md'], p['c'], p['Izz'], p['g'])
    a3 = a3 + p['fv3']*s['qd'] + p['fc3']*np.tanh(s['qd']/p['eps'])
    a4 = a4 + p['fv4']*s['dd'] + p['fc4']*np.tanh(s['dd']/p['eps'])
    return a3, a4


def both(p, s):
    """two-channel estimate: solve J' F = (effort of the model minus effort of the drives)"""
    a3, a4 = efforts(p, s)
    r = np.stack([a3 - s['t3'], a4 - s['f4']], axis=-1)[..., None]
    jj = np.empty((s['q'].size, 2, 2))
    m = jac(s['q'], s['d'])
    for i in range(2):
        for k in range(2):
            jj[:, k, i] = m[i][k]                                                 # transposed
    F = np.linalg.solve(jj, r)[..., 0]
    return F[:, 0], F[:, 1]


def saddle(p, s):
    a3, _ = efforts(p, s)
    return (a3 - s['t3'])/((s['d'] + 1.5)*np.cos(s['q']))


def three(e):
    return np.array([e.mean(), np.sqrt(np.mean(e*e)), np.abs(e).max()])/1e3


def md5(f):
    return hashlib.md5(open(f, 'rb').read()).hexdigest()


ok = True


def check(name, cond, text=''):
    global ok
    ok &= bool(cond)
    print(f"{'ok  ' if cond else 'NOT '} {name}{': ' + text if text else ''}")


print('1. FILES')
for line in open(os.path.join(HL, 'HLOAD_TRANSFER_MD5.txt')):
    h, size, f = line.split()
    p = os.path.join(HL, f)
    check(f, md5(p) == h and os.path.getsize(p) == int(size), h)

print('\n2. MODEL FILE AGAINST THE VERTICAL-ONLY MODEL (read as text)')


def blocks(f):
    r = ET.fromstring(zipfile.ZipFile(f).read('simulink/systems/system_root.xml'))
    skip = ('Position', 'ZOrder', 'PortCounts', 'LibraryVersion', 'PortId')
    B = {b.get('SID'): (b.get('Name').replace('\n', ' '), {p.get('Name'): (p.text or '') for p in b.iter('P') if p.get('Name') not in skip})
         for b in r.iter('Block')}
    lines = set()
    for ln in r.findall('Line'):
        src = [p.text for p in ln.findall('P') if p.get('Name') == 'Src'] or ['-']
        for p in ln.iter('P'):
            if p.get('Name') == 'Dst':
                lines.add(tuple(sorted((src[0], p.text))))
    return B, lines


A_, la = blocks(os.path.join(ROOT, 'M2/model/M2_TorqueDriven_Validation.slx'))
B_, lb = blocks(os.path.join(ROOT, 'M2/model/M2_TorqueDriven_Validation_Fx.slx'))
print('   new blocks:', sorted(B_[k][0] for k in set(B_) - set(A_)), '| removed blocks:', sorted(set(A_) - set(B_)))
for k in sorted(set(A_) & set(B_), key=int):
    diff = {n: (A_[k][1].get(n), B_[k][1].get(n)) for n in sorted(set(A_[k][1]) | set(B_[k][1])) if A_[k][1].get(n) != B_[k][1].get(n)}
    if diff:
        print('   changed:', B_[k][0], diff)
print('   connections removed:', sorted(la - lb))
print('   connections added  :', sorted(lb - la))
print('   note: "outF" (105) and the force block (104) are fed by the same sine blocks (65, 102): the logged force is the')
print('         command, not a force measured in the mechanism. What the mechanism feels is checked in sections 4 and 5.')

f = h5py.File(os.path.join(HL, 'MS02_HLOAD_results.mat'), 'r')
fo = h5py.File(OLD, 'r')


def arr(g_, k):
    return np.asarray(g_[k], float).ravel()


def signals(run, start=5.0):
    s0 = f[f'R/runs/{run}/signals']
    tt = arr(s0, 't')
    k = tt >= start
    names = dict(q='q_3', qd='q_3_dot', qdd='q_3_ddot', d='d_4', dd='d_4_dot', ddd='d_4_ddot', t3='tau3_cmd', f4='f4_cmd',
                 Fx='Fx', Fy='Fy', qr='q3_ref', dr='d4_ref', j3='tau_3', j4='f_4', c3='tau3_coul', c4='f4_coul')
    s = {a: arr(s0, b)[k] for a, b in names.items()}
    s['t'] = tt[k]
    return s


print('\n3. ERROR TABLES (kN, average / RMS / largest); new code against the stored tables and the printed log')
log = open(os.path.join(HL, 'MS02_HLOAD_log.txt')).read()
num = r'\s*([+-]?\d+\.\d+)\s*/\s*(\d+\.\d+)\s*/\s*(\d+\.\d+)'
rows = re.findall(r'^   (none|Md|Izz|c|all)\s+S Fy' + num + r' \| T Fy' + num + r' \| T Fx' + num, log, re.M)
check('log holds 6 x 5 rows', len(rows) == 30)
worst_store = worst_log = worst_pred = 0
tab = {}
for i, run in enumerate(RUNS):
    s = signals(run)
    if i == 0:
        check('samples in the window', s['t'].size == 18001, f"{s['t'].size}, {s['t'][0]:.4f} to {s['t'][-1]:.4f} s")
    pred = np.asarray(f[f'R/pred/{run}'], float).T
    if pred.shape == (6, 5):
        pred = pred.T
    for j, v in enumerate(VALUES):
        p = values(v)
        fx, fy = both(p, s)
        got = [three(saddle(p, s) - s['Fy']), three(fy - s['Fy']), three(fx - s['Fx'])]
        tab[run, v] = got
        st = [arr(f[f'R/runs/{run}/err/{v}'], n) for n in ('S', 'Ty', 'Tx')]
        worst_store = max(worst_store, max(np.abs(a - b).max() for a, b in zip(got, st)))
        lr = rows[5*i + j]
        assert lr[0] == v
        lv = np.array(lr[1:], float).reshape(3, 3)
        worst_log = max(worst_log, np.abs(lv - np.array(got)).max())
        six = np.array([got[0][0], got[0][1], got[1][0], got[1][1], got[2][0], got[2][1]])
        worst_pred = max(worst_pred, np.abs(six - pred[j]).max())
        print(f"   {run:5s} {v:4s} saddle only Fy {got[0][0]:+9.4f} / {got[0][1]:8.4f} / {got[0][2]:8.4f} | two channels Fy "
              f"{got[1][0]:+9.4f} / {got[1][1]:8.4f} / {got[1][2]:8.4f} | Fx {got[2][0]:+8.4f} / {got[2][1]:7.4f} / {got[2][2]:7.4f}")
check('stored MATLAB tables', worst_store < 1e-9, f'largest difference {worst_store:.1e} kN')
check('printed log (4 decimals)', worst_log <= 0.5001e-4, f'largest difference {worst_log:.1e} kN')
check('predictions written before the run (limit 0.005 kN)', worst_pred < 0.005, f'largest difference {worst_pred:.1e} kN')

print('\n4. THE FIVE PREDICTIONS AND THE GATES')
m1 = m2x = m2y = 0
for run in RUNS:
    s = signals(run)
    e = saddle(TRUE, s) - s['Fy']
    m1 = max(m1, np.abs(e + s['Fx']*np.tan(s['q'])).max())
    fx, fy = both(TRUE, s)
    m2x, m2y = max(m2x, np.abs(fx - s['Fx']).max()), max(m2y, np.abs(fy - s['Fy']).max())
check('P1 saddle-only error = -Fx tan(q3), limit 1 N', m1 < 1, f'{m1:.3e} N')
check('P2 two channels give both forces, limit 0.1 N', max(m2x, m2y) < 0.1, f'Fy {m2y:.3e} N, Fx {m2x:.3e} N')
exact = dict(TRUE, fv3=FV3_IN_MODEL)
r = max(max(np.abs(both(exact, signals(run))[0] - signals(run)['Fx']).max(), np.abs(both(exact, signals(run))[1] - signals(run)['Fy']).max()) for run in RUNS)
print(f'     the rest of P2 is the rounded damping in the model file: with the rounded value it falls to {r:.1e} N')
for m in ('E0', 'E1'):
    G = np.array([np.concatenate([np.concatenate([tab[f'{m}_{l}', v][1][:2], tab[f'{m}_{l}', v][2][:2]]) for v in VALUES[1:]]) for l in ('V', 'XY', 'X')])
    check(f'P4 {m} two-channel errors same for the three loads, limit 0.002 kN', np.ptp(G, axis=0).max() <= 0.002, f'{np.ptp(G, axis=0).max():.5f} kN')
for run in RUNS:
    s = signals(run)
    mot = {k: float(arr(f[f'R/runs/{run}/motion'], k)[0]) for k in ('q3B_deg', 'q3A_deg', 'd4B', 'd4A', 'w')}
    qdeg = np.rad2deg(s['q'])
    mid, half = (qdeg.max() + qdeg.min())/2, (qdeg.max() - qdeg.min())/2
    dm, dh = (s['d'].max() + s['d'].min())/2, (s['d'].max() - s['d'].min())/2
    w3 = np.abs(s['j3'] - (s['t3'] - s['c3'])).max()/np.abs(s['t3']).max()
    w4 = np.abs(s['j4'] - (s['f4'] - s['c4'])).max()/np.abs(s['f4']).max()
    tr3, tr4 = np.rad2deg(np.abs(s['q'] - s['qr']).max()), np.abs(s['d'] - s['dr']).max()*1e3
    good = abs(mid - mot['q3B_deg']) < .5 and abs(dm - mot['d4B']) < .02 and abs(half/mot['q3A_deg'] - 1) < .05 and abs(dh/mot['d4A'] - 1) < .05 and max(w3, w4) < 1e-6
    check(f'{run} motion and wiring', good, f'angle {mid:+.3f} +/- {half:.3f} deg, stroke {dm:.4f} +/- {dh:.4f} m, tracking error {tr3:.4f} deg, {tr4:.2f} mm, wiring {max(w3, w4):.1e}')

print('\n5. CHECKS THAT THE TEST DID NOT MAKE')
print('   a) load V against the vertical-only runs saved on 19 December (separate file, separate session)')
old = {}


def walk(name, o):
    if isinstance(o, h5py.Dataset) and name.endswith('/signals/q_3'):
        old[name[:-4]] = o.size


fo.visititems(walk)
for name in old:
    m = 'E0' if 'E0' in name else 'E1'
    s0, s1 = fo[name], f[f'R/runs/{m}_V/signals']
    w = n = 0
    for k in ('q_3', 'd_4', 'q_3_dot', 'd_4_dot', 'q_3_ddot', 'd_4_ddot', 'tau3_cmd', 'f4_cmd'):
        if k in s0 and s0[k].size == s1[k].size:
            n += 1
            w = max(w, np.abs(arr(s0, k) - arr(s1, k)).max()/np.abs(arr(s1, k)).max())
    check(f'{name}', n == 8 and w < 1e-6, f'{n} of 8 signals compared, largest relative difference {w:.1e}')

print('   b) energy balance over 60 s: work of drives, friction, load = change of kinetic and potential energy')
print('      (uses only speeds, positions and the efforts, not the equations of motion and not the accelerations)')
for run in RUNS:
    s = signals(run)
    p = exact
    rr = s['d'] + p['c']
    E = 0.5*(p['Izz'] + p['Md']*rr**2)*s['qd']**2 + 0.5*p['Md']*s['dd']**2 + p['Md']*p['g']*rr*np.sin(s['q'])

    def bal(arm, sx):
        vx = s['dd']*np.cos(s['q']) - (s['d'] + arm)*np.sin(s['q'])*s['qd']
        vy = s['dd']*np.sin(s['q']) + (s['d'] + arm)*np.cos(s['q'])*s['qd']
        P = (s['t3'] - p['fv3']*s['qd'] - p['fc3']*np.tanh(s['qd']/p['eps']))*s['qd'] \
            + (s['f4'] - p['fv4']*s['dd'] - p['fc4']*np.tanh(s['dd']/p['eps']))*s['dd'] + sx*s['Fx']*vx + s['Fy']*vy
        W = cumulative_simpson(P, x=s['t'], initial=0)
        return np.abs(W - (E - E[0])).max()/1e3
    print(f"      {run:5s} largest gap {bal(1.5, 1)*1e3:7.4f} J | if the load acted 0.1 m further out {bal(1.6, 1):6.2f} kJ | if Fx had the other sign {bal(1.5, -1):6.2f} kJ")

print('   c) saved speeds and accelerations against differences of the saved positions')
for run in RUNS:
    s = signals(run, 0.0)
    h = 1/300
    w = []
    for a, b in (('q', 'qd'), ('qd', 'qdd'), ('d', 'dd'), ('dd', 'ddd')):
        x = s[a]
        num5 = (x[:-4] - 8*x[1:-3] + 8*x[3:-1] - x[4:])/(12*h)
        dev = np.abs(num5 - s[b][2:-2])/np.abs(s[b]).max()
        w.append(np.quantile(dev, .99))
    print(f"      {run:5s} 99 of 100 samples agree within {max(w):.1e} of the peak")

print('\n6. SENTENCES IN results.md THAT HOLD A COMPARISON')
for m in ('E0', 'E1'):
    for l in ('XY', 'X'):
        s = signals(f'{m}_{l}')
        fxr = np.sqrt(np.mean(s['Fx']**2))/1e3
        e = tab[f'{m}_{l}', 'none'][0][1]
        print(f"   {m}_{l}: RMS of the horizontal force itself {fxr:.2f} kN, RMS error of the saddle-only estimate {e:.2f} kN = {e/fxr:.3f} of it; "
              f"tan(q3) from {np.tan(s['q']).min():+.3f} to {np.tan(s['q']).max():+.3f}")
print('\nALL CHECKS OK' if ok else '\nSOME CHECKS FAILED')
