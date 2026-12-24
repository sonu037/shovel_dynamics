# Audit of the wear test: what the answers depend on. DIAGNOSTIC, made after the run and not planned: no number from here may be quoted.
# New random shovels with other start numbers; the locked random shovels are not drawn again and no locked file is changed.
# The physics is imported from the locked design code, or from the separate check of the test (forces, fit and load reading written a second time).
# Usage, from the repository root (OMP_NUM_THREADS=1):  python M2/audit/load_or_machine_condition_audit_2026-12-24/diagnostics.py FOLDER_WITH_THE_RAW_FILES [project | separate]
import json, os, sys, time
from multiprocessing import Pool
import numpy as np
from scipy.io import loadmat
TEST = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'experiments', '11_load_or_machine_condition')
sys.path[:0] = [os.path.join(TEST, 'design'), TEST]
import condition_model as cm   # noqa: E402
import random_shovels as rs    # noqa: E402
import check_numbers_with_separate_code as sep   # noqa: E402
LIMITS = json.load(open(os.path.join(TEST, 'design', 'alarm_limits.json'))); G, TIP, UNIT = cm.G, cm.TIP, cm.UNIT; START = 20261224
SEPARATE = len(sys.argv) > 2 and sys.argv[2] == 'separate'
WORDS = {'hoist loss': (1, 'points'), 'crowd loss': (1, 'points'), 'saddle friction': (20, 'kN m'), 'slide friction': (5, 'kN'), 'dead weight': (1, 't')}


def separate_reading(o, E, x=None):
    """The force at the tooth tip read by model E, after taking off the terms x: with the functions of the separate check."""
    M = sep.machine(E); o = dict(o, Fc=o['Fm']); y = np.array(sep.left_over(o, M))
    return sep.as_force(o, y if x is None else y - np.tensordot(x, sep.one_unit_each(o, M), 1))


forces, worn, read_terms, reading = (sep.forces, sep.with_rock, sep.read_terms, separate_reading) if SEPARATE else (cm.forces, cm.changed, cm.read_terms, cm.as_load)
length = cm.length


def state(r, P, x, c):
    """The shovel P on one day: the change x and the healthy day-to-day differences of this day. Same rule as one_day of the test."""
    Q, y = dict(P), np.array(x, float)
    for k in ('muh', 'muc', 'fc3', 'fc4', 'fv3', 'fv4'):
        Q[k] *= float(np.exp(r.normal(0, c['friction'])))
    y[4] += r.normal(0, c['reading']); y[5] += r.normal(0, c['reading']); y[6] += abs(r.normal(0, c['stuck']))
    return worn(Q, y), y


def signals(z, Q, y, F=(0.0, 0.0), sp=None, hp=0.0, tilt=0.0):
    """Force readings for the motion z. tilt: the house stands at an angle [rad], so the weight pulls in another direction."""
    if tilt:       # the weight Md at (d + c, hM): what changes is an extra force at its centre
        W = Q['Md']*G; F, sp, hp = (-W*np.sin(tilt), W*(1 - np.cos(tilt))), z['d'] + Q['c'], Q['hM']
    o = forces(z, Q, *F, sp, hp); return dict(o, Fh=o['Fh']*(1 + y[4]*UNIT[4]), Fm=o['Fm']*(1 + y[5]*UNIT[5]))


def check_day(r, Q, y, E, c, tilt=0.0):
    runs = []
    for z in [rs.check_motion(r) for _ in range(6)]:
        o = signals(z, Q, y, tilt=tilt); n = len(z['t'])
        runs.append(dict(o, Fh=o['Fh'] + r.normal(0, c['force_noise'], n), Fm=o['Fm'] + r.normal(0, c['force_noise'], n)))
    slow = lambda n: np.concatenate([np.convolve(r.normal(size=n + 9), np.ones(10)/np.sqrt(10), 'valid') for _ in range(2)])*c['slow_error']
    return read_terms(runs, E, extra=slow)


# ------------------------------------------------------------------ A. does the correction help? cost and rest of a change
def correct(a):
    k, n = a; c = rs.MAIN; r = np.random.default_rng([START, 1, k]); none = np.zeros(7); out = []
    for _ in range(n):
        P = rs.shovel(r); E = rs.model_of(r, P, c['model']); Q0, y0 = state(r, P, none, c); x0 = check_day(r, Q0, y0, E, c); o, peak, on = rs.digging(r, P)
        z = {k: o[k] for k in ('t', 'q', 'qd', 'qdd', 'd', 'dd', 'ddd')}; F = cm.digging_load(z['q'], z['qd'], z['d'], z['dd'], peak, np.abs(z['qd']).max()); tip = z['d'] + 1.5 + TIP[0], TIP[1]
        read = lambda Q, y, x=None: np.array(reading(signals(z, Q, y, F, *tip), E, x)); gap = lambda u, v: length((u[0] - v[0])[on], (u[1] - v[1])[on])
        plain, first = read(P, none), read(Q0, y0)                       # healthy shovel without any daily difference; the shovel on the first day
        for kind, sizes in [('none', [0]), *rs.SIZES.items()]:
            i = 0 if kind == 'none' else cm.CHANGES[kind][0]
            for q in sizes:
                x = np.zeros(7); x[i] = q; Q, y = state(r, P, x, c); dx = check_day(r, Q, y, E, c) - x0; now, fixed = read(Q, y), read(Q, y, dx)
                out.append((-1 if kind == 'none' else i, q, peak/1e3, gap(read(worn(P, x), x), plain), rs.load_error(o, on, E, x), rs.load_error(o, on, E, x - dx), gap(now, first), gap(fixed, first), gap(now, F), gap(fixed, F)))
    return out


def part_a(p, n):
    R = np.array(sum(p.map(correct, [(k, n//4) for k in range(4)]), [])); print(f'A. DOES THE CORRECTION HELP? {n} new shovels, main case. Middle load errors while digging [kN]: before -> after the correction')
    print('   change                 cost of the change alone          formula of the test   against the first day     against the true load')
    for kind, sizes in [('none', [0]), *rs.SIZES.items()]:
        i = -1 if kind == 'none' else cm.CHANGES[kind][0]; f, unit = WORDS.get(kind, (1, ''))
        for q in sizes:
            v = R[(R[:, 0] == i) & (R[:, 1] == q)]; m = np.median(v, 0); cost = 100*v[:, 3]/v[:, 2]; half = lambda a, b: f"{m[a]:5.1f} -> {m[b]:5.1f} {'half' if m[b] <= m[a]/2 else '    '}"
            print(f"   {kind:15s} {q*f:5g} {unit:6s} {np.median(cost):5.1f} % (test {np.median(100*v[:, 4]/v[:, 2]):4.1f} %)    {half(4, 5)}   {half(6, 7)}   {half(8, 9)}")
    v = R[(R[:, 0] == 0) & (R[:, 1] == 5)]; r = np.random.default_rng(1)
    for name, j in (('calculated exactly', 3), ('formula of the test', 4)):
        c = 100*v[:, j]/v[:, 2]; b = [np.median(r.choice(c, len(c))) for _ in range(2000)]; print(f'   hoist loss +5 points, {name}: middle {np.median(c):.2f} % (95 % {np.quantile(b, .025):.2f} to {np.quantile(b, .975):.2f}), above 10 % in {100*np.mean(c > 10):.0f} % of the shovels')


# ------------------------------------------------------------------ B. true rate of false alarms
def healthy(a):
    j, case, k, n = a; return rs.job(([START, 2, j, k], n, case, True))[0]


def part_b(p):
    print('B. FALSE ALARMS of healthy shovels with the locked limits, many new shovels')
    for j, case in enumerate(rs.CASES):
        n = 20000 if j == 0 else 4000; H = np.vstack(p.map(healthy, [(j, case, k, n//8) for k in range(8)])); L = LIMITS[case]; s = cm.score(H, np.array(L['spread'])).max(1); k = int((s > L['limit']).sum()); lo, hi = rs.interval(k, n)
        print(f"   {case:26s} limit {L['limit']:.2f}: {100*k/n:.1f} % ({100*lo:.1f} to {100*hi:.1f}) of {n}; 5 % needs a limit of {np.quantile(s, .95):.2f}")


# ------------------------------------------------------------------ C. the house does not stand level on every day
def tilted(a):
    k, n, degrees = a; c = rs.MAIN; r = np.random.default_rng([START, 3, int(100*degrees), k]); H, W = [], []; five = np.zeros(7); five[0] = 5
    for _ in range(n):
        P = rs.shovel(r); E = rs.model_of(r, P, c['model']); Q, y = state(r, P, np.zeros(7), c); x0 = check_day(r, Q, y, E, c); t = np.radians(degrees)*r.choice([-1, 1])
        H.append(check_day(r, *state(r, P, np.zeros(7), c), E, c, t) - x0); W.append(check_day(r, *state(r, P, five, c), E, c, t) - x0)
    return np.array(H), np.array(W)


def part_c(p, n):
    print(f'C. THE HOUSE STANDS AT ANOTHER ANGLE on the second day, main case, {n} new shovels per angle'); L = LIMITS['main case']; C = np.array(L['spread'])
    for d in (0, .1, .25, .5, 1, 2):
        out = p.map(tilted, [(k, n//4, d) for k in range(4)]); H, W = (np.vstack([a[i] for a in out]) for i in (0, 1)); s, w = cm.score(H, C), cm.score(W, C); alarm = s.max(1) > L['limit']; name = s.argmax(1)[alarm]
        print(f"   {d:4g} degrees: false alarms {100*alarm.mean():3.0f} %, named {', '.join(f'{cm.TERMS[i]} {int((name == i).sum())}' for i in range(7) if (name == i).any())}; hoist loss of +5 points named rightly {100*np.mean((w.max(1) > L['limit']) & (w.argmax(1) == 0)):.0f} %")


# ------------------------------------------------------------------ D. what the load of the twin looks like
def part_d(folder):
    S = {}
    for f in os.listdir(folder):
        if f.endswith(('worn_hoist_drive_digging.mat', 'healthy_twin_load.mat', 'run_08_healthy_digging.mat')):
            m = loadmat(os.path.join(folder, f), simplify_cells=True)['signals']; t = np.asarray(m['t'], float); k = (t >= 24 - 1e-6) & (t < 72 - 1e-6); S[f[7:-4]] = [t[k]] + [np.asarray(m[n], float)[k] for n in ('handle_motion', 'hoist_drive', 'crowd_drive', 'load')]
    t, H, D, C, W = S['worn_hoist_drive_digging']; T = S['healthy_twin_load'][4]; step = 1/np.median(np.diff(t)); vh = D[:, 1]; size = np.hypot(*W[:, :2].T); turn = np.flatnonzero(np.sign(vh[1:]) != np.sign(vh[:-1]))
    print(f'D. THE LOAD OF THE TWIN (run 14) against the load of the worn shovel (run 9), {step:.0f} values per second, {len(turn)} changes of the direction of the rope in 48 s')
    w = max(1, int(round(0.02*step))); print('   change of the load within 0.04 s around each of them [kN]: twin', *[f'{np.hypot(*(T[min(i + w, len(t) - 1), :2] - T[max(i - w, 0), :2]))/1e3:.0f}' for i in turn], '| run 9', *[f'{np.hypot(*(W[min(i + w, len(t) - 1), :2] - W[max(i - w, 0), :2]))/1e3:.0f}' for i in turn])
    far = np.min(np.abs(np.arange(len(t))[:, None] - turn[None]), 1) > 3*w; jump = lambda X: np.hypot(*(X[2*w:, :2] - X[:-2*w, :2]).T)/1e3
    print(f'   largest change within 0.04 s anywhere else: twin {jump(T)[far[w:-w]].max():.0f} kN, run 9 {jump(W)[far[w:-w]].max():.0f} kN')
    q, qd, d, dd = H[:, 0], H[:, 1], H[:, 3], H[:, 4]; s = d + 1.5 + TIP[0]; v = np.array([dd*np.cos(q) - qd*(s*np.sin(q) + TIP[1]*np.cos(q)), dd*np.sin(q) + qd*(s*np.cos(q) - TIP[1]*np.sin(q))]); free = size < 1e3
    for name, X in (('twin', T), ('run 9', W)):
        P = X[:, 0]*v[0] + X[:, 1]*v[1]; print(f'   {name}: load while the dipper of run 9 is free {np.sqrt(np.mean(X[free, 0]**2 + X[free, 1]**2))/1e3:.1f} kN RMS; the load pushes the dipper along (more than 1 kW) in {100*np.mean(P > 1e3):.0f} % of the time, up to {P.max()/1e3:.0f} kW')


if __name__ == '__main__':
    t0 = time.time(); print('DIAGNOSTIC, not quotable. Physics:', 'separate check' if SEPARATE else 'locked design code')
    with Pool(4) as p:
        part_a(p, 400 if SEPARATE else 2000)
        if not SEPARATE:
            part_b(p)
        part_c(p, 200 if SEPARATE else 1000)
    part_d(sys.argv[1]); print(f'{time.time() - t0:.0f} s', file=sys.stderr)
