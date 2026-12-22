"""Tests of the MS04-EIV scripts on stand-in data and made-up signals; uses no Simscape signal and runs no experiment.

    python -I ../noise_p08b/standin.py DIR ; python -I code_tests/test_eiv.py DIR > code_tests/test_eiv_output.txt
"""
import copy
import json
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parents[1]; sys.path.insert(0, str(HERE))
import eiv_lib as L  # noqa: E402
import run_MS04_EIV as R  # noqa: E402

bad = []
def check(name, value, limit, low=False):
    ok = value >= limit if low else value <= limit
    bad.extend([] if ok else [name]); print(f"{'ok  ' if ok else 'FAIL'} {name}: {value:.3g} ({'at least' if low else 'limit'} {limit:g})")


def dense(ch):
    n = max(np.shape(c)[0] for c in ch if c is not None)
    return np.column_stack([np.zeros(n) if c is None else np.broadcast_to(c, (n, 1))[:, 0] for c in ch])[L.KEEP]


def main():
    rng = np.random.default_rng(3); data = R.read(sys.argv[1])
    with Pool(4) as pool:
        Z = R.instruments(pool)

    # 1. regressor times theta = the joint equations of MS02-HLOAD
    x = [rng.normal(0, s, (400, 1)) for s in (1, 0.3, 0.1, 1, 0.5, 0.2)]; x[3] += 8
    t = [np.nansum([0 * x[0] if y is None else y * v for y, v in zip(ch, L.theta(L.TRUE))], 0) for ch in L.regressor(*x)]
    m = L.H.model(L.T, *x[:3], *x[3:])
    check("Y theta = joint equations, relative", max(np.max(np.abs(a / b - 1)) for a, b in zip(t, m)), 1e-9)
    check("phys(theta(p)) = p, relative", np.max(np.abs(L.phys(L.theta(L.START_X)) / L.START_X - 1)), 1e-12)

    # 2. zero-phase low-pass: half amplitude at the cut-off (two passes), no delay
    n = np.arange(1951) / 30; w = 2 * np.pi * 1.5; y = L.lowpass(np.sin(w * n)[:, None])[300:-300, 0]; n1 = n[300:-300]
    a, b = np.linalg.lstsq(np.column_stack([np.sin(w * n1), np.cos(w * n1)]), y, rcond=None)[0]
    check("low-pass at 1.5 Hz: gain - 1/2", abs(a - 0.5), 1e-3); check("low-pass at 1.5 Hz: phase [rad]", abs(np.arctan2(b, a)), 1e-3)

    # 3. noise levels and encoder steps
    m = L.measure(data["E0"], (3e-3, 30e3, 3e3), rng, 200); m0 = L.measure(data["E0"])
    for k, sd in (("qd", 3e-3), ("dd", 3e-3), ("t3", 30e3), ("t4", 3e3)):
        check(f"noise on {k}: rms / specified - 1", abs(np.std(m[k] - m0[k]) / sd - 1), 0.01)
    check("saddle encoder: largest error / half a step", np.max(np.abs(m["q"][:, 0] - data["E0"]["q"])) / (L.STEP[0] / 2), 1.0001)

    # 4. each arm against plain matrix algebra on one record, both data sets, including the re-weighting
    ms = {c: L.measure(data[c], R.LEVELS["C2"], rng, 3) for c in R.CASES}; E = {c: L.equations(ms[c], Z[c]) for c in R.CASES}
    for arm in L.ARMS:
        th = L.solve([L.moments(*E[c][arm]) for c in R.CASES])[:, 1]
        pick = lambda ch: [None if v is None else (v[:, 1:2] if v.shape[1] > 1 else v) for v in ch]
        Y, V = ([np.vstack([dense(pick(E[c][arm][i][j])) for c in R.CASES]) for j in (0, 1)] for i in (0, 1))
        tau = [np.concatenate([E[c][arm][2][j][L.KEEP, 1] for c in R.CASES]) for j in (0, 1)]
        g = np.ones(2)
        for _ in range(2):
            A, B, T = (np.concatenate([M[j] * g[j] for j in (0, 1)]) for M in (Y, V, tau)); s = np.linalg.norm(A, axis=0)
            ref = np.linalg.solve((B / s).T @ (A / s), (B / s).T @ T) / s; g = np.array([1 / np.sqrt(np.mean((tau[j] - Y[j] @ ref) ** 2)) for j in (0, 1)])
        check(f"{arm}: library = plain matrix algebra, relative", np.max(np.abs(th / ref - 1)), 1e-6)

    # 5. a made-up errors-in-variables problem with a known answer: noise of equal variance halves the least-squares slope; an instrument does not
    X = [rng.standard_normal((60000, 1)) for _ in range(7)]; tau = sum(X); noisy = [v + (rng.standard_normal(v.shape) if i == 2 else 0) for i, v in enumerate(X)]
    mk = lambda Yc, Zc: L.solve([[L.moments([Yc], [Zc], [tau])[0], L.moments([Yc], [Zc], [tau])[0]]], weights=False)[:, 0]
    check("made-up problem: least squares gives 1/2", abs(mk(noisy, noisy)[2] - 0.5), 0.02); check("made-up problem: instrument gives 1", abs(mk(noisy, X)[2] - 1), 0.03)

    # 6. load error against the equations of MS02-HLOAD for the P08B wrong set
    s = data["E1"]; a = (s["q"], s["qd"], L.diff4(s["qd"]), s["d"], s["dd"], L.diff4(s["dd"])); P = dict(L.T, Md=54300 * 1.05, Izz=287900 * 1.1, c=-1.27)
    e = ((L.H.model(P, *a)[0] - L.H.model(L.T, *a)[0]) / ((s["d"] + 1.5) * np.cos(s["q"])))[L.KEEP]; r = L.load_error(L.theta(L.START), s)[0]
    print(f"     P08B wrong set on E1: {r:.2f} kN rms"); check("load error = direct computation, relative", abs(r / (np.sqrt(np.mean(e ** 2)) / 1e3) - 1), 1e-9)

    # 7. gates: pass on good data, catch planted errors
    mute = lambda *_: None
    check("gates pass on the stand-in", R.gates(data, Z, mute, files=False), 1, low=True)
    for name, k, f in (("torque scaled by 1e-5", "u3", 1 + 1e-5), ("position scaled by 1e-5", "q", 1 + 1e-5), ("crowd speed scaled by 1e-4", "dd", 1 + 1e-4)):
        d = copy.deepcopy(data); d["E1"][k] = d["E1"][k] * f; check(f"gates catch a {name}", R.gates(d, Z, mute, files=False), 0)

    # 8. predictions code: all hold on the table itself; one planted change refutes exactly the prediction it concerns
    S = json.loads(R.STANDIN.read_text())["results"]; keep = {k: np.zeros((7, 5)) for k in S}
    plant = dict(P1=("E0/T2/IV", "Md", "median", 1.0), P2=("E0+E1/C1/LS", "Izz", "mean", -499.0), P3=("E0+E1/T2/LSF", "Izz", "mean", -2.1), P4=("E0+E1/C3/LSF", "Izz", "mean", -219.0),
                 P5=("E0+E1/C3/IVX", "Izz", "mean", 4.1), P6=("E0+E1/C2/LSP", "Fy_E0_kN", "p975", 1.05), P7=("E0+E1/C1/LSP", "fc3", "sd", 99.0), P8=None)
    base = R.predictions(S, keep, S, mute); check("predictions: all hold on the table itself", sum(base.values()), len(plant), low=True)
    for name, c in plant.items():
        x, kp = copy.deepcopy(S), copy.deepcopy(keep)
        if c:
            x[c[0]][c[1]][c[2]] = c[3]
        else:
            kp["E0+E1/C2/IV"][2, 3] = 0.011 * L.TRUE[2]
        v = R.predictions(x, kp, S, mute); check(f"predictions: a planted change refutes {name} and nothing else", [k for k in v if not v[k]] != [name], 0)
    print("ALL TESTS PASS" if not bad else f"FAILED: {bad}")
    return bool(bad)


if __name__ == "__main__":
    raise SystemExit(main())
