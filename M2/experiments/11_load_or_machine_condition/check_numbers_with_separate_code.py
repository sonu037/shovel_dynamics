# Load or machine condition: the numbers of the results, computed a second time with separate code.
# The handle equations come from the Lagrangian and the rope from geometry with numerical derivatives; both were written for the
# audit of the rope and rack shovel (recompute_from_signals.py, not edited). Every column of the fit is found by switching one term
# on in the force balance. Nothing of condition_model.py is used for forces, fits, scores or load errors.
# Part 1 reads the 14 Simscape runs. Part 2 counts the saved random shovels again. Part 3 lets the locked script draw the same random
# numbers once more, but its forces, stuck rock, fit and load error are replaced by the separate code; the saved rows must come back.
# Same author as the design code, so this finds slips, not wrong ideas.
# Usage, from any folder:  check_numbers_with_separate_code.py [FOLDER WITH THE RESULTS] [SHOVELS PER BLOCK IN PART 3, 100 = all] [CASES IN PART 3]
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.io import loadmat
from scipy.ndimage import uniform_filter1d
from scipy.stats import binomtest
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, '..', '..', 'audit', 'rope_rack_shovel_audit_2026-12-23'), os.path.join(HERE, 'design')]
import recompute_from_signals as audit   # noqa: E402
G, START, TIP, SOFT = 9.80665, 202612240502, (2.318, -0.550), 1e-3
LIMITS = json.load(open(os.path.join(HERE, 'design', 'alarm_limits.json')))
TERMS = ['hoist loss', 'crowd loss', 'saddle friction', 'slide friction', 'hoist force reading', 'crowd force reading', 'dead weight']
WORN = {'worn_hoist_drive': (0, dict(lh=0.13)), 'worn_crowd_drive': (1, dict(lc=0.16)), 'saddle_friction': (2, dict(bc=40340.0)),
        'slide_friction': (3, dict(dc=10480.0)), 'stuck_rock': (6, dict(rock=2000.0))}


# ------------------------------------------------------------------ the shovel, written a second time
def machine(P):
    """Sizes of a shovel from the names of the design script."""
    return dict(M=P['Md'], c=P['c'], I=P['Izz'], h=P['hM'], bv=P['fv3'], bc=P['fc3'], dv=P['fv4'], dc=P['fc4'], hb=P['hb'], Rs=P['Rs'], Rp=P['Rp'], bail=P['datum'],
                sx=P['LBS']*np.cos(P['boom']), sy=P['LBS']*np.sin(P['boom']), Mh=P['Mh'], Mc=P['Mc'], lh=P['muh'], lc=P['muc'], kh=1.0, kc=1.0, rock=P.get('rock', 0.0))


def rope_arms(q, d, E, h=1e-5):
    """How much rope one radian and one metre take in. The rope length is the audit's; it has the bail at d + 1.5."""
    return audit.rope_arms(q, d + E['bail'] - 1.5, E, h)


def handle(o, E, rock_at=(1.5, 0.639)):
    """Moment about the shaft and force along the handle for the motion: mass, friction, and stuck rock as a point mass (along, above)."""
    x = [o[k] for k in ('q', 'w', 'a', 'd', 'v', 'b')]; m, f = audit.EOM(*x, E['M'], E['c'], E['I'], E['h'], G)
    if E['rock']:
        r = audit.EOM(*x, E['rock'], rock_at[0], 0.0, rock_at[1], G); m, f = m + r[0], f + r[1]
    return m + E['bv']*o['w'] + E['bc']*np.tanh(o['w']/SOFT), f + E['dv']*o['v'] + E['dc']*np.tanh(o['v']/SOFT)


def left_over(o, E, Fh=None, Fc=None, rock_at=(1.5, 0.639), arms=None):
    """What the drives cannot explain. Fh, Fc: other force values for the drive terms (the smoothed ones of the fit). arms: rope arms, if known."""
    Fh, Fc = o['Fh'] if Fh is None else Fh, o['Fc'] if Fc is None else Fc
    T = E['kh']*Fh - E['lh']*abs(Fh)*np.tanh(o['vh']/SOFT) - E['Mh']*o['ah']; R = E['kc']*Fc - E['lc']*abs(Fc)*np.tanh(o['vc']/SOFT) - E['Mc']*o['ac']
    m, f = handle(o, E, rock_at); aq, ad = arms or rope_arms(o['q'], o['d'], E)
    return m - aq*T + E['Rp']*R, f - ad*T - R


def one_unit_each(o, E, Fh=None, Fc=None):
    """Left-over of a shovel with one unit of a term, minus that of a shovel that is as model E says. Terms in rows.
    A force reading that is 1 % too high means that the true force is 1 % smaller than the reading."""
    arms = rope_arms(o['q'], o['d'], E); at = (1.5, E['hb']); base = np.array(left_over(o, {**E, 'rock': 0.0}, Fh, Fc, at, arms))
    more = [dict(lh=E['lh'] + .01), dict(lc=E['lc'] + .01), dict(bc=E['bc'] + 20e3), dict(dc=E['dc'] + 5e3), dict(kh=E['kh'] - .01), dict(kc=E['kc'] - .01), dict(rock=1000.0)]
    return np.array([base - np.array(left_over(o, {**E, **m}, Fh, Fc, at, arms)) for m in more])


def weigh(o, y):
    """Moments are divided by the distance of the bail, so both rows are forces."""
    return np.concatenate([y[..., 0, :]/(o['d'] + 1.5), y[..., 1, :]], axis=-1)


def fit(runs, E, samples=1, extra=None):
    A, Y = [], []
    for o in runs:
        s = (lambda v: uniform_filter1d(v, samples, mode='nearest')) if samples > 1 else (lambda v: v)
        y = weigh(o, np.array(left_over(o, E))); Y.append(y if extra is None else y + extra(len(o['q']))); A.append(weigh(o, one_unit_each(o, E, s(o['Fh']), s(o['Fc']))).T)
    A, Y = np.vstack(A), np.concatenate(Y); size = np.linalg.norm(A, axis=0)
    return np.linalg.lstsq(A/size, Y, rcond=None)[0]/size


def name_it(D, limit):
    """The single term that explains the difference D best: how much of D' C^-1 D it takes away. Returns number of the term (-1: healthy) and score."""
    L = np.linalg.cholesky(np.array(limit['spread'])); D = np.atleast_2d(D); w = np.linalg.solve(L, D.T); u = np.linalg.solve(L, np.eye(7))
    s = np.array([(u[:, i] @ w)**2/(u[:, i] @ u[:, i]) for i in range(7)]).T
    return np.where(s.max(1) > limit['limit'], s.argmax(1), -1), s.max(1)


def as_force(o, y):
    return audit.to_xy(y[0], y[1], *TIP, o['q'], o['d'])


def rms(*v):
    return float(np.sqrt(np.mean(sum(x*x for x in v))))/1e3


# ------------------------------------------------------------------ Part 1: Simscape
def load_run(path):
    m = loadmat(path, simplify_cells=True); S = m['signals']; t = np.asarray(S['t'], float); k = (t > 24 - 1e-6) & (t < 72 - 1e-6)
    H, D, C, W = (np.asarray(S[n], float)[k] for n in ('handle_motion', 'hoist_drive', 'crowd_drive', 'load'))
    return dict(zip(('q', 'w', 'a', 'd', 'v', 'b'), H.T), vh=D[:, 1], ah=D[:, 2], Fh=D[:, 3], vc=C[:, 1], ac=C[:, 2], Fc=C[:, 3], Fx=W[:, 0], Fy=W[:, 1])


def part_1(folder):
    O = {f[7:-4]: load_run(os.path.join(folder, f)) for f in sorted(os.listdir(folder)) if f.startswith('run_') and f.endswith('.mat')}
    if len(O) != 14:
        print(f'PART 1. {len(O)} runs found, 14 needed: left out'); return
    TRUE = {**audit.par('B'), 'bail': 1.5, 'rock': 0.0}; print('PART 1. Simscape runs\n  a model that knows every true value is wrong by')
    for r, o in O.items():
        E = next(({**TRUE, **c} for s, (_, c) in WORN.items() if r.startswith(s)), TRUE); x, y = as_force(o, left_over(o, E)); v = rms(x - o['Fx'], y - o['Fy'])
        print(f'    {r:32s} {v:.4f} kN' + ('' if v < 0.05 else '   TOO LARGE'))
    w, t = O['worn_hoist_drive_digging'], O['healthy_twin_load']; on = np.hypot(w['Fx'], w['Fy']) > 40e3
    print(f"  twin: hoist forces differ by {rms(w['Fh'] - t['Fh']):.2f}, crowd forces by {rms(w['Fc'] - t['Fc']):.2f}, true loads by {rms(w['Fx'] - t['Fx'], w['Fy'] - t['Fy']):.1f} kN RMS (while digging {rms((w['Fx'] - t['Fx'])[on], (w['Fy'] - t['Fy'])[on]):.1f})")
    print(f"  largest drive forces {max(o['Fh'].max() for o in O.values())/1e3:.0f} and {max(o['Fc'].max() for o in O.values())/1e3:.0f} kN, largest load {max(np.hypot(o['Fx'], o['Fy']).max() for o in O.values())/1e3:.1f} kN")
    flat = dict(Rs=0.0, Rp=0.0, hb=0.0, h=0.0); at = lambda deg: dict(flat, sx=TRUE['sx'] + 1.085*np.cos(np.radians(deg)), sy=TRUE['sy'] + 1.085*np.sin(np.radians(deg)))
    for label, E in (('true values', TRUE), ('point at the centre', {**TRUE, **flat}), ('point as drawn', {**TRUE, **at(60)}), ('point at the outer edge', {**TRUE, **at(0)})):
        first = fit([O['healthy_first_check']], E); print(f'  {label}')
        for s in ('healthy', *WORN):
            x = fit([O[s + '_second_check']], E) - first; n, v = name_it(x, LIMITS['main case']); o = O[s + '_digging']; k = np.hypot(o['Fx'], o['Fy']) > 40e3; e = []
            for y in (np.array(left_over(o, E)), np.array(left_over(o, E)) - np.tensordot(x, one_unit_each(o, E), 1)):
                f = as_force(o, y); e.append(rms((f[0] - o['Fx'])[k], (f[1] - o['Fy'])[k]))
            print(f"    {s:18s} named {TERMS[n[0]] if n[0] >= 0 else 'healthy':20s} score {v[0]:6.1f}  read {np.round(x, 2) + 0.0}  load error {e[0]:5.1f} -> {e[1]:5.1f} kN")


# ------------------------------------------------------------------ Part 2: counting again
def part_2(folder):
    J = json.load(open(os.path.join(folder, f'shares_start{START}.json'))); worst = 0.0; print(f'PART 2. Random shovels, start {START}, counted again from the saved rows')
    for j, (case, saved) in enumerate(J.items()):
        z = np.load(os.path.join(folder, f'shovels_start{START}_{j + 1}.npz')); H, R = z['healthy'], z['changed']; false = int((name_it(H, LIMITS[case])[0] >= 0).sum())
        ci = binomtest(false, len(H)).proportion_ci(0.95, 'wilson'); same = [false == saved['false alarms'][0]]; text = []; named = name_it(R[:, 2:9], LIMITS[case])[0]
        for i in (0, 1, 2, 3, 6):
            good = None
            for q in sorted(set(R[R[:, 0] == i, 1]), reverse=True):                              # from the largest size down, as long as it holds
                k = (R[:, 0] == i) & (R[:, 1] == q); right = int((named[k] == i).sum()); low = binomtest(right, int(k.sum())).proportion_ci(0.95, 'wilson').low
                row = next(r for r in saved[TERMS[i]]['rows'] if abs(r['size'] - q) < 1e-9); cost = np.median(R[k, 9]/R[k, 11])*100; after = np.median(R[k, 10]/R[k, 11])*100
                same.append(round(row['share']*k.sum()) == right); worst = max(worst, abs(row['low'] - low), abs(row['error'] - cost), abs(row['after'] - after))
                if low < 0.9:
                    break
                good = (q, cost)
            same.append((good[0] if good else None) == saved[TERMS[i]]['smallest']); text.append(f"{TERMS[i]} {f'{good[0]:g}, {good[1]:.1f} %' if good else 'not found'}")
        print(f"  {case:26s} false alarms {false} of {len(H)} ({100*ci.low:.1f} to {100*ci.high:.1f} %{', MORE THAN 10 %' if ci.high > 0.10 else ''}); smallest size found and its cost: {'; '.join(text)}  -> {'equal' if all(same) else 'NOT EQUAL'}")
    print(f'  largest difference in shares and costs: {worst:.1e}')


# ------------------------------------------------------------------ Part 3: the same random numbers, separate physics
def forces(z, P, Fx=0.0, Fy=0.0, sp=None, hp=0.0):
    """Drive forces for a given motion, worked out backwards (the rope does not stretch)."""
    E = machine(P); q, w, a, d, v, b = (z[k] for k in ('q', 'qd', 'qdd', 'd', 'dd', 'ddd')); o = dict(q=q, w=w, a=a, d=d, v=v, b=b); aq, ad = rope_arms(q, d, E); h = 1e-3
    up, down = rope_arms(q + h*w, d + h*v, E), rope_arms(q - h*w, d - h*v, E); vh = aq*w + ad*v; ah = aq*a + ad*b + ((up[0] - down[0])*w + (up[1] - down[1])*v)/(2*h)
    m, f = handle(o, E, (P['datum'], P['hb'])); along, across = Fx*np.cos(q) + Fy*np.sin(q), Fy*np.cos(q) - Fx*np.sin(q)
    if sp is not None:
        m, f = m - (sp*across - hp*along), f - along
    T = (m + E['Rp']*f)/(aq + E['Rp']*ad); R = f - ad*T; vc, ac = v - E['Rp']*w, b - E['Rp']*a; X, Y = T + E['Mh']*ah, R + E['Mc']*ac
    Fh, Fc = X/(1 - E['lh']*np.sign(X)*np.tanh(vh/SOFT)), Y/(1 - E['lc']*np.sign(Y)*np.tanh(vc/SOFT))
    return dict(z, w=w, a=a, v=v, b=b, T=T, Fh=Fh, Fm=Fc, vh=vh, ah=ah, vc=vc, ac=ac)


def with_rock(P, x):
    U = (0.01, 0.01, 20e3, 5e3); Q = dict(P)
    for k, i in (('muh', 0), ('muc', 1), ('fc3', 2), ('fc4', 3)):
        Q[k] = P[k] + x[i]*U[i]
    return dict(Q, rock=x[6]*1000.0)


def read_terms(runs, P, extra=None):
    return fit([dict(o, Fc=o['Fm']) for o in runs], machine(P), 11, extra)


def load_error(o, on, P, dx):
    o = dict(o, Fc=o['Fm']); x, y = as_force(o, np.tensordot(dx, one_unit_each(o, machine(P)), 1)); return rms(x[on], y[on])


def block(a):
    import random_shovels as locked
    locked.forces, locked.changed, locked.read_terms, locked.load_error = forces, with_rock, read_terms, load_error
    return locked.job(a)


def part_3(folder, n, cases):
    import random_shovels as locked
    print(f'PART 3. The same random numbers with separate physics, {4*n} shovels of {'every case' if cases > 1 else 'the main case'}'); jobs = [([START, j, k], n, c, False) for j, c in enumerate(locked.CASES) if j < cases for k in range(4)]
    with ProcessPoolExecutor(4) as pool:
        out = list(pool.map(block, jobs))
    for j, case in enumerate(list(locked.CASES)[:cases]):
        z = np.load(os.path.join(folder, f'shovels_start{START}_{j + 1}.npz')); gap = np.zeros(3); alarms = [0, 0]
        for k in range(4):
            H, R, _ = out[4*j + k]; m = len(z['changed'])//len(z['healthy']); h, r = z['healthy'][100*k:100*k + n], z['changed'][100*k*m:(100*k + n)*m]
            gap = np.maximum(gap, [abs(H - h).max(), abs(R[:, 2:9] - r[:, 2:9]).max(), abs(R[:, 9:11] - r[:, 9:11]).max()]); alarms[0] += int((name_it(h, LIMITS[case])[0] >= 0).sum()); alarms[1] += int((name_it(H, LIMITS[case])[0] >= 0).sum())
        print(f'  {case:26s} largest difference: healthy shovels {gap[0]:.1e} units, changed shovels {gap[1]:.1e} units, load error {gap[2]:.1e} kN; false alarms {alarms[0]} saved, {alarms[1]} now')


if __name__ == '__main__':
    results = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'results'); per_block = int(sys.argv[2]) if len(sys.argv) > 2 else 10; cases = int(sys.argv[3]) if len(sys.argv) > 3 else 9
    part_1(results); part_2(results); part_3(results, per_block, cases)
