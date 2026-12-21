#!/usr/bin/env python3
"""Tests of compare_P05_rev3.py (SPEC.md section 7): planted differences in the archived files.

    python3 -I M2/experiments/05_configuration_sweep/rev3/test_compare_P05_rev3.py
Each test changes one value of an archived file in memory, compares it with the unchanged file,
and checks that the right gate fails (or, for a change inside its bound, that nothing fails).
"""
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import compare_P05_rev3 as cp  # noqa: E402

LOCK = "0123456789abcdef0123456789abcdef01234567"   # stands for the lock commit
NEW = "20991231_000000"


def load(name, tmp):
    return cp.matflat.load(cp.archived(name, tmp))


def as_new(flat):
    """The archived summary as a rev3 run would write it: rev3 fields, lock commit, new stamp."""
    b = {k: (v.replace(cp.ARCH_STAMP, NEW) if isinstance(v, str) else v) for k, v in flat.items()}
    b.update({"R.acc_a.reference": "M2_LoadInjection run in this session (rev3)",
              "R.acc_a.reference_md5": "f17dcb99da107e28bae416fc79d4f5ec",
              "R.acc_a.signals_identical_to_reference": np.array([[True]]),
              "R.acc_a.identical_to_R2025b_file": np.array([[False]]), "R.commit": LOCK})
    return cp.normalise(b, NEW)


def bump(flat, key, idx, delta):
    v = np.array(flat[key], dtype=float, copy=True)
    v.flat[idx] += delta
    flat[key] = v


def main():
    results = []
    with tempfile.TemporaryDirectory() as tmp:
        A = load(f"MS02P05_{cp.ARCH_STAMP}.mat", tmp)
        S = load(f"MS02P05_{cp.ARCH_STAMP}_spot_q3p0_d4_7p3.mat", tmp)

        def summ(title, change, expect):
            b = as_new(A)
            change(b)
            k1, k2, k4, x, _ = cp.compare_summary(A, b, LOCK)
            got = {"K1": bool(k1), "K2": bool(k2), "K4": bool(k4)}
            ok = got == expect
            results.append((title, ok, "; ".join((k1 + k2 + k4)[:2]) or "no failure"))

        def run(title, change, expect):
            b = cp.normalise({k: (v.replace(cp.ARCH_STAMP, NEW) if isinstance(v, str) else v)
                              for k, v in S.items()}, NEW)
            change(b)
            c3, k4, _, bit = cp.compare_run(S, b, "spot_q3p0_d4_7p3")
            got = {"K3": bool(c3), "K4": bool(k4)}
            ok = got == expect
            results.append((title, ok, "; ".join((c3 + k4)[:2]) or f"no failure (bit-identical {bit})"))

        none = {"K1": False, "K2": False, "K4": False}
        summ("summary, rev3 form of the archive itself", lambda b: None, none)
        pk = float(np.max(np.abs(A["R.maps.det"])))
        summ("det, one cell + 2e-9 x peak", lambda b: bump(b, "R.maps.det", 500, 2e-9 * pk), dict(none, K2=True))
        summ("det, one cell + 5e-10 x peak (inside the bound)", lambda b: bump(b, "R.maps.det", 500, 5e-10 * pk), none)
        summ("theta_W, one cell + 1e-6 deg", lambda b: bump(b, "R.maps.thetaW_deg", 1234, 1e-6), dict(none, K2=True))
        summ("P5 E2 bound + 1e-6 m/s^2", lambda b: bump(b, "R.predictions.P5.E2_ms2", 0, 1e-6), dict(none, K2=True))
        summ("spot 1-R^2 changed (round-off field: reported only)",
             lambda b: bump(b, "R.spot.oneMinusR2(3)", 0, 1e-26), none)
        summ("(b) flag false", lambda b: b.__setitem__("R.acc_b.pass", np.array([[False]])), dict(none, K1=True))
        summ("spot 7 pass false", lambda b: b.__setitem__("R.spot.pass(7)", np.array([[False]])), dict(none, K1=True))
        summ("commit is not the lock commit", lambda b: b.__setitem__("R.commit", "15d918e"), dict(none, K4=True))
        summ("model MD5 string changed", lambda b: b.__setitem__("R.model_md5", "0" * 32), dict(none, K4=True))
        summ("rev3 field missing", lambda b: b.pop("R.acc_a.reference"), dict(none, K4=True))
        summ("printed read-back table differs (class X: reported only)",
             lambda b: b.__setitem__("R.acc_a.table(22)", "7.673420e-24"), none)
        summ("spot table dropped (spots not run)", lambda b: [b.pop(k) for k in list(b) if k.startswith("R.spot.")],
             dict(none, K4=True))
        nn = {"K3": False, "K4": False}
        pt = float(np.max(np.abs(S["R.sig.tau3_meas"])))
        run("spot file, unchanged but for the stamp", lambda b: None, nn)
        run("tau3_meas + 2e-9 x peak", lambda b: bump(b, "R.sig.tau3_meas", 100, 2e-9 * pt), dict(nn, K3=True))
        run("tau3_meas + 5e-10 x peak (inside the bound)", lambda b: bump(b, "R.sig.tau3_meas", 100, 5e-10 * pt), nn)
        run("e_tau3 + 1e-7 N m", lambda b: bump(b, "R.sig.e_tau3", 100, 1e-7), dict(nn, K3=True))
        run("time base + 1e-9 s", lambda b: bump(b, "R.t", 10, 1e-9), dict(nn, K3=True))
        run("setting R.opt.Amplitude + 1 N", lambda b: bump(b, "R.opt.Amplitude", 0, 1.0), dict(nn, K4=True))
        run("case name differs beyond the stamp",
            lambda b: b.__setitem__("R.case", b["R.case"] + "_x"), dict(nn, K4=True))
        run("host and MATLAB version differ (volatile)",
            lambda b: b.update({"R.prov.host": "", "R.prov.matlab": "26.2"}), nn)
        run("recover_load's two new empty options (rev3 addition)",
            lambda b: b.update({"R.opt.FxFrequency": np.zeros((0, 0)), "R.opt.FxPhase": np.zeros((0, 0))}), nn)
    n = sum(ok for _, ok, _ in results)
    print("| Test | Result | What the tool reported |\n|---|---|---|")
    for t, ok, msg in results:
        print(f"| {t} | {'as expected' if ok else 'NOT AS EXPECTED'} | {msg[:110]} |")
    print(f"\n{n} of {len(results)} tests as expected.")
    return 0 if n == len(results) else 1


if __name__ == "__main__":
    sys.exit(main())
