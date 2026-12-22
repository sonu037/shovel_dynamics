"""Audit of MS04-EIV. Reads the archive only; runs no project experiment and imports no project code.

    python -I audit_EIV.py > output_EIV.txt
A  The equations of motion, derived again from the Lagrangian with sympy, against the regressor of the spec.
B  Every number quoted in RESULTS.md section 1 and 3, read from MS04_EIV.json.
C  The bias separated from the scatter: 400 noisy records pooled into one long calibration, solved once.
D  Own Monte Carlo for all six arms at C1 to C3; the instruments come from scipy's adaptive integrator, the regressor from A.
E  DIAGNOSTICS (not pre-registered, not quotable): total joint inertia, encoder quality, filter alone, repeated instrument.
"""
import json
import sys
from pathlib import Path

import h5py
import numpy as np
import sympy as sp
from scipy import signal
from scipy.integrate import solve_ivp

ROOT = Path(__file__).resolve().parents[3]; E = ROOT / "M4/experiments/eiv_p08b"
J = json.loads((E / "results/MS04_EIV.json").read_text())["results"]; Z = np.load(E / "results/MS04_EIV_records.npz")
G, TS = 9.80665, 1 / 30
KEYS = ("Md", "c", "Izz", "fv3", "fc3", "fv4", "fc4"); TRUE = np.array([54300.0, -1.32, 287900.0, 3800.0, 340.0, 1473.0, 480.0])
CASES = dict(E0=(45, 15, 8.75, 2.0, np.pi / 10), E1=(-12, 9, 7.325, 0.275, 0.51))
bad = 0


def check(name, value, limit):
    global bad
    ok = value <= limit; bad += not ok; print(f"  {'ok  ' if ok else 'FAIL'} {name}: {value:.3g} (limit {limit:g})")


# ---------------------------------------------------------------- A
print("A. Equations of motion from the Lagrangian (point mass Md at r = d + c on the handle, inertia Izz, gravity, load Fy at d + 1.5)")
t = sp.symbols("t"); Md, c, Izz, g = sp.symbols("Md c Izz g"); q, d = sp.Function("q")(t), sp.Function("d")(t); r = d + c
x, y = r * sp.cos(q), r * sp.sin(q)
Lg = Md * (x.diff(t) ** 2 + y.diff(t) ** 2) / 2 + Izz * q.diff(t) ** 2 / 2 - Md * g * y
eq = [sp.expand(sp.simplify(Lg.diff(v.diff(t)).diff(t) - Lg.diff(v))) for v in (q, d)]
Q = sp.symbols("q0 v a d0 u b"); sub = [(q.diff(t, 2), Q[2]), (d.diff(t, 2), Q[5]), (q.diff(t), Q[1]), (d.diff(t), Q[4]), (q, Q[0]), (d, Q[3])]
th = sp.symbols("t1 t2 t3"); eq = [sp.expand(sp.simplify(e.subs(sub).subs(Izz, th[2] - Md * c ** 2)).subs(c, th[1] / Md).subs(Md, th[0])) for e in eq]
col = [[sp.simplify(e.coeff(k)) for k in th] for e in eq]
for e, k in zip(eq, col):
    assert sp.simplify(e - sum(a * b for a, b in zip(k, th))) == 0
print("  saddle:", col[0]); print("  crowd: ", col[1])
fcol = [[sp.lambdify((*Q, g), k, "numpy") for k in row] for row in col]


def rows(q, v, a, d, u, b):
    """(2, 7, N, records): both channels; friction columns v, tanh(v/eps), eps = 1e-3 as in the P08B plant."""
    S = np.broadcast_arrays(q, v, a, d, u, b); o = np.zeros_like(S[0])
    f = [[np.broadcast_to(k(*S, G), o.shape) for k in row] for row in fcol]
    return np.array([[*f[0], S[1], np.tanh(S[1] / 1e-3), o, o], [*f[1], o, o, S[4], np.tanh(S[4] / 1e-3)]])


def phys(p):
    return np.array([p[0], p[1] / p[0], p[2] - p[1] ** 2 / p[0], *p[3:]])


D = {}
with h5py.File(ROOT / "M2/experiments/08_held_out/rev2/MS02P08B_simscape_20261118_130959.mat") as f:
    for k in CASES:
        s = f[f"R/cases/{k}/S30"]; D[k] = {n: s[n][()].ravel()[:, None] for n in ("t", "q_3", "q_3_dot", "d_4", "d_4_dot", "tau3_cmd", "f4_cmd", "outF")}
KEEP = D["E0"]["t"][:, 0] >= 5 - 1e-9


def dif(x):
    y = np.gradient(x, TS, axis=0); y[2:-2] = (8 * (x[3:-1] - x[1:-3]) - (x[4:] - x[:-4])) / (12 * TS)
    return y


def lp(x, fc=1.5, order=4):
    return signal.sosfiltfilt(signal.butter(order, fc / 15, output="sos"), x, axis=-2 if x.ndim > 2 else 0)


# ---------------------------------------------------------------- B
print("\nB. Numbers printed in RESULTS.md against the JSON (rounded as printed)")
miss = n = 0


def same(printed, value, nd, what):
    global miss, n
    n += 1
    if abs(round(value, nd) - printed) > 0.5 * 10 ** -nd * 1.001:
        miss += 1; print(f"  DIFFERENT {what}: printed {printed}, archive {value:.4f}")


A5 = ("LS", "LSF", "LSP", "IV", "IVX", "IVO"); L3 = ("C1", "C2", "C3")
izz = dict(LS=((-583.09, 9.12), (-914.36, 9.79), (-967.12, 9.75)), LSF=((-3.65, 2.70), (-27.32, 8.36), (-235.81, 30.32)), LSP=((.50, 2.47), (.62, 7.40), (.96, 23.79)),
           IV=((-.56, 2.64), (-.38, 7.89), (-.32, 25.51)), IVX=((-.99, 3.15), (-.92, 9.42), (-.43, 31.16)), IVO=((-.56, 2.64), (-.38, 7.89), (-.32, 25.51)))
for a in A5:
    for lv, (m, s) in zip(L3, izz[a]):
        same(m, J[f"E0+E1/{lv}/{a}"]["Izz"]["mean"], 2, f"Izz mean {a} {lv}"); same(s, J[f"E0+E1/{lv}/{a}"]["Izz"]["sd"], 2, f"Izz sd {a} {lv}")
load = dict(LS=(4.16, 4.28, 5.55, 5.71, 6.66, 6.82, 8.75, 8.94, 7.76, 8.08, 9.92, 10.25), LSF=(.05, .10, .05, .10, .25, .38, .29, .44, 1.82, 2.30, 2.29, 2.89), LSP=(.05, .08, .05, .08, .12, .22, .12, .21, .41, .75, .39, .70),
            IV=(.05, .09, .04, .08, .13, .26, .13, .23, .45, .89, .43, .79), IVX=(.06, .16, .06, .13, .18, .46, .17, .36, .62, 1.48, .57, 1.20))
for a, v in load.items():
    i = iter(v)
    for lv in L3:
        for m in ("E0", "E1"):
            for s in ("median", "p975"):
                same(next(i), J[f"E0+E1/{lv}/{a}"][f"Fy_{m}_kN"][s], 2, f"load {a} {lv} {m} {s}")
for lv, a, b in zip(L3, (-.48, -.61, -.77), (2.69, 3.23, .37)):
    same(a, J[f"E0+E1/{lv}/LS"]["Md"]["mean"], 2, f"LS Md {lv}"); same(b, J[f"E0+E1/{lv}/LS"]["c"]["mean"], 2, f"LS c {lv}")
for a, v in dict(LSF=(-.86, -27.32, -177.38, -638.03), IV=(4.30, -.38, .24, .21), LSP=(3.13, .62, .70, .29)).items():
    for fc, w in zip(("@0.75", "", "@3", "@6"), v):
        same(w, J[f"E0+E1/C2/{a}{fc}"]["Izz"]["mean"], 2, f"cut-off {a}{fc}")
for k, w in {"E0/C2/IV": 16.73, "E1/C2/IV": 9.23}.items():
    same(w, J[k]["Izz"]["sd"], 2, k)
for k, w in {"E0/C2/LSF": -63.24, "E1/C2/LSF": -15.19, "E0+E1/V2/LSF": -27.55, "E0+E1/T2/LSF": -.59}.items():
    same(w, J[k]["Izz"]["mean"], 2, k)
for k, m, w in (("E1/C2/IV", "E0", (.18, .36)), ("E0/C2/IV", "E1", (.22, .42))):
    same(w[0], J[k][f"Fy_{m}_kN"]["median"], 2, k); same(w[1], J[k][f"Fy_{m}_kN"]["p975"], 2, k)
w5 = {(a, lv): 100 * J[f"E0+E1/{lv}/{a}"]["Izz"]["within5"] for a in A5 for lv in L3}
print(f"  {n} printed values compared, {miss} different")
print("  share of single calibrations within 5 % of Izz: " + "; ".join(f"{a} {w5[a, 'C2']:.1f} (C2) {w5[a, 'C3']:.1f} (C3)" for a in ("LSP", "IV", "IVX")))
worst = 0
for a in A5:
    for lv in L3:
        P = Z[f"E0+E1|{lv}|{a}"].astype(float); th = np.array([P[0], P[0] * P[1], P[0] * P[1] ** 2 + P[2], *P[3:]]); t0 = np.array([TRUE[0], TRUE[0] * TRUE[1], TRUE[0] * TRUE[1] ** 2 + TRUE[2], *TRUE[3:]])
        for k in CASES:
            m = D[k]; Y = rows(m["q_3"], m["q_3_dot"], dif(m["q_3_dot"]), m["d_4"], m["d_4_dot"], dif(m["d_4_dot"]))[0][:, KEEP, 0]
            x = np.sqrt(np.mean((Y.T @ (th - t0[:, None]) / ((m["d_4"] + 1.5) * np.cos(m["q_3"]))[KEEP]) ** 2, 0)) / 1e3; r = J[f"E0+E1/{lv}/{a}"][f"Fy_{k}_kN"]
            worst = max(worst, abs(np.median(x) - r["median"]), abs(np.quantile(x, .975) - r["p975"]))
check("load error of all 18 rows recomputed with the equations of A, largest difference [kN]", worst, 1e-3)
print(f"  largest |mean| of Md and c for LSP, IV, IVX at C1 to C3: {max(abs(J[f'E0+E1/{lv}/{a}'][k]['mean']) for lv in L3 for a in ('LSP', 'IV', 'IVX') for k in ('Md', 'c')):.3f} %")
bad += miss

# ---------------------------------------------------------------- own simulation of the instruments (adaptive integrator)


def closed_loop(p, case, wc=15.0, gains=TRUE):
    a = CASES[case]; qB, qA, dB, dA, w = np.deg2rad(a[0]), np.deg2rad(a[1]), *a[2:]
    J3, M = gains[2] + gains[0] * (dB + gains[1]) ** 2, gains[0]

    def acc(tt, s):
        q, v, d, u, i3, i4 = s; sn, cs = np.sin(w * tt), np.cos(w * tt); F = 1e5 * np.sin(2 * np.pi / 9 * tt)
        e3, e4 = qB + qA * sn - q, dB + dA * sn - d
        T3 = J3 * (wc ** 2 * e3 + 2 * wc * (qA * w * cs - v) + wc ** 3 / 4 * i3); T4 = M * (wc ** 2 * e4 + 2 * wc * (dA * w * cs - u) + wc ** 3 / 4 * i4)
        r = d + p[1]
        return ((T3 + F * (d + 1.5) * np.cos(q) - 2 * p[0] * r * u * v - p[0] * G * r * np.cos(q) - p[3] * v - p[4] * np.tanh(v / 1e-3)) / (p[2] + p[0] * r * r),
                (T4 + F * np.sin(q) + p[0] * r * v * v - p[0] * G * np.sin(q) - p[5] * u - p[6] * np.tanh(u / 1e-3)) / p[0], e3, e4)

    def f(tt, s):
        a3, a4, e3, e4 = acc(tt, s); return [s[1], a3, s[3], a4, e3, e4]
    s0 = [qB, qA * w, dB, dA * w, p[0] * G * (dB + p[1]) * np.cos(qB) / (J3 * wc ** 3 / 4), p[0] * G * np.sin(qB) / (M * wc ** 3 / 4)]
    tt = np.arange(1951) / 30; S = solve_ivp(f, (0, 65), s0, "DOP853", t_eval=tt, rtol=1e-9, atol=1e-11, max_step=0.02).y
    ac = np.array([acc(a, b)[:2] for a, b in zip(tt, S.T)])
    return [x[:, None] for x in (S[0], S[1], ac[:, 0], S[2], S[3], ac[:, 1])]


P_IV = TRUE * [1.05, 1, 1.10, 1, 1, 1, 1] + [0, .05, 0, 0, 0, 0, 0]; P_X = TRUE * [.80, 1, 1.50, 2, 2, 2, 2] + [0, .20, 0, 0, 0, 0, 0]
INS = {k: dict(IVO=closed_loop(TRUE, k), IV=closed_loop(P_IV, k), IVX=closed_loop(P_X, k, 3.0, P_X)) for k in CASES}
print("\n  own instrument simulation, true parameters, against the Simscape motion: " + ", ".join(f"{k} {max(np.max(np.abs(INS[k]['IVO'][i] - D[k][m])) for i, m in ((0, 'q_3'), (1, 'q_3_dot'), (3, 'd_4'), (4, 'd_4_dot'))):.1e}" for k in CASES))


def signals(k, lv, rng, n, step=(2 * np.pi / 4096 / 240, 2 * np.pi / 4096 / 109.3)):
    s = D[k]; w = lambda sd: sd * rng.standard_normal((1951, n)) if sd else 0.0
    q, d = (np.round(s[m] / e) * e if e else s[m] for m, e in zip(("q_3", "d_4"), step))
    return dict(q=q, d=d, v=s["q_3_dot"] + w(lv[0]), u=s["d_4_dot"] + w(lv[0]), t3=s["tau3_cmd"] + w(lv[1]) + (d + 1.5) * s["outF"] * np.cos(q), t4=s["f4_cmd"] + w(lv[2]) + s["outF"] * np.sin(q))


def design(m, arm, k, ins=None, fc=1.5):
    """(Y, Z, tau) of one motion, arrays (2, 7, N, n) and (2, N, n)."""
    T = np.array(np.broadcast_arrays(m["t3"], m["t4"]))
    if arm == "LS":
        Y = rows(m["q"], m["v"], dif(m["v"]), m["d"], m["u"], dif(m["u"])); return Y, Y, T
    if arm == "LSP":
        a, b = dif(lp(m["q"], fc)), dif(lp(m["d"], fc))
    else:
        a, b = lp(m["v"], fc), lp(m["u"], fc)
    Y = lp(rows(m["q"], a, dif(a), m["d"], b, dif(b)), fc); T = lp(T, fc)
    return (Y, Y, T) if arm in ("LSF", "LSP") else (Y, lp(rows(*(ins or INS)[k][arm]), fc), T)


def solve(parts):
    """Two-step weighted (IV) regression, one record at a time."""
    n = max(p[2].shape[-1] for p in parts); out = np.empty((7, n))
    for r in range(n):
        g = lambda X: X[..., min(r, X.shape[-1] - 1)]
        Y, V, T = ([np.concatenate([g(p[i])[j][..., KEEP] for p in parts], -1) for j in (0, 1)] for i in range(3)); w = [1.0, 1.0]
        for _ in range(2):
            A = sum(w[j] * V[j] @ Y[j].T for j in (0, 1)); b = sum(w[j] * V[j] @ T[j] for j in (0, 1))
            s = np.sqrt(np.abs(np.diag(A))); th = np.linalg.solve(A / s[:, None] / s, b / s) / s
            w = [1 / np.mean((T[j] - th @ Y[j]) ** 2) for j in (0, 1)]
        out[:, r] = th
    return out


err = lambda th: 100 * (phys(th) - TRUE[:, None]) / np.abs(TRUE)[:, None]
LV = dict(V2=(3e-3, 0, 0), T2=(0, 3e4, 3e3), C1=(1e-3, 1e4, 1e3), C2=(3e-3, 3e4, 3e3), C3=(1e-2, 1e5, 1e4))

# ---------------------------------------------------------------- C
print("\nC. Bias separated from scatter: the normal equations of 400 noisy records are pooled and solved ONCE, as one 800-minute calibration")
rng = np.random.default_rng(4242); far = 0
for lv in L3:
    line = f"  {lv}:"
    for arm in ("LS", "LSF", "LSP", "IV", "IVX"):
        ch = [[np.zeros((7, 7)), np.zeros(7), np.zeros((7, 7)), np.zeros(7), 0.0, 0] for _ in (0, 1)]
        for k in CASES:
            Y, V, T = design(signals(k, LV[lv], rng, 400), arm, k)
            for j in (0, 1):
                y, v, tt = (np.broadcast_to(X, X.shape[:-1] + (400,)) for X in (Y[j][:, KEEP], V[j][:, KEEP], T[j][KEEP])); m = ch[j]
                m[0] += np.einsum("anr,bnr->ab", v, y) / 400; m[1] += np.einsum("anr,nr->a", v, tt) / 400; m[2] += np.einsum("anr,bnr->ab", y, y) / 400
                m[3] += np.einsum("anr,nr->a", y, tt) / 400; m[4] += np.sum(tt * tt) / 400; m[5] += KEEP.sum()
        w = [1.0, 1.0]
        for _ in range(2):
            A = sum(w[j] * ch[j][0] for j in (0, 1)); b = sum(w[j] * ch[j][1] for j in (0, 1)); s = np.sqrt(np.abs(np.diag(A)))
            th = np.linalg.solve(A / s[:, None] / s, b / s) / s; w = [m[5] / (m[4] - 2 * th @ m[3] + th @ m[2] @ th) for m in ch]
        e = err(th[:, None])[2, 0]; se = J[f"E0+E1/{lv}/{arm}"]["Izz"]; line += f"  {arm} {e:8.2f} [{se['mean']:8.2f}]"
        far += abs(e - se["mean"]) / se["sd"] > 0.15
    print(line)
print("   in brackets: mean of the 1,000 calibrations of the locked run; all differences below 0.15 of the scatter: " + ("yes" if not far else "NO")); bad += far

# ---------------------------------------------------------------- D
print("\nD. Own Monte Carlo, 200 other records per level, E0 and E1 together: Izz mean error % (sd) [locked run]")
rng = np.random.default_rng(31337); worst = 0; TH = {}
for lv in L3:
    M = {k: signals(k, LV[lv], rng, 200) for k in CASES}
    for arm in A5:
        th = TH[lv, arm] = solve([design(M[k], arm, k) for k in CASES]); e = err(th); r = J[f"E0+E1/{lv}/{arm}"]
        for i, name in enumerate(KEYS):
            z = abs(e[i].mean() - r[name]["mean"]) / (r[name]["sd"] * np.sqrt(1 / 200 + 1 / 1000)); worst = max(worst, z)
        print(f"  {lv} {arm:<4} {e[2].mean():9.2f} ({e[2].std(ddof=1):.2f})   [{r['Izz']['mean']:9.2f} ({r['Izz']['sd']:.2f})]")
check("largest difference of two means over 126 values, in standard errors", worst, 4)

# ---------------------------------------------------------------- E
print("\nE. DIAGNOSTICS, not pre-registered, not quotable")
JT = lambda p, d: p[2] + p[0] * (d + p[1]) ** 2
print("  E1. The same calibrations as error of the TOTAL inertia about the saddle, J = Izz + Md (d + c)^2, at mid-stroke of E0 (d = 8.75 m) and E1 (7.325 m)")
print(f"      true Izz {TRUE[2]:,.0f}; true J {JT(TRUE, 8.75):,.0f} and {JT(TRUE, 7.325):,.0f} kg m2; Izz is {100*TRUE[2]/JT(TRUE, 8.75):.1f} % and {100*TRUE[2]/JT(TRUE, 7.325):.1f} % of J")
for arm in A5[:5]:
    s = f"      {arm:<4}"
    for lv in L3:
        p = Z[f"E0+E1|{lv}|{arm}"].astype(float); s += f"  {lv}" + "".join(f" {100*np.mean(JT(p, d) / JT(TRUE, d) - 1):8.2f} ({100*np.std(JT(p, d) / JT(TRUE, d), ddof=1):.2f})" for d in (8.75, 7.325))
    print(s)
neg = {lv: np.mean(Z[f"E0+E1|{lv}|LSF"][2] < 0) for lv in L3}
print("  E2. Share of calibrations with a NEGATIVE Izz (visible at once): LS " + ", ".join(f"{lv} {100*np.mean(Z[f'E0+E1|{lv}|LS'][2] < 0):.0f} %" for lv in L3) + "; LSF " + ", ".join(f"{lv} {100*v:.0f} %" for lv, v in neg.items()))
print("  E3. LSF at C2, 0.75 Hz: filter distortion alone and with noise")
for fc in (0.5, 0.75, 1.0, 1.5):
    rg = np.random.default_rng(5); c0 = err(solve([design(signals(k, (0, 0, 0), rg, 1), "LSF", k, fc=fc) for k in CASES]))[2, 0]; cp = err(solve([design(signals(k, (0, 0, 0), rg, 1), "LSP", k, fc=fc) for k in CASES]))[2, 0]
    e = err(solve([design(signals(k, LV["C2"], rg, 100), "LSF", k, fc=fc) for k in CASES]))[2]
    print(f"      {fc:4.2f} Hz: noise-free LSF {c0:+6.2f} %, LSP {cp:+6.2f} %; LSF at C2 {e.mean():+7.2f} % ({e.std(ddof=1):.2f})")
print("  E4. LSP at C2 with other encoders (joint-side step; the archive uses 6.4 urad and 14 um)")
for name, sa in (("as run: 12 bit on the motors", (2 * np.pi / 4096 / 240, 2 * np.pi / 4096 / 109.3)), ("16 bit on the joint, crowd as run", (2 * np.pi / 65536, 2 * np.pi / 4096 / 109.3)), ("14 bit on the joint, crowd as run", (2 * np.pi / 16384, 2 * np.pi / 4096 / 109.3)),
                 ("12 bit on the joint, crowd as run", (2 * np.pi / 4096, 2 * np.pi / 4096 / 109.3))):
    rg = np.random.default_rng(6); M = {k: signals(k, LV["C2"], rg, 100, sa) for k in CASES}; e = err(solve([design(M[k], "LSP", k) for k in CASES])); f = err(solve([design(M[k], "IV", k) for k in CASES]))
    print(f"      {name:<34} step {sa[0]*1e6:7.1f} urad: LSP Izz {e[2].mean():+7.2f} % ({e[2].std(ddof=1):.2f}); IV {f[2].mean():+7.2f} % ({f[2].std(ddof=1):.2f})")
print("  E5. Speed noise that the assumed motor encoder itself would give, by differencing over one 30 Hz sample (rms, step/sqrt(6)/Ts): "
      f"{2*np.pi/4096/240/np.sqrt(6)/TS*1e3:.3f} mrad/s and {2*np.pi/4096/109.3/np.sqrt(6)/TS*1e3:.3f} mm/s; the levels assume 1, 3 and 10")
print("  E6. IVX at C2, instrument simulated a second time with the fitted parameters (Janot et al. repeat until it settles), 20 records: Izz mean error % (sd)")
rg = np.random.default_rng(8); M = {k: signals(k, LV["C2"], rg, 20) for k in CASES}; first = solve([design(M[k], "IVX", k) for k in CASES]); o = err(solve([design(M[k], "IVO", k) for k in CASES]))[2]
print(f"      first {err(first)[2].mean():+.2f} ({err(first)[2].std(ddof=1):.2f}); oracle on the same records {o.mean():+.2f} ({o.std(ddof=1):.2f})")
for wc, name in ((3.0, "slow controller kept"), (15.0, "controller of the plant")):
    second = np.empty_like(first)
    for r in range(20):
        p = phys(first[:, r]); p[3:] = np.maximum(p[3:], 0); m1 = {k: {a: b[:, min(r, b.shape[1] - 1)][:, None] for a, b in M[k].items()} for k in CASES}
        I2 = {k: dict(IVX=closed_loop(p, k, wc, p)) for k in CASES}; second[:, r] = solve([design(m1[k], "IVX", k, I2) for k in CASES])[:, 0]
    e = err(second)[2]; print(f"      repeated, {name}: {e.mean():+.2f} ({e.std(ddof=1):.2f}); largest difference from the oracle {np.max(np.abs(e - o)):.2f} points")
print("  E7. IV instrument against the true motion: largest difference " + "; ".join(f"{k} {1e3*np.max(np.abs(INS[k]['IV'][0]-INS[k]['IVO'][0])[KEEP]):.4f} mrad, {1e3*np.max(np.abs(INS[k]['IV'][3]-INS[k]['IVO'][3])[KEEP]):.4f} mm" for k in CASES))
print(f"\nchecks failed: {bad}")
raise SystemExit(bool(bad))
