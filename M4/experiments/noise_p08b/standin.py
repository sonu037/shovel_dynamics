"""MS04-NOISE: stand-in data for design, predictions and script tests. NOT the Simscape data.

    python -I standin.py OUTDIR        writes standin_{E0,E1}_{sine,impact}.npz (30 Hz samples)
The plant is the closed-loop analytic plant of MS02-HLOAD (hload_predict.py), which reproduced the Simscape results of
MS02P08B to all printed decimals. It has the same equations as the estimators, so nothing computed from it is a result.
"""
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "M2/experiments/08_held_out/hload"))
import hload_predict as H  # noqa: E402

PULSE_START, RAMP, HOLD, FIMP = (10, 18, 26, 34, 42, 50), (0.05, 0.5) * 3, 2.0, 50e3


def pulses(t):
    """Six 50 kN trapezoids: ramp up, 2 s hold, ramp down; ramps alternate 0.05 s and 0.5 s."""
    x = [0.0] + [v for s, r in zip(PULSE_START, RAMP) for v in (s, s + r, s + r + HOLD, s + 2 * r + HOLD)] + [65.0]
    y = [0.0] + [0.0, FIMP, FIMP, 0.0] * len(RAMP) + [0.0]
    return np.interp(t, x, y)


def one(a):
    case, load, out = a
    add = pulses if load == "impact" else (lambda t: 0.0 * t)
    H.forces = lambda t, L: (100e3 * np.sin(2 * np.pi / 9 * t) + add(t), 0.0 * t)
    S = H.simulate(case, None, trim=0.0, rtol=1e-9, atol=1e-9)
    np.savez(Path(out) / f"standin_{case}_{load}.npz", **{k: S[k][::10] for k in ("t", "q", "qd", "d", "dd", "u3", "u4", "Fy")})
    return case, load, len(S["t"][::10])


if __name__ == "__main__":
    with Pool(4) as p:
        for r in p.imap(one, [(c, l, sys.argv[1]) for c in ("E0", "E1") for l in ("sine", "impact")]):
            print(*r)
