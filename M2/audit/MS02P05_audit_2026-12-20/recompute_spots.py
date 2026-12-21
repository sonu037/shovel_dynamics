# Read-only. Usage (from the repository root): python -I recompute_spots.py M2/experiments/05_configuration_sweep/rev2
# Read-only recompute of MS02P05 Part 2 spot checks from the saved signals.
import sys, glob, h5py, numpy as np
def arr(g, k): return np.array(g[k]).ravel()
floor = (7.037e-13, 6.461e-16)
for fn in sorted(glob.glob(sys.argv[1] + '/MS02P05_*_spot_*.mat')) + sorted(glob.glob(sys.argv[1] + '/MS02P05_*_readback.mat')) + sorted(glob.glob(sys.argv[1] + '/MS02P05_*_control*.mat')):
    f = h5py.File(fn, 'r'); S = f['R/sig']
    t = arr(f['R'], 't'); opt = f['R/opt']
    trim = float(np.array(opt['TrimStart']).ravel()[0]) if 'TrimStart' in opt else float('nan')
    idx = t >= trim - 1e-12
    out = []
    for e, Qp, mod in (('e_tau3', 'Qq3_pred', 'tau3_model'), ('e_f4', 'Qd4_pred', 'f4_model')):
        E = arr(S, e)[idx]; P = arr(S, Qp)[idx]; Mo = arr(S, mod)[idx]
        sl, ic = np.polyfit(P, E, 1)
        rel = np.max(np.abs(E + P)) / np.max(np.abs(Mo))
        out.append((sl, rel))
    q3 = np.rad2deg(arr(S, 'q3')[idx]); d4 = arr(S, 'd4')[idx]
    ok = out[0][1] <= 10*floor[0] and out[1][1] <= 10*floor[1]
    print('%-46s trim %4.1f n %4d | slope %.9f %.9f | rel %.2e %.2e (x floor %.2f %.2f) | q3 mid %+8.3f half %.4f | d4 mid %.3f half %.4f | %s' % (
        fn.split('/')[-1][24:], trim, idx.sum(), out[0][0], out[1][0], out[0][1], out[1][1], out[0][1]/floor[0], out[1][1]/floor[1],
        (q3.max()+q3.min())/2, (q3.max()-q3.min())/2, (d4.max()+d4.min())/2, (d4.max()-d4.min())/2, 'PASS' if ok else 'FAIL'))
