# Random shovels that are calibrated and then dig. After which calibration is the digging force read within 10 %?
#   python random_shovels_calibrated.py <start number> [shovels]           writes random_shovels_start<number>.npz and .json to the current folder
# DESIGN CALCULATION. Shovels, motions, digging loads and motors are drawn with the audited code of the earlier tests. Every calibration and every case
# sees the same shovels, the same motions and the same noise, so a difference comes from the calibration or from the case. Four processes share the work.
import json, os, sys, time
os.environ.setdefault('OMP_NUM_THREADS', '1')
from multiprocessing import Pool                                       # noqa: E402
import numpy as np                                                     # noqa: E402
from calibration import CALIBRATIONS, DISTANCES, GEAR, HEAVY, LIGHT, ORDER, SECOND, SHARES, SIGNALS, SIZES, WEIGHT_ERROR, calibrate, cm, force_left_over, join, known_sizes, load_error, weigh   # noqa: E402
import random_shovels as rs                                            # noqa: E402
import random_shovels_with_motors as rm                                # noqa: E402
from motor_and_drive import knowledge, read                            # noqa: E402

LIMIT, NEED = 10.0, 0.90                                               # % of the largest digging force; share of the shovels (lower end of the 95 % interval)
FRICTION = ('muh', 'muc', 'fc3', 'fc4', 'fv3', 'fv4')                  # these change from day to day
WORLDS = {'normal': (.1, .10), 'tilted': (1.0, .10), 'friction': (.1, .20)}      # what happens: tilt of the house that nobody has measured [deg], daily change of friction (one standard deviation)
CASES = {'good': ('good', 'normal', 1.), 'rough': ('rough', 'normal', 1.),        # machine data, what happens, how badly the distances are measured
         'good, tilt 1 degree': ('good', 'tilted', 1.), 'rough, tilt 1 degree': ('rough', 'tilted', 1.),
         'good, friction 20 %': ('good', 'friction', 1.), 'rough, friction 20 %': ('rough', 'friction', 1.),
         'good, distances twice as bad': ('good', 'normal', 2.), 'rough, distances twice as bad': ('rough', 'normal', 2.)}
KNOWN = [*DISTANCES, *SHARES['good']]
MASSES = (0., LIGHT, HEAVY); MOTIONS = {0.: 6, LIGHT: 3, HEAVY: 3}      # check motions of 48 s; with a weight the first three of the empty ones are used


def draw(start, i, world):
    """Shovel number i: its sizes, motors, errors and all its motions, with the drive forces it needs."""
    stream = lambda j: np.random.default_rng([start, i, j]); tilt, change = WORLDS[world]
    r = stream(0); P = rs.shovel(r); M = {k: rm.random_motor(r, k) for k in rm.DRIVES}
    r = stream(1); e = dict(zip(KNOWN, r.normal(size=len(KNOWN)))); K = {k: knowledge(M[k], r.normal(size=6)) for k in rm.DRIVES}; gear = {k: r.uniform(-1, 1) for k in rm.DRIVES}
    r = stream(2); days = []
    for _ in range(2):                                                 # the day of the calibration, the day of digging
        D = dict(P, tilt=np.radians(tilt)*r.normal())
        for k in FRICTION:
            D[k] *= float(np.exp(change*r.normal()))
        days.append((D, {k: r.uniform(.8, 1.2) for k in rm.DRIVES}))
    r = stream(4); true_mass = {m: (m*(1 + a*r.normal()), b*r.normal(), b*r.normal()) for m, (a, b) in WEIGHT_ERROR.items()}

    def moves(r, day, m):
        """A check motion with the mass m in the dipper; drawn again if the rope would go slack."""
        D, hot = days[day]
        if m:
            t = true_mass[m]; D = cm.add_mass(D, t[0], D['datum'] + t[1], D['hb'] + t[2])
        while True:
            o = cm.forces(rs.check_motion(r), D)
            if o['T'].min() > 0:
                return dict(o=o, hot=hot)
    r = stream(3); items = {('calibration', m): [moves(r, 0, m) for _ in range(n)] for m, n in MOTIONS.items()}
    items['daily check'] = [moves(r, 1, 0.) for _ in range(2)]; items['empty again'] = [moves(r, 1, 0.)]; items['second weight'] = [moves(r, 1, SECOND)]
    o, peak, on = rs.digging(stream(6), days[1][0]); items['digging'] = [dict(o=o, hot=days[1][1])]
    true = cm.digging_load(o['q'], o['qd'], o['d'], o['dd'], peak, np.abs(o['qd']).max())
    return dict(P=P, M=M, e=e, K=K, gear=gear, items=items, peak=peak, on=on, true=true, noise=stream(5))


def read_motors(shovels):
    """Puts the drive forces read from the two motor signals into every motion: item['F'][signal] = {'hoist': [N], 'crowd': [N]}."""
    every = [dict(it, s=s, back=it, M=s['M'], K=s['K'], digging=it['o']) for s in shovels for L in s['items'].values() for it in L]
    rm.all_drives(every, 'digging'); rm.all_drives(every, 'digging', corrected=True)
    for it in every:
        n = len(it['o']['t']); R = {k: read(it['digging signals'][k], it['digging corrected'][k]['inside'], np.zeros(n), it['K'][k], it['hot'][k], it['s']['noise'].normal(0, .005, (4, n)), 1/rs.FS) for k in rm.DRIVES}
        it['back']['F'] = {name: {k: R[k][way] for k in rm.DRIVES} for name, way in SIGNALS.items()}


def judge_shovel(s, data, distances):
    """Error of the digging force after every calibration, and what could be checked on a real machine. Rows: signals; columns: calibrations."""
    E = known_sizes(s['P'], s['e'], data, distances); wrong = {k: float(np.exp(GEAR[data]*s['gear'][k])) for k in rm.DRIVES}; out = np.full((len(SIGNALS), len(CALIBRATIONS), 4 + len(SIZES)), np.inf)
    F = lambda it, name: {k: it['F'][name][k]*wrong[k] for k in rm.DRIVES}
    for i, name in enumerate(SIGNALS):
        part = lambda key, n=None: join([it['o'] for it in s['items'][key][:n]], [F(it, name) for it in s['items'][key][:n]]); day = part('daily check')
        for j, c in enumerate(CALIBRATIONS):
            try:                                                       # a calculation that fails leaves infinity and counts as not passed
                mass = CALIBRATIONS[c][0]; runs = {0.: part(('calibration', 0.), 3 if mass else None)}
                if mass:
                    runs[mass] = part(('calibration', mass))
                Q = calibrate(c, E, data, runs, day, distances); d, a, b = (s['items'][k][0] for k in ('digging', 'empty again', 'second weight'))
                empty = weigh(a['o'], F(a, name), Q); row = [load_error(d['o'], F(d, name), Q, s['true'], s['on'], s['peak']), force_left_over(a['o'], F(a, name), Q), empty/1e3, 100*((weigh(b['o'], F(b, name), Q) - empty)/SECOND - 1)] + [Q[k] for k in SIZES]
                if np.isfinite(row[0]):
                    out[i, j] = row
            except (np.linalg.LinAlgError, FloatingPointError, ValueError):
                pass
    return out


def job(a):
    start, first, n = a; out = np.empty((n, len(CASES), len(SIGNALS), len(CALIBRATIONS), 4 + len(SIZES))); sizes = []
    for w in WORLDS:
        shovels = [draw(start, i, w) for i in range(first, first + n)]; read_motors(shovels)
        for c, (data, world, distances) in enumerate(CASES.values()):
            if world == w:
                for i, s in enumerate(shovels):
                    out[i, c] = judge_shovel(s, data, distances)
        if w == 'normal':
            sizes = [[s['P'][k] for k in rs.DRAWN] + [s['M'][k][j] for k in rm.DRIVES for j in ('im', 'slip', 'rs', 'leak', 'FN', 'vN')] + [s['peak']/1e3] for s in shovels]
    return out, np.array(sizes)


def judge(e):
    """Errors of all shovels: how many pass, 95 % interval, middle value, the value that 90 % stay below."""
    k, n = int(np.sum(e <= LIMIT)), len(e); lo, hi = rs.interval(k, n)
    return dict(passed=k, shovels=n, low=lo, high=hi, enough=bool(lo >= NEED), middle=float(np.median(e)), ninety=float(np.quantile(e, .9, method='higher')))


def answers(A):
    """A: shovel, case, signal, calibration, quantity (0 is the error of the digging force)."""
    return {c: {q: {k: judge(A[:, a, b, j, 0]) for j, k in enumerate(CALIBRATIONS)} for b, q in enumerate(SIGNALS)} for a, c in enumerate(CASES)}


def show(J):
    print(f'Shovels whose digging force is read within {LIMIT:g} % of the largest one (95 % interval), middle error, error that 90 % stay below')
    for c, d in J.items():
        print(f"\n{c}\n  {'':42s}" + ''.join(f'{q:>48s}' for q in d))
        for k in CALIBRATIONS:
            print(f'  {k:42s}' + ''.join(f"{v['passed']:12d} of {v['shovels']} ({100*v['low']:3.0f} to {100*v['high']:3.0f} %) {v['middle']:5.1f} {v['ninety']:5.1f} {'yes' if v['enough'] else 'no':>4s}" for v in (d[q][k] for q in d)))


if __name__ == '__main__':
    start = int(sys.argv[1]); N = int(sys.argv[2]) if len(sys.argv) > 2 else 400; t0 = time.time(); size = 5
    with Pool(4) as p:
        A, W = (np.concatenate(x) for x in zip(*p.map(job, [(start, i, min(size, N - i)) for i in range(0, N, size)], chunksize=1)))
    name = f'random_shovels_start{start}'; np.savez_compressed(name + '.npz', results=A.astype(np.float32) if N > 1000 else A, shovels=W); J = answers(A); json.dump(J, open(name + '.json', 'w'), indent=1); show(J)
    print(f'\n{len(W)} shovels, {len(np.unique(W, axis=0))} different ones; calculations that failed: {int(np.isinf(A[..., 0]).sum())} of {A[..., 0].size}; {time.time() - t0:.0f} s')
