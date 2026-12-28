# Writes the shovels that MATLAB Simscape calculates again: sizes, motion, digging force with hits. No reading error is calculated or shown here.
#   python write_shovels_for_matlab.py <start number> <shovels> <output .mat>
# They are the first shovels of the test (../design/many_shovels.py with the same start number), not picked by hand.
# 'setup' and 'points' are values of the Python shovel; check_shovels.m compares the MATLAB functions with them before the first run.
import os, sys, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'design'))
import digging_shovels as D                                            # noqa: E402
import numpy as np                                                     # noqa: E402
from multiprocessing import Pool                                       # noqa: E402
from scipy.io import savemat                                           # noqa: E402
SIZES = ['Md', 'c', 'Izz', 'fv3', 'fc3', 'fv4', 'fc4', 'datum', 'LBS', 'boom', 'eps', 'Rs', 'Rp', 'hb', 'hM', 'ht', 'tip_ahead', 'Mh', 'Mc', 'EA', 'boom_span', 'zeta', 'muh', 'muc']
SETUP = ['K', 'C', 'T0', 'Fc0', 'x00', 'Kph', 'Kdh', 'Kih', 'Kpc', 'Kdc', 'Kic']
TIMES = np.array([0., 1.3, 7.7, 12.503, 26.41, 40.217, 55.9, 73.99])   # [s], where the MATLAB functions are compared


def job(a):
    s = D.shovel(*a, tables=True); P, S, mm, f = s['P'], s['o']['setup'], s['motion'], [np.float64(np.float32(x)) for x in s['table']]; points = []
    for t in TIMES:
        q, qd, d, dd = D.reference(t, mm); J = D.g.rope(q, d, P)[4:]; x, y = (D.g.ramp(t)[0]*D.cm.from_table(t, k) for k in f)
        points.append([D.g.rope_travel(q, d, P) - S['x00'], J[0]*qd + J[1]*dd, d - P['Rp']*q - (S['d0'] - P['Rp']*S['q0']), dd - P['Rp']*qd, x, y])
    return [float(P[k]) for k in SIZES], [float(S[k]) for k in SETUP], [float(x) for x in mm], np.float32(f), points, s['largest']


if __name__ == '__main__':
    start, N, out, t0 = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3], time.time()
    with Pool(4) as p:
        sizes, setup, motion, table, points, largest = (np.array(x) for x in zip(*p.map(job, [(start, i) for i in range(N)], chunksize=1)))
    savemat(out, dict(start=float(start), number=np.arange(N, dtype=float), size_names=np.array(SIZES, object), sizes=sizes, setup_names=np.array(SETUP, object), setup=setup, motion=motion, load_x=table[:, 0].T, load_y=table[:, 1].T,
                      largest=largest, times=TIMES, points=points, end_time=D.END), do_compression=True, oned_as='column')
    print(f'start {start}: {N} shovels, largest force {largest.min()/1e3:.0f} to {largest.max()/1e3:.0f} kN, {os.path.getsize(out)/1e6:.1f} MB, {time.time() - t0:.0f} s')
