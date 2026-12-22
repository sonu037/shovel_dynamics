"""MS04-EIV: how sensor noise biases the calibration, and what remains of it in the load estimate. See SPEC.md.

    python -I run_MS04_EIV.py --data simscape --out results       the experiment (needs the locked spec and a clean commit)
    python -I run_MS04_EIV.py --data DIR --out DIR2 --seed N      stand-in data from noise_p08b/standin.py; design and tests only
Writes MS04_EIV.json, MS04_EIV_records.npz and MS04_EIV.log to --out.
"""
import argparse
import hashlib
import json
import platform
import subprocess
import sys
import time
from multiprocessing import Pool
from pathlib import Path

import h5py
import numpy as np
import scipy

HERE = Path(__file__).resolve().parent; sys.path.insert(0, str(HERE))
import eiv_lib as L  # noqa: E402

P08B = L.ROOT / "M2/experiments/08_held_out/rev2/MS02P08B_simscape_20261118_130959.mat"
TEST2 = L.ROOT / "M2/experiments/08_held_out/rev2/Test2_rev2/Test2_rev2_results.mat"
MD5 = {P08B: "5eaa1131f51257e72b24b2596a83598d", TEST2: "0eea4f949b9b182c7ab8c76af05bb13f"}
CASES, SETS = ("E0", "E1"), {"E0+E1": ("E0", "E1"), "E0": ("E0",), "E1": ("E1",)}
#        speed (rad/s, m/s), torque (N m), force (N): rms of white noise
LEVELS = {"V2": (3e-3, 0.0, 0.0), "T2": (0.0, 30e3, 3e3), "C1": (1e-3, 10e3, 1e3), "C2": (3e-3, 30e3, 3e3), "C3": (1e-2, 100e3, 1e4)}
RECORDS, BATCH, SEED = 1000, 125, 20261222
CUTS = (0.75, 1.5, 3.0, 6.0)                                        # Hz, at level C2
STANDIN = HERE / "design/MS04_EIV.json"


def read(data):
    names, out = dict(t="t", q="q_3", qd="q_3_dot", d="d_4", dd="d_4_dot", u3="tau3_cmd", u4="f4_cmd", F="outF"), {}
    for c in CASES:
        if data == "simscape":
            with h5py.File(P08B) as f:
                out[c] = {k: f[f"R/cases/{c}/S30/{n}"][()].ravel() for k, n in names.items()}
        else:
            z = np.load(Path(data) / f"standin_{c}_sine.npz"); out[c] = {k: z["Fy" if k == "F" else k] for k in names}
    return out


def _sim(a):
    return L.simulate(*a)


def instruments(pool):
    """Simulated motions per case: IVO the true parameters, IV the P08B wrong set, IVX a much worse start and a slower controller."""
    jobs = [(p, c, *x) for p, x in ((L.TRUE, ()), (L.START, ()), (L.START_X, (L.WC_X, L.START_X))) for c in CASES]
    r = pool.map(_sim, jobs)
    return {c: dict(IVO=r[i], IV=r[2 + i], IVX=r[4 + i]) for i, c in enumerate(CASES)}


def _batch(a):
    """One batch of noisy records: parameters (7, BATCH) per data set, cut-off and arm. The same records serve every arm."""
    data, Z, level, cuts, seed, n = a
    rng = np.random.default_rng(seed); M = {}
    for c in CASES:
        m = L.measure(data[c], LEVELS[level], rng, n)
        for fc in cuts:
            arms = L.ARMS if fc == L.FCUT else ("LSF", "LSP", "IV")
            for arm, e in L.equations(m, Z[c], arms, fc).items():
                M[c, fc, arm] = L.moments(*e)
    return {(s, fc, arm): L.solve([M[c, fc, arm] for c in cs]) for s, cs in SETS.items() for (c0, fc, arm) in M if c0 == "E0"}


def summary(th, data):
    """One arm, one level, one data set: th (7, records) -> the reported numbers. Errors in percent of the true value."""
    e = 100 * (L.phys(th) / L.TRUE[:, None] - 1) * np.sign(L.TRUE)[:, None]             # signed: + means a larger value (c: towards the bail)
    out = {k: dict(mean=float(e[i].mean()), se=float(e[i].std(ddof=1) / np.sqrt(e.shape[1])), median=float(np.median(e[i])), sd=float(e[i].std(ddof=1)),
                   within5=float(np.mean(np.abs(e[i]) <= 5))) for i, k in enumerate(L.NAMES)}
    for c in CASES:
        x = L.load_error(th, data[c]); out[f"Fy_{c}_kN"] = dict(median=float(np.median(x)), p975=float(np.quantile(x, 0.975)))
    return out


def run(data, Z, pool, records=RECORDS, seed=SEED):
    todo, R, keep = [], {}, {}
    for i, lv in enumerate(LEVELS):
        cuts = CUTS if lv == "C2" else (L.FCUT,)
        todo += [(data, Z, lv, cuts, [seed, i, b], min(BATCH, records - b * BATCH)) for b in range(-(-records // BATCH))]
    parts = pool.map(_batch, todo, chunksize=1)
    for lv in LEVELS:
        mine = [p for a, p in zip(todo, parts) if a[2] == lv]
        for key in mine[0]:
            th = np.concatenate([p[key] for p in mine], 1); s, fc, arm = key
            name = f"{s}/{lv}/{arm}" + ("" if fc == L.FCUT else f"@{fc:g}")
            R[name] = summary(th, data); keep[name] = L.phys(th)
    return R, keep


def gates(data, Z, log, files=True):
    ok = True

    def g(name, value, limit):
        nonlocal ok; ok &= bool(value <= limit); log(f"  {name}: {value:.3g} (limit {limit:g}) -> {'PASS' if value <= limit else 'FAIL'}")
    if files:
        for p, h in MD5.items():
            g(f"G1 MD5 of {p.name} differs", int(hashlib.md5(p.read_bytes()).hexdigest() != h), 0)
    for c in CASES:
        g(f"G1 {c}: 1951 samples at 30 Hz, largest time error [s]", np.max(np.abs(data[c]["t"] - np.arange(1951) / 30)) if len(data[c]["t"]) == 1951 else 9, 1e-9)
    M = {c: L.moments(*L.equations(L.measure(data[c], encoder=False), {}, ("LS",))["LS"]) for c in CASES}
    with h5py.File(TEST2) as f:
        for s, n in (("E0", "E0"), ("E1", "E1"), ("E0+E1", "combined")):
            ref = f[f"RESULTS/cases/{n}/theta_hat"][()].ravel()
            g(f"G2 LS without noise = Test2 rev2, {s}, largest relative difference", np.max(np.abs(L.solve([M[c] for c in SETS[s]], False)[:, 0] / ref - 1)), 1e-6)
    for c in CASES:
        for i, k, u in ((0, "q", "rad"), (1, "qd", "rad/s"), (3, "d", "m"), (4, "dd", "m/s")):
            g(f"G3 {c}: simulation with true parameters = plant, {k} [{u}]", np.max(np.abs(Z[c]["IVO"][i][:, 0] - data[c][k])), 1e-6)
    return ok


def report(R, log):
    log("\nMean error in % of the true value (sd of ONE record) | rms load error from the parameters alone, median (97.5 %), kN")
    log(f"  {'set/level/arm':<18}" + "".join(f"{k:>18}" for k in L.NAMES) + f"{'on E0':>14}{'on E1':>14}")
    for k, v in R.items():
        log(f"  {k:<18}" + "".join(f"{v[n]['mean']:>9.2f} ({v[n]['sd']:.2f})".rjust(18) for n in L.NAMES)
            + "".join(f"{v[f'Fy_{c}_kN']['median']:.2f} ({v[f'Fy_{c}_kN']['p975']:.2f})".rjust(14) for c in CASES))


def predictions(R, keep, S, log=print):
    """P1 to P8 of SPEC.md section 6. S: the stand-in result, computed before the lock with other noise draws."""
    out, C, good = {}, ("C1", "C2", "C3"), ("LSP", "IV", "IVX", "IVO")
    D = [abs(R[k][n]["median"] - S[k][n]["median"]) / S[k][n]["sd"] for k in S if "/V2/LSP" not in k for n in L.NAMES]     # V2 does not reach LSP
    out[f"P1 all {len(D)} medians within 0.25 sd of the stand-in table: largest {max(D):.3f} sd"] = max(D) <= 0.25
    x = [R[f"E0+E1/{lv}/LS"]["Izz"]["mean"] for lv in C]; y = [R[f"E0+E1/{lv}/LS"][f"Fy_{c}_kN"]["median"] for lv in C for c in CASES]
    out[f"P2 LS: Izz error below -500 % and load error above 4 kN at C1 to C3: {max(x):.0f} %, {min(y):.2f} kN"] = max(x) < -500 and min(y) > 4
    a, b = R["E0+E1/V2/LSF"]["Izz"], R["E0+E1/T2/LSF"]["Izz"]
    out[f"P3 the bias comes from the speed noise: LSF Izz {a['mean']:.1f} % with speed noise only, {b['mean']:.2f} % with torque noise only"] = a["mean"] < -20 and abs(b["mean"]) < 2
    x = [R[f"E0+E1/{lv}/LSF"]["Izz"]["mean"] for lv in C]
    out[f"P4 LSF: the filter alone is not enough, Izz at C1, C2, C3 about -4, -28, -234 %: {x[0]:.1f}, {x[1]:.1f}, {x[2]:.0f} %"] = -6 < x[0] < -2 and -30 < x[1] < -24 and -245 < x[2] < -220
    m = max(abs(R[f"E0+E1/{lv}/{arm}"][n]["mean"]) for lv in C for arm in good for n in ("Md", "c", "Izz"))
    out[f"P5 LSP, IV, IVX, IVO: mean error of Md, c and Izz within 4 % at C1 to C3: largest {m:.2f} %"] = m <= 4
    p = [max(R[f"E0+E1/{lv}/{arm}"][f"Fy_{c}_kN"]["p975"] for lv in C for arm in a for c in CASES) for a in (("LSP", "IV"), ("IVX",))]
    out[f"P6 load error from the parameters, 97.5 % of the records: at most 1.0 kN for LSP and IV, 1.8 kN for IVX: {p[0]:.2f}, {p[1]:.2f} kN"] = p[0] <= 1.0 and p[1] <= 1.8
    f = min(R[f"E0+E1/{lv}/{arm}"][n]["sd"] for lv in C for arm in L.ARMS for n in ("fv3", "fc3"))
    out[f"P7 saddle friction cannot be identified: sd of one record above 100 % in every arm: smallest {f:.0f} %"] = f > 100
    d = max(np.max(np.abs(keep[f"E0+E1/{lv}/IV"][2] - keep[f"E0+E1/{lv}/IVO"][2])) for lv in C) / L.TRUE[2] * 100
    out[f"P8 IV equals IVO in every record: largest difference in Izz {d:.2f} % (limit 1 %)"] = d <= 1
    for k, v in out.items():
        log(f"  {k} -> {'HOLDS' if v else 'REFUTED'}")
    return {k[:2]: bool(v) for k, v in out.items()}


def main():
    a = argparse.ArgumentParser(); a.add_argument("--data", required=True); a.add_argument("--out", required=True)
    a.add_argument("--records", type=int, default=RECORDS); a.add_argument("--seed", type=int, default=SEED); a = a.parse_args()
    real = a.data == "simscape"; git = lambda *x: subprocess.run(["git", "-C", str(HERE), *x], capture_output=True, text=True).stdout.strip()
    commit, dirty = git("rev-parse", "HEAD"), git("status", "--porcelain")
    if real and (dirty or a.records != RECORDS or a.seed != SEED or "**LOCKED" not in (HERE / "SPEC.md").read_text(encoding="utf-8")[:600]):
        raise SystemExit("The experiment runs only from a clean commit, with the locked SPEC.md, the specified number of records and seed.")
    out = Path(a.out); out.mkdir(parents=True, exist_ok=True); lines = []
    if real and (out / "MS04_EIV.json").exists():
        raise SystemExit("Refusing to overwrite an existing result.")

    def log(x): lines.append(str(x)); print(x, flush=True)
    t0 = time.time()
    log(f"MS04-EIV | data: {'MS02P08B Simscape' if real else 'STAND-IN, not a result'} | commit {commit}{' DIRTY' if dirty else ''}")
    log(f"Python {platform.python_version()}, numpy {np.__version__}, scipy {scipy.__version__}, h5py {h5py.__version__} | {a.records} records, seed {a.seed} | UTC {time.strftime('%Y-%m-%d %H:%M:%S', time.gmtime())}")
    data = read(a.data)
    with Pool(4) as pool:
        Z = instruments(pool); log("Gates"); ok = gates(data, Z, log, files=real)
        log(f"Gates: {'PASS' if ok else 'FAIL, nothing is computed'}"); R = {}
        for c in CASES:
            for arm in ("IV", "IVX"):
                r = [np.std((Z[c][arm][i] - Z[c]["IVO"][i])[L.KEEP]) / np.std(Z[c]["IVO"][i][L.KEEP]) for i in (1, 2, 4, 5)]
                log(f"  instrument {arm} {c}, rms difference from the true motion, % of its sd: speeds {100*r[0]:.2f}, {100*r[2]:.2f}; accelerations {100*r[1]:.2f}, {100*r[3]:.2f}")
        if ok:
            R, keep = run(data, Z, pool, a.records, a.seed); report(R, log)
    result = dict(gates=ok, results=R, meta=dict(commit=commit, dirty=bool(dirty), data=a.data if real else "stand-in", records=a.records, seed=a.seed))
    if ok:
        np.savez_compressed(out / "MS04_EIV_records.npz", **{k.replace("/", "|"): v.astype(np.float32) for k, v in keep.items()})
        if STANDIN.exists():
            log("\nPredictions (spec section 6)"); result["predictions"] = predictions(R, keep, json.loads(STANDIN.read_text())["results"], log)
    log(f"Done in {time.time() - t0:.0f} s")
    (out / "MS04_EIV.json").write_text(json.dumps(result, indent=1)); (out / "MS04_EIV.log").write_text("\n".join(lines) + "\n", encoding="utf-8")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
