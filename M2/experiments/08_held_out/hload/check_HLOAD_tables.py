# MS02-HLOAD: recompute the error tables of the run from its saved 300 Hz signals, in Python.
# Read-only; writes nothing. Usage (from the repository root; Python 3 with numpy, scipy, h5py):
#     python -I M2/experiments/08_held_out/hload/check_HLOAD_tables.py
# Written 22 Dec 2026, after the run, for RESULTS.md in this folder. It is a check added after
# the run, not part of SPEC.md: it changes no number and no verdict of the run.
#
# What it does, for each of the six runs in MS02_HLOAD_results.mat (R.runs.<motion>_<load>):
#   1. Takes the saved Simscape signals (q3, d4 and their derivatives, tau3_cmd, f4_cmd, Fx, Fy),
#      keeps t >= 5 s, as run_MS02_HLOAD.m local_evaluate does.
#   2. Applies the two estimators with the model and the estimator equations of hload_predict.py
#      (an implementation independent of the MATLAB one: model(), estimate(), br()).
#   3. Compares bias, RMS and max |e| with the values the MATLAB run stored (R.runs.*.err), and
#      the bias and RMS with the SPEC predictions (R.pred, the table of hload_predict_output.txt).
#   4. Recomputes P1 (max |e_S + Fx tan q3| with true values) and P4 (spread of T over the loads).
#   5. Asks what P3 tests: the same tables on the COMMANDED motion (the reference sines, no closed
#      loop, no tracking error), with the logged loads and true-value residuals set equal to Q = J'F.
#      The difference to the run's tables is how much the closed-loop motion (tracking errors of
#      0.01 to 0.02 deg and 1 to 2 mm) moves each number.
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..'))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, 'registry', 'tools'))
import hload_predict as hp  # noqa: E402  (model, estimate, br, mism, PARAMS; no simulation on import)
import matflat  # noqa: E402

RUNS = ['E0_V', 'E0_XY', 'E0_X', 'E1_V', 'E1_XY', 'E1_X']
F = matflat.load(os.path.join(HERE, 'MS02_HLOAD_results.mat'))


def sig(run, name):
    return np.asarray(F[f'R.runs.{run}.signals.{name}'], dtype=float).ravel()


worst_vs_matlab = 0.0
worst_vs_pred = 0.0
tables = {}
for run in RUNS:
    t = sig(run, 't')
    k = t >= 5.0
    S = dict(t=t[k], q=sig(run, 'q_3')[k], qd=sig(run, 'q_3_dot')[k], qdd=sig(run, 'q_3_ddot')[k],
             d=sig(run, 'd_4')[k], dd=sig(run, 'd_4_dot')[k], ddd=sig(run, 'd_4_ddot')[k],
             u3=sig(run, 'tau3_cmd')[k], u4=sig(run, 'f4_cmd')[k], Fy=sig(run, 'Fy')[k], Fx=sig(run, 'Fx')[k])
    pred = np.asarray(F[f'R.pred.{run}'], dtype=float)
    print(f'{run}: {k.sum()} samples, t {S["t"][0]:.4f} to {S["t"][-1]:.4f} s')
    rows = []
    for i, pn in enumerate(hp.PARAMS):
        eS, eTy, eTx = hp.estimate(S, hp.mism(pn))
        got = [hp.br(eS), hp.br(eTy), hp.br(eTx)]
        stored = [np.asarray(F[f'R.runs.{run}.err.{pn}.{c}'], dtype=float).ravel() for c in ('S', 'Ty', 'Tx')]
        d_m = max(np.abs(np.array(g) - s).max() for g, s in zip(got, stored))
        six = np.array([got[0][0], got[0][1], got[1][0], got[1][1], got[2][0], got[2][1]])
        d_p = np.abs(six - pred[i]).max()
        worst_vs_matlab = max(worst_vs_matlab, d_m)
        worst_vs_pred = max(worst_vs_pred, d_p)
        rows.append(six)
        print(f'   {pn:4s} S Fy {got[0][0]:+10.4f} / {got[0][1]:9.4f} / {got[0][2]:9.4f} | '
              f'T Fy {got[1][0]:+10.4f} / {got[1][1]:9.4f} / {got[1][2]:9.4f} | '
              f'T Fx {got[2][0]:+10.4f} / {got[2][1]:9.4f} / {got[2][2]:9.4f} | '
              f'vs MATLAB {d_m:.1e} kN, vs prediction {d_p:.1e} kN')
    tables[run] = np.array(rows)
    eS0, _, _ = hp.estimate(S, hp.mism('none'))
    p1 = np.abs(eS0 + S['Fx']*np.tan(S['q'])).max()
    print(f'   P1 check: max |e_S + Fx tan q3| with true values {p1:.3e} N '
          f'(MATLAB stored {float(np.asarray(F[f"R.runs.{run}.S_identity_N"]).ravel()[0]):.3e} N)')

print('Tables on the commanded motion minus the run tables (largest |difference| over the five value sets, kN):')
for run in RUNS:
    v = lambda n: float(np.asarray(F[f'R.runs.{run}.motion.{n}']).ravel()[0])
    q3B, q3A, d4B, d4A, w = np.deg2rad(v('q3B_deg')), np.deg2rad(v('q3A_deg')), v('d4B'), v('d4A'), v('w')
    t = sig(run, 't')
    k = t >= 5.0
    t = t[k]
    q, qd, qdd = q3B + q3A*np.sin(w*t), q3A*w*np.cos(w*t), -q3A*w*w*np.sin(w*t)
    d, dd, ddd = d4B + d4A*np.sin(w*t), d4A*w*np.cos(w*t), -d4A*w*w*np.sin(w*t)
    Fy, Fx = sig(run, 'Fy')[k], sig(run, 'Fx')[k]
    s = d + 1.5
    Q3, Q4 = s*(Fy*np.cos(q) - Fx*np.sin(q)), Fx*np.cos(q) + Fy*np.sin(q)
    m3, m4 = hp.model(hp.T, q, qd, qdd, d, dd, ddd)
    C = dict(q=q, qd=qd, qdd=qdd, d=d, dd=dd, ddd=ddd, u3=m3 - Q3, u4=m4 - Q4, Fy=Fy, Fx=Fx)
    dif = []
    for i, pn in enumerate(hp.PARAMS):
        eS, eTy, eTx = hp.estimate(C, hp.mism(pn))
        six = np.array([hp.br(eS)[0], hp.br(eS)[1], hp.br(eTy)[0], hp.br(eTy)[1], hp.br(eTx)[0], hp.br(eTx)[1]])
        dif.append(np.abs(six - tables[run][i]))
    dif = np.array(dif)
    print(f'   {run}: S bias/RMS {dif[:, :2].max():.5f}  T Fy {dif[:, 2:4].max():.5f}  T Fx {dif[:, 4:].max():.5f}')

for m in ('E0', 'E1'):
    G = np.array([tables[f'{m}_{ld}'][1:, 2:].ravel() for ld in ('V', 'XY', 'X')])
    print(f'P4 check {m}: largest spread of T bias/RMS over V, XY, X {np.ptp(G, axis=0).max():.5f} kN '
          f'(MATLAB stored {float(np.asarray(F[f"R.loadfree.maxspread.{m}"]).ravel()[0]):.5f} kN)')
print(f'Largest difference from the MATLAB tables: {worst_vs_matlab:.2e} kN')
print(f'Largest difference from the SPEC predictions (bias and RMS): {worst_vs_pred:.2e} kN '
      f'(the predictions are stored to 6 decimals, so up to 5e-7 kN is rounding)')
