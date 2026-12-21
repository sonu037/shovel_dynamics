#!/usr/bin/env python3
"""Compare the R0 outputs (MATLAB R2026b) with the archived outputs (R2025b), value by value.

Spec: reproduction/R0_2026b_M1M2/SPEC.md ("How the comparison is made"). Read-only: it reads the
archived files from git at the given commit and the new files from out/<ID>/, and writes only into
the report folder.

    python3 -I reproduction/R0_2026b_M1M2/compare_R0.py --commit <spec commit>            # the R0 comparison
    python3 -I reproduction/R0_2026b_M1M2/compare_R0.py --commit <c> --self-test          # archive against itself
    python3 -I reproduction/R0_2026b_M1M2/compare_R0.py --pair OLD.mat NEW.mat            # one pair, every field

Gates, per experiment (all fixed in SPEC.md before the run):
  C1 structure   same field paths and shapes; strings equal except the VOLATILE ones (date, commit, ...)
  C2 registry    the registry/RESULTS.json checks of the experiment, on the new file, with the R0 rules below
  C3 signals     every R.sig channel within its bound; R.t and the M1 time grid within their bounds
  C4 verdicts    every gate and prediction flag the script stores (S.G1, S.G2, S.pass.*) is true,
                 except the class X flags, which compare with a file made on R2025b and are only reported
  C0 complete    every expected output was written by this run (MANIFEST.csv)
"""
import argparse
import csv
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "registry" / "tools"))
import matflat  # noqa: E402

# Strings that record when, where and by what a file was made. They are expected to differ.
# md5_M1, md5_M1C: run_M1_closure.m computes them with Windows certutil, absent on Linux (SPEC.md).
# gitCommit, gitDirty: recover_load.m asks git in the working folder, which is not a repository.
# "commit" is NOT volatile: each script records the commit it ran at, and the driver runs it at the
# archived run's commit, so the new string must equal the archived one (C1 checks it).
VOLATILE = {"date", "matlab", "timestamp", "host", "script", "OutDir", "gitCommit",
            "gitDirty", "md5_M1", "md5_M1C"}

SIG_REL = 1e-9        # physics signals: |difference| <= 1e-9 x archived peak of that signal
RES_REL = 1e-14       # residual signals: |difference| <= 1e-14 x archived peak of the measured channel
T_ABS = 1e-12         # M2 output times [s]
GRID_ABS = 1e-9       # M1 solver time grid [s]
ROUNDOFF_BOUND = 1e-8  # N m; the bound the original specs set for a round-off floor (P01 B1, P03 P3)

# Registry entries whose archived value contains floating-point round-off (SPEC.md, "Registry numbers").
#   'det+roundoff': damping-rounding value plus round-off; |new - archived| <= 1e-14 x peak |tau3_meas|
#   'roundoff'    : round-off floor alone; new value <= 1e-8 N m
R0_RULES = {
    "R003": ("det+roundoff", "MS02P01_rev2_A.mat"),
    "R004": ("roundoff", None),
    "R011": ("det+roundoff", "MS02P03_rev2_ORIG_10kN.mat"),
    "R012": ("roundoff", None),
}


def git(*args):
    return subprocess.run(["git", "-C", str(ROOT), *args], check=True, capture_output=True).stdout


def num(v):
    a = np.asarray(v, dtype=float).reshape(-1)
    if a.size != 1:
        raise ValueError(f"expected one number, found {a.size}")
    return float(a[0])


def leaf(key):
    return re.sub(r"\(\d+\)", "", key).split(".")[-1]


def compare_flat(a, b, name):
    """Every field of two flattened .mat files. Returns rows and the C1/C3 results."""
    rows, c1, c3 = [], [], []
    for k in sorted(set(a) - set(b)):
        c1.append(f"{name}: field {k} missing in the new file")
    for k in sorted(set(b) - set(a)):
        c1.append(f"{name}: field {k} only in the new file")
    for k in sorted(set(a) & set(b)):
        va, vb = a[k], b[k]
        if isinstance(va, str) != isinstance(vb, str):
            # Amendment 3 (SPEC.md section 17): matflat reads an empty char array of a v7.3 file as an
            # empty numeric array, so an empty string (R.prov.host on MATLAB Online) arrives as an array.
            # Opposite a string, an empty array is the empty string; a non-empty one is a C1 difference.
            ea, eb = (v if isinstance(v, str) else ("" if np.asarray(v).size == 0 else None) for v in (va, vb))
            if ea is None or eb is None:
                c1.append(f"{name}: {k} is a string in one file and a number in the other")
                rows.append(dict(file=name, field=k, kind="str", shape="", exact=0, max_abs_diff="",
                                 scale="", bound="", gate="C1", ok=0))
                continue
            va, vb = ea, eb
        if isinstance(va, str) or isinstance(vb, str):
            same = va == vb
            if not same and leaf(k) not in VOLATILE:
                c1.append(f"{name}: string {k} differs: {va!r} -> {vb!r}")
            rows.append(dict(file=name, field=k, kind="str", shape="", exact=int(same), max_abs_diff="",
                             scale="", bound="", gate="C1" if leaf(k) not in VOLATILE else "volatile",
                             ok=int(same or leaf(k) in VOLATILE)))
            continue
        va, vb = np.asarray(va), np.asarray(vb)
        if va.shape != vb.shape:
            c1.append(f"{name}: {k} shape {va.shape} -> {vb.shape}")
            rows.append(dict(file=name, field=k, kind=va.dtype.kind, shape=str(va.shape), exact=0,
                             max_abs_diff="", scale="", bound="", gate="C1", ok=0))
            continue
        fa, fb = va.astype(float), vb.astype(float)
        exact = bool(np.array_equal(fa, fb, equal_nan=True))
        with np.errstate(invalid="ignore"):
            d = np.abs(fa - fb)
        both_nan = np.isnan(fa) & np.isnan(fb)
        d[both_nan] = 0.0
        mad = float(np.nanmax(d)) if d.size else 0.0
        if np.isnan(d).any():
            mad = float("inf")              # NaN on one side only
        scale = float(np.nanmax(np.abs(fa))) if fa.size and not np.isnan(fa).all() else 0.0
        gate, bound = "reported", None
        m = re.fullmatch(r"R\.sig\.(\w+)", k)
        if m:
            gate = "C3"
            ch = m.group(1)
            if ch in ("e_tau3", "e_f4"):
                meas = "R.sig.tau3_meas" if ch == "e_tau3" else "R.sig.f4_meas"
                bound = RES_REL * float(np.max(np.abs(np.asarray(a[meas], dtype=float))))
            else:
                bound = SIG_REL * scale
        elif k == "R.t":
            gate, bound = "C3", T_ABS
        elif k == "S.t_grid":
            gate, bound = "C3", GRID_ABS
        ok = 1 if bound is None else int(mad <= bound)
        if gate == "C3" and not ok:
            c3.append(f"{name}: {k} max |diff| {mad:.3e} > bound {bound:.3e}")
        rows.append(dict(file=name, field=k, kind=va.dtype.kind, shape=str(va.shape), exact=int(exact),
                         max_abs_diff=f"{mad:.6e}", scale=f"{scale:.6e}",
                         bound="" if bound is None else f"{bound:.3e}", gate=gate, ok=ok))
    bit = not c1 and all(r["exact"] for r in rows if r["gate"] != "volatile")
    return rows, c1, c3, bit


def registry_checks(reg, exp, flats_old, flats_new):
    """C2: the registry checks of one experiment, evaluated on the new files with the R0 rules."""
    out = []
    for e in reg["entries"]:
        if e["exp_id"] != exp["id"]:
            continue
        rid, c = e["id"], e["check"]
        f = Path(c["file"]).name
        if f not in flats_new:
            out.append((rid, False, f"new file {f} not available"))
            continue
        new, old = flats_new[f], flats_old[f]
        rule = R0_RULES.get(rid, ("registered", None))[0]
        try:
            if c["type"] == "value":
                got = num(matflat.value_at(new, c["field"]))
                ref = num(matflat.value_at(old, c["field"]))
                if "den" in c:
                    got /= num(matflat.value_at(new, c["den"]))
                    ref /= num(matflat.value_at(old, c["den"]))
                tol = c.get("atol", 0.0) + c.get("rtol", 0.0) * abs(c["value"])
                reg_ok = abs(got - c["value"]) <= tol
                if rule == "registered":
                    out.append((rid, reg_ok, f"{c['field']} = {got!r} (archived {ref!r}; registry {c['value']} +/- {tol:.3g})"))
                elif rule == "det+roundoff":
                    peakf = R0_RULES[rid][1]
                    peak = float(np.max(np.abs(np.asarray(flats_old[peakf]["R.sig.tau3_meas"], dtype=float))))
                    bound = RES_REL * peak
                    ok = abs(got - ref) <= bound
                    out.append((rid, ok, f"{c['field']} = {got!r}, archived {ref!r}, |diff| {abs(got - ref):.3e} "
                                         f"<= {bound:.3e} (1e-14 x peak tau3 {peak:.4g}); registered check "
                                         f"{'passes' if reg_ok else 'fails'}"))
                elif rule == "roundoff":
                    ok = got <= ROUNDOFF_BOUND
                    out.append((rid, ok, f"{c['field']} = {got!r} <= 1e-8 N m; archived {ref!r}; registered "
                                         f"check {'passes' if reg_ok else 'fails'}"))
            elif c["type"] in ("all_true", "all_false"):
                x = set(exp.get("x_gates") or [])
                fl = {k: v for k, v in new.items() if (k == c["field"] or k.startswith(c["field"] + "."))
                      and not isinstance(v, str)}
                keep = {k: v for k, v in fl.items() if leaf(k) not in x}
                vals = [bool(np.asarray(v).astype(bool).all()) for v in keep.values()]
                xs = ", ".join(f"{leaf(k)}={bool(np.asarray(v).all())}" for k, v in fl.items() if leaf(k) in x)
                ok = bool(vals) and all(vals)
                out.append((rid, ok, f"{c['field']}: {sum(vals)}/{len(vals)} true" + (f"; class X reported: {xs}" if xs else "")))
            elif c["type"] == "startswith":
                got = matflat.value_at(new, c["field"])
                out.append((rid, got.startswith(c["value"]), repr(got)))
        except (KeyError, ValueError, IndexError) as err:
            out.append((rid, False, f"cannot read: {err}"))
    return out


def verdict_flags(exp, flat):
    """C4: S.G1, S.G2 and S.pass.* of the summary; class X flags reported separately."""
    x = set(exp.get("x_gates") or [])
    bad, xs = [], []
    for k, v in flat.items():
        if isinstance(v, str):
            continue
        if re.fullmatch(r"S\.(G1|G2|pass\.\w+)", k):
            t = bool(np.asarray(v).all())
            if leaf(k) in x:
                xs.append(f"{leaf(k)}={'PASS' if t else 'FAIL'}")
            elif not t:
                bad.append(f"{k} is false")
    return bad, xs


def log_verdicts(old_txt, new_txt):
    """Lines whose PASS/FAIL words differ between the archived and the new log (same line order)."""
    tok = lambda s: re.findall(r"\b(PASS|FAIL)\b", s)  # noqa: E731
    o, n = old_txt.splitlines(), new_txt.splitlines()
    diffs = [f"line {i + 1}: {a.strip()[:90]!r} -> {b.strip()[:90]!r}"
             for i, (a, b) in enumerate(zip(o, n)) if tok(a) != tok(b)]
    if len(o) != len(n):
        diffs.append(f"line count {len(o)} -> {len(n)}")
    return diffs


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--commit", help="commit holding the archive and the spec (the R0 spec commit)")
    ap.add_argument("--out", default=str(HERE / "out"))
    ap.add_argument("--report", default=str(HERE / "comparison"))
    ap.add_argument("--self-test", action="store_true", help="use the archived files as the new files")
    ap.add_argument("--pair", nargs=2, metavar=("OLD", "NEW"))
    a = ap.parse_args()

    if a.pair:
        rows, c1, c3, bit = compare_flat(matflat.load(a.pair[0]), matflat.load(a.pair[1]), Path(a.pair[1]).name)
        for r in rows:
            print(f"{r['field']:45s} {r['kind']:3s} {r['shape']:10s} exact {r['exact']} "
                  f"max|d| {r['max_abs_diff']:>13s} bound {r['bound']:>10s} {r['gate']:8s} ok {r['ok']}")
        print("C1:", c1 or "PASS")
        print("C3:", c3 or "PASS")
        print("bit-identical:", bit)
        return 0 if not c1 and not c3 else 1

    cfg = json.loads(git("show", f"{a.commit}:reproduction/R0_2026b_M1M2/experiments.json"))
    reg = json.loads(git("show", f"{a.commit}:registry/RESULTS.json"))
    outdir, rep = Path(a.out), Path(a.report)
    rep.mkdir(parents=True, exist_ok=True)
    written = {}
    man = outdir / "MANIFEST.csv"
    if not a.self_test and man.exists():
        for r in csv.DictReader(open(man, encoding="utf-8")):
            written[(r["exp_id"], r["file"])] = r["written_this_run"] == "1" and r["copy_ok"] == "1"

    tmp = Path(tempfile.mkdtemp(prefix="r0cmp_"))
    allrows, summary, ok_all = [], [], True
    for exp in cfg["experiments"]:
        eid = exp["id"]
        flats_old, flats_new, c0, c1, c3, bits = {}, {}, [], [], [], []
        logs = []
        for f in exp["files"]:
            arch = tmp / f"{eid}__{f}"
            arch.write_bytes(git("show", f"{a.commit}:{exp['outdir']}/{f}"))
            new = arch if a.self_test else outdir / eid / f
            if not a.self_test and not written.get((eid, f), False):
                c0.append(f"{f} not written by this run (or copy not verified)")
            if not new.exists():
                c0.append(f"{f} missing in {new.parent}")
                continue
            if f.endswith(".txt"):
                logs = log_verdicts(arch.read_text(errors="replace"), new.read_text(errors="replace"))
                continue
            flats_old[f], flats_new[f] = matflat.load(str(arch)), matflat.load(str(new))
            rows, e1, e3, bit = compare_flat(flats_old[f], flats_new[f], f)
            for r in rows:
                r["exp_id"] = eid
            allrows += rows
            c1 += e1
            c3 += e3
            bits.append(bit)
        c2 = registry_checks(reg, exp, flats_old, flats_new)
        summ = [f for f in flats_new if f.endswith("_summary.mat")]
        c4, xs = verdict_flags(exp, flats_new[summ[0]]) if summ else (["summary file not read"], [])
        g = dict(C0=not c0, C1=not c1, C2=all(ok for _, ok, _ in c2), C3=not c3, C4=not c4)
        reproduced = all(g.values())
        ok_all = ok_all and reproduced
        summary.append(dict(id=eid, gates=g, reproduced=reproduced, bit_identical=bool(bits) and all(bits),
                            c0=c0, c1=c1, c2=c2, c3=c3, c4=c4, x=xs, log=logs))

    cols = ["exp_id", "file", "field", "kind", "shape", "exact", "max_abs_diff", "scale", "bound", "gate", "ok"]
    with open(rep / "fields.csv", "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=cols)
        w.writeheader()
        w.writerows(allrows)
    head = git("rev-parse", "--short", "HEAD").decode().strip()
    L = [f"# R0 comparison{' (self-test: archive against itself)' if a.self_test else ''}", "",
         f"Made by `compare_R0.py` at HEAD `{head}`; archive and spec read from commit `{a.commit}`; "
         f"new files from `{outdir.relative_to(ROOT) if outdir.is_relative_to(ROOT) else outdir}`. "
         f"Every field of every file: `fields.csv` ({len(allrows)} rows).", "",
         "| Experiment | C0 complete | C1 structure | C2 registry | C3 signals | C4 script verdicts | Reproduced | Bit-identical |",
         "|---|---|---|---|---|---|---|---|"]
    pf = lambda b: "PASS" if b else "FAIL"  # noqa: E731
    for s in summary:
        g = s["gates"]
        L.append(f"| {s['id']} | {pf(g['C0'])} | {pf(g['C1'])} | {pf(g['C2'])} | {pf(g['C3'])} | {pf(g['C4'])} | "
                 f"{'yes' if s['reproduced'] else 'NO'} | {'yes' if s['bit_identical'] else 'no'} |")
    for s in summary:
        L += ["", f"## {s['id']}", ""]
        for name in ("c0", "c1", "c3", "c4"):
            for m in s[name]:
                L.append(f"- {name.upper()} FAIL: {m}")
        for rid, ok, msg in s["c2"]:
            L.append(f"- C2 {rid} {pf(ok)}: {msg}")
        if s["x"]:
            L.append(f"- Class X (compares with an R2025b file; reported only): {', '.join(s['x'])}")
        sig = [r for r in allrows if r["exp_id"] == s["id"] and r["gate"] == "C3"]
        if sig:
            def ratio(r):
                d, bd = float(r["max_abs_diff"]), float(r["bound"])
                return d / bd if bd > 0 else (0.0 if d == 0 else float("inf"))
            worst = max(sig, key=ratio)
            L.append(f"- C3: {len(sig)} signals compared; closest to its bound: {worst['file']} {worst['field']} "
                     f"max |diff| {worst['max_abs_diff']} (bound {worst['bound']})")
        if s["log"]:
            L.append("- Log lines whose PASS/FAIL words differ from the archived log:")
            L += [f"  - {m}" for m in s["log"]]
        else:
            L.append("- Log: same PASS/FAIL words on every line as the archived log")
    (rep / "summary.md").write_text("\n".join(L) + "\n", encoding="utf-8")
    print("\n".join(L[:6 + len(summary)]))
    return 0 if ok_all else 1


if __name__ == "__main__":
    sys.exit(main())
