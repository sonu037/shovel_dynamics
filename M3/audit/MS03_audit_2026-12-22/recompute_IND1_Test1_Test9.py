"""Recompute MS03-IND1, Test1 and Test9 and compare with the saved files. Read-only.
Run from the repository root:  python -I M3/audit/MS03_audit_2026-12-22/recompute_IND1_Test1_Test9.py
"""
import sys
from pathlib import Path
import h5py
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import gmo_check as G

ROOT = Path(__file__).resolve().parents[3]
DATA = ROOT / "M2/experiments/08_held_out/rev2/MS02P08B_simscape_20261118_130959.mat"
P, EPS = G.A_MACH, 3e-4
WRONG = dict(P, Md=57015.0, Izz=316690.0, c=-1.27)
BAIL, TOOTH = 1.5, 2.0 - 2.82
P0 = ((1e4, 1e10, 1e12), (1e2, 1e8, 1e10))


def s30(case):
    with h5py.File(DATA) as f:
        g = f[f"R/cases/{case}/S30"]
        return {k: g[k][()].ravel() for k in ("t", "q_3", "q_3_dot", "d_4", "d_4_dot", "tau3_cmd", "f4_cmd", "outF")}


def observe(q, qd, d, dd, t3, f4, par, qn=(G.Q3_M3, G.Q4_M3)):
    """Branch B and KF-GMO, both channels; noise records may sit on axis 1."""
    p, h, fc, D = G.momentum_terms(q, qd, d, dd, t3, f4, par, EPS)
    D = np.asarray(D).reshape(len(q), -1)[:, 0]
    R = ((D * 0.003) ** 2, np.full(len(q), (par["Md"] * 0.003) ** 2))
    B = [G.linear_gmo(p[i], h[i], G.foh_gains()) for i in (0, 1)]
    K = [G.kf_gmo(p[i], G.mean_input(h[i] - fc[i]), R[i], qn[i], P0[i])[0] for i in (0, 1)]
    return B, K


def ind1():
    print("=== MS03-IND1 ===  data MD5", G.md5(DATA))
    ref = h5py.File(ROOT / "M3/experiments/ind1_p08b/MS03_IND1_20261118_160926.mat")["R/results"]
    big = 0.0
    for case in ("E0", "E1"):
        s = s30(case); k = s["t"] >= 5 - 1e-9
        arm = (s["d_4"] + BAIL) * np.cos(s["q_3"]); Fy, Q4 = s["outF"], s["outF"] * np.sin(s["q_3"])
        phi, bo, bn = G.foh_gains()
        x = arm * Fy
        Fyf = G.lfilter([bn * G.KO, bo * G.KO], [1, -phi], x, zi=[x[0] * (1 - bn * G.KO)])[0] / arm
        for name, par in (("control", P), ("mismatch", WRONG)):
            B, K = observe(s["q_3"], s["q_3_dot"], s["d_4"], s["d_4_dot"], s["tau3_cmd"], s["f4_cmd"], par)
            b, f = B[0] / arm, K[0] / arm
            got = dict(B_bias_kN=np.mean((b - Fy)[k]), B_rms_kN=G.rms((b - Fy)[k]), B_rmsLag_kN=G.rms((b - Fyf)[k]),
                       KF_bias_kN=np.mean((f - Fy)[k]), KF_rms_kN=G.rms((f - Fy)[k]),
                       B_crowd_rms_kN=G.rms((B[1] - Q4)[k]), KF_crowd_rms_kN=G.rms((K[1] - Q4)[k]))
            r = ref[f"{case}/{name}"]
            sig = max(np.max(np.abs(b - r["FyB"][()].ravel())), np.max(np.abs(f - r["FyK"][()].ravel())))
            num = max(abs(v / 1e3 - r[n][0, 0]) for n, v in got.items())
            big = max(big, num)
            print(f"  {case} {name:<9}" + " ".join(f"{v/1e3:8.3f}" for v in got.values()) + f"   | saved signals differ by at most {sig:.1e} N, scalars {num:.1e} kN")
    print(f"  largest scalar difference {big:.1e} kN")
    for case in ("E0", "E1"):                # gain and delay of the saved estimates at the load frequency
        s = s30(case); w = 2 * np.pi / 9; k = (s["t"] >= 5) & (s["t"] < 59 - 1e-9)          # six whole periods
        F = lambda y: np.sum(y[k] * np.exp(-1j * w * s["t"][k]))
        for lab, n in (("Branch B", "FyB"), ("KF-GMO", "FyK")):
            H = F(ref[f"{case}/control/{n}"][()].ravel()) / F(s["outF"])
            print(f"  {case} {lab:<9} at 1/9 Hz: gain {abs(H):.4f}, delay {-np.angle(H) / w * 1000:6.1f} ms")


def diff4(x):
    y = np.empty_like(x)
    y[2:-2] = (-x[4:] + 8 * x[3:-1] - 8 * x[1:-3] + x[:-4]) / (12 * G.TS)
    y[:2], y[-2:] = np.gradient(x[:4], G.TS)[:2], np.gradient(x[-4:], G.TS)[2:]
    return y


def test1(seeds=400):
    print("\n=== Test1 payload ===")
    ref = h5py.File(ROOT / "M3/06_RESULTS_MAT/Test1_payload_results.mat")["RESULTS/results"]
    step = 2 * np.pi / 4096 / np.array([240, 109.3])
    rng = np.random.default_rng(1)
    exact, outside, total, allerr = 0.0, 0, 0, []
    for case in ("E0", "E1"):
        s = s30(case); q, qd, d, dd = s["q_3"], s["q_3_dot"], s["d_4"], s["d_4_dot"]
        k = s["t"] >= 5; g = P["g"]; r = d + TOOTH
        qdd, ddd = diff4(qd), diff4(dd)
        t0 = s["tau3_cmd"] + (d + BAIL) * s["outF"] * np.cos(q); f0 = s["f4_cmd"] + s["outF"] * np.sin(q)

        def masses(B, K, arm=r):
            a, c, sn = (v[k].reshape((-1,) + (1,) * (B[0].ndim - 1)) for v in (arm, np.cos(q), np.sin(q)))
            pit = lambda x: np.mean(x[0][k] / (g * a * c), axis=0)
            mul = lambda x: np.mean((x[0][k] / a * c + x[1][k] * sn) / g, axis=0)
            return dict(B_pitch=pit(B), KF_pitch=pit(K), B_multi=mul(B), KF_multi=mul(K))

        for mp in (0, 5000, 10000, 15000):
            t3 = t0 - mp * (r**2 * qdd + 2 * r * dd * qd + g * r * np.cos(q))
            f4 = f0 - mp * (ddd - r * qd**2 + g * np.sin(q))
            qe, de = step[0] * np.round(q / step[0]), step[1] * np.round(d / step[1])
            bd = lambda x: np.diff(x, prepend=2 * x[0] - x[1]) / G.TS
            for cond in ("N0", "N1", "N2", "N4", "N5_all"):
                n = 1 if cond in ("N0", "N4") else seeds
                z = rng.standard_normal((4, len(q), n)) if n > 1 else np.zeros((4, len(q), 1))
                enc = cond in ("N4", "N5_all")
                qm, dm = (qe, de) if enc else (q, d)
                qdm, ddm = ((bd(qe), bd(de)) if enc else (qd, dd))
                v = 0.003 if cond in ("N1", "N5_all") else 0
                w = 0.01 if cond in ("N2", "N5_all") else 0
                B, K = observe(qm, qdm[:, None] + v * z[0], dm, ddm[:, None] + v * z[1],
                               t3[:, None] + w * G.rms(t3) * z[2], f4[:, None] + w * G.rms(f4) * z[3], P)
                M = masses(B, K)
                for name, val in M.items():
                    a, b = name.split("_")
                    saved = ref[f"{case}/P{mp//1000}/{cond}/err_{a}_{b}_kg"][0, 0]
                    e = val - mp
                    if n == 1:
                        exact = max(exact, abs(e[0] - saved))
                    else:
                        lo, hi = np.percentile(e, [0.5, 99.5]); total += 1
                        outside += not (lo <= saved <= hi)
                        allerr.append(np.max(np.abs(e)))
        # what the test does not vary: parameters and the tooth position
        t3 = t0 - 10000 * (r**2 * qdd + 2 * r * dd * qd + g * r * np.cos(q)); f4 = f0 - 10000 * (ddd - r * qd**2 + g * np.sin(q))
        out = []
        for par in (P, dict(P, Md=P["Md"] * 1.05), dict(P, c=-1.27), WRONG):
            B, K = observe(q, qd, d, dd, t3, f4, par)
            out.append(masses(B, K)["B_pitch"] - 10000)
        print(f"  {case}: 10 t payload, noise-free, Branch B pitch error [kg]: true values {out[0]:.1f}; Md +5 % {out[1]:.0f}; c +0.05 m {out[2]:.0f}; MS02P08B wrong set {out[3]:.0f}")
        rows = []
        for off in (0.5, 1.5, 2.0):          # the load really acts at d4+off, the estimator still divides by d4-0.82
            rr = d + off
            t3x = t0 - 10000 * (rr**2 * qdd + 2 * rr * dd * qd + g * rr * np.cos(q)); f4x = f0 - 10000 * (ddd - rr * qd**2 + g * np.sin(q))
            B, K = observe(q, qd, d, dd, t3x, f4x, P)
            rows.append(f"d4+{off}: {masses(B, K)['B_pitch'] - 10000:+.0f}")
        print(f"      same, if the load really acts at another station: " + "; ".join(rows) + " kg")
    print(f"  N0 and N4 (no random numbers): largest difference from the saved errors {exact:.1e} kg (64 values)")
    print(f"  N1, N2, N5: {total - outside} of {total} saved errors lie inside the 99 % range of {seeds} independent noise records; largest error in any record {max(allerr):.1f} kg")


def test9():
    print("\n=== Test9 ===")
    ref = G.struct(ROOT / "M3/06_RESULTS_MAT/Test9_coulomb_smoothing_mismatch_results.mat", "RESULTS")
    v = np.linspace(-3e-3, 3e-3, 2000)
    peak = np.max(np.abs(340 * (np.tanh(v / 1e-3) - np.tanh(v / 3e-4))))
    t = G.grid(15); q, qd, qdd = np.radians(45) - 0.02 * np.cos(t), 0.02 * np.sin(t), 0.02 * np.cos(t)
    r = 6.0 - 1.32; D = np.full(len(t), P["Izz"] + P["Md"] * r**2)
    t3 = D * qdd + P["Md"] * P["g"] * r * np.cos(q) + P["fv3"] * qd + 340 * np.tanh(qd / 1e-3)
    h = t3 - P["Md"] * P["g"] * r * np.cos(q) - P["fv3"] * qd
    p, k = D * qd, t >= 2
    hA = lambda e: h - 340 * np.tanh(qd / e)
    A = G.linear_gmo(p, hA(3e-4), G.foh_gains()); B = G.linear_gmo(p, h, G.foh_gains())
    A0 = G.linear_gmo(p, hA(1e-3), G.foh_gains())
    kf = lambda e, qn: G.kf_gmo(p, G.mean_input(hA(e)), (D * 0.003) ** 2, qn, P0[0])[0]
    pk = lambda x: np.max(np.abs(x[k]))
    K = kf(3e-4, G.Q3_M4)
    # the script starts Branch A with a zero old sample of h only at k=0, so its first output equals ours
    print(f"  peak friction difference {peak:.4f} (saved {ref.peak_coulomb_mismatch:.4f}); Branch A peak {pk(A):.4f} (saved {ref.BranchA.peak_leakage:.4f}); KF peak {pk(K):.4f} (saved {ref.KF_GMO.peak_filtered:.4f})")
    cyc = (t >= 5) & (t <= 5 + 4 * np.pi)
    bias = abs(np.mean(A[cyc] / (P["g"] * (6 - 0.82) * np.cos(q[cyc])))) / 1000
    print(f"  payload bias {bias:.6f} t (saved {ref.payload_mass.bias_tonnes:.6f})")
    print(f"  Branch A with the SAME friction law as the plant still peaks at {pk(A0):.2f} N m (sampling), so the mismatch part is {pk(A - A0):.2f} N m")
    print(f"  Branch B: load error with zero load: peak {pk(B):.2f} N m, rms {G.rms(B[k]):.2f} N m (all of the Coulomb friction)")
    K3, K3s = kf(3e-4, G.Q3_M3), kf(1e-3, G.Q3_M3)
    print(f"  KF peak with M3's own process noise: {pk(K3):.2f} N m -> attenuation vs {peak:.1f}: {100*(1-pk(K3)/peak):.1f} %; vs Branch A's peak: {100*(1-pk(K3)/pk(A)):.1f} %  (saved run vs Branch A: {100*(1-pk(K)/pk(A)):.1f} %)")
    print(f"  KF, matched friction: Test9 tuning {pk(kf(1e-3, G.Q3_M4)):.2f}, M3 tuning {pk(K3s):.2f} N m")
    print(f"  samples with |speed| < 1e-3 rad/s inside the window: {np.sum(np.abs(qd[k]) < 1e-3)} of {k.sum()}")


if __name__ == "__main__":
    ind1(); test1(); test9()
