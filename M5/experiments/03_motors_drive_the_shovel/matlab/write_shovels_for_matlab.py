# Writes the shovels that MATLAB Simscape calculates again: sizes, motors, motion, ground. No reading error is calculated or shown here.
#   python write_shovels_for_matlab.py <start number> <shovels> <output .mat>
# They are the first shovels of the test on the ground with hard spots (../design/many_shovels.py with the same start number), not picked by hand.
# 'setup' and 'check_...' are values of the Python shovel; check_functions.m compares the MATLAB functions with them before the first run.
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'design'))
import shovels_and_readings as R                                       # noqa: E402
import motor_driven_shovel as ms                                       # noqa: E402
import numpy as np                                                     # noqa: E402
from multiprocessing import Pool                                       # noqa: E402
from scipy.io import savemat                                           # noqa: E402
SIZES = ['Md', 'c', 'Izz', 'fv3', 'fc3', 'fv4', 'fc4', 'datum', 'LBS', 'boom', 'eps', 'Rs', 'Rp', 'hb', 'hM', 'ht', 'tip_ahead', 'Mh', 'Mc', 'EA', 'boom_span', 'zeta', 'muh', 'muc']      # order of the audited list
SETUP = ['K', 'C', 'T0', 'Fc0', 'x00', 'Kph', 'Kdh', 'Kih', 'Kpc', 'Kdc', 'Kic']
TIMES = np.array([0., 1.3, 7.7, 12.5, 26.4, 40.2, 55.9, 73.9])         # [s], where the MATLAB functions are compared


def job(a):
    s = R.shovel(*a, 'hard spots'); P, S, mm = s['P'], s['o'][False]['setup'], s['motion']; strength, push = (np.float64(np.float32(x)) for x in s['tables']); points = []
    for c in (False, True):
        o = s['o'][c]; H, C = s['motors'][c]['hoist'], s['motors'][c]['crowd']
        for t in TIMES:
            j = int(round(t*R.FINE)); x, dx, y = np.array([o[k][j] for k in ms.START]), np.empty(14), np.empty(15); t = j/R.FINE
            ms.rate(t, x, R.numbers(P), np.array([S[k] for k in ms.SETUP], float), np.array(mm, float), strength, push, H, C, dx, y); points.append(np.r_[t, x, dx, y])
    return [float(P[k]) for k in SIZES], [float(S[k]) for k in SETUP], [float(x) for x in mm], np.float32(s['tables']), float(P['yield_speed']), [[s['motors'][c][k] for k in R.DRIVES] for c in (False, True)], np.array(points).reshape(2, len(TIMES), -1), \
        [np.hypot(s['o'][c]['Fx'], s['o'][c]['Fy']).max() for c in (False, True)]


if __name__ == '__main__':
    start, N, out, t0 = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3], time.time()
    with Pool(4) as p:
        sizes, setup, motion, table, slow, motors, points, largest = (np.array(x) for x in zip(*p.map(job, [(start, i) for i in range(N)], chunksize=1)))
    savemat(out, dict(start=float(start), number=np.arange(N, dtype=float), size_names=np.array(SIZES, object), sizes=sizes, setup_names=np.array(SETUP, object), setup=setup, motion=motion, ground=table[:, 0].T, push=table[:, 1].T, yield_speed=slow,
                      motors=motors.transpose(3, 2, 1, 0), points=points, largest=largest, end_time=R.END), do_compression=True, oned_as='column')
    print(f'start {start}: {N} shovels, largest force {largest.min()/1e3:.0f} to {largest.max()/1e3:.0f} kN, {os.path.getsize(out)/1e6:.1f} MB, {time.time() - t0:.0f} s')
