#!/usr/bin/env python3
"""List the fields of a .mat file, or find where a number is stored.

    python3 -I registry/tools/find_value.py FILE.mat               # list every field
    python3 -I registry/tools/find_value.py FILE.mat 21.90 0.005   # fields within 0.5 % of 21.90

Read-only. Use it when adding a RESULTS.json check: the number in claims.md must be
found in the archived .mat, and the check must name that field.
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import matflat  # noqa: E402


def main():
    flat = matflat.load(sys.argv[1])
    if len(sys.argv) == 2:
        for k, v in flat.items():
            desc = repr(v)[:70] if isinstance(v, str) else f"{v.dtype} {v.shape}"
            if not isinstance(v, str) and v.size == 1:
                desc += f" = {v.item()!r}"
            print(f"{k}: {desc}")
        return
    target = float(sys.argv[2])
    rtol = float(sys.argv[3]) if len(sys.argv) > 3 else 1e-3
    for k, v in flat.items():
        if isinstance(v, str) or v.dtype.kind not in "fiub" or v.size == 0:
            continue
        a = np.asarray(v, dtype=float).flatten(order="F")
        for scale in (1, 1e-3, 1e3, 100, 0.01):
            hit = np.nonzero(np.abs(a * scale - target) <= rtol * abs(target))[0]
            for i in hit[:5]:
                print(f"{k}[{i + 1}] = {a[i]!r}" + (f"  (x{scale:g})" if scale != 1 else "") + f"  size {v.shape}")


if __name__ == "__main__":
    main()
