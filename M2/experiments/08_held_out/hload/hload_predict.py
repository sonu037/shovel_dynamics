# MS02-HLOAD predictions: closed-loop analytic plant of MS02P08B with a horizontal bail force.
# Read-only; writes nothing. Usage (from the repository root, Python 3 with numpy and scipy):
#     python -I M2/experiments/08_held_out/hload/hload_predict.py > hload_predict_output.txt
# Written 21 Dec 2026 for SPEC.md in this folder; its printed tables are the predictions P1 to P4.
# Calibration: with load V it reproduces the Simscape values of the P08B addendum run (19 Dec,
# RESULTS.md in ../rev2/P08B_addendum/) to all four printed decimals (SPEC.md, "Predictions").
#
# Plant: the M1 two-joint equations (same as run_MS02P08B_simscape.m local_model), with the
# generalised load of a world-frame bail force (recover_load.m:211):
#     Q3 = s (Fy cos q3 - Fx sin q3),  Q4 = Fx cos q3 + Fy sin q3,  s = d4 + 1.5.
# Controller: the P08B PID per joint (run_MS02P08B_simscape.m local_simulate), truth values.
# Plant revolute damping is the model's rounded 66.322512 N m/(deg/s) (P08B G0 allows 1e-4).
# Estimators on the 300 Hz samples of t in [5, 65] s (18,001 samples):
#   S  saddle only (P08B):  Fy_S = (tau3_model - tau3_cmd) / (s cos q3)
#   T  two channels:        R3 = tau3_model - tau3_cmd, R4 = f4_model - f4_cmd,
#                           Fy_T = cos q3 R3/s + sin q3 R4,  Fx_T = -sin q3 R3/s + cos q3 R4
# Parameter cases: none, Md +5 %, Izz +10 %, c +0.05 m, all (MS02P08B_SPEC.md).
import numpy as np
from scipy.integrate import solve_ivp

g = 9.80665
T = dict(Md=54300.0, c=-1.32, Izz=287900.0, fv3=3800.0, fc3=340.0, fv4=1473.0, fc4=480.0, eps=1e-3)
FV3_PLANT = 66.322512 * 180 / np.pi
CASES = {'E0': (45, 15, 8.75, 2.0, np.pi/10), 'E1': (-12, 9, 7.325, 0.275, 0.51)}
F0 = 100e3
LOADS = {  # name: (Fy amplitude, Fy omega, Fx amplitude, Fx omega, Fx phase)
    'V':  (F0, 2*np.pi/9, 0.0, np.pi/9, 0.0),          # MS02P08B
    'XY': (F0, 2*np.pi/9, F0,  np.pi/9, np.pi/2),      # Fx shape of MS02P02 rev3 case E4
    'X':  (0.0, 2*np.pi/9, F0, np.pi/9, 0.0),          # Fx shape of MS02P02 rev3 case E1
}
def mism(which):
    P = dict(T)
    if which in ('Md', 'all'):  P['Md'] *= 1.05
    if which in ('Izz', 'all'): P['Izz'] *= 1.10
    if which in ('c', 'all'):   P['c'] += 0.05
    return P
PARAMS = ['none', 'Md', 'Izz', 'c', 'all']

def model(P, q, qd, qdd, d, dd, ddd):
    r = d + P['c']
    t3 = (P['Izz'] + P['Md']*r**2)*qdd + 2*P['Md']*r*dd*qd + P['Md']*g*r*np.cos(q) + P['fv3']*qd + P['fc3']*np.tanh(qd/P['eps'])
    f4 = P['Md']*ddd - P['Md']*r*qd**2 + P['Md']*g*np.sin(q) + P['fv4']*dd + P['fc4']*np.tanh(dd/P['eps'])
    return t3, f4

def forces(t, L):
    Ay, wy, Ax, wx, px = L
    return Ay*np.sin(wy*t), Ax*np.sin(wx*t + px)

def simulate(case, L, Tend=65.0, trim=5.0, rtol=1e-10, atol=1e-10):
    q3B_deg, q3A_deg, d4B, d4A, w = CASES[case]
    q3B, q3A = np.deg2rad(q3B_deg), np.deg2rad(q3A_deg)
    wc = 15.0
    J3 = T['Izz'] + T['Md']*(d4B + T['c'])**2
    Kp3, Kd3 = J3*wc**2, 2*J3*wc; Ki3 = Kp3*wc/4
    Kp4, Kd4 = T['Md']*wc**2, 2*T['Md']*wc; Ki4 = Kp4*wc/4
    I30 = T['Md']*g*(d4B + T['c'])*np.cos(q3B)/Ki3
    I40 = T['Md']*g*np.sin(q3B)/Ki4
    def ctrl(t, q, qd, d, dd, i3, i4):
        e3 = q3B + q3A*np.sin(w*t) - q; ed3 = q3A*w*np.cos(w*t) - qd
        e4 = d4B + d4A*np.sin(w*t) - d; ed4 = d4A*w*np.cos(w*t) - dd
        return Kp3*e3 + Ki3*i3 + Kd3*ed3, Kp4*e4 + Ki4*i4 + Kd4*ed4, e3, e4
    def acc(t, q, qd, d, dd, u3, u4):
        r = d + T['c']; s = d + 1.5
        Fy, Fx = forces(t, L)
        Q3 = s*(Fy*np.cos(q) - Fx*np.sin(q)); Q4 = Fx*np.cos(q) + Fy*np.sin(q)
        M = T['Izz'] + T['Md']*r**2
        qdd = (u3 + Q3 - (2*T['Md']*r*dd*qd + T['Md']*g*r*np.cos(q) + FV3_PLANT*qd + T['fc3']*np.tanh(qd/T['eps'])))/M
        ddd = (u4 + Q4 - (-T['Md']*r*qd**2 + T['Md']*g*np.sin(q) + T['fv4']*dd + T['fc4']*np.tanh(dd/T['eps'])))/T['Md']
        return qdd, ddd
    def f(t, x):
        q, qd, d, dd, i3, i4 = x
        u3, u4, e3, e4 = ctrl(t, q, qd, d, dd, i3, i4)
        qdd, ddd = acc(t, q, qd, d, dd, u3, u4)
        return [qd, qdd, dd, ddd, e3, e4]
    x0 = [q3B, q3A*w, d4B, d4A*w, I30, I40]
    te = np.round(np.arange(0, round(Tend*300) + 1)/300, 12)
    sol = solve_ivp(f, (0, Tend), x0, method='Radau', t_eval=te, rtol=rtol, atol=atol, max_step=2e-3)
    assert sol.success, sol.message
    t = sol.t; q, qd, d, dd, i3, i4 = sol.y
    u3, u4, _, _ = ctrl(t, q, qd, d, dd, i3, i4)
    qdd, ddd = acc(t, q, qd, d, dd, u3, u4)
    k = t >= trim - 1e-9
    S = dict(t=t[k], q=q[k], qd=qd[k], qdd=qdd[k], d=d[k], dd=dd[k], ddd=ddd[k], u3=u3[k], u4=u4[k])
    S['Fy'], S['Fx'] = forces(S['t'], L)
    S['ref_q'] = q3B + q3A*np.sin(w*S['t']); S['ref_d'] = d4B + d4A*np.sin(w*S['t'])
    return S

def estimate(S, P):
    q, d = S['q'], S['d']; s = d + 1.5
    m3, m4 = model(P, q, S['qd'], S['qdd'], d, S['dd'], S['ddd'])
    R3, R4 = m3 - S['u3'], m4 - S['u4']
    FyS = R3/(s*np.cos(q))
    FyT = np.cos(q)*R3/s + np.sin(q)*R4
    FxT = -np.sin(q)*R3/s + np.cos(q)*R4
    return FyS - S['Fy'], FyT - S['Fy'], FxT - S['Fx']

def br(e):  # bias, RMS, max |e| in kN
    return e.mean()/1e3, np.sqrt((e**2).mean())/1e3, np.abs(e).max()/1e3

if __name__ == '__main__':
    import sys
    out = {}
    for case in CASES:
        for ln in LOADS:
            S = simulate(case, LOADS[ln])
            qm = np.rad2deg(S['q'])
            trk3 = np.rad2deg(np.abs(S['q'] - S['ref_q']).max()); trk4 = np.abs(S['d'] - S['ref_d']).max()
            print(f"{case} {ln:2s} n {S['t'].size} | q3 mid {(qm.max()+qm.min())/2:+.3f} half {(qm.max()-qm.min())/2:.3f} deg"
                  f" | d4 mid {(S['d'].max()+S['d'].min())/2:.4f} half {(S['d'].max()-S['d'].min())/2:.4f} m"
                  f" | max track err {trk3:.4f} deg {trk4*1e3:.3f} mm | peak |Fy| {np.abs(S['Fy']).max()/1e3:.2f} |Fx| {np.abs(S['Fx']).max()/1e3:.2f} kN")
            for pn in PARAMS:
                eS, eTy, eTx = estimate(S, mism(pn))
                out[(case, ln, pn)] = (br(eS), br(eTy), br(eTx))
                print(f"   {pn:4s} S Fy {br(eS)[0]:+9.4f} / {br(eS)[1]:8.4f} / max {br(eS)[2]:8.4f} | "
                      f"T Fy {br(eTy)[0]:+9.4f} / {br(eTy)[1]:8.4f} / max {br(eTy)[2]:8.4f} | "
                      f"T Fx {br(eTx)[0]:+9.4f} / {br(eTx)[1]:8.4f} / max {br(eTx)[2]:8.4f}")
            if ln != 'V':
                eS, _, _ = estimate(S, T)
                pred = -S['Fx']*np.tan(S['q'])
                print(f"   check: S error with true values minus (-Fx tan q3): max {np.abs(eS - pred).max():.3e} N")
    print('\n% MATLAB literal for run_MS02_HLOAD.m local_predictions (rows none, Md, Izz, c, all;')
    print('% columns S bias, S RMS, T Fy bias, T Fy RMS, T Fx bias, T Fx RMS, kN)')
    for case in CASES:
        for ln in LOADS:
            rows = []
            for pn in PARAMS:
                (sb, sr, _), (yb, yr, _), (xb, xr, _) = out[(case, ln, pn)]
                v = [sb, sr, yb, yr, xb, xr]
                v = [0.0 if abs(a) < 5e-7 else a for a in v]
                rows.append(' '.join(f'{a:.6f}' for a in v))
            print(f"    PRED.{case}_{ln} = [" + '; ...\n        '.join(rows) + '];')
    sys.stdout.flush()
