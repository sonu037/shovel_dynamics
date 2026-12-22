"""Recompute MS04P01 to MS04P06 and compare with the saved files. Read-only.
Cases without random numbers, and those that used numpy's generator, are compared value by value.
MATLAB's random numbers cannot be repeated here (P02, P05), so the saved value is placed in the
distribution over many independent noise records.
Run from the repository root:  python -I M4/audit/MS04_audit_2026-12-22/recompute_M4_P01_P06.py [P01 ...]
"""
import sys
from pathlib import Path
import numpy as np
from scipy import signal
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "M3/audit/MS03_audit_2026-12-22"))
import gmo_check as G

EXP = ROOT / "M4/experiments"
P = G.A_MACH
EPS = 1e-4                                    # M4 scripts; the M3 suite uses 3e-4
P0 = ((1e4, 1e10, 1e12), (1e2, 1e8, 1e10))
GEAR = (240.0, 109.27)
t = G.grid(30); N = len(t); m = G.standard_motion(t); k5 = t >= 5 - 1e-9
sd = lambda x: np.std(x, axis=0, ddof=1)      # MATLAB's std


def to_fy(t3, t4, q, d):
    a, b = (d + 1.5) * np.cos(q), np.sin(q)
    if np.ndim(t3) > 1:
        a, b = a[:, None], b[:, None]
    return (a * t3 + b * t4) / (a**2 + b**2)


def score(est, true, k=k5):
    e, y = (est - (true[:, None] if est.ndim > 1 else true))[k], true[k]
    r = G.rms(e)
    return dict(r2=1 - np.sum(e**2, 0) / np.sum((y - y.mean()) ** 2), nrmse=100 * r / np.ptp(y), rmse=r, mae=np.mean(np.abs(e), 0))


def quantise(x, gear, bits=12):
    s = 2 * np.pi / (gear * 2**bits)
    return s * np.round(x / s), s


def run_observers(q, qd, d, dd, t3, f4, sv, par=P, qn=(G.Q3_M4, G.Q4_M4), eps=EPS, mode="FOH input", gate=None, scale=(1, 1)):
    """Branch B and KF load estimates in both channels; sv = speed noise std given to the filter."""
    p, h, fc, D = G.momentum_terms(q, qd, d, dd, t3, f4, par, eps)
    D = np.asarray(D).reshape(N, -1)[:, 0]
    R = [np.maximum((D * sv[0]) ** 2, 1e-4), np.maximum(np.full(N, (par["Md"] * sv[1]) ** 2), 1e-4)]
    B = [G.linear_gmo(p[i], h[i], G.foh_gains()) for i in (0, 1)]
    K = []
    for i in (0, 1):
        u = G.mean_input(h[i] - fc[i]) if mode == "FOH input" else h[i]          # P06 feeds h with friction, new sample only
        qi = (qn[i][0] * scale[i], qn[i][1] * scale[i], qn[i][2] * scale[i])
        K.append(G.kf_gmo(p[i], u, R[i], qi, P0[i], gate=gate)[0])
    return B, K


def show(name, got, ref, keys):
    d = max(abs(float(got[a]) - float(getattr(ref, b))) / max(abs(float(getattr(ref, b))), 1e-12) for a, b in keys)
    print(f"  {name:<30}" + " ".join(f"{b}={float(got[a]):.6g}" for a, b in keys) + f"   [largest relative difference {d:.1e}]")


def P01():
    print("=== MS04P01 quantisation (no random numbers) ===")
    R = G.struct(EXP / "01_quantization/MS04P01_quantization_results.mat", "RESULTS")
    t3, f4 = G.drive(m, P, EPS)
    for case, gear in (("Case1A_JointSide", (1, 1)), ("Case1B_MotorShaft", GEAR)):
        for bits in (10, 12, 14, 16):
            q, sq = quantise(m["q"], gear[0], bits); d, sd4 = quantise(m["d"], gear[1], bits)
            v = lambda x: np.gradient(x, G.TS)
            def acc(x):
                y = np.empty(N); y[1:-1] = np.diff(x, 2) / G.TS**2; y[0], y[-1] = y[1], y[-2]; return y
            qd, dd = v(q), v(d); r = d + P["c"]
            A = (P["Izz"] + P["Md"] * r**2) * acc(q) + 2 * P["Md"] * r * dd * qd + P["Md"] * P["g"] * r * np.cos(q) + P["fv3"] * qd + P["fc3"] * np.tanh(qd / EPS)
            sv = np.array([sq, sd4]) / (np.sqrt(12) * G.TS)
            B, K = run_observers(q, qd, d, dd, t3, f4, sv, qn=(G.Q3_M3, G.Q4_M3))
            K2 = run_observers(q, qd, d, dd, t3, f4, sv)[1]
            got = dict(A=G.rms((t3 - A)[k5]), B=G.rms(B[0][k5]), C=G.rms(K[0][k5]), g=P["Md"] * P["g"] * 7.43 * np.sin(np.pi / 4) * sq / np.sqrt(12))
            show(f"{case} {bits} bit", got, getattr(R, f"{case}_{bits}bits"), [("A", "rms_brA"), ("B", "rms_brB"), ("C", "rms_brC"), ("g", "grav_err_rms")])
            if bits == 12:
                r0 = m["d"] + P["c"]
                G_true = P["Md"] * P["g"] * r0 * np.cos(m["q"]); Gq = P["Md"] * P["g"] * r * np.cos(q)
                fr = G.linear_gmo((P["Izz"] + P["Md"] * r0**2) * m["qd"], P["fc3"] * np.tanh(m["qd"] / EPS), G.foh_gains())
                print(f"      gravity error really simulated (both q3 and d4 stepped): {G.rms((Gq - G_true)[k5]):.2f} N m rms; actual rms speed error {G.rms((qd - m['qd'])[k5])*1e3:.4f} mrad/s vs value given to the filter {sv[0]*1e3:.4f}")
                clean = run_observers(m["q"], m["qd"], m["d"], m["dd"], t3, f4, sv, qn=(G.Q3_M3, G.Q4_M3))
                print(f"      exact signals, no quantisation: Branch B {G.rms(clean[0][0][k5]):.1f} N m (its own friction term), KF {G.rms(clean[1][0][k5]):.1f} N m; KF with the P02/P05 tuning {G.rms(K2[0][k5]):.1f} N m")


def noisy(alpha, t3, f4, n, rng, load_std=True):
    z = rng.standard_normal((4, N, n))
    s = [sd(x) for x in (m["qd"], m["dd"], t3, f4)]
    return (m["qd"][:, None] + alpha * s[0] * z[0], m["dd"][:, None] + alpha * s[1] * z[1],
            t3[:, None] + alpha * s[2] * z[2], f4[:, None] + alpha * s[3] * z[3], s)


def finite_diff_fy(q, d, qd, dd, t3, f4):
    c = lambda x: np.concatenate([(x[2:3] - x[0:1]), x[2:] - x[:-2], (x[-1:] - x[-3:-2])]) / (2 * G.TS)
    r = (d + P["c"])[:, None]; q_ = q[:, None]
    a = (P["Izz"] + P["Md"] * r**2) * c(qd) + 2 * P["Md"] * r * dd * qd + P["Md"] * P["g"] * r * np.cos(q_) + P["fv3"] * qd + P["fc3"] * np.tanh(qd / EPS) - t3
    b = P["Md"] * c(dd) - P["Md"] * r * qd**2 + P["Md"] * P["g"] * np.sin(q_) + P["fv4"] * dd + P["fc4"] * np.tanh(dd / EPS) - f4
    return to_fy(a, b, q, d)


def pct(v, saved):
    lo, md, hi = np.percentile(v, [2.5, 50, 97.5])
    return f"median {md:8.4f} [95 % {lo:8.4f} .. {hi:8.4f}] saved {saved:8.4f} (rank {100*np.mean(v < saved):5.1f} %)"


SINE = 100e3 * np.sin(2 * np.pi / 9 * t)
LOAD = ((m["d"] + 1.5) * SINE * np.cos(m["q"]), SINE * np.sin(m["q"]))
QM, SQ = quantise(m["q"], GEAR[0]); DM, SD = quantise(m["d"], GEAR[1])


def P02(n=1000):
    print(f"\n=== MS04P02 noise sweep: R2 of Fy over {n} noise records ===")
    R = G.struct(EXP / "02_awgn/MS04P02_awgn_results.mat", "RESULTS")
    t3, f4 = G.drive(m, P, EPS, LOAD); rng = np.random.default_rng(2)
    for a, tag in ((0, None), (.01, "Tier_1pct"), (.05, "Tier_5pct"), (.10, "Tier_10pct"), (.20, "Tier_20pct"), (.25, "Tier_25pct")):
        qd, dd, a3, a4, s = noisy(a, t3, f4, n if a else 1, rng)
        sv = [max(a * s[0], SQ / (np.sqrt(12) * G.TS)), max(a * s[1], SD / (np.sqrt(12) * G.TS))]
        B, K = run_observers(QM, qd, DM, dd, a3, a4, sv)
        X = dict(A=finite_diff_fy(QM, DM, qd, dd, a3, a4), B=to_fy(*B, QM, DM), C=to_fy(*K, QM, DM))
        for b, x in X.items():
            v = score(x, SINE)["r2"]
            print(f"  {100*a:4.0f} % Branch {b}: " + (pct(v, getattr(getattr(R, tag), 'r2_' + b)) if a else f"noise-free R2 {v[0]:.4f}"))
        if a:       # diagnostic: the same filter with the process noise of the M3 archive and MS04-IND1
            x = score(to_fy(*run_observers(QM, qd, DM, dd, a3, a4, sv, qn=(G.Q3_M3, G.Q4_M3))[1], QM, DM), SINE)
            print(f"        diagnostic, KF with M3's process noise: median R2 {np.median(x['r2']):.4f}, NRMSE {np.median(x['nrmse']):.2f} %; design target (R2 > 0.95 and NRMSE < 2.5 %) met in {100*np.mean((x['r2'] > .95) & (x['nrmse'] < 2.5)):.0f} % of records")
        if a == .10:
            C = score(X["C"], SINE); print(f"        10 % KF: NRMSE median {np.median(C['nrmse']):.2f} %; records with R2 > 0.95 and NRMSE < 2.5 %: {np.mean((C['r2'] > .95) & (C['nrmse'] < 2.5))*100:.1f} %")
            for lab, old in (("gains swapped", (G.foh_gains()[0], G.foh_gains()[2], G.foh_gains()[1])),):
                p, h, fc, D = G.momentum_terms(QM, qd, DM, dd, a3, a4, P, EPS)
                x = to_fy(*[G.linear_gmo(p[i], h[i], old) for i in (0, 1)], QM, DM); print(f"        Branch B with FOH {lab}: median R2 {np.median(score(x, SINE)['r2']):.4f}")
            print(f"        10 % means: speed noise {1e3*a*s[0]:.2f} mrad/s and {1e3*a*s[1]:.1f} mm/s, torque noise {a*s[2]/1e3:.1f} kN m = {100*a*s[2]/G.rms(t3):.2f} % of the torque rms")


def P03():
    print("\n=== MS04P03 errors in variables (numpy seed 42, same draw order) ===")
    R = G.struct(EXP / "03_eiv_bias/MS04P03_eiv_results.mat", "RESULTS")
    k = t >= 5.0; g = P["g"]
    def Y(q, qd, qdd, d, dd, ddd):
        o = np.zeros(len(q))
        a = np.c_[d**2 * qdd + 2 * d * dd * qd + g * d * np.cos(q), 2 * d * qdd + 2 * dd * qd + g * np.cos(q), qdd, qd, np.tanh(qd / EPS), o, o]
        b = np.c_[ddd - d * qd**2 + g * np.sin(q), -qd**2, o, o, o, dd, np.tanh(dd / EPS)]
        return np.vstack([a, b])
    names = ("q", "qd", "qdd", "d", "dd", "ddd")
    t3, f4 = G.drive(m, P, EPS); Z = Y(*[m[n][k] for n in names])
    b, a = signal.butter(2, 1.5 / 15)
    q, _ = quantise(m["q"], GEAR[0]); d, _ = quantise(m["d"], GEAR[1])
    def trials(n, seed):
        rng = np.random.default_rng(seed); O = []
        for _ in range(n):
            qd, dd = (signal.filtfilt(b, a, x + 3e-3 * rng.standard_normal(N)) for x in (m["qd"], m["dd"]))
            y = np.r_[(t3 + .01 * G.rms(t3) * rng.standard_normal(N))[k], (f4 + .01 * G.rms(f4) * rng.standard_normal(N))[k]]
            X = Y(q[k], qd[k], np.gradient(qd, G.TS)[k], d[k], dd[k], np.gradient(dd, G.TS)[k])
            row = []
            for th in (np.linalg.lstsq(X, y, rcond=None)[0], np.linalg.solve(Z.T @ X, Z.T @ y)):
                row += [th[0], th[1] / th[0], th[2] - th[1] ** 2 / th[0], th[3], th[4], th[5], th[6]]
            O.append(row)
        return np.array(O)
    X = trials(100, 42); true = np.array([54300, -1.32, 287900])
    for i, nm in ((0, "OLS"), (7, "IV")):
        s = getattr(R, nm); d0 = np.max(np.abs(X[:, i:i + 3] - s.phys_mc.T) / np.abs(s.phys_mc.T))
        bias = 100 * (X[:, i:i + 3].mean(0) - true) / np.abs(true); se = 100 * X[:, i:i + 3].std(0, ddof=1) / 10 / np.abs(true)
        print(f"  {nm:<4} bias Md {bias[0]:+.4f} +/- {se[0]:.4f} %, c {bias[1]:+.4f} +/- {se[1]:.4f} %, Izz {bias[2]:+.2f} +/- {se[2]:.2f} % (1 standard error); saved trials differ by at most {d0:.1e} (relative)")
    L = trials(4000, 7)
    print("  4000 new trials: " + "; ".join(f"{nm} Izz bias {100*(L[:, i+2].mean()/287900-1):+.2f} +/- {100*L[:, i+2].std()/np.sqrt(4000)/287900:.2f} %, scatter {100*L[:, i+2].std()/287900:.1f} %" for i, nm in ((0, "OLS"), (7, "IV"))))
    print(f"  IV gate |Izz bias| <= 5 % passes in {100*np.mean(np.abs(L[:, 9].reshape(40, 100).mean(1)/287900-1) <= .05):.0f} % of 40 repeats of the 100-trial experiment; one single trial is within 5 % in {100*np.mean(np.abs(L[:, 9]/287900-1) <= .05):.0f} %")
    fr = [3800, 340, 1473, 480]
    print("  friction, estimated but not reported (mean +/- scatter over 100 trials, true value): " + "; ".join(f"{nm} " + ", ".join(f"{X[:, i+3+j].mean():.0f} +/- {X[:, i+3+j].std(ddof=1):.0f} ({fr[j]})" for j in range(4)) for i, nm in ((0, "OLS"), (7, "IV"))))
    f = lambda x: signal.filtfilt(b, a, x)
    q_, d_ = q[k], d[k]
    Xs = Y(q_, f(m["qd"])[k], np.gradient(f(m["qd"]), G.TS)[k], d_, f(m["dd"])[k], np.gradient(f(m["dd"]), G.TS)[k]); y = np.r_[t3[k], f4[k]]
    th = np.linalg.solve(Z.T @ Xs, Z.T @ y); print(f"  IV without any random noise (encoder steps and filter only): Izz bias {100*((th[2]-th[1]**2/th[0])/287900-1):+.3f} %")
    print("  the instrument Z is built from q3_true ... d4dd_true, the exact motion (script lines 'Z_instrument = build_2dof_Y(q3_true...)'); no 10 % offset is applied anywhere")


def P04():
    print("\n=== MS04P04 harmonics (formulas only) ===")
    R = G.struct(EXP / "04_harmonics/MS04P04_harmonics_results.mat", "RESULTS")
    f0 = np.linspace(0, 60, 121); f6, f12 = 6 * f0, 12 * f0
    al = lambda f: np.abs(f - 30 * np.round(f / 30)); fc = 20 / (2 * np.pi)
    lp = lambda f: 1 / np.sqrt(1 + (f / fc) ** 2); bw = lambda f: 1 / np.sqrt(1 + (f / 10) ** 4)
    a6, a12 = .03 * 2.797e6 / np.sqrt(2), .015 * 2.797e6 / np.sqrt(2)
    raw = a6 * lp(al(f6)) + a12 * lp(al(f12)); fil = a6 * bw(f6) * lp(al(f6)) + a12 * bw(f12) * lp(al(f12))
    s = R.sweep
    print(f"  saved arrays: largest difference raw {np.max(np.abs(raw - s.raw_ripple_rms)):.1e}, filtered {np.max(np.abs(fil - s.filtered_ripple_rms)):.1e} N m")
    print(f"  log line 'peak ripple reduced from {raw.max()/1e3:.1f} to {fil.max()/1e3:.2f} kN m (> 98% reduction)': the peak of both is at f0 = {f0[raw.argmax()]:.0f} and {f0[fil.argmax()]:.0f} Hz, reduction {100*(1-fil.max()/raw.max()):.0f} %")
    for lo in (0.5, 2.5, 5, 10):
        j = f0 >= lo; print(f"    f0 >= {lo:4.1f} Hz: worst raw {raw[j].max()/1e3:6.2f}, worst filtered {fil[j].max()/1e3:7.3f} kN m, reduction {100*(1-fil[j].max()/raw[j].max()):.1f} %")
    j = (f0 > 0)
    print(f"  6 f0 below the 15 Hz Nyquist limit (not aliased at all, filter cannot help) for f0 <= 2.5 Hz; share of f0 > 0 folding below 3.18 Hz: {100*np.mean(al(f6[j]) <= fc):.1f} %")
    # combination of two different frequencies: rms values add in squares, not linearly
    i = np.argmin(np.abs(f0 - 11.5)); print(f"  at 11.5 Hz: linear sum of rms {raw[i]/1e3:.2f} kN m; correct root-sum-square {np.hypot(a6*lp(al(f6[i])), a12*lp(al(f12[i])))/1e3:.2f} kN m")
    tt = np.arange(0, 30, 1 / 30); print("  DC folding at 5 Hz (6 f0 = 30 Hz) gives a constant set by the phase: " + ", ".join(f"{ph:3d} deg -> {.03*2.797e6*np.mean(np.sin(2*np.pi*30*tt+np.radians(ph)))/1e3:6.1f} kN m" for ph in (0, 30, 90, 180, 270)))
    p, zz = 20 / (20 + 1j * 2 * np.pi * 9), np.exp(1j * 2 * np.pi * 9 * G.TS)
    phi, bo, bn = G.foh_gains(); H = 20 * (bn * zz + bo) / (zz - phi)
    print(f"  observer gain at the 9 Hz alias: formula used {abs(p):.4f}, exact discrete Branch B {abs(H):.4f}")


def P05(n=1000):
    print(f"\n=== MS04P05 filter ablation: 10 % noise, {n} noise records ===")
    R = G.struct(EXP / "05_ablation/MS04P05_ablation_results.mat", "RESULTS")
    t3, f4 = G.drive(m, P, EPS, LOAD); rng = np.random.default_rng(5)
    b, a = signal.butter(2, 4 / 15)
    def arms(noise, cnt):
        qd, dd, a3, a4, s = noisy(noise, t3, f4, cnt, rng)
        sv = [max(.1 * s[0], SQ / (np.sqrt(12) * G.TS)), max(.1 * s[1], SD / (np.sqrt(12) * G.TS))]
        B, K = run_observers(QM, qd, DM, dd, a3, a4, sv)
        K3 = run_observers(QM, qd, DM, dd, a3, a4, sv, qn=(G.Q3_M3, G.Q4_M3))[1]
        lo, zp = (lambda x: signal.lfilter(b, a, x, axis=0)), (lambda x: signal.filtfilt(b, a, x, axis=0))
        return {"Arm1_Raw_FiniteDiff": finite_diff_fy(QM, DM, qd, dd, a3, a4), "Arm2_Causal_Butterworth": finite_diff_fy(QM, DM, *map(lo, (qd, dd, a3, a4))),
                "Arm3_ZeroPhase_Filtfilt": finite_diff_fy(QM, DM, *map(zp, (qd, dd, a3, a4))), "Arm4_ExactFOH_GMO": to_fy(*B, QM, DM),
                "Arm5_Kalman_KF_GMO": to_fy(*K, QM, DM), "(KF with M3 tuning)": to_fy(*K3, QM, DM)}
    def lag(x):
        y = SINE[k5] - SINE[k5].mean(); x = x[k5] - x[k5].mean(0)
        c = np.array([np.sum(x[max(0, L):len(x) + min(0, L)] * y[max(0, -L):len(y) - max(0, L), None], 0) for L in range(-20, 21)])
        return (c.argmax(0) - 20) * 1000 * G.TS
    X, clean = arms(.10, n), arms(0.0, 1)
    phase = np.exp(1j * 2 * np.pi / 9 * t[k5]); kp = (t >= 5) & (t < 23 - 1e-9)   # two whole load periods
    for a_, x in X.items():
        v = score(x, SINE)["r2"]; c = clean[a_]
        F = lambda y: np.sum(y[kp] * np.exp(-1j * 2 * np.pi / 9 * t[kp])); d = -np.angle(F(c[:, 0]) / F(SINE)) / (2 * np.pi / 9) * 1000
        sv = getattr(R, a_, None)
        print(f"  {a_:<24} R2 " + (pct(v, sv.r2) if sv else f"median {np.median(v):.4f}") + f" | noise-free R2 {score(c, SINE)['r2'][0]:.4f}, delay at the load frequency {d:6.1f} ms, xcorr delay median {np.median(lag(x)):5.0f} ms" + (f" (saved -delay_ms {-sv.delay_ms:.0f})" if sv else ""))
    print(f"  KF arm beats causal Butterworth in {100*np.mean(score(X['Arm5_Kalman_KF_GMO'], SINE)['r2'] > score(X['Arm2_Causal_Butterworth'], SINE)['r2']):.1f} % of records")
    F = np.array([[1, G.TS, G.TS**2 / 2], [0, 1, G.TS], [0, 0, 1]]); C = np.array([[1., 0, 0]])
    from scipy.linalg import solve_discrete_are
    for lab, q, s in (("lead report (P05 tuning, 3 mrad/s)", G.Q3_M4, 3e-3), ("the run itself (P05 tuning, 10 % noise)", G.Q3_M4, .1 * sd(m["qd"])), ("M3 tuning, 3 mrad/s", G.Q3_M3, 3e-3)):
        D = P["Izz"] + P["Md"] * 7.43**2; Q = np.diag([q[0], (q[1] * G.TS) ** 2, (q[2] * G.TS) ** 2]); Rk = (D * s) ** 2
        S = solve_discrete_are(F.T, C.T, Q, [[Rk]]); K = S @ C.T / (S[0, 0] + Rk); A = (np.eye(3) - K @ C) @ F
        z = np.linalg.eigvals(A); sp = np.log(z) / G.TS; c = sp[np.argmax(sp.imag)]
        zz = np.exp(1j * 2 * np.pi / 9 * G.TS)
        # transfer from a true load (exact plant, h does not contain it) to the load state: measurement part only
        H = (np.linalg.solve(zz * np.eye(3) - A, K * zz))[1, 0] * (1 / 1j / (2 * np.pi / 9))
        print(f"    steady filter, {lab}: speed noise {1e3*s:.2f} mrad/s, wn {abs(c):.3f} rad/s, damping {-c.real/abs(c):.3f}, delay at 1/9 Hz {-np.angle(H)/(2*np.pi/9)*1000:.0f} ms, gain {abs(H):.3f}")


def P06(n=400):
    print("\n=== MS04P06 two machines (numpy seed 42, same draw order) ===")
    R = G.struct(EXP / "06_heldout/MS04P06_heldout_results.mat", "RESULTS")
    PB = dict(g=9.80665, Md=56500.0, c=-1.35, Izz=310000.0, fv3=4200.0, fv4=1600.0, fc3=380.0, fc4=520.0)
    step = ((t >= 10) & (t <= 14)) | ((t >= 20) & (t <= 24))
    L2, L1 = 80e3 * np.sin(2 * np.pi * t / 7) + 50e3 * step, SINE
    def sim(par, gear, Fy, gate, z):
        load = ((m["d"] + 1.5) * Fy * np.cos(m["q"]), Fy * np.sin(m["q"])); t3, f4 = G.drive(m, par, EPS, load)
        q, sq = quantise(m["q"], gear[0]); d, s4 = quantise(m["d"], gear[1]); s0 = lambda x: np.std(x, axis=0)
        qd, dd = m["qd"][:, None] + .1 * s0(m["qd"]) * z[0], m["dd"][:, None] + .1 * s0(m["dd"]) * z[1]
        a3, a4 = t3[:, None] + .1 * s0(t3) * z[2], f4[:, None] + .1 * s0(f4) * z[3]
        out = []
        D0 = par["Izz"] + par["Md"] * (d[0] + par["c"]) ** 2; sc = D0 / 3.28e6; sm = par["Md"] / 54300
        p, h, fc, D = G.momentum_terms(q, qd, d, dd, a3, a4, par, EPS); D = D[:, 0]
        for j in range(z.shape[2]):             # the script estimates the noise level from each record, so R differs per record
            sv = max(.1 * s0(qd[:, j]), sq / (np.sqrt(12) * G.TS)), max(.1 * s0(dd[:, j]), s4 / (np.sqrt(12) * G.TS))
            e = [G.kf_gmo(p[i][:, j], h[i][:, j], (D * sv[0]) ** 2 if i == 0 else np.full(N, (par["Md"] * sv[1]) ** 2),
                          (G.Q3_M4[0] * sc, G.Q3_M4[1] * sc, G.Q3_M4[2] * sc) if i == 0 else (G.Q4_M4[0] * sm, G.Q4_M4[1] * sm, G.Q4_M4[2] * sm), P0[i], gate=gate) for i in (0, 1)]
            out.append((to_fy(e[0][0], e[1][0], q, d), 100 * e[0][2][k5].mean()))
        return np.array([o[0] for o in out]).T, np.mean([o[1] for o in out])
    z42 = np.random.default_rng(42).standard_normal((4, N))[:, :, None]
    gB, gate = (312.0, 125.4), (50.0, 3.0)
    for lab, par, gear, Fy, g_, ref in (("A impact, fixed", P, GEAR, L2, None, R.Test1_MachineA_Impact.baseline), ("A impact, adaptive", P, GEAR, L2, gate, R.Test1_MachineA_Impact.adaptive),
                                        ("B impact, fixed", PB, gB, L2, None, R.Test2_MachineB_WK20.baseline), ("B impact, adaptive", PB, gB, L2, gate, R.Test2_MachineB_WK20.adaptive),
                                        ("A sine, adaptive", P, GEAR, L1, gate, R.MatchedSinusoid.MachineA), ("B sine, adaptive", PB, gB, L1, gate, R.MatchedSinusoid.MachineB),
                                        ("A sine, fixed (not reported)", P, GEAR, L1, None, None), ("B sine, fixed (not reported)", PB, gB, L1, None, None)):
        x, hit = sim(par, gear, Fy, g_, z42); s = score(x[:, 0], Fy)
        if ref is None:
            print(f"  {lab:<30} r2={s['r2']:.4f} nrmse={s['nrmse']:.2f}")
        else:
            show(lab, s, ref, [("r2", "r2"), ("nrmse", "nrmse"), ("rmse", "rmse"), ("mae", "mae")])
        if g_: print(f"      gate (saddle channel) opens on {hit:.1f} % of samples")
    zz = np.random.default_rng(11).standard_normal((4, N, n // 8)); a = {}
    for lab, par, gear, g_ in (("A fixed", P, GEAR, None), ("A adaptive", P, GEAR, gate), ("B fixed", PB, gB, None), ("B adaptive", PB, gB, gate)):
        a[lab] = score(sim(par, gear, L2, g_, zz)[0], L2)["r2"]
        print(f"  {n//8} other noise records, impact load, {lab:<10}: R2 median {np.median(a[lab]):.4f}, range {a[lab].min():.4f} .. {a[lab].max():.4f}")
    print(f"  same noise record on both machines: |R2(A) - R2(B)| fixed gain at most {np.max(np.abs(a['A fixed'] - a['B fixed'])):.1e}")
    x0 = sim(P, GEAR, L2, None, np.zeros((4, N, 1)))[0][:, 0]
    print(f"  without any noise: A fixed R2 {score(x0, L2)['r2']:.4f} (the error is mostly filter delay, not noise)")


if __name__ == "__main__":
    for name in sys.argv[1:] or ("P01", "P02", "P03", "P04", "P05", "P06"):
        globals()[name]()
