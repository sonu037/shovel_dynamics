# The four Simulink runs: what goes in, what is read out, and the predictions. DESIGN CALCULATION, no Simulink here.
#   python four_runs.py <folder with the saved runs of the first test>       solves the four runs in Python and prints the predictions
# The shovel follows the saved runs of the audited rope and rack model (M2/experiments/11_load_or_machine_condition): run 8
# (digging) and run 1 (empty dipper). The motors follow the shovel and do not act back on it.
import json, os, sys, time
import numpy as np
from scipy.io import loadmat
HERE = os.path.dirname(os.path.abspath(__file__)); M2 = os.path.join(HERE, '..', '..', '..', '..', 'M2', 'experiments')
sys.path[:0] = [HERE, os.path.join(M2, '11_load_or_machine_condition', 'design')]
from condition_model import as_load, g                                # noqa: E402
from motor_and_drive import RATED_HZ, WAYS, knowledge, motor, one_cable, read, solve, with_heat_correction   # noqa: E402

SAVED = {'digging': 'run_08_healthy_digging.mat', 'empty': 'run_01_healthy_first_check.mat'}
RUNS = {'digging_cold': ('digging', 0.8), 'digging_hot': ('digging', 1.2), 'empty_cold': ('empty', 0.8), 'empty_hot': ('empty', 1.2)}
# One invented motor that fits the nameplates, in shares of the rated values; the same for both drives. Force at rated torque and speed at rated
# frequency: hoist 2 x 11,937 N m, 31.5, drum 1.05 m, 2 rope parts, 3 pole pairs; crowd 4,545 N m, 48.6, pinion 0.34 m, 77 rad/s.
VALUES = dict(im=0.42, slip=0.01, rs=0.014, leak=0.2)
MOTORS = {'hoist': motor(FN=1432e3, vN=0.887, **VALUES), 'crowd': motor(FN=650e3, vN=0.544, **VALUES)}
T_FROM, T_END, FS = 24.0, 72.0, 10.0                                   # the audited window; ten readings per second
ONE_SIGMA = np.ones(6)                                                 # every data sheet value is wrong by one standard deviation, all upwards


def shovel_runs(folder):
    """Signals of the two saved runs, 300 per second, under the names of the design functions."""
    out = {}
    for name, f in SAVED.items():
        L = loadmat(os.path.join(folder, f), simplify_cells=True)['signals']; H, D, C, W = (L[k] for k in ('handle_motion', 'hoist_drive', 'crowd_drive', 'load')); eps = g.L2['eps']
        out[name] = dict(t=L['t'], q=H[:, 0], qd=H[:, 1], qdd=H[:, 2], d=H[:, 3], dd=H[:, 4], ddd=H[:, 5], vh=D[:, 1], ah=D[:, 2], Fh=D[:, 3], vc=C[:, 1], ac=C[:, 2], Fm=C[:, 3],
                         sh=np.tanh(D[:, 1]/eps), sc=np.tanh(C[:, 1]/eps), Fx=W[:, 0], Fy=W[:, 1])
    return out


def drive_settings():
    """Every motor of every run: (run, drive, heat correction), saved shovel run, motor as the drive sees it, true rotor resistance / the one the
    drive uses, the same for the stator. The drives without heat correction use the values of a warm motor all the time."""
    for run, (which, hot) in RUNS.items():
        for k, M in MOTORS.items():
            yield (run, k, False), which, M, hot, hot
            yield (run, k, True), which, *with_heat_correction(M, hot, knowledge(M, ONE_SIGMA)['temp']), hot


def python_runs(saved):
    """All motors (four runs, two drives, without and with heat correction) solved step by step in Python. Signals 1000 per second."""
    rows = list(drive_settings()); col = {'hoist': ('Fh', 'vh'), 'crowd': ('Fm', 'vc')}; names, which, motors, hot, warm = zip(*rows)
    need, speed = ([saved[w][col[n[1]][j]]/M[q] for n, w, M in zip(names, which, motors)] for j, q in enumerate(('FN', 'vN')))
    return {n: dict(t=S['t'], i=S['i_fixed'], v=S['v_fixed'], inside=S['inside'], true=S['true'], speed=S['speed'])
            for n, S in zip(names, solve(saved['digging']['t'], need, speed, motors, hot, warm))}


def measured(S, S2, M, hot, seed):
    """The six readings of the drive force [N], ten per second, from signals at 1000 per second (stationary frame), and the true forces of the
    drive without (S) and with heat correction (S2)."""
    r = np.random.default_rng(seed); n = int(round(T_END*FS)); k = np.arange(n)*100; box = lambda u: np.convolve(np.pad(u, 50, mode='edge'), np.r_[.5, np.ones(99), .5]/100, 'valid')
    turn = np.unwrap(np.angle(S['i'])); K = knowledge(M, ONE_SIGMA); f = box(np.gradient(turn)*1000)/(2*np.pi*RATED_HZ)
    power, size2 = box((S['v']*np.conj(S['i'])).real), box(np.abs(S['i'])**2); cable = S['i'].real[::2][:n*50] + r.normal(0, .01, n*50)
    # the reading functions take one current and one voltage per reading: the same size and power as the mean over 0.1 s
    i = np.sqrt(size2[k]); s = dict(speed=S['speed'][k], true=S['true'][k], f=f[k], inside=S['inside'][k], i=i, v=power[k]/i)
    R = read(s, S2['inside'][k], one_cable(cable, 500.0, n), K, hot, r.normal(0, .005, (4, n)), 1/FS)
    return {w: F - (S2 if w == WAYS[5] else S)['true'][k]*M['FN'] for w, F in R.items()}


def load_errors(saved, signals):
    """RMS load error that each way adds, in % of the largest digging force of run 8: while digging, or over the whole empty motion."""
    peak = np.hypot(saved['digging']['Fx'], saved['digging']['Fy']).max(); out = {}
    for j, (run, (which, hot)) in enumerate(RUNS.items()):
        o = {k: u[::30][:int(T_END*FS)] for k, u in saved[which].items()}; size = np.hypot(o['Fx'], o['Fy']); on = (o['t'] >= T_FROM - 1e-9) & ((size > .1*peak) if which == 'digging' else True)
        d = {k: measured(signals[run, k, False], signals[run, k, True], MOTORS[k], hot, [j, c]) for c, k in enumerate(MOTORS)}; out[run] = {}
        for w in WAYS:
            x, y = as_load(dict(o, Fh=o['Fh'] + d['hoist'][w], Fm=o['Fm'] + d['crowd'][w]), g.L2)
            out[run][w] = float(100*np.sqrt(np.mean(((x - o['Fx'])**2 + (y - o['Fy'])**2)[on]))/peak)
    return out


def show(E):
    print(f"{'load error in % of the largest digging force':46s}" + ''.join(f'{r:>14s}' for r in RUNS))
    for w in WAYS:
        print(f'  {w:44s}' + ''.join(f'{E[r][w]:14.2f}' for r in RUNS))


if __name__ == '__main__':
    t0 = time.time(); saved = shovel_runs(sys.argv[1]); S = python_runs(saved); E = load_errors(saved, S); show(E)
    print(f"largest current {max(np.abs(s['i']).max() for s in S.values()):.2f} and voltage {max(np.abs(s['v']).max() for s in S.values()):.2f} of the rated ones"); json.dump(E, open('four_runs_python.json', 'w'), indent=1); print(f'{time.time() - t0:.0f} s')
