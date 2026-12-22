"""MS04-NOISE: noise study of four load estimators on independently integrated Simscape data. Spec: SPEC.md (this folder).

    python -I run_MS04_NOISE.py --data simscape --out results       the experiment (needs the lock commit, clean tree)
    python -I run_MS04_NOISE.py --data DIR --out OUTDIR             stand-in data from standin.py (design and tests only)
Writes OUTDIR/MS04_NOISE.json (every number of the report), MS04_NOISE_records.npz (per-record values), MS04_NOISE.log.
"""
import argparse
import json
import platform
import subprocess
import sys
from pathlib import Path

import h5py
import numpy as np
import scipy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import noise_lib as L  # noqa: E402
from noise_lib import G, ROOT  # noqa: E402

HERE = Path(__file__).resolve().parent
P08B = ROOT / "M2/experiments/08_held_out/rev2/MS02P08B_simscape_20261118_130959.mat"
P08B_MD5 = "5eaa1131f51257e72b24b2596a83598d"
IND1 = ROOT / "M3/experiments/ind1_p08b/MS03_IND1_20261118_160926.mat"
IMPACT = HERE / "impact_data/MS04_NOISE_impact.mat"
STANDIN = HERE / "design/MS04_NOISE.json"
CASES, LOADS, PARAMS = ("E0", "E1"), ("sine", "impact"), dict(true=L.TRUE, wrong=L.WRONG)
SPEED, TORQUE = (1e-3, 3e-3, 10e-3), (10e3, 30e3, 100e3)           # rms: rad/s, N m
LEVELS = {f"V{i+1}": (s, 0.0) for i, s in enumerate(SPEED)} | {f"T{i+1}": (0.0, s) for i, s in enumerate(TORQUE)} \
    | {f"C{i+1}": (a, b) for i, (a, b) in enumerate(zip(SPEED, TORQUE))}
RECORDS, SEED, BANDWIDTHS = 200, 20261222, (5.0, 10.0, 20.0, 40.0)
PULSE_START, RAMP, HOLD, FIMP = (10, 18, 26, 34, 42, 50), (0.05, 0.5) * 3, 2.0, 50e3


def read_simscape():
    out = {}
    for load, path in (("sine", P08B), ("impact", IMPACT)):
        with h5py.File(path) as f:
            for c in CASES:
                s = f[f"R/cases/{c}/S30"]
                out[c, load] = {k: s[n][()].ravel() for k, n in dict(t="t", q="q_3", qd="q_3_dot", d="d_4", t3="tau3_cmd", F="outF").items()}
    return out


def read_standin(folder):
    out = {}
    for c in CASES:
        for load in LOADS:
            z = np.load(Path(folder) / f"standin_{c}_{load}.npz")
            out[c, load] = dict(t=z["t"], q=z["q"], qd=z["qd"], d=z["d"], t3=z["u3"], F=z["Fy"])
    return out


def fy(arm, s, P, dq=0.0, dt=0.0, **k):
    """Fy estimate [N]; dq, dt: noise added to speed and torque, (N, records)."""
    add = lambda x, n: x if np.ndim(n) == 0 else x[:, None] + n
    noisy = np.ndim(dq) + np.ndim(dt) > 0
    qd, t3 = add(s["qd"], dq), add(s["t3"], dt)
    if noisy:
        qd, t3 = np.broadcast_arrays(*(x if x.ndim == 2 else x[:, None] for x in (qd, t3)))
    return L.to_fy(L.estimate(arm, s["q"], qd, s["d"], t3, P, **k), s["q"], s["d"])


def edge_mask(t):
    """One second after the start of every pulse and after the start of every release."""
    m = np.zeros(len(t), bool)
    for s, r in zip(PULSE_START, RAMP):
        for a in (s, s + r + HOLD):
            m |= (t >= a - 1e-9) & (t < a + 1 - 1e-9)
    return m


def pulse_metrics(est, true, t):
    """Per pulse: delay of the 50 % crossing [ms] and overshoot above 50 kN [%] of the pulse part of the estimate."""
    delay, over = [], []
    for s, r in zip(PULSE_START, RAMP):
        w = (t >= s - 0.5) & (t <= s + r + HOLD)
        x, tw = est[w], t[w]
        i = np.argmax(x >= FIMP / 2)
        cross = tw[i - 1] + (FIMP / 2 - x[i - 1]) / (x[i] - x[i - 1]) * L.TS
        delay.append((cross - (s + r / 2)) * 1e3)
        over.append((x.max() / FIMP - 1) * 100)
    return delay, over


def summary(x):
    a, b, c = np.percentile(x, (2.5, 50, 97.5))
    return dict(median=b, low=a, high=c)


def run(data, records=RECORDS, seed=SEED, log=print):
    lam = L.lam_for(L.WB)
    kw = {a: dict(lam=lam) if a == "KE" else {} for a in L.ARMS}
    R, rec = dict(design=dict(w_b=L.WB, lam=lam, butter_hz=L.WB / 2 / np.pi), clean={}, noise={}, pulses={}, sweep={}), {}
    for ic, c in enumerate(CASES):
        base = {}
        for il, ld in enumerate(LOADS):
            s = data[c, ld]; t = s["t"]
            k, six, edge = t >= 5 - 1e-9, (t >= 5 - 1e-9) & (t < 59 - 1e-9), edge_mask(t)
            z = np.random.default_rng([seed, ic, il]).standard_normal((2, len(t), records))
            for pn, P in PARAMS.items():
                for a in L.ARMS:
                    f0 = fy(a, s, P, **kw[a]); e = (f0 - s["F"]) / 1e3; key = f"{c}/{ld}/{pn}/{a}"
                    m = dict(bias_kN=e[k].mean(), rms_kN=G.rms(e[k]), edge_rms_kN=G.rms(e[edge]))
                    if ld == "sine":
                        m["gain"], m["lag_ms"] = L.lag_ms(f0[six], s["F"][six], t[six])
                    R["clean"][key] = m; base[ld, pn, a] = f0
                    for lv, (sv, st) in LEVELS.items():
                        f1 = fy(a, s, P, sv * z[0] if sv else 0.0, st * z[1] if st else 0.0, **kw[a])
                        n = G.rms((f1 - f0[:, None])[k]) / 1e3
                        tot, ed = G.rms((f1 - s["F"][:, None])[k]) / 1e3, G.rms((f1 - s["F"][:, None])[edge]) / 1e3
                        rec[f"{key}/{lv}"] = np.array([n, tot, ed])
                        R["noise"][f"{key}/{lv}"] = dict(noise_kN=summary(n), total_kN=summary(tot), edge_total_kN=summary(ed))
        t = data[c, "sine"]["t"]
        for a in L.ARMS:
            d, o = pulse_metrics(base["impact", "true", a] - base["sine", "true", a], data[c, "impact"]["F"] - data[c, "sine"]["F"], t)
            R["pulses"][f"{c}/{a}"] = dict(delay_ms=d, overshoot_pct=o)
        # trade-off: the same three arms at other bandwidths (fixed list, nothing is selected)
        for wb in BANDWIDTHS:
            for a in ("B", "BW", "KE"):
                kk = dict(wb=wb, lam=L.lam_for(wb) if a == "KE" else None); s = data[c, "impact"]
                f0 = fy(a, s, L.TRUE, **kk); f1 = fy(a, s, L.TRUE, SPEED[1] * z[0], TORQUE[1] * z[1], **kk)
                R["sweep"][f"{c}/{a}/{wb:g}"] = dict(noise_kN=float(np.median(G.rms((f1 - f0[:, None])[k]))) / 1e3,
                                                     clean_rms_kN=G.rms((f0 - s["F"])[k]) / 1e3,
                                                     total_kN=float(np.median(G.rms((f1 - s["F"][:, None])[k]))) / 1e3)
        log(f"  {c} done")
    return R, rec


def report(R, log=print):
    log(f"design: w_b {R['design']['w_b']} rad/s, KE lam {R['design']['lam']:.3f} 1/s^3, Butterworth {R['design']['butter_hz']:.4f} Hz")
    log("noise-free, sine load:  Fy bias / rms error [kN], gain, lag [ms] at 1/9 Hz (positive = late)")
    for k, m in R["clean"].items():
        if "/sine/" in k:
            log(f"  {k:<20} {m['bias_kN']:+8.3f} {m['rms_kN']:8.3f}   {m['gain']:.4f} {m['lag_ms']:7.1f}")
    log("noise-induced Fy error, rms [kN]: median [2.5 .. 97.5 %] over the records; sine load, true parameters")
    for c in CASES:
        for a in L.ARMS:
            log(f"  {c} {a:<4}" + "".join(f" {lv} {R['noise'][f'{c}/sine/true/{a}/{lv}']['noise_kN']['median']:8.3f}" for lv in LEVELS))
    log("total Fy error, rms [kN], median: sine | impact | impact, 1 s after each edge   (true ; wrong parameters)")
    for lv in ("C1", "C2", "C3"):
        for c in CASES:
            for a in L.ARMS:
                x = [[R["noise"][f"{c}/{ld}/{p}/{a}/{lv}"][m]["median"] for ld, m in (("sine", "total_kN"), ("impact", "total_kN"), ("impact", "edge_total_kN"))] for p in PARAMS]
                log(f"  {lv} {c} {a:<4} " + " ; ".join(" | ".join(f"{v:8.2f}" for v in y) for y in x))
    log("50 kN pulses, noise-free: delay of the 50 % crossing [ms] and overshoot [%], fast (0.05 s) and slow (0.5 s) ramps, mean of 3")
    for k, m in R["pulses"].items():
        log(f"  {k:<7} delay {np.mean(m['delay_ms'][::2]):6.1f} {np.mean(m['delay_ms'][1::2]):6.1f}   overshoot {np.mean(m['overshoot_pct'][::2]):6.1f} {np.mean(m['overshoot_pct'][1::2]):6.1f}")
    log("trade-off, impact load, level C2: bandwidth [rad/s]: noise / noise-free error / total [kN]")
    for k, m in R["sweep"].items():
        log(f"  {k:<9} {m['noise_kN']:8.2f} {m['clean_rms_kN']:8.2f} {m['total_kN']:8.2f}")


def predictions(R, rec, S, log=print):
    """P1 to P7 of SPEC.md section 6. S: the stand-in result, computed before the lock with other noise draws."""
    med = lambda k, m="noise_kN": R["noise"][k][m]["median"]
    out = {}
    d = max(abs(med(k) / S["noise"][k]["noise_kN"]["median"] - 1) for k in S["noise"])
    out[f"P1 noise-induced error, all {len(S['noise'])} medians within 3 % of the stand-in table: largest {100*d:.2f} %"] = d <= 0.03
    keys = [f"{c}/{ld}/{p}/{a}" for c in CASES for ld in LOADS for p in PARAMS for a in L.ARMS]
    d = max(abs(med(f"{k}/{x}3") / med(f"{k}/{x}1") / 10 - 1) for k in keys for x in "VT")
    out[f"P2 ten times the noise gives ten times the error, within 1 %: largest {100*d:.3f} %"] = d <= 0.01
    share = min(np.mean(rec[f"{c}/sine/true/{x}/C2"][0] < rec[f"{c}/sine/true/{y}/C2"][0]) for c in CASES for x, y in (("BW", "KE"), ("KE", "B")))
    out[f"P3 equal bandwidth, level C2: noise BW < KE < B in at least 95 % of the records: {100*share:.1f} %"] = share >= 0.95
    C = [k for k in S["clean"] if "/sine/true/" in k]
    d = max(abs(R["clean"][k]["lag_ms"] - S["clean"][k]["lag_ms"]) for k in C); g = max(abs(R["clean"][k]["gain"] - S["clean"][k]["gain"]) for k in C)
    out[f"P4 lags at 1/9 Hz within 1 ms and gains within 0.005, no estimate early: {d:.2f} ms, {g:.4f}"] = d <= 1 and g <= 0.005 and min(R["clean"][k]["lag_ms"] for k in C) >= 0
    d = max(np.max(np.abs(np.subtract(R["pulses"][k]["delay_ms"], S["pulses"][k]["delay_ms"]))) for k in S["pulses"])
    g = max(np.max(np.abs(np.subtract(R["pulses"][k]["overshoot_pct"], S["pulses"][k]["overshoot_pct"]))) for k in S["pulses"])
    out[f"P5 every pulse: delay within 5 ms and overshoot within 3 points: {d:.2f} ms, {g:.2f}"] = d <= 5 and g <= 3
    x = [med(f"{c}/sine/wrong/{a}/C1", "total_kN") for c in CASES for a in L.ARMS[1:]]
    out[f"P6 wrong parameters, level C1: total error of B, BW, KE, K3 between 21 and 25 kN: {min(x):.2f} to {max(x):.2f}"] = min(x) >= 21 and max(x) <= 25
    e = {(c, a): med(f"{c}/impact/true/{a}/C2", "edge_total_kN") for c in CASES for a in L.ARMS}
    n = all(med(f"{c}/impact/true/K3/C2") < med(f"{c}/impact/true/{a}/C2") for c in CASES for a in L.ARMS[:4])
    out["P7 level C2: K3 has the lowest noise, but after impacts a larger error than BW and KE"] = n and all(e[c, "K3"] > e[c, a] for c in CASES for a in ("BW", "KE"))
    for k, v in out.items():
        log(f"  {k} -> {'HOLDS' if v else 'REFUTED'}")
    return {k[:2]: bool(v) for k, v in out.items()}


def gates(data):
    """G1 input files and grid; G2 arms B and K3 reproduce the saved MS03-IND1 estimates (true and wrong parameters)."""
    ok = {"G1 P08B MD5": G.md5(P08B) == P08B_MD5}
    with h5py.File(IMPACT) as f:
        ok["G1 impact run gates"] = bool(f["R/meta/gatesPass"][()].ravel()[0]) and not bool(f["R/meta/smoke"][()].ravel()[0])
    ok["G1 30 Hz grid"] = all(len(s["t"]) == 1951 and np.max(np.abs(s["t"] - G.grid(65))) < 1e-9 for s in data.values())
    t = G.grid(65); want = np.interp(t, *_trapezoids())
    ok["G1 impact load as specified"] = all(np.max(np.abs(data[c, "impact"]["F"] - 1e5 * np.sin(2 * np.pi / 9 * t) - want)) < 0.1 for c in CASES)
    worst = 0.0
    with h5py.File(IND1) as f:
        for c in CASES:
            for pn, name in (("true", "control"), ("wrong", "mismatch")):
                for a, x in (("B", "FyB"), ("K3", "FyK")):
                    worst = max(worst, np.max(np.abs(fy(a, data[c, "sine"], PARAMS[pn]) - f[f"R/results/{c}/{name}/{x}"][()].ravel())))
    ok[f"G2 B and K3 = MS03-IND1 (max {worst:.1e} N, limit 1e-6)"] = worst <= 1e-6
    return ok


def _trapezoids():
    x = [0.0] + [v for s, r in zip(PULSE_START, RAMP) for v in (s, s + r, s + r + HOLD, s + 2 * r + HOLD)] + [65.0]
    return x, [0.0] + [0.0, FIMP, FIMP, 0.0] * len(RAMP) + [0.0]


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--data", required=True); ap.add_argument("--out", required=True)
    ap.add_argument("--records", type=int, default=RECORDS); ap.add_argument("--seed", type=int, default=SEED); o = ap.parse_args()
    real = o.data == "simscape"; out = Path(o.out)
    git = lambda *a: subprocess.run(["git", "-C", str(ROOT), *a], capture_output=True, text=True, check=True).stdout.strip()
    commit, dirty = git("rev-parse", "HEAD"), git("status", "--porcelain")
    if real:
        assert not dirty, f"tree not clean:\n{dirty}"
        assert "**LOCKED" in (HERE / "SPEC.md").read_text(encoding="utf-8")[:600], "SPEC.md is not locked"
        assert o.records == RECORDS and o.seed == SEED
    out.mkdir(parents=True, exist_ok=False)
    lines = []
    def log(x): lines.append(str(x)); print(x, flush=True)
    log(f"MS04-NOISE  data: {'Simscape' if real else 'STAND-IN, NOT A RESULT'}  commit {commit} clean {not dirty}")
    log(f"Python {platform.python_version()} numpy {np.__version__} scipy {scipy.__version__} {platform.platform()}")
    data = read_simscape() if real else read_standin(o.data)
    ok = gates(data) if real else {}
    for k, v in ok.items():
        log(f"  {k}: {'PASS' if v else 'FAIL'}")
    if not all(ok.values()):
        log("GATE FAILED: nothing computed."); code = 1
    else:
        R, rec = run(data, o.records, o.seed, log); report(R, log); code = 0
        if STANDIN.exists() and o.seed == SEED:
            log("predictions (spec section 6)"); R["predictions"] = predictions(R, rec, json.loads(STANDIN.read_text()), log)
        R["meta"] = dict(commit=commit, data="simscape" if real else "stand-in", records=o.records, seed=o.seed, gates=ok)
        (out / "MS04_NOISE.json").write_text(json.dumps(R, indent=1, default=float))
        np.savez_compressed(out / "MS04_NOISE_records.npz", **rec)
    (out / "MS04_NOISE.log").write_text("\n".join(lines) + "\n")
    raise SystemExit(code)


if __name__ == "__main__":
    main()
