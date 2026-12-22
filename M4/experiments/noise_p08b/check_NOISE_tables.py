"""MS04-NOISE: check of the saved result, written after the lock. Not part of the locked run and not a new experiment.

    python -I check_NOISE_tables.py > check_NOISE_tables_output.txt
    python -I check_NOISE_tables.py STANDIN_DIR RESULT_DIR              (test of this script on stand-in data)
1. Every median and 2.5 / 97.5 % value of MS04_NOISE.json from the saved single records (MS04_NOISE_records.npz).
2. Own observers, written sample by sample from the spec and M3's update equations, with other random numbers and other methods for
   the lag (complex Fourier sum) and the pulses (fine linear interpolation). It imports nothing from noise_lib.py, run_MS04_NOISE.py or gmo_check.py.
"""
import json
import sys
from pathlib import Path

import h5py
import numpy as np

HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[2]
RES = Path(sys.argv[2]) if len(sys.argv) > 2 else HERE / "results"
J = json.loads((RES / "MS04_NOISE.json").read_text()); Z = np.load(RES / "MS04_NOISE_records.npz")
TS, KO, g = 1 / 30, 20.0, 9.80665
TRUE = dict(Md=54300.0, c=-1.32, I=287900.0, fv=3800.0, fc=340.0)
WRONG = dict(Md=57015.0, c=-1.27, I=316690.0, fv=3800.0, fc=340.0)
SETS, ARMS, N = dict(true=TRUE, wrong=WRONG), ("RAW", "B", "BW", "KE", "K3"), 150
LV = dict(V2=(3e-3, 0.0), T2=(0.0, 30e3), C1=(1e-3, 10e3), C2=(3e-3, 30e3), C3=(10e-3, 100e3))
T0, RAMP = [10, 18, 26, 34, 42, 50], [0.05, 0.5] * 3
worst = {}


def note(k, v, lim):
    worst[k] = (max(worst.get(k, (0, lim))[0], float(v)), lim)


D = {}
if len(sys.argv) > 1:
    for c in ("E0", "E1"):
        for ld in ("sine", "impact"):
            z = np.load(Path(sys.argv[1]) / f"standin_{c}_{ld}.npz"); D[c, ld] = [z[k] for k in ("t", "q", "qd", "d", "u3", "Fy")]
else:
    for ld, p in (("sine", ROOT / "M2/experiments/08_held_out/rev2/MS02P08B_simscape_20261118_130959.mat"), ("impact", HERE / "impact_data/MS04_NOISE_impact.mat")):
        with h5py.File(p) as f:
            for c in ("E0", "E1"):
                s = f[f"R/cases/{c}/S30"]; D[c, ld] = [s[k][()].ravel() for k in ("t", "q_3", "q_3_dot", "d_4", "tau3_cmd", "outF")]

# ---- 1. table values from the single records
n = 0
for k, v in J["noise"].items():
    for row, m in zip(Z[k], ("noise_kN", "total_kN", "edge_total_kN")):
        x = np.sort(row); q = lambda p: np.interp(p * (len(x) - 1), np.arange(len(x)), x)
        for a, b in ((v[m]["median"], q(0.5)), (v[m]["low"], q(0.025)), (v[m]["high"], q(0.975))):
            note("1. table value against the single records [relative]", abs(a / b - 1), 1e-9); n += 1
print(f"1. {n} table values recomputed from {len(Z.files)} x 200 single records")


# ---- 2. own observers; x has one column per record
def kalman(p, u, R, Q):
    """Textbook 3-state filter, sample by sample; R: measurement variance per sample, Q: (level, slope, curvature) variances."""
    A = np.array([[1, TS, TS * TS / 2], [0, 1, TS], [0, 0, 1]]); P = np.diag([1e4, 1e10, 1e12]); x = np.zeros((3, p.shape[1])); x[0] = p[0]
    out = np.zeros_like(p)
    for k in range(1, len(p)):
        x = A @ x; x[0] += TS * u[k]; P = A @ P @ A.T + np.diag(Q)
        K = P[:, 0] / (P[0, 0] + R[k]); x = x + np.outer(K, p[k] - x[0]); P = P - np.outer(K, P[0]); out[k] = x[1]
    return out


def own(arm, c, ld, S, dq, dt):
    t, q, qd, d, t3, F = (y[:, None] for y in D[c, ld]); qd = qd + dq; t3 = t3 + dt
    r = d + S["c"]; M = S["I"] + S["Md"] * r * r; p = M * qd
    hB = t3 - S["Md"] * g * r * np.cos(q) - S["fv"] * qd; h = hB - S["fc"] * np.tanh(qd / 3e-4)
    if arm == "B":                                           # z' = -kO z + (hB + kO p), estimate kO (p - z), inputs linear between samples
        e = np.exp(-KO * TS); b1 = (1 - (1 - e) / (KO * TS)) / KO; b0 = (1 - e) / KO - b1
        w = hB + KO * p; z = p[0].copy(); y = np.zeros_like(p)
        for k in range(1, len(p)):
            z = e * z + b0 * w[k - 1] + b1 * w[k]; y[k] = KO * (p[k] - z)
    elif arm in ("RAW", "BW"):
        x = np.empty_like(p); x[1:] = (p[1:] - p[:-1]) / TS - (h[1:] + h[:-1]) / 2; x[0] = x[1]; y = x
        if arm == "BW":                                      # bilinear transform of 1/(s^2 + sqrt2 s + 1) with the corner placed at 20 rad/s
            w = np.tan(20 * TS / 2); a0 = 1 + 2**0.5 * w + w * w; b = w * w / a0; a1 = 2 * (w * w - 1) / a0; a2 = (1 - 2**0.5 * w + w * w) / a0
            x = np.vstack([x[:1], x]); y = np.empty_like(x); y[:2] = x[0]        # one sample before the start, at rest at x[0]
            for k in range(2, len(x)):
                y[k] = b * (x[k] + 2 * x[k - 1] + x[k - 2]) - a1 * y[k - 1] - a2 * y[k - 2]
            y = y[1:]
    else:
        u = np.vstack([h[:1], (h[1:] + h[:-1]) / 2])
        if arm == "K3":
            y = kalman(p, u, (M.ravel() * 3e-3) ** 2, (10.0, (1000 * TS) ** 2, (1.5e6 * TS) ** 2))
        else:                                                # KE: lam = q/(D sigma_v) constant, so R = 1 and q = lam in scaled units
            lam = J["design"]["lam"]; s = 1e6
            y = kalman(p, u, np.full(len(p), s**2), (0.0, 0.0, (lam * s * TS) ** 2))
    return y / ((d + 1.5) * np.cos(q)) / 1e3, F / 1e3


rms = lambda x: np.sqrt(np.mean(x * x, axis=0))
t = D["E0", "sine"][0]; late = t > 4.99; six = (t > 4.99) & (t < 58.99)
edge = np.zeros(len(t), bool)
for s, r in zip(T0, RAMP):
    for a in (s, s + r + 2):
        edge |= (t > a - 1e-6) & (t < a + 1 - 1e-6)
print(f"   samples scored: {late.sum()}, after an edge: {edge.sum()}")
rng, table = np.random.default_rng(777), []
for c in ("E0", "E1"):
    for ld in ("sine", "impact"):
        z1, z2 = rng.standard_normal((2, len(t), N))
        for pn, S in SETS.items():
            for a in ARMS:
                y0, F = own(a, c, ld, S, 0.0, 0.0); key = f"{c}/{ld}/{pn}/{a}"; m = J["clean"][key]; e = (y0 - F)[:, 0]
                for k, v in (("bias_kN", e[late].mean()), ("rms_kN", rms(e[late])), ("edge_rms_kN", rms(e[edge]))):
                    note("2. noise-free bias and rms error [kN]", abs(v - m[k]), 1e-3)
                if ld == "sine":
                    X = np.exp(-2j * np.pi / 9 * t[six]); ratio = np.sum(y0[six, 0] * X) / np.sum(F[six, 0] * X)
                    note("2. gain at 1/9 Hz", abs(abs(ratio) - m["gain"]), 1e-3); note("2. lag at 1/9 Hz [ms]", abs(-np.angle(ratio) / (2 * np.pi / 9) * 1e3 - m["lag_ms"]), 0.5)
                for lv, (sv, st) in LV.items():
                    y, _ = own(a, c, ld, S, sv * z1, st * z2); w = J["noise"][f"{key}/{lv}"]
                    for k, v in (("noise_kN", rms((y - y0)[late])), ("total_kN", rms((y - F)[late])), ("edge_total_kN", rms((y - F)[edge]))):
                        r = np.median(v) / w[k]["median"] - 1; note(f"2. median {k}, own noise records [relative]", abs(r), 0.03)
                        if lv == "C2" and pn == "true" and ld == "sine" and k == "noise_kN":
                            table.append(f"   {c} {a:<4} noise at C2: own {np.median(v):7.3f}, saved {w[k]['median']:7.3f} kN")
    for a in ARMS:                                            # pulses: difference of the two noise-free estimates, on a 0.1 ms grid
        x = own(a, c, "impact", TRUE, 0.0, 0.0)[0][:, 0] - own(a, c, "sine", TRUE, 0.0, 0.0)[0][:, 0]
        for i, (s, r) in enumerate(zip(T0, RAMP)):
            f = np.arange(s - 0.5, s + r + 2, 1e-4); v = np.interp(f, t, x)
            note("2. delay of the 50 % crossing [ms]", abs((f[np.argmax(v >= 25)] - s - r / 2) * 1e3 - J["pulses"][f"{c}/{a}"]["delay_ms"][i]), 0.2)
            note("2. overshoot [points]", abs((v.max() / 50 - 1) * 100 - J["pulses"][f"{c}/{a}"]["overshoot_pct"][i]), 0.05)
print(f"2. own observers, {N} other noise records, levels {', '.join(LV)}, both loads, both parameter sets"); print("\n".join(table))
print("largest differences"); bad = 0
for k, (v, lim) in worst.items():
    bad += v > lim; print(f"  {'ok  ' if v <= lim else 'FAIL'} {k}: {v:.3g} (limit {lim:g})")
raise SystemExit(bool(bad))
