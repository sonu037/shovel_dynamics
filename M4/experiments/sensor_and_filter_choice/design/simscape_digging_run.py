# The saved Simscape digging run (wear test, run 8: a smooth load of up to 400 kN), read with every sensor set and filter at its fixed setting.
#   python simscape_digging_run.py <folder with the eight saved runs> <start number> <output .json>
# No new MATLAB run. The shovel model is first calibrated from the saved runs with the empty dipper and with the steel weight, as in the calibration test
# (M5/experiments/02_which_calibration/design/simscape_shovel.py, imported and not edited): everything we know is wrong by one standard deviation, motors
# cold (80 % resistance) or hot (120 %) at the calibration and while digging. New here: the sensors, their noise and the filters.
# Every case is calculated with 20 different draws of the noise. Judged is the middle one, the largest one is shown too.
import itertools, json, os, sys, time
import digging_shovels as D
import numpy as np
from multiprocessing import Pool
import simscape_shovel as S
sys.path.insert(0, str(D.TOP/'M2/experiments/10_known_weight_test/design'))
import known_weight_model                                              # noqa: E402,F401  adds the motion 'work' of the saved run
HERE, DRAWS, WORK = os.path.dirname(os.path.abspath(__file__)), 20, {}
SETTING = json.load(open(os.path.join(HERE, 'filter_settings.json')))


def digging_run(folder):
    """Signals of the digging run, 30 per second, as the random shovels have them. The shovel is the audited one on ground that is tilted as much as a tilt meter leaves."""
    P = dict(D.g.L2, tilt=0.); o = D.m.read_simscape_run(D.Path(folder)/S.RUNS['digging'], P, 'work'); n = int(round(D.TO*D.FS)); step = int(round(D.m.LOG/D.FS))
    return P, D.with_crowd({k: (v[::step][:n] if isinstance(v, np.ndarray) else v) for k, v in o.items()}, P)


def calibrated(R, heat):
    """The shovel model after the calibration with the steel weight, for both motor signals."""
    E, wrong, mass = dict(S.known_sizes(D.g.L2, S.UP['sizes'], D.DATA), tilt=S.TILT), {k: S.GEAR[D.DATA] for k in S.M}, S.LIGHT; share, metre = S.WEIGHT_ERROR[mass]; Q = {}
    for name in D.SIGNALS:
        part = lambda runs: S.join([R[a, heat][0] for a in runs], [{k: u*wrong[k] for k, u in R[a, heat][1][name].items()} for a in runs])
        Q[name] = S.calibrate(D.CALIBRATION, E, D.DATA, {0.: part(S.EMPTY), mass: part(S.WEIGHT)}, believed=(S.TRUE_MASS[mass]*(1 + share), metre, metre))
    return Q, wrong


def one_case(a):
    """Errors [%] for one pair of motor heats: middle and largest of all noise draws."""
    one, two = a; P, o, R, start = WORK['P'], WORK['o'], WORK['R'], WORK['start']; Q, wrong = calibrated(R, one)
    s = dict(P=P, Q=Q, o=o, M=S.M, K={k: D.rm.knowledge(S.M[k], np.ones(6)) for k in S.M}, hot={k: S.HEAT[two] for k in S.M}, wrong=wrong, largest=np.hypot(o['Fx'], o['Fy']).max(), edges=[])
    D.motor_forces([s]); out = {}
    for j, case in enumerate(D.NOISE):
        for k, which in enumerate(D.SETS):
            for f, name in enumerate(D.FILTERS):
                out[case, which, name] = np.zeros((DRAWS, len(D.SIGNALS)))
    for draw, (i, signal), (j, (case, noise)) in itertools.product(range(DRAWS), enumerate(D.SIGNALS), enumerate(D.NOISE.items())):
        s['noise'] = [start, draw, 9]; r = np.random.default_rng([*s['noise'], j]); F = D.drive_forces(s, signal, noise, r); E = Q[signal]; Fh, Fm = F['hoist'][:, None]*E['kh'], F['crowd'][:, None]*E['kc']; seed = int(r.integers(1 << 62))
        for which in D.SETS:
            z = D.motion_read(s, which, noise, np.random.default_rng(seed), E, Fh); both = D.balances(z, Fh, Fm, E, P['tilt'])
            for name in D.FILTERS:
                out[case, which, name][draw, i] = D.force_error(s, z, both, name, SETTING[case][which][name])[0]
    return f'{one}, then {two}', {k: dict(middle=np.median(v, 0).round(3).tolist(), largest=v.max(0).round(3).tolist()) for k, v in out.items()}, [x[0] for x in D.best_possible(s)]


if __name__ == '__main__':
    t0 = time.time(); folder, start, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]; saved = S.saved_runs(folder); WORK['P'], WORK['o'] = digging_run(folder); WORK['R'] = S.readings(saved, S.motor_signals(saved), S.UP['motor']); WORK['start'] = start
    with Pool(4) as p:
        L = p.map(one_case, list(itertools.product(S.HEAT, S.HEAT)), chunksize=1)
    J = {case: {which: {name: {heat: d[case, which, name] for heat, d, _ in L} for name in D.FILTERS} for which in D.SETS} for case in D.NOISE}; json.dump(dict(judged=J, best_possible={heat: b for heat, _, b in L}), open(out, 'w'), indent=1)
    print(f'Error of the digging force [%], middle of {DRAWS} noise draws (largest): electric power | torque value, drive corrects for heat\n{"motors: calibration, then digging":66s}' + ''.join(f'{h:>34s}' for h, _, _ in L))
    print(f'{"true motion, no noise, hardly any smoothing":66s}' + ''.join(f'{b[0]:20.1f} | {b[1]:4.1f}       ' for _, _, b in L))
    for case, a in J.items():
        for which, b in a.items():
            for name, c in b.items():
                print(f'{case:7s}{which:37s}{name:22s}' + ''.join(f"{v['middle'][0]:12.1f} ({v['largest'][0]:4.1f}) | {v['middle'][1]:4.1f} ({v['largest'][1]:4.1f})" for v in c.values()))
    print(f'{time.time() - t0:.0f} s')
