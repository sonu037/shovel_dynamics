"""Audit of MS04-NOISE. Reads the archive only; runs no project experiment and imports no project code.

    python -I audit_NOISE.py > output_NOISE.txt
A  Every number quoted in RESULTS.md section 1, read from MS04_NOISE.json.
B  Impact data: the load as specified, and the momentum balance of the logged motion.
C  The Kalman setting: lambda for a -3 dB point at 20 rad/s, from an own Riccati iteration.
D  Noise-induced error WITHOUT random numbers: the exact response of each arm to a unit error in every single sample gives the variance.
E  DIAGNOSTICS (not pre-registered, not quotable): comparison at equal noise-free error; speed from the motor encoder.
"""
import json
from pathlib import Path

import h5py
import numpy as np
from scipy import signal
from scipy.optimize import brentq

ROOT = Path(__file__).resolve().parents[3]; X = ROOT / "M4/experiments/noise_p08b"; J = json.loads((X / "results/MS04_NOISE.json").read_text())
TS, G, KO = 1 / 30, 9.80665, 20.0; bad = 0
TRUE = dict(Md=54300.0, c=-1.32, I=287900.0, fv=3800.0, fc=340.0); WRONG = dict(Md=57015.0, c=-1.27, I=316690.0, fv=3800.0, fc=340.0)
ARMS, CASES = ("RAW", "B", "BW", "KE", "K3"), ("E0", "E1")
LV = {"V1": (1e-3, 0), "V2": (3e-3, 0), "V3": (1e-2, 0), "T1": (0, 1e4), "T2": (0, 3e4), "T3": (0, 1e5), "C1": (1e-3, 1e4), "C2": (3e-3, 3e4), "C3": (1e-2, 1e5)}


def check(name, value, limit):
    global bad
    ok = value <= limit; bad += not ok; print(f"  {'ok  ' if ok else 'FAIL'} {name}: {value:.3g} (limit {limit:g})")


D = {}
for ld, p in (("sine", ROOT / "M2/experiments/08_held_out/rev2/MS02P08B_simscape_20261118_130959.mat"), ("impact", X / "impact_data/MS04_NOISE_impact.mat")):
    with h5py.File(p) as f:
        for c in CASES:
            s = f[f"R/cases/{c}/S30"]; D[c, ld] = {k: s[n][()].ravel() for k, n in dict(t="t", q="q_3", v="q_3_dot", d="d_4", T="tau3_cmd", F="outF").items()}
t = D["E0", "sine"]["t"]; N = len(t); late = t >= 5 - 1e-9
START, RAMP = np.arange(10, 51, 8.0), np.array([.05, .5] * 3)
edge = np.any([(t >= a - 1e-9) & (t < a + 1 - 1e-9) for s, r in zip(START, RAMP) for a in (s, s + r + 2)], axis=0)
rms = lambda x: np.sqrt(np.mean(x ** 2, axis=0))

# ---------------------------------------------------------------- A
print("A. Numbers printed in RESULTS.md against the JSON (rounded as printed)")
n = miss = 0


def same(printed, value, nd, what):
    global n, miss
    n += 1
    if abs(round(value, nd) - printed) > .5 * 10 ** -nd * 1.001:
        miss += 1; print(f"  DIFFERENT {what}: printed {printed}, archive {value:.4f}")


med = lambda c, ld, p, a, lv, m="noise_kN", q="median": J["noise"][f"{c}/{ld}/{p}/{a}/{lv}"][m][q]
q1 = dict(RAW=(68.65, 33.41, 16.7, 16.7, 0, 0, 16.4, 16.3), B=(27.26, 13.29, 49.9, 49.9, 0, 0, 36.9, 36.8), BW=(11.67, 5.83, 84.7, 84.8, 4, 4, 88.4, 88.5), KE=(14.31, 7.14, .7, .6, 36, 36, 61.9, 61.9), K3=(4.30, 2.94, 8.5, 5.4, 40, 40, 170.3, 137.0))
rng95 = dict(B=((26.22, 28.29), (12.84, 13.73)), BW=((10.95, 12.56), (5.56, 6.09)), KE=((13.42, 15.23), (6.82, 7.42)), K3=((3.98, 4.66), (2.74, 3.18)))
for a, v in q1.items():
    for i, c in enumerate(CASES):
        same(v[i], med(c, "sine", "true", a, "C2"), 2, f"noise {a} {c}"); same(v[2 + i], J["clean"][f"{c}/sine/true/{a}"]["lag_ms"], 1, f"lag {a} {c}")
        same(v[4 + i], np.mean(J["pulses"][f"{c}/{a}"]["overshoot_pct"][::2]), 0, f"overshoot {a} {c}"); same(v[6 + i], np.mean(J["pulses"][f"{c}/{a}"]["delay_ms"][::2]), 1, f"pulse delay {a} {c}")
        if a in rng95:
            for w, q in zip(rng95[a][i], ("low", "high")):
                same(w, med(c, "sine", "true", a, "C2", q=q), 2, f"range {a} {c} {q}")
sweep = {5: ((7.85, 11.37), (2.09, 17.42), (2.27, 13.26)), 10: ((14.95, 6.19), (4.96, 9.88), (5.45, 7.01)), 20: ((27.23, 3.41), (11.72, 5.89), (14.37, 3.84)), 40: ((44.96, 1.91), (26.15, 3.59), (37.25, 2.04))}
for w, r in sweep.items():
    for a, (x, y) in zip(("B", "BW", "KE"), r):
        same(x, J["sweep"][f"E0/{a}/{w}"]["noise_kN"], 2, f"sweep {a} {w}"); same(y, J["sweep"][f"E0/{a}/{w}"]["clean_rms_kN"], 2, f"sweep {a} {w} clean")
for k, w in {"E0/BW/20": 13.14, "E0/KE/20": 14.86, "E0/BW/10": 11.06, "E0/KE/10": 8.89}.items():
    same(w, J["sweep"][k]["total_kN"], 2, "sweep total " + k)
for c, r in (("E0", (26.89, 15.17, 16.29, 17.11)), ("E1", (14.51, 11.69, 11.14, 15.28))):
    for a, w in zip(ARMS[1:], r):
        same(w, med(c, "impact", "true", a, "C2", "edge_total_kN"), 2, f"edge {a} {c}")
same(21.84, med("E0", "impact", "true", "K3", "C3", "edge_total_kN"), 2, "K3 edge C3"); same(38.63, med("E0", "impact", "true", "BW", "C3", "edge_total_kN"), 2, "BW edge C3")
q4 = dict(B=(9.41, 5.07, 23.96, 21.88, 27.37, 13.52, 36.37, 25.67, 90.90, 44.38, 99.21, 52.03), BW=(5.72, 4.61, 22.49, 21.66, 12.40, 7.18, 25.35, 22.44, 39.12, 19.89, 46.91, 29.93),
          KE=(4.79, 2.41, 22.47, 21.47, 14.32, 7.15, 26.66, 22.64, 47.71, 23.81, 55.25, 33.14), K3=(2.70, 1.97, 21.90, 21.35, 4.88, 3.40, 22.30, 21.53, 14.52, 9.95, 26.40, 23.55))
for a, v in q4.items():
    i = iter(v)
    for lv in ("C1", "C2", "C3"):
        for p in ("true", "wrong"):
            for c in CASES:
                same(next(i), med(c, "sine", p, a, lv, "total_kN"), 2, f"total {a} {lv} {p} {c}")
same(27.15, med("E0", "sine", "true", "B", "V2"), 2, "V2"); same(2.14, med("E0", "sine", "true", "B", "T2"), 2, "T2")
print(f"  {n} printed values compared, {miss} different"); bad += miss

# ---------------------------------------------------------------- B
print("\nB. Impact data")
want = 1e5 * np.sin(2 * np.pi / 9 * t) + 5e4 * np.sum([np.clip(np.minimum((t - s) / r, (s + 2 * r + 2 - t) / r), 0, 1) for s, r in zip(START, RAMP)], axis=0)


def ph(S, P):
    r = S["d"] + P["c"]; M = P["I"] + P["Md"] * r * r
    return M * S["v"], S["T"] - P["Md"] * G * r * np.cos(S["q"]) - P["fv"] * S["v"], P["fc"] * np.tanh(S["v"] / 3e-4), M


for c in CASES:
    S = D[c, "impact"]; check(f"{c}: logged load - specified load [N]", np.max(np.abs(S["F"] - want)), .1)
    p, h, fc, _ = ph(S, TRUE); L = (S["d"] + 1.5) * np.cos(S["q"]); lhs = np.diff(p) / TS - (h - fc)[1:] / 2 - (h - fc)[:-1] / 2; mid = (S["F"] * L)[1:] / 2 + (S["F"] * L)[:-1] / 2
    quiet = ~np.any([(t[1:] > s - 1e-9) & (t[1:] < s + r + 1.0) for s, r in zip(np.r_[START, START + RAMP + 2], np.r_[RAMP, RAMP])], axis=0) & late[1:]
    check(f"{c}: momentum balance of the logged motion away from the edges, rms [kN at the bail]", rms(((lhs - mid) / L[1:])[quiet]) / 1e3, .1)
    k = late[1:]; print(f"       same with the edges: rms {rms(((lhs-mid)/L[1:])[k])/1e3:.3f} kN (30 Hz samples cannot follow a 0.05 s ramp exactly)")

# ---------------------------------------------------------------- C
print("\nC. Kalman setting from the rule")
F = np.array([[1, TS, TS * TS / 2], [0, 1, TS], [0, 0, 1]])


def steady(lam):
    """Gain for measurement variance 1: plain Riccati recursion until it stands still."""
    P = np.diag([1.0, 1e4, 1e6]); K0 = np.zeros(3)
    for _ in range(20000):
        P = F @ P @ F.T; P[2, 2] += (lam * TS) ** 2; K = P[:, 0] / (P[0, 0] + 1); A = np.eye(3); A[:, 0] -= K; P = A @ P @ A.T + np.outer(K, K)
        if np.max(np.abs(K - K0) / np.abs(K)) < 1e-14:
            break
        K0 = K
    return K


def gain(K, w):
    """|estimate / load| for p = load/(jw), h = 0."""
    A = np.eye(3); A[:, 0] -= K; z = np.exp(1j * w * TS); x = np.linalg.solve(z * np.eye(3) - A @ F, K * z) / (1j * w)
    return abs(x[1])


lam_of = lambda wb: np.exp(brentq(lambda s: gain(steady(np.exp(s)), wb) - np.sqrt(.5), np.log((wb / 6) ** 3), np.log((2 * wb) ** 3), xtol=1e-12))
lam = lam_of(20.0); check(f"lambda {lam:.3f}, archive {J['design']['lam']:.3f}, relative difference", abs(lam / J["design"]["lam"] - 1), 1e-6)
print(f"       K3 at mid-stroke: 1.5e6/(D 3e-3) = {1.5e6/(287900+54300*7.43**2)/3e-3:.0f} (E0), {1.5e6/(287900+54300*6.005**2)/3e-3:.0f} (E1) 1/s^3")
peak = max((gain(steady(lam), w), w) for w in np.linspace(.5, 60, 1191)); W = np.linspace(.5, 60, 1191); z = np.exp(-1j * W * TS); raw = np.abs((1 - z) / TS / (1j * W))
bw = np.abs(signal.sosfreqz(signal.iirfilter(2, 20 / (2 * np.pi), btype="low", ftype="butter", fs=30, output="sos"), W * TS)[1]) * raw
ad, bd, cd, dd, _ = signal.cont2discrete((np.array([[-KO]]), np.array([[KO]]), np.array([[-KO]]), np.array([[KO]])), TS, "foh"); gb = np.abs((cd[0, 0] * bd[0, 0] / (1 / z - ad[0, 0]) + dd[0, 0]) / (1j * W))
print(f"       largest amplification of a load, 0.5 to 60 rad/s: KE {peak[0]:.2f} at {peak[1]:.1f} rad/s; low-pass {bw.max():.2f}; momentum observer {gb.max():.2f}")

# ---------------------------------------------------------------- D


def arm_run(arm, p, hB, fc, M, wb=20.0, lam=lam, K=None):
    """Load torque from momentum p and torque balance hB (N, m); own forms, LTI arms by scipy.lfilter on exactly discretised models."""
    h = hB - fc
    if arm == "B":                                           # z' = -k z + h + k p, y = k (p - z), exact for inputs linear between samples
        Ad, Bd, Cd, Dd, _ = signal.cont2discrete((np.array([[-wb]]), np.array([[wb, 1.0]]), np.array([[-wb]]), np.array([[wb, 0.0]])), TS, "foh")
        y = np.zeros_like(p); x = (Dd[0, 0] * p[0] + Dd[0, 1] * hB[0]) / -Cd[0, 0]                   # estimate 0 at t = 0
        for i in range(1, len(p)):
            x = Ad[0, 0] * x + Bd[0, 0] * p[i - 1] + Bd[0, 1] * hB[i - 1]; y[i] = Cd[0, 0] * x + Dd[0, 0] * p[i] + Dd[0, 1] * hB[i]
        return y
    if arm in ("RAW", "BW"):
        r = np.empty_like(p); r[1:] = np.diff(p, axis=0) / TS - (h[1:] + h[:-1]) / 2; r[0] = r[1]
        if arm == "RAW":
            return r
        so = signal.iirfilter(2, wb / (2 * np.pi), btype="low", ftype="butter", fs=30, output="sos"); zi = signal.sosfilt_zi(so)
        return signal.sosfilt(so, r, axis=0, zi=zi.reshape(1, 2, 1) * r[:1][None])[0]
    y = np.zeros_like(p); x = np.zeros((3, p.shape[1])); x[0] = p[0]; P = np.diag([1e4, 1e10, 1e12]); K = steady(lam) if arm == "KE" else None
    for i in range(1, len(p)):
        x = F @ x; x[0] += TS * (h[i] + h[i - 1]) / 2
        if arm == "K3":
            P = F @ P @ F.T + np.diag([10.0, (1000 * TS) ** 2, (1.5e6 * TS) ** 2]); R = (M[i] * 3e-3) ** 2; K = P[:, 0] / (P[0, 0] + R); A = np.eye(3); A[:, 0] -= K; P = A @ P @ A.T + R * np.outer(K, K)
        x = x + np.outer(K, p[i] - x[0]); y[i] = x[1]
    return y


def clean(arm, S, P, **k):
    p, h, fc, M = ph(S, P); return arm_run(arm, p[:, None], h[:, None], fc[:, None], M, **k)[:, 0] / ((S["d"] + 1.5) * np.cos(S["q"])) / 1e3


def impulse(arm, S, P, **k):
    """Rows: time; columns: sample that carries a unit error. (speed error, torque error) -> Fy [kN]. Coulomb friction (340 N m) held fixed."""
    M = ph(S, P)[3]; I = np.eye(N); z = np.zeros((N, N)); L = ((S["d"] + 1.5) * np.cos(S["q"]))[:, None] * 1e3
    return arm_run(arm, M[:, None] * I, -P["fv"] * I, z, M, **k) / L, arm_run(arm, z, I, z, M, **k) / L


print("\nD. Noise-induced error without random numbers (sine load; true and wrong parameters), against the medians of the 200 records")
for c in CASES:
    S = D[c, "sine"]; w = 0
    for a in ARMS:
        w = max(w, max(abs(np.mean(clean(a, S, P)[late] - S["F"][late] / 1e3) - J["clean"][f"{c}/sine/{pn}/{a}"]["bias_kN"]) for pn, P in (("true", TRUE), ("wrong", WRONG))))
    check(f"{c}: noise-free bias of all arms, own code - archive [kN]", w, 1e-6)
print("  Expected rms [kN] at C2 (archive median)   and the largest relative difference over all nine levels")
big = 0
for pn, P in (("true", TRUE), ("wrong", WRONG)):
    for c in CASES:
        line = f"  {pn:<5} {c}"
        for a in ARMS:
            Hv, Ht = impulse(a, D[c, "sine"], P); vv, vt = np.mean(np.sum(Hv ** 2, 1)[late]), np.mean(np.sum(Ht ** 2, 1)[late])
            e = {lv: np.sqrt(vv * s * s + vt * q * q) for lv, (s, q) in LV.items()}; x = max(abs(med(c, "sine", pn, a, lv) / e[lv] - 1) for lv in LV); big = max(big, x)
            line += f"   {a} {e['C2']:.2f} ({med(c, 'sine', pn, a, 'C2'):.2f}) {100*x:.1f} %"
        print(line)
check("largest relative difference between the exact expectation and the archived median, 180 values", big, .03)

# ---------------------------------------------------------------- E
print("\nE. DIAGNOSTICS, not pre-registered, not quotable")
print("  E1. Impact load, level C2. The bandwidth of the Kalman filter is moved until its noise-free error equals that of the low-pass")
for c in CASES:
    S = D[c, "impact"]; err = lambda a, wb: rms((clean(a, S, TRUE, wb=wb, lam=lam_of(wb) if a == "KE" else None) - S["F"] / 1e3)[late])

    def nz(a, wb):
        Hv, Ht = impulse(a, S, TRUE, wb=wb, lam=lam_of(wb) if a == "KE" else None); return np.sqrt(np.mean(np.sum(Hv ** 2, 1)[late]) * 9e-6 + np.mean(np.sum(Ht ** 2, 1)[late]) * 9e8)
    for wb in (10.0, 20.0, 40.0):
        e0 = err("BW", wb); out = f"      {c} low-pass {wb:4.0f} rad/s: noise-free {e0:5.2f}, noise {nz('BW', wb):5.2f} kN"
        for a in ("KE", "B"):
            w = brentq(lambda x: err(a, x) - e0, 2, 80, xtol=1e-3); out += f" | {a} at {w:5.2f} rad/s: noise {nz(a, w):5.2f}"
        print(out)
print("  E2. Same, but equal error in the second after each edge")
for c in CASES:
    S = D[c, "impact"]; ee = lambda a, wb: rms((clean(a, S, TRUE, wb=wb, lam=lam_of(wb) if a == "KE" else None) - S["F"] / 1e3)[edge]); e0 = ee("BW", 20.0)
    out = f"      {c} low-pass 20 rad/s: noise-free edge error {e0:5.2f} kN"
    for a in ("KE", "B"):
        w = brentq(lambda x: ee(a, x) - e0, 2, 80, xtol=1e-3); Hv, Ht = impulse(a, S, TRUE, wb=w, lam=lam_of(w) if a == "KE" else None)
        out += f" | {a} at {w:5.2f} rad/s: noise {np.sqrt(np.mean(np.sum(Hv**2,1)[late])*9e-6 + np.mean(np.sum(Ht**2,1)[late])*9e8):5.2f}"
    Hv, Ht = impulse("BW", S, TRUE); print(out + f" (low-pass {np.sqrt(np.mean(np.sum(Hv**2,1)[late])*9e-6 + np.mean(np.sum(Ht**2,1)[late])*9e8):5.2f})")
print("  E3. Where the load noise comes from if the speed is taken from the 12-bit motor encoder of MS04-IND1 and MS04-EIV instead of a sensor with the assumed noise")
step = 2 * np.pi / 4096 / 240; print(f"      encoder step at the joint {step*1e6:.2f} urad; speed by backward difference over 1/30 s: error {step/np.sqrt(6)/TS*1e3:.3f} mrad/s rms, against 1, 3 and 10 mrad/s in the levels")
for c in CASES:
    S = D[c, "sine"]; qr = np.round(S["q"] / step) * step; vb = lambda q: np.r_[S["v"][0], np.diff(q) / TS]; out = f"      {c}"
    for a in ARMS[1:]:
        e = clean(a, dict(S, v=vb(qr)), TRUE) - clean(a, dict(S, v=vb(S["q"])), TRUE); out += f"  {a} encoder {rms(e[late]):.3f}, torque noise T2 {med(c, 'sine', 'true', a, 'T2'):.2f}, assumed speed noise V2 {med(c, 'sine', 'true', a, 'V2'):.2f} kN;"
    print(out)
print("  E4. What a calibration leaves (MS04-EIV, IV, 97.5 % of the calibrations) beside the noise of the estimate (this archive, KE and K3, true parameters), kN, E0 / E1")
Q = json.loads((ROOT / "M4/experiments/eiv_p08b/results/MS04_EIV.json").read_text())["results"]
for lv in ("C1", "C2", "C3"):
    print(f"      {lv}: after calibration " + " / ".join(f"{Q[f'E0+E1/{lv}/IV'][f'Fy_{c}_kN']['p975']:.2f}" for c in CASES) + "; noise KE " + " / ".join(f"{med(c, 'sine', 'true', 'KE', lv):.2f}" for c in CASES)
          + ", K3 " + " / ".join(f"{med(c, 'sine', 'true', 'K3', lv):.2f}" for c in CASES) + "; uncalibrated wrong set " + " / ".join(f"{abs(J['clean'][f'{c}/sine/wrong/RAW']['bias_kN']):.1f}" for c in CASES))
print(f"\nchecks failed: {bad}")
raise SystemExit(bool(bad))
