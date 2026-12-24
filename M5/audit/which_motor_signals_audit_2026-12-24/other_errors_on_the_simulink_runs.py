# Audit of the motor signals test: the four saved Simulink runs read again with other errors of the known values and with weaker recordings.
# DIAGNOSTIC, not planned: no number from here may be quoted. Nothing is simulated. Uses the audit's own reading code (recompute_from_saved_files.py), nothing from the project.
# Usage, from the repository root:
#   python M5/audit/which_motor_signals_audit_2026-12-24/other_errors_on_the_simulink_runs.py FOLDER_WITH_THE_FOUR_RUN_FILES FOLDER_WITH_THE_SAVED_SHOVEL_RUNS
import contextlib, io, itertools, os, sys
import numpy as np
from scipy.io import loadmat
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
with contextlib.redirect_stdout(io.StringIO()):
    import recompute_from_saved_files as rc
FN = [rc.DRIVE[c][0] for c in rc.DRIVE]; ONES = np.ones(6)


def shovel(run):
    """What tip_force needs of the shovel run, the digging time and the largest digging force."""
    L = loadmat(os.path.join(rc.SHOVEL, rc.RUN[run][0] + '.mat'), simplify_cells=True)['signals']; s = slice(0, 21600, 30); load = np.hypot(*L['load'][s, :2].T)
    o = dict(q=L['handle_motion'][s, 0], d=L['handle_motion'][s, 3], vh=L['hoist_drive'][s, 1], Fh=L['hoist_drive'][s, 3], vc=L['crowd_drive'][s, 1], Fm=L['crowd_drive'][s, 3])
    peak = np.hypot(*loadmat(os.path.join(rc.SHOVEL, 'run_08_healthy_digging.mat'), simplify_cells=True)['signals']['load'][:, :2].T).max(); return o, (L['t'][s] > 24 - 1e-6) & ((load > .1*peak) | ('empty' in run)), peak


def percent(o, on, peak, h, c):
    return 100*np.sqrt(np.mean(sum(x*x for x in rc.tip_force(o, h*FN[0], c*FN[1]))[on]))/peak


def power_way(S, angle=0.0, gap=1.0, only_sizes=False):
    """Torque from currents and voltages minus the true one; errors of the known values as in the test. only_sizes: no power, steady state, push or pull given."""
    k = np.arange(0, 72000, 100); I, V = S[:, 0] + 1j*S[:, 1], S[:, 2] + 1j*S[:, 3]; true = S[k, 5]; c = lambda u: np.concatenate([[0], np.cumsum(u)]); a, b = np.maximum(k - 50, 0), np.minimum(k + 51, len(I)); mean = lambda u: (c(u)[b] - c(u)[a])/(b - a)
    A = np.sqrt(mean(np.abs(I)**2))*1.01; hz = mean(np.gradient(np.unwrap(np.angle(I)))*1000/2/np.pi)/rc.HZ; j = np.arange(len(k)); ok = np.abs(hz)*rc.HZ > gap
    if only_sizes:
        U = np.sqrt(mean(np.abs(V)**2))*1.005; x = np.linspace(0, 12, 2401)[:, None]; Z = np.abs(rc.RS + 1j*np.abs(hz)*(rc.LEAK + (rc.LS - rc.LEAK)/(1 + 1j*x*np.sign(true)*np.sign(hz)))); y = x[np.abs(Z*A - U).argmin(0), 0]
        T = (rc.LS - rc.LEAK)*A*A*y/(1 + y*y)/rc.TN*np.sign(true)
    else:
        T = (mean((V*I.conj()*np.exp(1j*np.radians(angle))).real)*1.005*1.01 - rc.RS*A*A)/np.where(ok, hz, 1)/rc.TN
    return np.interp(j, j[ok], T[ok])*1.01 - true


if __name__ == '__main__':
    runs = {r: (loadmat(os.path.join(rc.RAW, r + '.mat'), simplify_cells=True)['signals'], shovel(r)) for r in rc.RUN}; head = ' '*48 + ''.join(f'{r[7:]:>14s}' for r in rc.RUN)
    print('DIAGNOSTIC. Load error of the motor part in % of the largest digging force, four Simulink runs (limit of the test: 10 %)\n\n1. The known values are wrong by one standard deviation, as in the test, but not all upwards: smallest and largest error over all choices of the signs')
    print(head); used = {'one cable': (0, (0, 1, 2)), 'one cable, push or pull known': (1, (0, 1, 2)), 'torque value of the drive': (2, (1, 4)), 'torque value, corrected afterwards': (3, (1, 4, 5)), 'currents and voltages': (4, (1, 2, 3)),
                                        'torque value, drive corrects (temperature + 3 %)': (5, (1, 4))}
    for w, (i, items) in used.items():
        cells = []
        for r, (m, sh) in runs.items():
            e = []
            for c in rc.DRIVE:
                e.append([])
                for q in itertools.product((-1, 1), repeat=len(items)):
                    s = ONES.copy(); s[list(items)] = q; rc.rng = np.random.default_rng(1); e[-1].append(rc.readings(m[c], m[c + '_heat_corrected'], rc.RUN[r][1], s)[i])
            v = [percent(*sh, h, c) for h in e[0] for c in e[1]]; cells.append(f'{min(v):.1f} to {max(v):.1f}')
        print(f'  {w:46s}' + ''.join(f'{x:>14s}' for x in cells))
    print('\n2. Currents and voltages, weaker recordings (no reading noise)\n' + head)
    for name, a in {'as in the test': {}, 'angle wrong by +1 degree': dict(angle=1), 'angle wrong by -1 degree': dict(angle=-1), 'angle wrong by +2 degrees': dict(angle=2), 'angle wrong by -2 degrees': dict(angle=-2), 'nothing usable below 2 Hz': dict(gap=2), 'nothing usable below 3 Hz': dict(gap=3), 'only the sizes, no power': dict(only_sizes=True)}.items():
        print(f'  {name:46s}' + ''.join(f"{percent(*sh, power_way(m['hoist'], **a), power_way(m['crowd'], **a)):14.1f}" for m, sh in runs.values()))
