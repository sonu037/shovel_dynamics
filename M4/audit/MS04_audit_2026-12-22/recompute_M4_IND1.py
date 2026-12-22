"""Recompute MS04-IND1 (all three saved files) and the tuning check for MS04P06. Read-only.
Run from the repository root:  python -I M4/audit/MS04_audit_2026-12-22/recompute_M4_IND1.py
"""
import sys
from pathlib import Path
import h5py
import numpy as np
ROOT = Path(__file__).resolve().parents[3]
sys.path[:0] = [str(ROOT / "M3/audit/MS03_audit_2026-12-22"), str(Path(__file__).resolve().parent)]
import gmo_check as G
import recompute_IND1_Test1_Test9 as M3
import recompute_M4_P01_P06 as M4

DIR = ROOT / "M4/experiments/ind1_p08b_noise"
GEAR = (240.0, 109.3)


def ind1(n=1000):
    files = sorted(DIR.glob("*.mat")); H = [h5py.File(f)["R/results"] for f in files]
    print("=== MS04-IND1 ===  files", ", ".join(f.name for f in files))
    same = max(np.max(np.abs(H[0][f"{e}/{c}/{x}"][()] - h[f"{e}/{c}/{x}"][()])) for h in H[1:] for e in ("E0", "E1") for c in ("N0", "N1", "N2", "N3", "N4", "N5") for x in ("FyB", "FyK"))
    print(f"  the three files hold the same estimates: largest difference {same} N")
    rng = np.random.default_rng(3)
    for e in ("E0", "E1"):
        s = M3.s30(e); q, qd, d, dd, a, f = (s[x] for x in ("q_3", "q_3_dot", "d_4", "d_4_dot", "tau3_cmd", "f4_cmd"))
        k = s["t"] >= 5 - 1e-9; base = None
        for c in ("N0", "N1", "N2", "N3", "N4", "N5"):
            m = 1 if c in ("N0", "N3", "N4") else n
            z = rng.standard_normal((4, len(q), m)); z *= m > 1
            qm, dm, qv, dv, tm, fm = q, d, qd[:, None], dd[:, None], a[:, None], f[:, None]
            if c == "N1":
                qv, dv = qv + 3e-3 * z[0], dv + 3e-3 * z[1]
            if c in ("N3", "N4", "N5"):
                st = 2 * np.pi / 4096 / (np.ones(2) if c == "N3" else np.array(GEAR))
                qm, dm = st[0] * np.round(q / st[0]), st[1] * np.round(d / st[1])
                bd = lambda x: (np.diff(x, prepend=2 * x[0] - x[1]) / G.TS)[:, None]
                qv, dv = bd(qm), bd(dm)
            if c in ("N2", "N5"):
                tm, fm = tm + .01 * G.rms(a) * z[2], fm + .01 * G.rms(f) * z[3]
            B, K = M3.observe(qm, qv, dm, dv, tm, fm, G.A_MACH)
            arm = ((dm + 1.5) * np.cos(qm))[:, None]; b, kf = B[0] / arm, K[0] / arm
            if base is None:
                base = b, kf
            got = [G.rms((x - y)[k]) / 1e3 for x, y in ((b, base[0]), (kf, base[1]))]
            ref = [H[0][f"{e}/{c}/{x}_noise_kN"][0, 0] for x in ("B", "KF")]
            if m == 1:
                sig = max(np.max(np.abs(x[:, 0] - H[0][f"{e}/{c}/{y}"][()].ravel())) for x, y in ((b, "FyB"), (kf, "FyK")))
                print(f"  {e} {c}: B {got[0][0]:8.3f}, KF {got[1][0]:7.3f} kN (saved {ref[0]:.3f}, {ref[1]:.3f}); signals differ by at most {sig:.1e} N")
            else:
                w = lambda v, r: f"median {np.median(v):7.3f} [95 % {np.percentile(v, 2.5):.3f} .. {np.percentile(v, 97.5):.3f}] saved {r:.3f}"
                print(f"  {e} {c}: B {w(got[0], ref[0])}; KF {w(got[1], ref[1])}")


def p06_tuning():
    print("\n=== Diagnostic, not a result: MS04P06 impact load with M3's own process noise and no adaptation ===")
    t, m = M4.t, M4.m
    step = ((t >= 10) & (t <= 14)) | ((t >= 20) & (t <= 24)); L = 80e3 * np.sin(2 * np.pi * t / 7) + 50e3 * step
    t3, f4 = G.drive(m, G.A_MACH, M4.EPS, ((m["d"] + 1.5) * L * np.cos(m["q"]), L * np.sin(m["q"])))
    qd, dd, a3, a4, s = M4.noisy(.10, t3, f4, 200, np.random.default_rng(12))
    for lab, qn in (("P06 process noise, fixed", (G.Q3_M4, G.Q4_M4)), ("M3 process noise, fixed", (G.Q3_M3, G.Q4_M3))):
        K = M4.run_observers(M4.QM, qd, M4.DM, dd, a3, a4, (.1 * s[0], .1 * s[1]), qn=qn)[1]
        v = M4.score(M4.to_fy(*K, M4.QM, M4.DM), L)
        print(f"  {lab:<26} R2 median {np.median(v['r2']):.4f} [{v['r2'].min():.4f} .. {v['r2'].max():.4f}], NRMSE {np.median(v['nrmse']):.2f} % (200 records)")
    print("  saved run: adaptive R2 0.7757, NRMSE 13.68 %")


if __name__ == "__main__":
    ind1(); p06_tuning()
