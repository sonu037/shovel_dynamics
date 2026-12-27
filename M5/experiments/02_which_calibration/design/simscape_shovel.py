# The Simscape shovel: calibrated from its saved runs, then its digging force is read. DESIGN CALCULATION in Python; no new MATLAB run.
#   python simscape_shovel.py <folder with the eight saved runs> <start number> <output file>     the test
#   python simscape_shovel.py python <start number> <output file>                                 the same eight runs solved with the Python equations: the predictions
# The shovel is the audited rope and rack model. Its rope stretches, which the calibration does not know. The motors are those of the motor signals
# test (design/four_runs.py there), solved step by step, once cold (80 % resistance) and once hot (120 %).
import itertools, json, os, sys, time
from multiprocessing import Pool
os.environ.setdefault('OMP_NUM_THREADS', '1')
import numpy as np                                                     # noqa: E402
from scipy.io import loadmat                                           # noqa: E402
from calibration import CALIBRATIONS, DISTANCES, HEAVY, LIGHT, SHARES, SIGNALS, TOP, WEIGHT_ERROR, calibrate, cm, join, known_sizes, load_error   # noqa: E402
import four_runs as fr                                                 # noqa: E402
from motor_and_drive import solve, with_heat_correction                # noqa: E402

EMPTY, WEIGHT, FULL = ['empty 1', 'empty 2', 'empty 3'], ['weight 1', 'weight 2'], ['full 1']
RUNS = {'empty 1': 'run_with_drives_1_empty_dipper_no_force.mat', 'empty 2': 'run_with_drives_3_empty_dipper_no_force.mat', 'empty 3': 'run_with_drives_6_empty_dipper_no_force.mat',
        'weight 1': 'run_with_drives_2_known_weight_no_force.mat', 'weight 2': 'run_with_drives_4_known_weight_no_force.mat', 'full 1': 'run_with_drives_5_full_dipper_no_force.mat',
        'daily check': 'run_01_healthy_first_check.mat', 'digging': 'run_08_healthy_digging.mat'}      # known-weight test (first six), wear test (last two)
TRUE_MASS = {LIGHT: 8420., HEAVY: 35000.}                              # in the dipper of the saved runs, at the bail [kg]
HEAT = {'cold': .8, 'hot': 1.2}
TILT = np.radians(.1)                                                  # what a tilt meter leaves
GEAR = {'good': 1.0, 'rough': float(np.exp(.36/np.sqrt(3)))}           # one standard deviation of the even spread of the random shovels
KNOWN = [*DISTANCES, *SHARES['good']]
UP = dict(sizes={k: 1. for k in KNOWN}, motor=np.ones(6), gear=(1., 1.), tilt=1., weight=(1., 1., 1.))      # everything we know is wrong by one standard deviation upwards
M = fr.MOTORS; _keep = {}


def saved_runs(folder):
    out = {}
    for name, f in RUNS.items():
        m = loadmat(os.path.join(folder, f), simplify_cells=True); L = m['signals']; H, D, C, W = (L[k] for k in ('handle_motion', 'hoist_drive', 'crowd_drive', 'load')); eps = cm.g.L2['eps']
        out[name] = dict(t=L['t'], q=H[:, 0], qd=H[:, 1], qdd=H[:, 2], d=H[:, 3], dd=H[:, 4], ddd=H[:, 5], vh=D[:, 1], ah=D[:, 2], Fh=D[:, 3], vc=C[:, 1], ac=C[:, 2], Fm=C[:, 3],
                         sh=np.tanh(D[:, 1]/eps), sc=np.tanh(C[:, 1]/eps), Fx=W[:, 0], Fy=W[:, 1])
    return out


def python_runs():
    """The same eight runs with the audited Python equations, rope stretch included, from 0 to 72 s."""
    sys.path.insert(0, os.path.join(TOP, 'M2', 'experiments', '10_known_weight_test', 'design'))
    import known_weight_model                                          # noqa: F401  adds the motions 'calibration', 'check' and 'work'
    qm, qa, kq, dm, da, kd = cm.g.MOTIONS['work']; z = cm.motion((qm, qa, kq, 0., dm, da, kd, 0.), 100.); table = cm.digging_load(z['q'], z['qd'], z['d'], z['dd'], 400e3, np.abs(z['qd']).max())
    motion = {'empty 1': 'calibration', 'empty 2': 'check', 'empty 3': 'work', 'weight 1': 'calibration', 'weight 2': 'check', 'full 1': 'check', 'daily check': 'calibration', 'digging': 'work'}; P = cm.g.L2
    mass = {'weight 1': TRUE_MASS[LIGHT], 'weight 2': TRUE_MASS[LIGHT], 'full 1': TRUE_MASS[HEAVY]}
    return {r: cm.solve(cm.add_mass(P, mass.get(r, 0), P['datum'], P['hb']), m, table if r == 'digging' else None, Tend=72.1, tw=0., fs=300.) for r, m in motion.items()}


def motor_signals(saved, temp=1.03):
    """Hoist and crowd motor in every run, cold and hot, on a drive without and with heat correction. temp: error of the measured motor heat."""
    rows, setup = [], []
    for run, heat, k, corrected in itertools.product(RUNS, HEAT, M, (False, True)):
        hot = HEAT[heat]; rows.append((run, heat, k, corrected)); setup.append((*with_heat_correction(M[k], hot, temp), hot) if corrected else (M[k], hot, hot))
    motors, hot, warm = zip(*setup); col = {'hoist': ('Fh', 'vh'), 'crowd': ('Fm', 'vc')}
    need, speed = ([saved[run][col[k][j]]/m[q] for (run, _, k, _), m in zip(rows, motors)] for j, q in enumerate(('FN', 'vN')))
    return {n: dict(i=s['i_fixed'], v=s['v_fixed'], **{k: s[k] for k in ('inside', 'true', 'speed')}) for n, s in zip(rows, solve(saved['digging']['t'], need, speed, motors, hot, warm))}


def readings(saved, S, e, seed=0):
    """What is recorded, ten times per second in the audited window: motion, drive forces from the motor signals. e: errors of what we know about the motors."""
    out = {}; n = int(round(fr.T_END*fr.FS)); old = fr.ONE_SIGMA; fr.ONE_SIGMA = e
    try:
        for (i, run), heat in itertools.product(enumerate(RUNS), HEAT):
            o = {k: u[::30][:n] for k, u in saved[run].items()}; w = o['t'] >= fr.T_FROM - 1e-9
            d = {k: fr.measured(S[run, heat, k, False], S[run, heat, k, True], M[k], HEAT[heat], [seed, i, j]) for j, k in enumerate(M)}
            out[run, heat] = {k: u[w] for k, u in o.items()}, {name: {k: (o[c] + d[k][way])[w] for k, c in (('hoist', 'Fh'), ('crowd', 'Fm'))} for name, way in SIGNALS.items()}
    finally:
        fr.ONE_SIGMA = old
    return out


def errors(R, data, e):
    """Error of the digging force [%] after every calibration: signal, calibration, heat of the motors at the calibration and while digging."""
    E = dict(known_sizes(cm.g.L2, e['sizes'], data), tilt=TILT*e['tilt']); wrong = {'hoist': GEAR[data]**e['gear'][0], 'crowd': GEAR[data]**e['gear'][1]}; out = {}
    for signal in SIGNALS:
        out[signal] = {}
        for c, (mass, _, _) in CALIBRATIONS.items():
            row = {}
            for one, two in itertools.product(HEAT, HEAT):
                part = lambda names, heat: join([R[n, heat][0] for n in names], [{k: u*wrong[k] for k, u in R[n, heat][1][signal].items()} for n in names]); runs = {0.: part(EMPTY, one)}
                believed = None
                if mass:                                               # the dipper holds the true mass at the bail; we believe something else
                    share, metre = WEIGHT_ERROR[mass]; a, b, h = e['weight']; believed = (TRUE_MASS[mass]*(1 + share*a), metre*b, metre*h); runs[mass] = part(WEIGHT if mass == LIGHT else FULL, one)
                Q = calibrate(c, E, data, runs, part(['daily check'], two), believed=believed)
                o, F = R['digging', two]; F = {k: u*wrong[k] for k, u in F[signal].items()}; size = np.hypot(o['Fx'], o['Fy']); peak = size.max()
                row[f'{one}, then {two}'] = load_error(o, F, Q, (o['Fx'], o['Fy']), size > .1*peak, peak)
            out[signal][c] = row
    return out


def other_signs(r):
    """The same errors, each one standard deviation, but up or down by chance. Looked at only."""
    s = lambda n: r.choice([-1., 1.], n); return dict(sizes=dict(zip(KNOWN, s(len(KNOWN)))), motor=s(6), gear=tuple(s(2)), tilt=float(s(1)[0]), weight=tuple(s(3)))


def one_pattern(a):
    """All errors for one pattern of ups and downs (used by other_patterns)."""
    seed, j = a; e = other_signs(np.random.default_rng([seed, 1000 + j])); R = readings(_keep['saved'], _keep[e['motor'][5]], e['motor'], j); return {data: errors(R, data, e) for data in SHARES}


def other_patterns(saved, S, seed, n=16):
    """Looked at only: n patterns with every error up or down by chance."""
    _keep.update({'saved': saved, 1.: S, -1.: motor_signals(saved, temp=.97)})
    with Pool(4) as p:
        return p.map(one_pattern, [(seed, j) for j in range(n)], chunksize=1)


def show(E):
    for data, d in E.items():
        for signal, rows in d.items():
            print(f'\n{data} machine data, {signal}\n  {"calibrated, then digging with":42s}' + ''.join(f'{h:>17s}' for h in next(iter(rows.values()))))
            for c, v in rows.items():
                print(f'  {c:42s}' + ''.join(f'{x:17.2f}' for x in v.values()))


def show_patterns(L):
    print(f'\nLooked at only: {len(L)} other patterns of ups and downs, four heat cases each. Cases within 10 %, largest error')
    for data in SHARES:
        for signal in SIGNALS:
            x = {c: np.array([list(J[data][signal][c].values()) for J in L]) for c in CALIBRATIONS}; print(f'\n{data} machine data, {signal}'); [print(f'  {c:42s} {int((v <= 10).sum()):3d} of {v.size}   {v.max():6.1f}') for c, v in x.items()]


if __name__ == '__main__':
    t0 = time.time(); saved = python_runs() if sys.argv[1] == 'python' else saved_runs(sys.argv[1]); S = motor_signals(saved); R = readings(saved, S, UP['motor']); J = {data: errors(R, data, UP) for data in SHARES}; show(J)
    L = other_patterns(saved, S, int(sys.argv[2])); show_patterns(L); json.dump(dict(judged=J, other_patterns=L), open(sys.argv[3], 'w'), indent=1); print(f'\n{time.time() - t0:.0f} s')
