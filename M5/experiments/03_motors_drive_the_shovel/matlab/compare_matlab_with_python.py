# The same motor-driven shovels in MATLAB Simscape and in Python: how far apart are the errors of the digging force?
#   python compare_matlab_with_python.py <matlab_shovels_60_per_second.mat> <output .npz>
# Shovel, calibration, sensors, noise and the ways to read the force are the same for both, number by number. The digging run with its motors comes from another program.
import os, sys, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'design'))
import shovels_and_readings as R                                       # noqa: E402
import numpy as np                                                     # noqa: E402
from multiprocessing import Pool                                       # noqa: E402
from scipy.io import loadmat                                           # noqa: E402
COMPARED = {'handle angle [degree]': ('q', 180/np.pi), 'crowd travel [mm]': ('d', 1e3), 'rope force [kN]': ('T', 1e-3), 'hoist motor force [kN]': ('Fh', 1e-3), 'crowd motor force [kN]': ('Fm', 1e-3),
            'digging force, x [kN]': ('Fx', 1e-3), 'digging force, y [kN]': ('Fy', 1e-3), 'slip of the hoist motor [%]': ('slip_h', 100.), 'slip of the crowd motor [%]': ('slip_c', 100.)}


def from_matlab(S, names, o):
    """Signals of one Simscape run in the form of the Python run o."""
    S = S[:len(o['t'])].astype(float); new = dict(o, **{n: S[:, names.index(n)] for n in names if n != 't'})
    assert np.abs(S[:, names.index('t')] - o['t']).max() < 1e-4; return new


def job(a):
    start, i, corrected, S, names = a; c = bool(corrected); s = R.shovel(start, i, 'hard spots'); other = dict(s, o={**s['o'], c: from_matlab(S, names, s['o'][c])}); rms = lambda x: float(np.sqrt(np.mean(x**2)))
    d = [(other['o'][c][n] - s['o'][c][n])*f for n, f in COMPARED.values()]; return R.errors(s)[0], R.errors(other)[0], [np.abs(x).max() for x in d], [rms(x) for x in d]


if __name__ == '__main__':
    t0 = time.time(); M = loadmat(sys.argv[1], simplify_cells=True); start, names = int(M['start']), [str(x) for x in M['names']]; number, corrected = (np.atleast_1d(M[k]).astype(int) for k in ('number', 'corrected'))
    with Pool(4) as p:
        A, B, C, D = (np.array(x) for x in zip(*p.map(job, [(start, int(i), c, M['signals'][:, :, k], names) for k, (i, c) in enumerate(zip(number, corrected))], chunksize=1)))
    np.savez_compressed(sys.argv[2], start=start, number=number, corrected=corrected, python=A, matlab=B, signals=C, signals_rms=D, compared=list(COMPARED), ways=R.ROWS, machine_checks_pass=np.atleast_1d(M['machine_checks_pass']).astype(bool),
                        commit=str(M['commit']), raw_md5=np.array([str(x) for x in np.atleast_1d(M['raw_md5'])]))
    print(f'{len(number)} runs with start {start}. Largest difference of the signals (RMS): ' + ', '.join(f'{n} {v:.2g} ({w:.2g})' for n, v, w in zip(COMPARED, C.max(0), D.max(0))))
    k = R.ROWS.index(R.WAYS[2])
    for c, w in ((0, [x for x in range(len(R.ROWS)) if x != k]), (1, [k])):
        if (corrected == c).any(): print(f"   {('plain drives', 'drives that correct for heat')[c]}, {int((corrected == c).sum())} runs: " + ', '.join(f'{R.ROWS[x]} {np.abs(A - B)[corrected == c][:, x, 1:, 0].max():.4f} %' for x in w))
    print(f'{time.time() - t0:.0f} s')
