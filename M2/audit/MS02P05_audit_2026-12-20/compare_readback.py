# Read-only: compares the MS02P05 read-back and control archives with the baseline
# M2/experiments/02_known_load/M2_100kN_0p1111Hz_sp1p50.mat, signal by signal.
# Usage (from the repository root): python -I compare_readback.py
import h5py, numpy as np
base = h5py.File('M2/experiments/02_known_load/M2_100kN_0p1111Hz_sp1p50.mat', 'r')['R']
d = 'M2/experiments/05_configuration_sweep/rev2/'
rb = h5py.File(d + 'MS02P05_20261118_145954_readback.mat', 'r')['R']
ct = h5py.File(d + 'MS02P05_20261118_145954_control_Aq3_10.mat', 'r')['R']
print('t identical (read-back):', np.array_equal(np.array(base['t']), np.array(rb['t'])))
for k in base['sig']:
    x = np.array(base['sig'][k]).ravel(); y = np.array(rb['sig'][k]).ravel(); z = np.array(ct['sig'][k]).ravel()
    print('%-11s read-back identical %-5s | control max |diff| %.3e' % (k, np.array_equal(x, y), np.max(np.abs(x - z))))
