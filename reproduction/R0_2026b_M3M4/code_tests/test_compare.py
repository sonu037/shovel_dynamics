#!/usr/bin/env python3
"""Tests of compare_R0_M3M4.py: planted changes must be caught, allowed ones accepted.

    python3 -I reproduction/R0_2026b_M3M4/code_tests/test_compare.py

The 'new' file is always the archived R2025b file with one change planted in memory; nothing is run.
"""
import hashlib
import json
import sys
import tempfile
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import compare_R0_M3M4 as C  # noqa: E402

cfg = json.loads((C.HERE / "experiments.json").read_text(encoding="utf-8"))
EXP = {e["id"]: e for e in cfg["experiments"]}
OLD = {k: C.matflat.load(str(C.ROOT / e["outputs"][0]["archive"])) for k, e in EXP.items()}
S = "M3_DISC.cases.M3_DISC_"
bad = 0


def check(name, exp, change, want):
    """want: set of gates expected to fail, among C1 C2 C3 C4."""
    global bad
    new = {k: (v if isinstance(v, str) else np.array(v, copy=True)) for k, v in OLD[exp].items()}
    change(new)
    _, c1, c3 = C.compare_flat(OLD[exp], new)
    got = {n for n, f in (("C1", c1), ("C3", c3)) if f}
    if not all(q[3] for q in C.quoted(EXP[exp], new)):
        got.add("C2")
    if exp != "MS03-SUITE" and C.verdicts(new)[0]:
        got.add("C4")
    ok = got == want
    bad += not ok
    print(f"{'ok  ' if ok else 'BAD '} {exp:<10} {name:<68} fails: {', '.join(sorted(got)) or 'none'}")


def add(k, v, i=0):
    def f(d):
        x = d[k].astype(float)
        x.flat[i] += v                  # .flat, because reshape(-1) of a MATLAB-ordered array is a copy
        assert not np.array_equal(x, d[k])
        d[k] = x
    return f


def put(k, v):
    return lambda d: d.__setitem__(k, v)


SLX = "M3_DISC.metadata.slx_status"
print("Allowed differences")
check("no change", "MS03-SUITE", lambda d: None, set())
check("one torque sample moves by 5e-7 N m", "MS03-SUITE", add(S + "SIN_100kN.tau_hat_B", 5e-7, 900), set())
check("noisy CovFric moves by one sample", "MS03-SUITE", add(S + "NOISY_RESOLVER.coverage.CovFricPct_q3", 100 / 751), set())
check("the same status text with a Linux path", "MS03-SUITE",
      put(SLX, 'Created "/tmp/r0wt_x/M3/model/M3_DiscreteObserver_30Hz.slx" with Atomic Subsystem M3_GMO_30Hz (SampleTime = 1/30 s).'), set())
check("Linux separators in the data path", "MS03-IND1", put("R.data_file", OLD["MS03-IND1"]["R.data_file"].replace("\\", "/")), set())
check("G1 difference 1e-13, new stamp and MATLAB version", "MS03-IND1",
      lambda d: (put("R.G1.detail.relKF", np.array([[1e-13]]))(d), put("R.stamp", "x")(d), put("R.matlab", "26.2 (R2026b)")(d)), set())
print("Planted errors")
check("one torque sample moves by 2e-6 N m", "MS03-SUITE", add(S + "SIN_100kN.tau_hat_B", 2e-6, 900), {"C3"})
check("NaN in one estimate", "MS03-SUITE", add(S + "SIN_100kN.tau_hat_KF", float("nan"), 7), {"C3"})
check("noisy CovFric moves by three samples", "MS03-SUITE", add(S + "NOISY_RESOLVER.coverage.CovFricPct_q3", -300 / 751), {"C3"})
check("another coverage moves by one sample", "MS03-SUITE", add(S + "SIN_100kN.coverage.CovLagPct_q3", 100 / 751), {"C2", "C3"})
check("KF rmse 1.356 -> 1.366 N m", "MS03-SUITE", add(S + "ZERO_LOAD.kf_gmo.rmse_q3_Nm", 0.01), {"C2", "C3"})
check("Simulink step skipped (other status text)", "MS03-SUITE", put(SLX, "Standalone discrete execution mode"), {"C1"})
check("a field is missing", "MS03-SUITE", lambda d: d.pop(S + "SIN_100kN.sigma_kf"), {"C1"})
check("an unknown field appears", "MS03-SUITE", put("M3_DISC.extra", np.array([[1.0]])), {"C1"})
check("one sample fewer", "MS03-IND1", lambda d: put("R.results.E0.t", d["R.results.E0.t"][:-1])(d), {"C1"})
check("another commit", "MS03-IND1", put("R.commit", "0" * 40), {"C1"})
check("another data file", "MS03-IND1", put("R.G2.md5", "0" * 32), {"C1"})
check("dirty tree", "MS03-IND1", put("R.dirty", np.array([[True]])), {"C3", "C4"})
check("a prediction refuted", "MS03-IND1", put("R.predictions.P2", np.array([[False]])), {"C3", "C4"})
check("wrong-parameter bias moves by 1 N", "MS03-IND1", add("R.results.E0.mismatch.B_bias_kN", 1e-3), {"C2", "C3"})
check("G1 difference 2e-9 (script limit 1e-9)", "MS03-IND1", put("R.G1.detail.relB", np.array([[2e-9]])), {"C3"})
check("other random numbers in N1 (1 N)", "MS04-IND1", add("R.results.E0.N1.FyB", 1.0, 500), {"C3"})
check("G3 difference 2e-6 N (script limit 1e-6)", "MS04-IND1", put("R.results.E0.N0.G3diff_N", np.array([[0, 2e-6]])), {"C3"})

print("C0: which file is taken as the new one")
exp, o = EXP["MS03-IND1"], EXP["MS03-IND1"]["outputs"]
for name, extra, field, val, want in (("complete", 0, None, None, 0), ("file older than the run", 0, "written_this_run", "0", 3),
                                      ("copy not verified", 0, "copy_ok", "0", 3), ("file changed after the copy", 0, "md5_worktree", "0" * 32, 3),
                                      ("two results files", 1, None, None, 1), ("nothing written", -1, None, None, 3)):
    t, man = Path(tempfile.mkdtemp()), {}
    d = t / exp["id"] / o[0]["dir"]; d.mkdir(parents=True)
    for n in [] if extra < 0 else ["MS03_IND1_20270101_000000.mat", "MS03_IND1_20270101_000000.png", "MS03_IND1_log_20270101_000000.txt"]:
        (d / n).write_text(n)
        man[(exp["id"], f"{o[0]['dir']}/{n}")] = {"written_this_run": "1", "copy_ok": "1", "md5_worktree": hashlib.md5(n.encode()).hexdigest()}
    if extra > 0:
        (d / "MS03_IND1_20270101_000001.mat").write_text("x")
    if field:
        for r in man.values():
            r[field] = val
    n = len(C.locate(exp, t, man)[1])
    bad += n != want
    print(f"{'ok  ' if n == want else 'BAD '} {name:<79} C0 failures: {n}")
print(f"\n{'ALL TESTS AS EXPECTED' if not bad else str(bad) + ' TEST(S) NOT AS EXPECTED'}")
sys.exit(bool(bad))
