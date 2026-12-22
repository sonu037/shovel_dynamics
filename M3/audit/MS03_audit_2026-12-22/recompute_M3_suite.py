"""Recompute the M3 archive suite (5 cases) and compare with the saved file. Read-only.
Run from the repository root:  python -I M3/audit/MS03_audit_2026-12-22/recompute_M3_suite.py
"""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import gmo_check as G

ROOT = Path(__file__).resolve().parents[3]
ARCH = ROOT / "M3/06_RESULTS_MAT/M3_discrete_30Hz_verification.mat"
P, EPS = G.A_MACH, 3e-4
t = G.grid(30)
m = G.standard_motion(t)
Fy = 100e3 * np.sin(2 * np.pi / 9 * t)
zero, one = np.zeros_like(t), np.ones_like(t)
sine = ((m["d"] + 1.5) * Fy * np.cos(m["q"]), Fy * np.sin(m["q"]))
CASES = {"ZERO_LOAD": (zero, zero), "CONST_REV": (220e3 * one, 42e3 * one), "CONST_UNI": (220e3 * one, 42e3 * one),
         "SIN_100kN": sine, "NOISY_RESOLVER": sine}
worst_sig = worst_num = 0.0
print("file MD5", G.md5(ARCH))
print(f"{'case':<15}{'ch':<4}{'A rmse':>12}{'B rmse':>12}{'KF rmse':>12} |{'Fric%':>7}{'Lag%':>7}{'Raw%':>7}{'Comp%':>7}{'KFcomp%':>8} | A exact-FOH: Fric%")
for name, load in CASES.items():
    ref = G.struct(ARCH, "M3_DISC", "cases", "M3_DISC_" + name)
    qd, dd = m["qd"], m["dd"]
    if name == "NOISY_RESOLVER":
        n1, n2 = G.park_miller(len(t), 202603)
        qd, dd = qd + 0.003 * n1, dd + 0.003 * n2
    t3, f4 = G.drive(m, P, EPS, load)
    p, h, fc, D = G.momentum_terms(m["q"], qd, m["d"], dd, t3, f4, P, EPS)
    mask = (t >= 15.5 - 1e-9) & (t <= 24.5 + 1e-9) if name == "CONST_UNI" else t >= 5 - 1e-9
    for ch, (R, q, P0, f) in enumerate([((D * 0.003) ** 2, G.Q3_M3, (1e4, 1e10, 1e12), P["fc3"]),
                                        (np.full(len(t), (P["Md"] * 0.003) ** 2), G.Q4_M3, (1e2, 1e8, 1e10), P["fc4"])]):
        hA = h[ch] - fc[ch]
        A = G.linear_gmo(p[ch], hA, G.rk4_gains())
        Ax = G.linear_gmo(p[ch], hA, G.foh_gains())
        B = G.linear_gmo(p[ch], h[ch], G.foh_gains())
        K, s, _ = G.kf_gmo(p[ch], G.mean_input(hA), R, q, P0)
        lagged = G.lfilter([G.foh_gains()[2] * G.KO, G.foh_gains()[1] * G.KO], [1, -G.foh_gains()[0]], load[ch],
                           zi=[load[ch][0] * (1 - G.foh_gains()[2] * G.KO)])[0]
        for x, y in ((A, ref.tau_hat_A[ch]), (B, ref.tau_hat_B[ch]), (K, ref.tau_hat_KF[ch]), (s, ref.sigma_kf[ch])):
            worst_sig = max(worst_sig, np.max(np.abs(x - y)) / max(np.max(np.abs(y)), 1.0))
        cov = lambda e, b: 100 * np.mean(np.abs(e[mask]) <= (b[mask] if np.ndim(b) else b) + 1e-6)
        T = load[ch]
        got = [G.rms((A - T)[mask]), G.rms((B - T)[mask]), G.rms((K - T)[mask]), cov(A - B, f), cov(B - lagged, f),
               cov(B - T, f), cov(B - T, f + 2 * s), cov(K - T, 2 * s)]
        tag, u = ("q3", "Nm") if ch == 0 else ("d4", "N")
        c = ref.coverage
        exp = [getattr(ref.branch_A, f"rmse_{tag}_{u}"), getattr(ref.branch_B, f"rmse_{tag}_{u}"), getattr(ref.kf_gmo, f"rmse_{tag}_{u}")] \
            + [getattr(c, f"{k}Pct_{tag}") for k in ("CovFric", "CovLag", "CovRaw", "CovComp", "CovKFComp")]
        worst_num = max(worst_num, max(abs(a - b) / max(abs(b), 1.0) for a, b in zip(got, exp)))
        print(f"{name:<15}{tag:<4}" + "".join(f"{x:12.3f}" for x in got[:3]) + " |" + "".join(f"{x:7.2f}" for x in got[3:7])
              + f"{got[7]:8.2f} | {cov(Ax - B, f):6.2f}   max|A-B| {np.max(np.abs(A - B)[mask]):.6f}, exact {np.max(np.abs(Ax - B)[mask]):.6f}")
print(f"\nlargest difference from the saved signals (relative to peak): {worst_sig:.2e}")
print(f"largest difference from the 80 saved scalars:                  {worst_num:.2e}")

print("\n--- statements in the READMEs and claims.md ---")
r = np.array([6.75, 10.75]) + P["c"]
D = P["Izz"] + P["Md"] * r**2
print(f"inertia D11 over the suite's stroke 6.75-10.75 m: {D[0]:.4g} to {D[1]:.4g} kg m^2, ratio {D[1]/D[0]:.2f} (README: 4.75)")
hB = [G.drive(m, P, EPS)[0]]
p, h, fc, Dk = G.momentum_terms(m["q"], m["qd"], m["d"], m["dd"], *G.drive(m, P, EPS, sine), P, EPS)
k = t >= 5
foh = G.linear_gmo(p[0], h[0], G.foh_gains())
phi = G.foh_gains()[0]
b = (1 - phi) / G.KO
for lab, g in {"ZOH, old sample": (phi, b, 0.0), "ZOH, new sample": (phi, 0.0, b), "forward Euler": (1 - G.KO * G.TS, G.TS, 0.0),
               "FOH gains swapped (code before fc749e2 order)": (phi, G.foh_gains()[2], G.foh_gains()[1])}.items():
    x = G.linear_gmo(p[0], h[0], g)
    print(f"  {lab:<46} rmse to true load {G.rms((x - sine[0])[k]):10.1f} N m, to FOH {G.rms((x - foh)[k]):10.1f} N m, peak to FOH {np.max(np.abs(x - foh)[k]):10.1f}")
A0 = G.linear_gmo(p[0], h[0] - fc[0], G.rk4_gains()); A1 = G.linear_gmo(p[0], h[0] - fc[0], G.foh_gains())
print(f"  RK4 (67 sub-steps) minus exact FOH, same input: peak {np.max(np.abs(A0 - A1)[k]):.4f} N m")
