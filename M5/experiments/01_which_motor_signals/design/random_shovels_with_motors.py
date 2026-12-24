# Random shovels with random motors. Which way to measure the motors is enough, and which piece of data must not be missing?
#   python random_shovels_with_motors.py <start number> [shovels]     writes two files to the current folder
# DESIGN CALCULATION. The shovels, the digging motions and the digging loads are those of M2/experiments/11_load_or_machine_condition/design,
# not edited. New: motors, drives and what is measured on them (motor_and_drive.py). Set OMP_NUM_THREADS=1; four processes share the work.
import json, os, sys, time
from multiprocessing import Pool
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', '..', '..', '..', 'M2', 'experiments', '11_load_or_machine_condition', 'design')]
from condition_model import as_load, digging_load, forces            # noqa: E402
import random_shovels as rs                                           # noqa: E402
from motor_and_drive import RATED_HZ, WAYS, follow, knowledge, motor, one_cable, read, with_heat_correction   # noqa: E402

LIMIT, NEED = 10.0, 0.90                                              # % of the largest digging force; share of the shovels
FAST = 500.0                                                          # readings per second of the current of one cable
DRIVES = {'hoist': ('Fh', 'vh'), 'crowd': ('Fm', 'vc')}
CASES = ['motor part only', 'with a shovel model that has small errors', 'hoist motor only', 'crowd motor only']
MISSING = ['nothing missing', 'gear ratio, drum radius, rope parts or pole number', 'temperature of the rotor', 'inertia of motor and gears', 'loss in the gears', 'clocks 0.1 s apart',
           'clocks 0.3 s apart', 'only 1 reading per second, held', 'only 1 reading per second, straight lines', 'factor of the current sensor, 18 % low']


def random_motor(r, kind):
    """Ranges around the nameplates: hoist 2 x 600 kW, crowd 350 kW. FN: force at rated torque [N]; power fixes the rated speed."""
    FN, power = (r.uniform(1000e3, 1430e3), 1.2e6) if kind == 'hoist' else (r.uniform(550e3, 750e3), 350e3)
    return motor(r.uniform(.30, .50), r.uniform(.006, .015), r.uniform(.008, .02), r.uniform(.15, .25), FN, power/FN)


def all_drives(shovels, which, corrected=False):
    """Signals of every drive of these shovels in one calculation. which: 'digging' or 'empty'; corrected: drives that correct for heat."""
    rows = [(s, k) for s in shovels for k in DRIVES]; column = lambda x: np.array(x)[:, None]; heat = [(s['M'][k], s['hot'][k]) for s, k in rows]; warm = column([h for _, h in heat])
    if corrected:
        heat = [with_heat_correction(*x, s['K'][k]['temp']) for x, (s, k) in zip(heat, rows)]
    M = {q: column([m[q] for m, _ in heat]) for q in heat[0][0]}; at = lambda j: np.array([s[which][DRIVES[k][j]] for s, k in rows])
    X = follow(at(0)/M['FN'], at(1)/M['vN'], M, column([h for _, h in heat]), warm, 1/rs.FS)
    for j, (s, k) in enumerate(rows):
        s.setdefault(which + (' corrected' if corrected else ' signals'), {})[k] = {q: x[j] for q, x in X.items()}


def cable_current(S, r):
    """Current of one cable, FAST readings per second, with a clamp that has a noise of 1 % of the rated peak."""
    n = len(S['f']); t = np.arange(int(n/rs.FS*FAST))/FAST; ts = np.arange(n)/rs.FS; at = lambda u: np.interp(t, ts, u)
    turn = 2*np.pi*RATED_HZ*np.cumsum(at(S['frame']))/FAST + r.uniform(0, 2*np.pi)
    return at(S['i'].real)*np.cos(turn) - at(S['i'].imag)*np.sin(turn) + r.normal(0, .01, len(t))


def error(o, F, P, true, on, peak):
    """RMS load error in % of the largest digging force when the drive forces F are read by the shovel model P."""
    x, y = as_load(dict(o, Fh=F['hoist'], Fm=F['crowd']), P); return 100*np.sqrt(np.mean(((x - true[0])**2 + (y - true[1])**2)[on]))/peak


def late(u, s):
    n = len(u); return np.interp((np.arange(n) - s*rs.FS) % n, np.arange(n + 1), np.r_[u, u[0]])


def without(name, F, k, S, u, r):
    """The drive force as read when one thing is missing. Otherwise the torque value of the drive is right, except for a noise of 0.5 %."""
    noise = r.normal(0, .005, len(F))*k['FN']; G = F + noise
    if name.startswith('gear'): G = F*np.exp(u[0]) + noise
    if name.startswith('temperature'): G = S['inside']*k['FN'] + noise
    if name.startswith('clocks'): G = late(G, float(name.split()[1]))
    if name.endswith('held'): G = np.repeat(G[::10], 10)
    if name.endswith('lines'): G = np.interp(np.arange(len(G)), np.arange(0, len(G) + 1, 10), np.r_[G[::10], G[0]])
    if name.startswith('factor'): G = F*.82 + noise
    return G


def job(a):
    seed, n = a; r = np.random.default_rng(seed); shovels, A, B, W = [], [], [], []
    for _ in range(n):
        P = rs.shovel(r); E = rs.model_of(r, P, 'small errors'); M = {k: random_motor(r, k) for k in DRIVES}; hot = {k: r.uniform(.8, 1.2) for k in DRIVES}
        o, peak, on = rs.digging(r, P); z = rs.check_motion(r)
        shovels.append(dict(P=P, E=E, M=M, hot=hot, K={k: knowledge(M[k], r.normal(size=6)) for k in DRIVES}, digging=o, peak=peak, on=on, z=z, empty=forces(z, P), u={k: (r.uniform(-.36, .36), r.uniform(-.7, .7), r.uniform(.03, .12)) for k in DRIVES}))
    all_drives(shovels, 'digging'); all_drives(shovels, 'digging', corrected=True); all_drives(shovels, 'empty')
    for s in shovels:
        P, E, M, o, peak, on, u, S = (s[k] for k in ('P', 'E', 'M', 'digging', 'peak', 'on', 'u', 'digging signals'))
        true = digging_load(o['q'], o['qd'], o['d'], o['dd'], peak, np.abs(o['qd']).max()); clean = {k: o[f] for k, (f, _) in DRIVES.items()}; m = len(o['t'])
        R = {k: read(S[k], s['digging corrected'][k]['inside'], one_cable(cable_current(S[k], r), FAST, m), s['K'][k], s['hot'][k], r.normal(0, .005, (4, m)), 1/rs.FS) for k in DRIVES}
        for w in WAYS:
            F = {k: R[k][w] for k in DRIVES}
            A.append((error(o, F, P, true, on, peak), error(o, F, E, true, on, peak), error(o, dict(clean, hoist=F['hoist']), P, true, on, peak), error(o, dict(clean, crowd=F['crowd']), P, true, on, peak)))
        A.append((error(o, clean, P, true, on, peak), error(o, clean, E, true, on, peak), 0, 0))
        # what a missing piece of data costs, before and after a calibration with the empty dipper: one factor for each drive
        for name in MISSING:
            Q = dict(P)
            if name.startswith('inertia'): Q['Mh'] *= np.exp(u['hoist'][1]); Q['Mc'] *= np.exp(u['crowd'][1])
            if name.startswith('loss'): Q['muh'], Q['muc'] = u['hoist'][2], u['crowd'][2]
            model = forces(s['z'], Q); F, C = {}, {}
            for k, (f, _) in DRIVES.items():
                F[k] = without(name, o[f], M[k], S[k], u[k], r); e = without(name, s['empty'][f], M[k], s['empty signals'][k], u[k], r); C[k] = F[k]*float(e @ model[f]/(e @ e))
            B.append((error(o, F, Q, true, on, peak), error(o, C, Q, true, on, peak)))
        W.append([P[k] for k in rs.DRAWN] + [M[k][j] for k in DRIVES for j in ('im', 'slip', 'rs', 'leak', 'FN', 'vN')] + [*s['hot'].values(), peak/1e3] + [np.abs(S[k][q]).max() for q in ('true', 'speed') for k in DRIVES])
    return np.array(A).reshape(n, len(WAYS) + 1, 4), np.array(B).reshape(n, len(MISSING), 2), np.array(W)


def judge(e):
    """Errors of all shovels: how many pass, 95 % interval, middle value, the value that 90 % stay below."""
    k, n = int(np.sum(e <= LIMIT)), len(e); lo, hi = rs.interval(k, n)
    return dict(passed=k, shovels=n, low=lo, high=hi, enough=bool(lo >= NEED), middle=float(np.median(e)), ninety=float(np.quantile(e, .9)))


def answers(A, B):
    out = {'ways': {w: {c: judge(A[:, i, j]) for j, c in enumerate(CASES)} for i, w in enumerate(WAYS)}, 'shovel model alone': judge(A[:, len(WAYS), 1])}
    out['missing'] = {m: {'without it': judge(B[:, i, 0]), 'after the empty dipper': judge(B[:, i, 1])} for i, m in enumerate(MISSING)}
    for m, d in out['missing'].items():
        d['verdict'] = 'not needed' if d['without it']['enough'] else 'useful, repaired by the empty dipper' if d['after the empty dipper']['enough'] else 'must'
    return out


def show(J):
    line = lambda d: f"{d['passed']:4d} of {d['shovels']} ({100*d['low']:3.0f} to {100*d['high']:3.0f} %), middle {d['middle']:5.1f}, 90 % below {d['ninety']:5.1f}"
    print(f'Shovels with a load error of at most {LIMIT:g} % of the largest digging force')
    for w, d in J['ways'].items():
        for c in CASES:
            print(f"  {w if c == CASES[0] else '':46s} {c:42s} {line(d[c])}{'  -> ' + ('passes' if d[c]['enough'] else 'not enough') if c == CASES[0] else ''}")
    print(f"  {'true drive forces':46s} {CASES[1]:42s} {line(J['shovel model alone'])}\nOne thing missing, torque value of the drive otherwise right")
    for m, d in J['missing'].items():
        print(f"  {m:52s} {line(d['without it'])} | after the empty dipper {line(d['after the empty dipper'])} -> {d['verdict']}")


if __name__ == '__main__':
    start = int(sys.argv[1]); N = int(sys.argv[2]) if len(sys.argv) > 2 else 400; t0 = time.time(); name = f'random_shovels_start{start}'
    with Pool(4) as p:
        A, B, W = (np.concatenate(x) for x in zip(*p.map(job, [([start, k], N//4) for k in range(4)])))
    np.savez_compressed(name + '.npz', ways=A, missing=B, shovels=W); J = answers(A, B); json.dump(J, open(name + '.json', 'w'), indent=1); show(J)
    print(f'{len(W)} shovels, {len(np.unique(W, axis=0))} different ones; all numbers finite: {bool(np.isfinite(A).all() and np.isfinite(B).all())}; largest torque {W[:, -4].max():.2f} and {W[:, -3].max():.2f}, '
          f'largest speed {W[:, -2].max():.2f} and {W[:, -1].max():.2f} of the rated ones (hoist, crowd); {time.time() - t0:.0f} s')
