# The same shovels in MATLAB Simscape and in Python: how far apart are the errors of the digging force?
#   python compare_matlab_with_python.py <matlab_shovels_30_per_second.mat> <output .npz>
# Shovel, calibration, motors, sensors, noise and filters are the same for both, number by number. Only the digging run comes from another program.
import os, sys, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'design'))
import digging_shovels as D                                            # noqa: E402
import many_shovels                                                    # noqa: E402
import numpy as np                                                     # noqa: E402
from multiprocessing import Pool                                       # noqa: E402
from scipy.io import loadmat                                           # noqa: E402
COMPARED = {'handle angle [degree]': ('q', 180/np.pi), 'crowd travel [mm]': ('d', 1e3), 'rope force [N]': ('T', 1.), 'hoist drive force [N]': ('Fh', 1.), 'crowd drive force [N]': ('Fm', 1.)}


def from_matlab(S, names, o):
    """Signals of one Simscape run in the form of the Python run o."""
    S = S[:len(o['t'])].astype(float); new = dict(o, **{n: S[:, names.index(n)] for n in names if n != 't'})
    assert np.abs(S[:, names.index('t')] - o['t']).max() < 1e-4; return new


def job(a):
    start, i, S, names = a; s = D.shovel(start, i); other = dict(s, o=from_matlab(S, names, s['o'])); out = []
    for x in (s, other):
        D.motor_forces([x]); out.append(many_shovels.at_fixed_settings(D.all_errors(x)))
    return out[0], out[1], [np.abs(other['o'][n] - s['o'][n]).max()*f for n, f in COMPARED.values()]


if __name__ == '__main__':
    t0 = time.time(); M = loadmat(sys.argv[1], simplify_cells=True); start, number, names = int(M['start']), [int(x) for x in np.atleast_1d(M['number'])], [str(x) for x in M['names']]
    with Pool(4) as p:
        A, B, C = (np.array(x) for x in zip(*p.map(job, [(start, i, M['signals'][:, :, k], names) for k, i in enumerate(number)], chunksize=1)))
    np.savez_compressed(sys.argv[2], start=start, number=number, python=A, matlab=B, signals=C, compared=list(COMPARED), machine_checks_pass=np.atleast_1d(M['machine_checks_pass']).astype(bool), commit=str(M['commit']), raw_md5=np.array([str(x) for x in np.atleast_1d(M['raw_md5'])]))
    print(f'{len(number)} shovels with start {start}. Largest difference of the signals: ' + ', '.join(f'{n} {v:.2g}' for n, v in zip(COMPARED, C.max(0))))
    print(f'Largest difference of the error, all sensors and filters: {np.abs(A - B)[..., 0].max():.4f} % of the largest digging force; {time.time() - t0:.0f} s')
