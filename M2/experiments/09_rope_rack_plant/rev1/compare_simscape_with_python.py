# Compare the 13 Simscape runs of the rope- and rack-driven shovel with the Python prediction.
# Spec: SPEC.md in this folder, gates in section 8, predictions P1 to P6 in section 9. The tables and limits
# below are typed from the specification and must not be edited after results have been seen.
# Usage, from the repository root (python -I, with numpy and scipy):
#   compare_simscape_with_python.py                 reads results/run_*.mat, prints every gate and prediction
#   compare_simscape_with_python.py --self-test     the same checks on the Python model's own signals (must
#                                                   pass), then with planted mistakes (each must be caught)
# Writes nothing. Exit code 0 only if every gate and prediction holds.
import glob
import math
import os
import re
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.io import loadmat
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'design'))
import rope_rack_shovel_model as g   # noqa: E402
import predict_load_errors as p      # noqa: E402

RUNS = list(p.RUNS)
FS, T_END, T_FROM = 300, 72, 24
# columns of each group in the .mat files; same order as column_names() in run_rope_rack_shovel_experiment.m
GROUPS = {'handle_motion': 6, 'hoist_drive': 5, 'crowd_drive': 5, 'rope': 4, 'rack_force': 1, 'load': 5, 'references': 4}

# ---- limits of the gates (SPEC section 8)
G1_TRAVEL, G1_ANGLE, G2_TRAVEL, G3_REL, G4_REL = 1e-4, 1e-3, 1e-5, 1e-5, 1e-4       # m, deg, m, -, -
G5_RANGE, G6_FORCE, G6_POINT = (5.89, 10.79), 0.1, 1e-5                             # m, N, m
G7_Q3, G7_D4, G7_T = 1e-3, 1e-4, 50.0                                               # deg, m, N
# ---- predictions (SPEC section 9), kN
TOL, TOL_CAL = 0.05, 0.2
P2 = {  # run, assumed point, offset of the assumed point: RMS Fx, RMS Fy
    ('A5', 'bail', (0, 0)): (9.898, 17.103), ('A5', 'tip', (0.3, 0)): (0.922, 1.781), ('A5', 'tip', (0, 0.3)): (0.450, 1.526),
    ('A6', 'tip', (0, 0)): (2.257, 3.850), ('A6', 'bail', (0, 0)): (7.564, 14.099)}
P2_ZERO = (('A5', 'tip'), ('A6', 'moving'))
P3 = {  # run, term left out: bias Fx, RMS Fx, bias Fy, RMS Fy
    ('A5', 'sheave radius'): (42.163, 44.947, 2.085, 6.622), ('A5', 'normal offsets'): (-8.869, 9.157, 4.530, 5.505),
    ('A5', 'rack moment'): (0.531, 1.560, -0.051, 3.013), ('B5', 'drive losses'): (0.796, 9.800, -2.399, 24.818),
    ('B5', 'crowd drive inertia'): (-0.136, 22.150, -0.315, 11.548), ('B5', 'hoist drive inertia'): (-0.520, 1.688, -0.413, 7.546)}
P4 = {  # layer and sheave point, run, assumed point: RMS Fx, RMS Fy
    ('A', 'centre'): {('3', 'bail'): (9.430, 12.294), ('4', 'bail'): (18.169, 19.136), ('5', 'bail'): (25.687, 13.495), ('5', 'tip'): (19.648, 19.675)},
    ('A', 'rim'): {('3', 'bail'): (1.605, 2.291), ('4', 'bail'): (5.340, 2.571), ('5', 'bail'): (8.363, 17.458), ('5', 'tip'): (4.604, 3.627)},
    ('B', 'rim'): {('3', 'bail'): (12.840, 25.814), ('4', 'bail'): (48.743, 46.332), ('5', 'bail'): (46.631, 41.533), ('5', 'tip'): (48.823, 44.637)}}
P6 = {  # RMS Fx, RMS Fy [kN]; largest q3 error [deg]; q3 rate error RMS, largest [mrad/s]
    'A3': (0.068, 0.024, 0.034, 0.092, 0.201), 'A5': (0.296, 0.264, 0.172, 0.921, 2.130), 'B5': (0.515, 0.741, 0.175, 0.944, 3.671)}


class Report:
    def __init__(self, quiet=False):
        self.failed, self.count, self.quiet = [], 0, quiet

    def check(self, name, ok, text):
        self.count += 1
        if not ok:
            self.failed.append(name)
        if not self.quiet:
            print(f"  {'PASS' if ok else 'FAIL'}  {name:12s} {text}")


def read_runs(folder):
    """Signals of every run file, as groups of columns."""
    runs = {}
    for f in sorted(glob.glob(os.path.join(folder, 'run_*.mat'))):
        m = loadmat(f, simplify_cells=True)
        runs[m['name']] = {k: np.asarray(m['signals'][k], float).reshape(-1, n) for k, n in GROUPS.items()}
        runs[m['name']]['t'] = np.asarray(m['signals']['t'], float)
    return runs


def as_groups(o):
    """The Python model's signals written as the run script would log them."""
    P, S = o['P'], o['setup']
    q, d = o['q'], o['d']
    _, _, ex, ey, Jq, Jd = g.rope(q, d, P)
    stretch = o['xh'] - (g.rope_travel(q, d, P) - S['x00'])
    eu, en = ex*np.cos(q) + ey*np.sin(q), -ex*np.sin(q) + ey*np.cos(q)
    lh = P['muh']*np.abs(o['Fh'])*np.tanh(o['vh']/P['eps'])
    s0 = S['d0'] - P['Rp']*S['q0']
    pe, al = -o['Fx']*np.sin(q) + o['Fy']*np.cos(q), o['Fx']*np.cos(q) + o['Fy']*np.sin(q)
    ahead, above = o['sp'] - d - P['datum'], o['hp'] - P['hb']
    vc, ac = o['dd'] - P['Rp']*o['qd'], o['ddd'] - P['Rp']*o['qdd']
    return dict(t=o['t'],
                handle_motion=np.column_stack([q, o['qd'], o['qdd'], d, o['dd'], o['ddd']]),
                hoist_drive=np.column_stack([o['xh'], o['vh'], o['ah'], o['Fh'], o['Fh'] - lh]),
                crowd_drive=np.column_stack([d - P['Rp']*q - s0, vc, ac, o['Fm'], o['Fr']]),
                rope=np.column_stack([o['xh'] - stretch, Jq*o['qd'] + Jd*o['dd'], o['T']*eu, o['T']*en]),
                rack_force=(o['Fr'] - P['Mc']*ac)[:, None],
                load=np.column_stack([o['Fx'], o['Fy'], ahead*pe - above*al, ahead, above]),
                references=np.zeros((q.size, 4)))


def as_model(name, L, window=True):
    """Logged signals under the names the design functions use. The rack force is the force on the handle."""
    P = p.RUNS[name][3]
    k = (L['t'] >= T_FROM - 1e-9) & (L['t'] < T_END - 1e-9) if window else np.ones(L['t'].size, bool)
    H, D, C, R, W = (L[n][k] for n in ('handle_motion', 'hoist_drive', 'crowd_drive', 'rope', 'load'))
    o = dict(t=L['t'][k], q=H[:, 0], qd=H[:, 1], qdd=H[:, 2], d=H[:, 3], dd=H[:, 4], ddd=H[:, 5],
             xh=D[:, 0], vh=D[:, 1], ah=D[:, 2], Fh=D[:, 3], T=np.hypot(R[:, 2], R[:, 3]),
             Fm=C[:, 3], rack=L['rack_force'][k][:, 0], Fx=W[:, 0], Fy=W[:, 1],
             P=P, setup=g.plant_setup(P, p.RUNS[name][0]))
    o['sp'], o['hp'] = o['d'] + P['datum'] + W[:, 3], P['hb'] + W[:, 4]
    return o


def gates(name, L, reference, out):
    """G1 to G6 on every sample from t = 0, written again here; G7 on the window."""
    o = as_model(name, L, window=False); P, S = o['P'], o['setup']
    q, qd, d, dd = o['q'], o['qd'], o['d'], o['dd']
    D, C, R, W = (L[n] for n in ('hoist_drive', 'crowd_drive', 'rope', 'load'))
    out.check(f'{name} grid', L['t'].size in (FS*T_END, FS*T_END + 1) and np.abs(L['t'] - np.arange(L['t'].size)/FS).max() < 1e-9,
              f"{L['t'].size} samples at {FS} Hz")
    _, _, ex, ey, Jq, Jd = g.rope(q, d, P)
    e1 = np.abs(R[:, 0] - (g.rope_travel(q, d, P) - S['x00'])).max()
    al, pe = ex*np.cos(q) + ey*np.sin(q), -ex*np.sin(q) + ey*np.cos(q)
    e1a = np.degrees(np.abs(np.arctan2(R[:, 2]*pe - R[:, 3]*al, R[:, 2]*al + R[:, 3]*pe)).max())
    out.check(f'{name} G1', e1 <= G1_TRAVEL and e1a <= G1_ANGLE, f"drum travel {1e3*e1:.1e} mm, rope direction {e1a:.1e} deg")
    e2 = np.abs(C[:, 0] - (d - P['Rp']*q) + (S['d0'] - P['Rp']*S['q0'])).max()
    out.check(f'{name} G2', e2 <= G2_TRAVEL, f"crowd travel {1e3*e2:.1e} mm (speed {np.abs(C[:, 1] - dd + P['Rp']*qd).max():.1e} m/s)")
    Qq, Qd = g.load_to_joint(o['Fx'], o['Fy'], o['sp'], o['hp'], q)
    if name == 'Z':
        fq, fd = g.handle_forces(q, qd, o['qdd'], d, dd, o['ddd'], P)      # h_M = 0: the M1 equations
        a = np.abs(fq - (Jq*o['T'] - P['Rp']*o['rack']) - Qq).max()/np.abs(fq).max()
        b = np.abs(fd - (Jd*o['T'] + o['rack']) - Qd).max()/np.abs(fd).max()
        out.check('Z G3', max(a, b) <= G3_REL, f"M1 equations: saddle {a:.1e}, crowd {b:.1e} of the peak")
    # energy
    M, h, r = P['Md'], P['hM'], d + P['c']; eps = P['eps']; x = D[:, 0] - R[:, 0]
    E = 0.5*(P['Izz'] + M*(r*r + h*h))*qd**2 - M*h*qd*dd + 0.5*M*dd**2 + M*g.G*(r*np.sin(q) + h*np.cos(q)) \
        + 0.5*P['Mh']*D[:, 1]**2 + 0.5*P['Mc']*C[:, 1]**2 + S['T0']*x + 0.5*S['K']*x*x
    lost = P['muh']*np.abs(D[:, 3])*np.tanh(D[:, 1]/eps)*D[:, 1] + P['muc']*np.abs(C[:, 3])*np.tanh(C[:, 1]/eps)*C[:, 1] \
        + P['fv3']*qd**2 + P['fc3']*np.tanh(qd/eps)*qd + P['fv4']*dd**2 + P['fc4']*np.tanh(dd/eps)*dd + S['C']*(D[:, 1] - R[:, 1])**2
    pw = D[:, 3]*D[:, 1] + C[:, 3]*C[:, 1] + Qq*qd + Qd*dd - lost
    work = np.concatenate([[0], np.cumsum((pw[1:] + pw[:-1])/2)/FS])
    e4 = np.abs(E - E[0] - work).max()/np.ptp(E)
    out.check(f'{name} G4', e4 <= G4_REL, f"energy balance {e4:.1e} of the swing of stored energy")
    s = d + P['datum']; pull = (R[:, 2]*al + R[:, 3]*pe).min()
    out.check(f'{name} G5', pull > 0 and s.min() >= G5_RANGE[0] and s.max() <= G5_RANGE[1],
              f"smallest rope force {pull/1e3:.1f} kN, bail station {s.min():.4f} to {s.max():.4f} m")
    want = np.array([g.load(a, p.RUNS[name][1]) for a in o['t']]); sp, hp = g.contact(o['t'], p.RUNS[name][2], d, P)
    ef = np.abs(W[:, :2] - want).max(); ep = max(np.abs(o['sp'] - sp).max(), np.abs(o['hp'] - hp).max())
    out.check(f'{name} G6', ef <= G6_FORCE and ep <= G6_POINT, f"load {ef:.1e} N, contact point {1e3*ep:.1e} mm")
    w = as_model(name, L)
    e = [np.degrees(np.abs(w['q'] - reference['q']).max()), np.abs(w['d'] - reference['d']).max(), np.abs(w['T'] - reference['T']).max()]
    out.check(f'{name} G7', e[0] <= G7_Q3 and e[1] <= G7_D4 and e[2] <= G7_T,
              f"against Python: q3 {e[0]:.1e} deg, d4 {1e3*e[1]:.1e} mm, rope force {e[2]:.2f} N")


def near(values, table, tol):
    return all(abs(a - b) <= tol for a, b in zip(values, table))


def show(values, table):
    return ', '.join(f'{a:+.3f} ({b:+.3f})' for a, b in zip(values, table))


def predictions(O, out):
    """P1 to P6 with the estimators of the design model on the logged signals. Printed: value (prediction), kN."""
    for k in ('A4', 'A5', 'A6', 'B4', 'B5', 'B6'):
        e = g.estimate(O[k], O[k]['P'], 'bail')
        a, b = np.abs(e[2]).max(), np.abs(e[3]).max()
        out.check(f'P1 {k}', a <= 10 and b <= 100, f"without the contact point: F_along {a:.2f} N (10), M_O {b:.2f} N m (100)")
    for k, pt in P2_ZERO:
        e = g.estimate(O[k], O[k]['P'], pt); a = max(np.abs(e[0]).max(), np.abs(e[1]).max())
        out.check(f'P2 {k}', a <= 20, f"told the true point: largest error {a:.2f} N (20)")
    for (k, pt, dp), row in P2.items():
        e = g.estimate(O[k], O[k]['P'], pt, dpoint=dp); v = [g.stats(e[0])[1], g.stats(e[1])[1]]
        out.check(f'P2 {k}', near(v, row, TOL), f"told {pt} {dp}: {show(v, row)}, largest F_y {g.stats(e[1])[2]:.1f}")
    for (k, term), row in P3.items():
        e = g.estimate(O[k], {**O[k]['P'], **g.TERMS[term]}, p.RUNS[k][2]); v = [*g.stats(e[0])[:2], *g.stats(e[1])[:2]]
        out.check(f'P3 {k}', near(v, row, TOL), f"without {term}: {show(v, row)}")
    for (layer, point), table in P4.items():
        P = O[layer + '5']['P']; E = {**P, **g.STANDARD}
        if point == 'rim':
            E.update(g.rim_point(P))
        c = p.calibrate(O[layer + '1'], O[layer + '2'], E, False)
        for (n, pt), row in table.items():
            e = g.estimate(p.scaled(O[layer + n], c), p.unscale(c), pt); v = [g.stats(e[0])[1], g.stats(e[1])[1]]
            out.check(f'P4 {layer}{n}', near(v, row, TOL_CAL), f"calibrated standard model, sheave {point}, told {pt}: {show(v, row)}")
    P = O['B5']['P']; c = p.calibrate(O['B1'], O['B2'], P, True); F = p.unscale(c)
    rel = {n: F[n]/P[n] - 1 for n in ('Md', 'c', 'hM', 'Mh', 'Mc', 'muh', 'muc')}; rel.update({'hoist scale': c['kh'] - 1, 'crowd scale': c['kc'] - 1})
    out.check('P5 values', max(map(abs, rel.values())) <= 0.005, 'calibrated rope-and-rack model: ' + ', '.join(f'{n} {100*v:+.3f} %' for n, v in rel.items()))
    for n in '3456':
        e = g.estimate(p.scaled(O['B' + n], c), F, p.RUNS['B' + n][2]); v = [g.stats(e[0])[1], g.stats(e[1])[1]]
        out.check(f'P5 B{n}', max(v) <= 0.1, f"calibrated rope-and-rack model: RMS {v[0]:.4f}, {v[1]:.4f} (0.1)")
    for k, row in P6.items():
        o = O[k]; z = g.drive_state(o); e = g.estimate(o, o['P'], p.RUNS[k][2], sensors='drive'); w = 1e3*(z['qd'] - o['qd'])
        v = [g.stats(e[0])[1], g.stats(e[1])[1], np.degrees(np.abs(z['q'] - o['q']).max()), np.sqrt((w*w).mean()), np.abs(w).max()]
        ok = near(v[:2], row[:2], TOL) and abs(v[3] - row[3]) <= 0.02 and all(abs(v[i]/row[i] - 1) <= 0.05 for i in (2, 4))
        out.check(f'P6 {k}', ok, f"motor encoders only (kN, kN, deg, mrad/s, mrad/s): {show(v, row)}")


def prediction_file_is_current(O, out):
    """The Python runs made now must print the stored rows of section A and B (rope force range, contact errors)."""
    text = open(os.path.join(HERE, '..', 'design', 'predict_load_errors_output.txt')).read()
    ok = True
    for k, o in O.items():
        m = re.search(rf'^  {k} .*?q3 +(\S+) to +(\S+) deg, s (\S+) to (\S+) m, rope +(\S+) to +(\S+) kN', text, re.M)
        now = (np.degrees(o['q'].min()), np.degrees(o['q'].max()), o['d'].min() + 1.5, o['d'].max() + 1.5, o['T'].min()/1e3, o['T'].max()/1e3)
        ok &= all(abs(float(a) - b) <= t for a, b, t in zip(m.groups(), now, (6e-4, 6e-4, 6e-5, 6e-5, 0.06, 0.06)))
    out.check('prediction', ok, 'the Python model still gives the stored prediction file, 13 runs')


def python_run(name, whole=False):
    m, ln, where, P = p.RUNS[name]
    return g.simulate(P, m, ln, where, tw=0.0) if whole else p.run(name)


def judge(runs, reference, out):
    for k in RUNS:
        gates(k, runs[k], reference[k], out)
    predictions({k: as_model(k, runs[k]) for k in RUNS}, out)
    return out


def self_test(pool):
    whole = dict(zip(RUNS, pool.map(python_run, RUNS, [True]*13)))
    runs = {k: as_groups(o) for k, o in whole.items()}
    k24 = whole['A1']['t'] >= T_FROM - 1e-9
    reference = {k: {n: o[n][k24] for n in ('q', 'd', 'T')} for k, o in whole.items()}
    print('Self-test 1: the Python signals themselves')
    out = judge(runs, reference, Report()); ok = not out.failed
    print(f'  -> {out.count} checks, failed: {out.failed}')
    print('Self-test 2: planted mistakes, each must be caught by the named check')

    def planted(run, group, column, change, expect):
        L = {n: v.copy() for n, v in runs[run].items()}
        L[group][:, column] = change(L[group][:, column], L['t'])
        r = Report(quiet=True); gates(run, L, reference[run], r); hit = f'{run} {expect}' in r.failed
        print(f"  {'PASS' if hit else 'FAIL'}  {run} {group} column {column}: caught by {r.failed}")
        return hit
    ramp = lambda t: np.clip(t/10, 0, 1)
    ok &= planted('A5', 'rope', 0, lambda v, t: v + 1.2e-4*ramp(t), 'G1')
    ok &= planted('A5', 'rope', 3, lambda v, t: v*1.0002, 'G1')
    ok &= planted('B5', 'crowd_drive', 0, lambda v, t: v + 1.2e-5*ramp(t), 'G2')
    ok &= planted('Z', 'rack_force', 0, lambda v, t: v + 10*ramp(t), 'G3')
    ok &= planted('B2', 'hoist_drive', 3, lambda v, t: v*1.001, 'G4')
    ok &= planted('A4', 'rope', 3, lambda v, t: -v, 'G5')
    ok &= planted('A6', 'load', 1, lambda v, t: v + 0.2*ramp(t), 'G6')
    ok &= planted('A6', 'load', 3, lambda v, t: v + 2e-5, 'G6')
    ok &= planted('B6', 'handle_motion', 0, lambda v, t: v + np.radians(1.2e-3), 'G7')
    ok &= planted('B6', 'handle_motion', 3, lambda v, t: v + 1.2e-4, 'G7')
    O = {k: as_model(k, runs[k]) for k in RUNS}
    for text, run, key, change, expect in (
            ('hoist force 2 % high in A5', 'A5', 'Fh', lambda v: 1.02*v, 'P2 A5'), ('hoist force 2 % high in B5', 'B5', 'Fh', lambda v: 1.02*v, 'P1 B5'),
            ('crowd force 2 kN high in A6', 'A6', 'Fm', lambda v: v + 2e3, 'P2 A6'), ('hoist acceleration lost in B5', 'B5', 'ah', lambda v: 0*v, 'P3 B5'),
            ('hoist force 2 % high in B1', 'B1', 'Fh', lambda v: 1.02*v, 'P5 values'), ('drive speed 1 % high in A5', 'A5', 'vh', lambda v: 1.01*v, 'P6 A5'),
            ('hoist force 2 % high in A2', 'A2', 'Fh', lambda v: 1.02*v, 'P4 A3')):
        r = Report(quiet=True); predictions({**O, run: {**O[run], key: change(O[run][key])}}, r); hit = expect in r.failed; ok &= hit
        print(f"  {'PASS' if hit else 'FAIL'}  {text}: caught by {sorted(set(r.failed))}")
    return ok


if __name__ == '__main__':
    pool = ProcessPoolExecutor(4)
    if '--self-test' in sys.argv:
        good = self_test(pool)
        print('SELF-TEST:', 'PASS' if good else 'FAIL')
    else:
        runs = read_runs(os.path.join(HERE, 'results'))
        missing = [k for k in RUNS if k not in runs]
        if missing:
            sys.exit(f'Missing runs: {missing}')
        reference = dict(zip(RUNS, pool.map(python_run, RUNS)))
        out = Report(); print('Gates and predictions, value (prediction). Forces in kN unless stated.')
        prediction_file_is_current(reference, out)
        judge(runs, reference, out); good = not out.failed
        print(f"\n{out.count} checks, {len(out.failed)} failed {out.failed}\nOVERALL: {'PASS' if good else 'FAIL'}")
    sys.exit(0 if good else 1)
