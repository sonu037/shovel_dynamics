"""Audit check for M2 (2026-11-19). Read-only: opens saved M2 result files, writes nothing.

Run from the repository root:
    python audit/m2_checks/m2_recompute.py

Needs numpy, scipy, h5py. Every number is recomputed from the saved signals
(q3, q3d, q3dd, d4, d4d, d4dd, tau3_meas, f4_meas, Fy), not from stored metrics.

Section A  P01-P03 and the station runs: slope, 1-R^2, max error.
Section B  P04: load-vs-mass correlations.
Section C  P06: condition numbers as stored, then with the lever-arm column c added.
Section D  Static equivalence: a vertical force Fy at the bail equals, in both
           channels and without dynamics, a dipper-mass change dMd = Fy/g plus a
           first-moment change d(Md*c) = 1.5*Fy/g.
Section E  P07: the c = +0.10 m case with the P07 basis and with the M1 grouped regressor.
"""
import glob
import os

import h5py
import numpy as np
import scipy.io as sio

E = os.path.join('M2', 'experiments')
G0, C0, MD, IZZ, FV3 = 9.80665, -1.32, 54300.0, 287900.0, 3800.0


def load(fn):
    f = h5py.File(os.path.join(E, fn), 'r')
    sig = {k: f['R/sig/' + k][()].flatten() for k in f['R/sig']}
    t = f['R/t'][()].flatten()
    trim = float(f['R/opt/TrimStart'][()][0, 0])
    station = float(f['R/opt/Station'][()][0, 0])
    commit = ''.join(chr(c) for c in f['R/prov/gitCommit'][()].flatten())
    dirty = ''.join(chr(c) for c in f['R/prov/gitDirty'][()].flatten())
    return sig, t >= trim - 1e-9, station, commit, dirty


def pear(a, b):
    a, b = a - a.mean(), b - b.mean()
    return a @ b / np.sqrt((a @ a) * (b @ b))


def cond(S):
    S = S / np.linalg.norm(S, axis=0)
    sv = np.linalg.svd(S, compute_uv=False)
    return sv[0] / sv[-1]


def angle(a, B):
    a = a / np.linalg.norm(a)
    Q, _ = np.linalg.qr(B)
    return np.degrees(np.arcsin(min(1.0, np.linalg.norm(a - Q @ (Q.T @ a)))))


mr = lambda x: x - x.mean()

print('A. P01-P03 and station runs (recomputed from saved signals)')
files = ['01_zero_force/M2_null.mat', '02_known_load/M2_100kN_0p1111Hz_sp1p50.mat',
         '02_known_load/M2_100kN_0p1111Hz_s-1p32.mat'] + \
    sorted(os.path.relpath(p, E) for p in glob.glob(os.path.join(E, '03_amplitude_sweep', '*.mat'))) + \
    ['06_identifiability/M2_wrongstation_narrowband.mat', '06_identifiability/M2_wrongstation_bi_band.mat']
for fn in files:
    s, idx, st, com, dirty = load(fn)
    q3, q3d, q3dd, d4, d4d, d4dd = (s[k] for k in ['q3', 'q3d', 'q3dd', 'd4', 'd4d', 'd4dd'])
    r = d4 + C0
    t3m = (IZZ + MD * r**2) * q3dd + 2 * MD * r * d4d * q3d + MD * G0 * r * np.cos(q3) + FV3 * q3d
    f4m = MD * d4dd - MD * r * q3d**2 + MD * G0 * np.sin(q3) + 1473.0 * d4d
    e3, e4 = s['tau3_meas'] - t3m, s['f4_meas'] - f4m
    Q3 = (d4 + st) * (s['Fy'] * np.cos(q3) - s['Fx'] * np.sin(q3))
    Q4 = s['Fx'] * np.cos(q3) + s['Fy'] * np.sin(q3)
    Q3true = (d4 + 1.5) * (s['Fy'] * np.cos(q3) - s['Fx'] * np.sin(q3))
    maxerr = np.max(np.abs(e3[idx] + Q3true[idx]))
    if np.max(np.abs(s['Fy'])) > 0:
        p3, p4 = np.polyfit(Q3[idx], e3[idx], 1), np.polyfit(Q4[idx], e4[idx], 1)
        res = e3[idx] - np.polyval(p3, Q3[idx])
        omr2 = np.sum(res**2) / np.sum(mr(e3[idx])**2)
        print(f'  {os.path.basename(fn):34s} {com} {dirty[:5]:5s} Fy {np.max(np.abs(s["Fy"]))/1e3:7.1f} kN  station {st:+.2f}'
              f'  slope q3 {p3[0]:.6f}  d4 {p4[0]:.6f}  1-R2 {omr2:.3e}  max|err| {maxerr:.3e} N m')
    else:
        print(f'  {os.path.basename(fn):34s} {com} {dirty[:5]:5s} zero force  max|residual| {maxerr:.3e} N m')

print('\nB. P04 load-vs-mass correlation (mean-removed Pearson)')
for fam, pat in [('wide', 'M2_04_w*.mat'), ('narrow', 'M2_04n_w*.mat')]:
    for p in sorted(glob.glob(os.path.join(E, '04_frequency_sweep', pat))):
        s, idx, *_ = load(os.path.relpath(p, E))
        q3, q3d, q3dd, d4, d4d = (s[k][idx] for k in ['q3', 'q3d', 'q3dd', 'd4', 'd4d'])
        r = d4 + C0
        sl = (d4 + 1.5) * np.cos(q3)
        sf = G0 * r * np.cos(q3) + r**2 * q3dd + 2 * r * d4d * q3d
        print(f'  {fam:6s} {os.path.basename(p):18s} 1 - r(load, mass) = {1 - pear(sl, sf):.4e}')

cases = [('Wide 0.314', '04_frequency_sweep/M2_04_w0.314.mat'), ('Wide 1.36', '04_frequency_sweep/M2_04_w1.360.mat'),
         ('Narrow 0.314', '04_frequency_sweep/M2_04n_w0.314.mat'), ('Narrow 1.36', '04_frequency_sweep/M2_04n_w1.360.mat')]
print('\nC. P06: as stored (load, Md; s_bar = 10 m) and with the lever-arm column c added')
print('D. Static equivalence: angle between the load column and span{Md, c}, both channels')
for lab, fn in cases:
    s, idx, *_ = load(fn)
    q3, q3d, q3dd, d4, d4d, d4dd = (s[k][idx] for k in ['q3', 'q3d', 'q3dd', 'd4', 'd4d', 'd4dd'])
    r = d4 + C0
    L = np.concatenate([mr((d4 + 1.5) * np.cos(q3)), 10 * mr(np.sin(q3))])
    M = np.concatenate([mr(r**2 * q3dd + 2 * r * d4d * q3d + G0 * r * np.cos(q3)),
                        10 * mr(d4dd - r * q3d**2 + G0 * np.sin(q3))])
    C = np.concatenate([mr(2 * MD * r * q3dd + 2 * MD * d4d * q3d + MD * G0 * np.cos(q3)), 10 * mr(-MD * q3d**2)])
    Ms = np.concatenate([mr(G0 * r * np.cos(q3)), 10 * mr(G0 * np.sin(q3))])
    Cs = np.concatenate([mr(MD * G0 * np.cos(q3)), 0 * q3])
    n = len(q3)
    print(f'  {lab:13s} saddle-only cond(load,Md) {cond(np.column_stack([L[:n], M[:n]])):8.2f}'
          f' | joint cond(load,Md) {cond(np.column_stack([L, M])):6.2f}'
          f' | angle(load, Md) {angle(L, M[:, None]):7.3f} deg'
          f' | angle(load, span{{Md,c}}) {angle(L, np.column_stack([M, C])):7.3f} deg'
          f' | static terms only {angle(L, np.column_stack([Ms, Cs])):.1e} deg')

print('\nE. P07, c = +0.10 m, trajectory of M2_100kN_0p1111Hz_sp1p50')
s, idx, *_ = load('02_known_load/M2_100kN_0p1111Hz_sp1p50.mat')
q3, q3d, q3dd, d4, d4d = (s[k][idx] for k in ['q3', 'q3d', 'q3dd', 'd4', 'd4d'])


def tau(c):
    r = d4 + c
    return (IZZ + MD * r**2) * q3dd + 2 * MD * r * d4d * q3d + MD * G0 * r * np.cos(q3) + FV3 * q3d


r0 = d4 + C0
phi = np.column_stack([r0**2 * q3dd + 2 * r0 * d4d * q3d + G0 * r0 * np.cos(q3), q3dd, q3d, np.tanh(q3d / 3e-4)])
est = np.linalg.lstsq(phi, tau(C0 + 0.10) - tau(C0), rcond=None)[0]
print('  P07 basis [Md, Izz, fv3, fc3] (no c column): dMd %.1f kg, dIzz %.0f kg m^2, dfv3 %.0f, dfc3 %.0f' % tuple(est))
Y = np.column_stack([G0 * d4 * np.cos(q3) + d4**2 * q3dd + 2 * d4 * d4d * q3d,
                     G0 * np.cos(q3) + 2 * d4 * q3dd + 2 * d4d * q3d, q3dd, q3d])
th = np.linalg.lstsq(Y, tau(C0 + 0.10), rcond=None)[0]
print('  M1 grouped regressor on the same data: Md %.1f kg, c %.4f m, Izz %.1f kg m^2, fv3 %.1f'
      % (th[0], th[1] / th[0], th[2] - th[1]**2 / th[0], th[3]))
saved = sio.loadmat(os.path.join(E, '07_model_perturbation', 'M2_p07_perturbation_results.mat'),
                    squeeze_me=True)['P07']['COG_c__0p10m'].item()['est_theta3']
print('  stored in M2_p07_perturbation_results.mat:', np.array2string(saved, precision=1))
