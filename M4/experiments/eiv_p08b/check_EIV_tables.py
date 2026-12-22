"""MS04-EIV: check of the saved result, written after the run. Not part of the locked run and not a new experiment.

    python -I check_EIV_tables.py > check_EIV_tables_output.txt
1. Every number of results/MS04_EIV.json from the saved parameters (MS04_EIV_records.npz), with the load error from the joint equations of
   MS02-HLOAD (hload_predict.model) on the Simscape signals; it does not import eiv_lib.py or run_MS04_EIV.py.
2. Own small re-run: LS, LSF and IV at level C2, other random numbers, written from the spec with numpy.linalg.lstsq and plain loops.
"""
import json
import sys
from pathlib import Path

import h5py
import numpy as np
from scipy import signal

HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "M2/experiments/08_held_out/hload"))
import hload_predict as H  # noqa: E402

T, g, dt = H.T, H.g, 1 / 30
KEYS = ("Md", "c", "Izz", "fv3", "fc3", "fv4", "fc4"); TRUE = np.array([T[k] for k in KEYS])
J = json.loads((HERE / "results/MS04_EIV.json").read_text()); Z = np.load(HERE / "results/MS04_EIV_records.npz")
S = {}
with h5py.File(ROOT / "M2/experiments/08_held_out/rev2/MS02P08B_simscape_20261118_130959.mat") as f:
    for c in ("E0", "E1"):
        s = f[f"R/cases/{c}/S30"]; S[c] = {k: s[k][()].ravel() for k in ("t", "q_3", "q_3_dot", "d_4", "d_4_dot", "tau3_cmd", "f4_cmd", "outF")}


def deriv(v):                                                       # fourth-order central difference, second order at the ends
    a = np.gradient(v, dt)
    for i in range(2, len(v) - 2):
        a[i] = (-v[i + 2] + 8 * v[i + 1] - 8 * v[i - 1] + v[i - 2]) / (12 * dt)
    return a


# ---- 1. tables from the saved parameters
def fy_rms(p, c):
    s = S[c]; a = (s["q_3"], s["q_3_dot"], deriv(s["q_3_dot"]), s["d_4"], s["d_4_dot"], 0.0)
    P = dict(zip(KEYS, p), eps=T["eps"]); e = (H.model(P, *a)[0] - H.model(T, *a)[0]) / ((s["d_4"] + 1.5) * np.cos(s["q_3"]))
    return np.sqrt(np.mean(e[s["t"] >= 5 - 1e-9] ** 2)) / 1e3


big = {"tables": 0.0, "load": 0.0}; n = 0
for k, r in J["results"].items():
    p = Z[k.replace("/", "|")].astype(float); e = 100 * (p - TRUE[:, None]) / np.abs(TRUE)[:, None]
    for i, name in enumerate(KEYS):
        want = r[name]; sd = e[i].std(ddof=1); scale = max(sd, 0.01)
        for key, have in (("mean", e[i].mean()), ("median", np.median(e[i])), ("sd", sd)):
            big["tables"] = max(big["tables"], abs(have - want[key]) / scale); n += 1
        assert abs(np.mean(np.abs(e[i]) <= 5) - want["within5"]) <= 0.002
    if "@" not in k and k.startswith("E0+E1/C"):
        for c in S:
            x = np.array([fy_rms(q, c) for q in p.T[:]])
            for key, have in (("median", np.median(x)), ("p975", np.quantile(x, 0.975))):
                big["load"] = max(big["load"], abs(have - r[f"Fy_{c}_kN"][key])); n += 1
print(f"1. {n} table values recomputed. Largest difference: {big['tables']:.1e} of the scatter (or of 0.01 %); load error {big['load']:.1e} kN")


# ---- 2. own small re-run
def lp(x):
    b = signal.butter(4, 1.5 / 15, output="sos"); return signal.sosfiltfilt(b, x)


def rows(q, v, a, d, u, b):
    o = np.zeros_like(q)
    return (np.array([d * d * a + 2 * d * u * v + g * d * np.cos(q), 2 * d * a + 2 * u * v + g * np.cos(q), a, v, np.tanh(v / 1e-3), o, o]).T,
            np.array([b - d * v * v + g * np.sin(q), -v * v, o, o, o, u, np.tanh(u / 1e-3)]).T)


rng = np.random.default_rng(987654); out = {a: [] for a in ("LS", "LSF", "IV")}; keep = S["E0"]["t"] >= 5 - 1e-9
ref = {}
for c, (q0, q1, d0, d1, w) in H.CASES.items():                      # instrument: the reference motion itself (the controller holds it), no simulation
    x = w * S[c]["t"]; ref[c] = (np.deg2rad(q0 + q1 * np.sin(x)), np.deg2rad(q1) * w * np.cos(x), -np.deg2rad(q1) * w * w * np.sin(x), d0 + d1 * np.sin(x), d1 * w * np.cos(x), -d1 * w * w * np.sin(x))
for _ in range(300):
    E = {a: ([], [], []) for a in out}
    for c, s in S.items():
        N = lambda sd: sd * rng.standard_normal(len(s["t"]))
        eq, ed = 2 * np.pi / 4096 / 240, 2 * np.pi / 4096 / 109.3; q, d = np.round(s["q_3"] / eq) * eq, np.round(s["d_4"] / ed) * ed
        v, u = s["q_3_dot"] + N(3e-3), s["d_4_dot"] + N(3e-3)
        t3 = s["tau3_cmd"] + N(30e3) + (d + 1.5) * s["outF"] * np.cos(q); t4 = s["f4_cmd"] + N(3e3) + s["outF"] * np.sin(q)
        F = lambda M: np.apply_along_axis(lp, 0, M)
        raw = rows(q, v, deriv(v), d, u, deriv(u)); vf, uf = lp(v), lp(u); flt = [F(M) for M in rows(q, vf, deriv(vf), d, uf, deriv(uf))]; ins = [F(M) for M in rows(*ref[c])]
        for a, Y, V, tt in (("LS", raw, raw, (t3, t4)), ("LSF", flt, flt, (lp(t3), lp(t4))), ("IV", flt, ins, (lp(t3), lp(t4)))):
            for lst, item in zip(E[a], (Y, V, tt)):
                lst.append([m[keep] for m in item])
    for a, (Y, V, tt) in E.items():
        Y, V, tt = ([np.concatenate([part[j] for part in X]) for j in (0, 1)] for X in (Y, V, tt)); wgt = [1.0, 1.0]
        for _ in range(2):
            A, B, b = (np.concatenate([X[j] * wgt[j] for j in (0, 1)]) for X in (Y, V, tt)); sc = np.linalg.norm(A, axis=0)
            if a == "IV":                                           # two-stage form: project Y on the instruments, then least squares
                Qz, _ = np.linalg.qr(B / np.linalg.norm(B, axis=0)); th = np.linalg.lstsq(Qz.T @ (A / sc), Qz.T @ b, rcond=None)[0] / sc
            else:
                th = np.linalg.lstsq(A / sc, b, rcond=None)[0] / sc
            wgt = [1 / np.sqrt(np.mean((tt[j] - Y[j] @ th) ** 2)) for j in (0, 1)]
        out[a].append([th[0], th[1] / th[0], th[2] - th[1] ** 2 / th[0]])
print("2. Own re-run, 300 records, level C2, E0 and E1 together: mean error in % (sd of one record); in brackets the locked run")
worst = 0
for a, p in out.items():
    e = 100 * (np.array(p) - TRUE[:3]) / np.abs(TRUE[:3]); r = J["results"][f"E0+E1/C2/{a}"]
    for i, k in enumerate(KEYS[:3]):
        worst = max(worst, abs(e[:, i].mean() - r[k]["mean"]) / (r[k]["sd"] * np.sqrt(1 / 300 + 1 / 1000)))
    print(f"   {a:<4}" + "".join(f"  {k} {e[:, i].mean():9.3f} ({e[:, i].std(ddof=1):.3f}) [{r[k]['mean']:9.3f} ({r[k]['sd']:.3f})]" for i, k in enumerate(KEYS[:3])))
print(f"   largest difference of two means: {worst:.1f} standard errors")
