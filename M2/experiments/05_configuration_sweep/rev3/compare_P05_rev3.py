#!/usr/bin/env python3
"""Compare the MS02P05 rev3 run (MATLAB R2026b) with the 18 Nov run (R2025b), value by value.

Spec: M2/experiments/05_configuration_sweep/rev3/SPEC.md, section 7 (fixed before the run).
Read-only: the archived files are read from git at the archive commit, the new files from the
rev3 folder; it writes only into the report folder.

    python3 -I M2/experiments/05_configuration_sweep/rev3/compare_P05_rev3.py --lock <lock commit>
    python3 -I .../compare_P05_rev3.py --lock <c> --new-dir DIR --report DIR   # other folders (tests)

Gates (SPEC.md section 7):
  K0 complete    the 19 files the rev3 script writes are all present, under one stamp
  K1 verdicts    every acceptance and prediction flag of the new summary file is true
  K2 numbers     every number of the summary file within 1e-9 x the archived largest |value| of that
                 field (exact where that is 0); fields made of round-off are reported only
  K3 signals     every R.sig channel of the 12 Simscape files within the R0 bounds of compare_R0.py
                 (1e-9 x peak; residuals 1e-14 x peak of the measured channel); R.t within 1e-12 s
  K4 structure   same fields, shapes and strings (the new stamp read as the old one), except the
                 rev3 additions and the strings that record when, where and by what; run settings
                 (R.opt, R.params) exactly equal; the new summary records the lock commit
Reported, not gates: the read-back table against the R2025b file (class X), the baseline run against
the R0 batch's MS02P02-rev2 case A (same model, settings and platform), bit-identity, the log summary.
"""
import argparse
import csv
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.dont_write_bytecode = True   # leave no __pycache__ in the repository
sys.path.insert(0, str(ROOT / "registry" / "tools"))
sys.path.insert(0, str(ROOT / "reproduction" / "R0_2026b_M1M2"))
import matflat  # noqa: E402
import compare_R0 as c0  # noqa: E402  (compare_flat and the R0 signal bounds; the file is not changed)

ARCH_COMMIT = "d28d698195ca8ded70fd682f899220381fb65b20"   # results(m2): MS02P05 run 20261118_145954
ARCH_STAMP = "20261118_145954"
ARCH_DIR = "M2/experiments/05_configuration_sweep/rev2"
R0_P02A = ROOT / "reproduction/R0_2026b_M1M2/out/MS02P02-rev2/MS02P02_rev2_A.mat"
SPOTS = ["q3m40_d4_7p3", "q3m20_d4_7p3", "q3m10_d4_7p3", "q3m3_d4_7p3", "q3p0_d4_7p3",
         "q3p10_d4_7p3", "q3p20_d4_7p3", "q3p45_d4_7p3", "q3p0_d4_4p5", "q3p0_d4_8p5"]
REL = 1e-9  # K2: summary numbers

# Strings that record when, where and by what (compare_R0.VOLATILE) plus the run stamp and saved paths.
c0.VOLATILE |= {"stamp", "file"}
# Summary fields made of floating-point round-off: reported, not gated (SPEC.md section 7).
ROUNDOFF = [r"R\.maps\.det_closed_reldiff", r"R\.predictions\.P3\.d4_dependence",
            r"R\.acc_d\.table\.reldiff\(\d+\)", r"R\.spot\.(intercept|oneMinusR2|relMaxErr|rel)\(\d+\)"]
# Flags that must be true in the new summary (K1).
FLAGS = [r"R\.allAcceptancePass", r"R\.acc_[abcd]\.pass", r"R\.acc_a\.(readback_identical|control_differs|"
         r"control_slopes_ok)", r"R\.predictions\.P[1-6]\.holds", r"R\.spot\.pass\(\d+\)"]
# Class X: the printed read-back table. rev3 compares with a different reference, so it is reported.
CLASS_X = [r"R\.acc_a\.table\(\d+\)"]
# Fields only rev3 writes (expected additions; SPEC.md section 3).
ADDED = [r"R\.acc_a\.(reference|reference_md5|signals_identical_to_reference|identical_to_R2025b_file)",
         r"R\.acc_a\.table_R2025b_file\(\d+\)", r"R\.opt\.(FxFrequency|FxPhase)"]
# rev3 additions the new summary must hold (K4).
REQUIRED = ["R.acc_a.reference", "R.acc_a.reference_md5", "R.acc_a.signals_identical_to_reference",
            "R.acc_a.identical_to_R2025b_file"]


def match(k, pats):
    return any(re.fullmatch(p, k) for p in pats)


def names(stamp):
    """The 19 files of a rev3 run (18 as in the archive, plus the baseline run)."""
    n = [f"MS02P05_{stamp}.mat", f"MS02P05_log_{stamp}.txt", f"MS02P05_{stamp}_readback.mat",
         f"MS02P05_{stamp}_control_Aq3_10.mat", f"MS02P05_{stamp}_baseline.mat"]
    n += [f"MS02P05_{stamp}_spot_{s}.mat" for s in SPOTS]
    n += [f"MS02P05_map{i}_{stamp}.png" for i in range(1, 5)]
    return n


def normalise(flat, new_stamp):
    """Read the new run's stamp as the archived one inside strings (case names carry the stamp)."""
    return {k: (v.replace(new_stamp, ARCH_STAMP) if isinstance(v, str) else v) for k, v in flat.items()}


def archived(name, tmp):
    p = Path(tmp) / name
    p.write_bytes(subprocess.run(["git", "-C", str(ROOT), "show", f"{ARCH_COMMIT}:{ARCH_DIR}/{name}"],
                                 check=True, capture_output=True).stdout)
    return p


def compare_summary(a, b, lock):
    """K1, K2, K4 for the summary file. a archived, b new (normalised)."""
    k1, k2, k4, xrep, rows = [], [], [], [], []
    for k in sorted(b):
        if match(k, FLAGS) and not bool(np.asarray(b[k]).all()):
            k1.append(f"{k} is false")
    for k in sorted(set(a) | set(b)):
        if k in b and k not in a and not match(k, ADDED):
            k4.append(f"field {k} only in the new file")
        if k in a and k not in b:
            k4.append(f"field {k} missing in the new file")
    for k in REQUIRED:
        if k not in b:
            k4.append(f"rev3 field {k} missing in the new file")
    if b.get("R.commit") != lock:
        k4.append(f"R.commit {b.get('R.commit')!r} is not the lock commit {lock}")
    keep = [k for k in set(a) & set(b) if k != "R.commit" and not match(k, CLASS_X)]
    r, c1, _, _ = c0.compare_flat({k: a[k] for k in keep}, {k: b[k] for k in keep}, "summary")
    k4 += c1
    for row in r:
        k = row["field"]
        if row["gate"] == "reported" and not match(k, FLAGS):
            if match(k, ROUNDOFF):
                row["gate"] = "round-off"
            elif row["max_abs_diff"] != "":
                bound = REL * float(row["scale"])
                row.update(gate="K2", bound=f"{bound:.3e}", ok=int(float(row["max_abs_diff"]) <= bound))
                if not row["ok"]:
                    k2.append(f"{k} max |diff| {row['max_abs_diff']} > {bound:.3e}")
        rows.append(row)
    for k in sorted(k for k in set(a) & set(b) if match(k, CLASS_X)):
        if a[k] != b[k]:
            xrep.append(f"{k}: {a[k]!r} -> {b[k]!r}")
    return k1, k2, k4, xrep, rows


def compare_run(a, b, name):
    """K3, K4 for one recover_load file."""
    a = {k: v for k, v in a.items()}
    k4 = [f"{name}: field {k} only in the new file" for k in set(b) - set(a) if not match(k, ADDED)]
    k4 += [f"{name}: field {k} missing in the new file" for k in set(a) - set(b)]
    keep = set(a) & set(b)
    rows, c1, c3, bit = c0.compare_flat({k: a[k] for k in keep}, {k: b[k] for k in keep}, name)
    k4 += c1
    for row in rows:
        if re.match(r"R\.(opt|params)\.", row["field"]) and row["kind"] != "str" and not row["exact"]:
            k4.append(f"{name}: setting {row['field']} differs ({row['max_abs_diff']})")
    return c3, k4, rows, bit


def log_summary(txt):
    m = re.search(r"SUMMARY \(\d{8}_\d{6}\) ===\n(.*?)OVERALL acceptance: (\w+)", txt, flags=re.S)
    if not m:
        return None
    pairs = re.findall(r"^\s+(\(\w\)[^\n]*?|prediction P\d)\s{2,}(PASS|FAIL|HOLDS|REFUTED|not run)\s*$",
                       m.group(1), flags=re.M)
    return [(p.strip(), v) for p, v in pairs] + [("OVERALL", m.group(2))]


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--lock", required=True, help="the lock commit the rev3 run was made at")
    ap.add_argument("--new-dir", default=str(HERE))
    ap.add_argument("--report", default=str(HERE / "comparison"))
    ap.add_argument("--r0-p02a", default=str(R0_P02A))
    o = ap.parse_args(argv)
    new_dir, rep = Path(o.new_dir), Path(o.report)
    logs = sorted(new_dir.glob("MS02P05_log_*.txt"))
    if len(logs) != 1:
        raise SystemExit(f"expected one MS02P05_log_<stamp>.txt in {new_dir}, found {len(logs)}")
    stamp = re.fullmatch(r"MS02P05_log_(\d{8}_\d{6})\.txt", logs[0].name).group(1)
    want = names(stamp)
    k0 = [f"missing: {n}" for n in want if not (new_dir / n).is_file()]
    others = sorted(p.name for p in new_dir.glob("MS02P05_*") if p.name not in want)
    k0 += [f"unexpected file: {n}" for n in others]
    G = {g: [] for g in ("K0", "K1", "K2", "K3", "K4")}
    G["K0"] = k0
    allrows, bits, xrep = [], {}, []
    with tempfile.TemporaryDirectory() as tmp:
        a = matflat.load(archived(f"MS02P05_{ARCH_STAMP}.mat", tmp))
        f = new_dir / f"MS02P05_{stamp}.mat"
        if f.is_file():
            b = normalise(matflat.load(f), stamp)
            k1, k2, k4, xrep, rows = compare_summary(a, b, o.lock)
            G["K1"] += k1; G["K2"] += k2; G["K4"] += k4
            allrows += [dict(r, file=f.name) for r in rows]
        runs = ["readback", "control_Aq3_10"] + [f"spot_{s}" for s in SPOTS]
        for r in runs:
            f = new_dir / f"MS02P05_{stamp}_{r}.mat"
            if not f.is_file():
                continue
            a = matflat.load(archived(f"MS02P05_{ARCH_STAMP}_{r}.mat", tmp))
            b = normalise(matflat.load(f), stamp)
            c3, k4, rows, bit = compare_run(a, b, f.name)
            G["K3"] += c3; G["K4"] += k4; bits[f.name] = bit
            allrows += rows
        rep_base, base_bit = [], None
        f = new_dir / f"MS02P05_{stamp}_baseline.mat"
        if f.is_file() and Path(o.r0_p02a).is_file():
            r_, c1_, c3_, base_bit = c0.compare_flat(matflat.load(o.r0_p02a), matflat.load(f), "baseline vs R0 P02rev2 A")
            sig = [x for x in r_ if x["field"].startswith("R.sig.") or x["field"] == "R.t"]
            rep_base = [f"{len(sig)} fields (the R.sig channels and R.t); identical: {sum(x['exact'] for x in sig)}; "
                        f"within the R0 bounds: {sum(x['ok'] for x in sig)}"] + c1_ + c3_
        old_log = subprocess.run(["git", "-C", str(ROOT), "show", f"{ARCH_COMMIT}:{ARCH_DIR}/MS02P05_log_{ARCH_STAMP}.txt"],
                                 check=True, capture_output=True, text=True).stdout
    new_log = logs[0].read_text(encoding="utf-8", errors="replace")
    ls_old, ls_new = log_summary(old_log), log_summary(new_log)
    rep.mkdir(parents=True, exist_ok=True)
    cols = ["file", "field", "kind", "shape", "exact", "max_abs_diff", "scale", "bound", "gate", "ok"]
    with open(rep / "fields.csv", "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=cols, extrasaction="ignore")
        w.writeheader()
        w.writerows(allrows)
    verdict = {g: ("PASS" if not v else "FAIL") for g, v in G.items()}
    ok = all(not v for v in G.values())
    L = [f"# MS02P05 rev3 against the 18 Nov run: comparison", "",
         f"New run stamp `{stamp}`, lock commit `{o.lock}`; archive `{ARCH_STAMP}` at `{ARCH_COMMIT[:7]}`.", "",
         "| K0 complete | K1 verdicts | K2 summary numbers | K3 signals | K4 structure | Reproduced |",
         "|---|---|---|---|---|---|",
         "| " + " | ".join(verdict[g] for g in G) + f" | **{'yes' if ok else 'no'}** |", ""]
    for g, v in G.items():
        if v:
            L += [f"## {g} failures", ""] + [f"- {x}" for x in v] + [""]
    k2rows = [r for r in allrows if r.get("gate") == "K2"]
    if k2rows:
        worst = max(k2rows, key=lambda r: float(r["max_abs_diff"]) / max(float(r["bound"]), 1e-300)
                    if float(r["bound"]) > 0 else (0.0 if float(r["max_abs_diff"]) == 0 else float("inf")))
        L += [f"- K2: {len(k2rows)} summary fields; identical: {sum(r['exact'] for r in k2rows)}; closest to its bound: "
              f"`{worst['field']}` {worst['max_abs_diff']} (bound {worst['bound']})"]
    k3rows = [r for r in allrows if r.get("gate") == "C3"]
    if k3rows:
        worst = max(k3rows, key=lambda r: float(r["max_abs_diff"]) / float(r["bound"]) if float(r["bound"]) > 0 else 0)
        L += [f"- K3: {len(k3rows)} signals; identical: {sum(r['exact'] for r in k3rows)}; closest to its bound: "
              f"{worst['file']} `{worst['field']}` {worst['max_abs_diff']} (bound {worst['bound']})"]
    L += [f"- Bit-identical Simscape files: {sum(bits.values())} of {len(bits)}", ""]
    L += ["## Reported, not gates", "", "Class X, the printed read-back table (rev3 compares with a different reference):", ""]
    L += [f"- {x}" for x in xrep] or ["- no difference"]
    L += ["", "Baseline run against the R0 batch's MS02P02-rev2 case A (same model, settings and platform):", ""]
    L += [f"- {x}" for x in rep_base] or ["- not compared (file missing)"]
    L += ["", "Log summary block, archived -> new:", ""]
    if ls_old and ls_new:
        L += [f"- {p}: {v}" + ("" if (p, v) in ls_old else "  (archived: "
              + ", ".join(v2 for p2, v2 in ls_old if p2 == p) + ")") for p, v in ls_new]
    else:
        L += ["- summary block not found"]
    (rep / "summary.md").write_text("\n".join(L) + "\n", encoding="utf-8")
    print("\n".join(L))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
