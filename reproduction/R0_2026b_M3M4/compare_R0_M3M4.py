#!/usr/bin/env python3
"""Compare the R0 outputs (MATLAB R2026b) of MS03-SUITE, MS03-IND1 and MS04-IND1 with the archive (R2025b).

Spec: reproduction/R0_2026b_M3M4/SPEC.md, sections 5 and 6 (gates and bounds, fixed before the run).
Read-only: the archived files are read from git at each experiment's results commit, the new files from
out/<ID>/; it writes only into the report folder.

    python3 -I reproduction/R0_2026b_M3M4/compare_R0_M3M4.py              # the comparison
    python3 -I reproduction/R0_2026b_M3M4/compare_R0_M3M4.py --self-test  # the archive against itself

Gates, per experiment:
  C0 complete   every expected output written by this run, exactly one file per pattern, copies verified
  C1 structure  same field names, sizes and strings (commit included); every field has a rule in RULES
  C2 numbers    the numbers printed in claims.md and the audits hold to their last printed digit
  C3 values     every stored number is within its bound of the archived one
  C4 verdicts   every gate and prediction flag the script stores is true and it ran from a clean commit
                (M3 suite, which stores none: its two copies of the results file are identical)
"""
import argparse
import csv
import hashlib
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

SI = 1e-6           # N m or N; every stored torque, force, RMSE, bias or sigma in SI units
KN = 1e-9           # kN, the same bound in kN
PCT_ONE = 100 / 751  # one of the 751 scored samples, in per cent
# Field rules: (pattern, class, bound). First match wins. Classes 'abs' |new - archived| <= bound;
# 'own' the new value itself <= bound (the script's own limit); 'text' and 'when' are strings.
RULES = [
    (r"R\.stamp|R\.matlab", "when", None),
    (r"M3_DISC\.metadata\.slx_status|R\.data_file", "path", None),
    (r"M3_DISC\.metadata\.version|.*\.case_id|.*\.description|R\.commit|.*md5", "text", None),
    (r"R\.G1\.detail\.rel(B|KF)|R\.gates\.G1_detail\.rel(B|KF)", "own", 1e-9),
    (r".*\.G3diff_N", "own", 1e-6),
    (r"M3_DISC\.cases\.M3_DISC_NOISY_RESOLVER\.coverage\.CovFricPct_q3", "abs", 2 * PCT_ONE + 1e-9),
    (r".*\.coverage\.Cov\w+Pct_(q3|d4)", "abs", 1e-9),
    (r".*\.(tau_L_true|tau_hat_A|tau_hat_B|tau_hat_KF|sigma_kf|FyB|FyK|Fy|Fy_filt)", "abs", SI),
    (r".*\.(rmse|bias|sigma)_(q3|d4)_(Nm|N|mean)", "abs", SI),
    (r".*_kN", "abs", KN),
    (r".*\.t_30|R\.results\.E[01]\.t", "abs", 1e-12),
    (r"M3_DISC\.metadata\.(Phi|Beta0|Beta1)_diag|R\.G1\.detail\.(phi|beta0|beta1)", "abs", 1e-14),
    (r"R\.pred_values\.N[1-5]", "abs", 1e-12),
    (r"M3_DISC\.metadata\.(Ts_s|Fs_Hz|kO_s_inv)|.*\.N_eval|R\.(kO|Ts|T_trim)|R\.bands\.N[1-5]", "abs", 0.0),
    (r"R\.(valid|dirty)|R\.G[12]\.(pass|grid_ok)|R\.gates\.G[123]|R\.predictions\.\w+", "abs", 0.0),
]
SIGNALS = re.compile(RULES[7][0])


def git(*a):
    return subprocess.run(["git", "-C", str(ROOT), *a], check=True, capture_output=True).stdout


def rule(k):
    for pat, cls, b in RULES:
        if re.fullmatch(pat, k):
            return cls, b
    return None, None


def portable(s):
    """A stored path without its root folder and with forward slashes."""
    s = s.replace("\\", "/")
    return re.sub(r"[^\"]*?(M[23]/(?:model|experiments)/)", r"\1", s)


def text(v):
    """matflat returns an empty char array of a v7.3 file as an empty numeric array."""
    return v if isinstance(v, str) else ("" if np.asarray(v).size == 0 else None)


def compare_flat(a, b):
    """Two flattened files, archived and new: rows for fields.csv and the C1 and C3 failures."""
    rows, c1, c3 = [], [], []
    for k in sorted(set(a) ^ set(b)):
        c1.append(f"field {k} only in the {'archived' if k in a else 'new'} file")
    for k in sorted(set(a) & set(b)):
        cls, bound = rule(k)
        r = dict(field=k, rule=cls or "NONE", shape="", exact="", max_abs_diff="", peak="", bound="", ok=0)
        rows.append(r)
        if cls is None:
            c1.append(f"{k}: no rule for this field")
            continue
        if cls in ("when", "path", "text"):
            x, y = text(a[k]), text(b[k])
            if x is None or y is None:
                c1.append(f"{k}: a string in one file and a number in the other")
                continue
            r["exact"] = int(x == y)
            r["ok"] = int(cls == "when" or x == y or (cls == "path" and portable(x) == portable(y)))
            if not r["ok"]:
                c1.append(f"{k}: {x!r} -> {y!r}")
            continue
        if isinstance(a[k], str) or isinstance(b[k], str):
            c1.append(f"{k}: a number in one file and a string in the other")
            continue
        x, y = np.asarray(a[k], float), np.asarray(b[k], float)
        r["shape"] = "x".join(map(str, x.shape))
        if x.shape != y.shape:
            c1.append(f"{k}: size {x.shape} -> {y.shape}")
            continue
        d = np.abs(y) if cls == "own" else np.abs(y - x)
        m = float(np.max(d)) if d.size and np.isfinite(y).all() else (0.0 if not d.size else float("inf"))
        r.update(exact=int(np.array_equal(x, y)), max_abs_diff=f"{m:.6e}", bound=f"{bound:.3e}",
                 peak=f"{float(np.max(np.abs(x))) if x.size else 0:.6e}", ok=int(m <= bound))
        if not r["ok"]:
            c3.append(f"{k}: {'value' if cls == 'own' else 'max |new - archived|'} {m:.3e} > {bound:.3e}")
    return rows, c1, c3


def quoted(exp, new):
    """C2: each printed number against the new file, to half a unit of its last printed digit."""
    out = []
    for q in exp["quoted"]:
        v = float(np.asarray(new[q["field"]], float).reshape(-1)[0]) if q["field"] in new else float("nan")
        gap = q["half_unit"] * (1 + 1e-9) - abs(v - float(q["printed"]))
        out.append((q["field"], q["printed"], v, bool(gap >= 0), gap))
    return out


def verdicts(new):
    """C4 for the IND1 experiments: every stored flag."""
    pat = r"R\.valid|R\.G[12]\.(pass|grid_ok)|R\.gates\.G[123]|R\.predictions\.\w+"
    flags = {k: bool(np.asarray(v).astype(bool).all()) for k, v in new.items()
             if not isinstance(v, str) and re.fullmatch(pat, k)}
    bad = [f"{k} is false" for k, v in flags.items() if not v]
    if "R.dirty" not in new or bool(np.asarray(new["R.dirty"]).any()):
        bad.append("R.dirty is true or missing")
    return (bad if flags else ["no flags found"]), len(flags)


def log_words(old, new):
    """Lines whose verdict words differ between the archived and the new log."""
    tok = lambda s: re.findall(r"\b(PASS|FAIL|HOLDS|REFUTED)\b", s)  # noqa: E731
    o, n = old.splitlines(), new.splitlines()
    d = [f"line {i + 1}: {a.strip()[:80]!r} -> {b.strip()[:80]!r}" for i, (a, b) in enumerate(zip(o, n)) if tok(a) != tok(b)]
    return d + ([f"line count {len(o)} -> {len(n)}"] if len(o) != len(n) else [])


def evaluate(exp, files, c0):
    """files: kind -> (archived path, new path). Returns the gates and everything the report prints."""
    old, new = (matflat.load(str(p)) for p in files["mat"])
    rows, c1, c3 = compare_flat(old, new)
    c2 = quoted(exp, new)
    if "copy" in files:
        same = files["mat"][1].read_bytes() == files["copy"][1].read_bytes()
        c4, n = ([] if same else ["the script's two copies of the results file differ"]), 1
    else:
        c4, n = verdicts(new)
    logs = log_words(*(p.read_text(errors="replace") for p in files["log"])) if "log" in files else None
    gates = dict(C0=not c0, C1=not c1, C2=all(q[3] for q in c2), C3=not c3, C4=not c4)
    return dict(id=exp["id"], gates=gates, ok=all(gates.values()), rows=rows, c0=c0, c1=c1, c2=c2, c3=c3, c4=c4,
                flags=n, logs=logs, matlab=text(new.get("R.matlab", "")))


def locate(exp, out, man):
    """New file for each output pattern, and the C0 failures."""
    found, c0 = {}, []
    for o in exp["outputs"]:
        d = out / exp["id"] / o["dir"]
        hits = [p for p in (d.iterdir() if d.is_dir() else []) if re.fullmatch(o["name"], p.name)]
        if len(hits) != 1:
            c0.append(f"{o['dir']}/{o['name']}: {len(hits)} files found, 1 expected")
            continue
        r = man.get((exp["id"], f"{o['dir']}/{hits[0].name}"))
        md5 = hashlib.md5(hits[0].read_bytes()).hexdigest()
        if not r or r["written_this_run"] != "1" or r["copy_ok"] != "1" or r["md5_worktree"] != md5:
            c0.append(f"{hits[0].name}: not written by this run, or its MD5 is not the one in MANIFEST.csv")
        found[o["kind"]] = hits[0]
    return found, c0


def report(res, how):
    pf = lambda b: "PASS" if b else "**FAIL**"  # noqa: E731
    L = [f"# R0-M3M4-26b comparison{how}", "", f"Made by `compare_R0_M3M4.py` at HEAD `{git('rev-parse', '--short', 'HEAD').decode().strip()}`. "
         "Every field of every results file: `fields.csv`.", "",
         "| Experiment | C0 complete | C1 structure | C2 numbers | C3 values | C4 verdicts | Reproduced |", "|---|---|---|---|---|---|---|"]
    for s in res:
        L.append(f"| {s['id']} | " + " | ".join(pf(v) for v in s["gates"].values()) + f" | {'yes' if s['ok'] else '**NO**'} |")
    for s in res:
        L += ["", f"## {s['id']}", ""] + [f"- {n.upper()} FAIL: {m}" for n in ("c0", "c1", "c3", "c4") for m in s[n]]
        num = [r for r in s["rows"] if r["bound"]]
        if s["matlab"]:
            L.append(f"- MATLAB of the new file: {s['matlab']}")
        L.append(f"- {len(s['rows'])} fields, {len(num)} numeric; {sum(r['exact'] == 1 for r in num)} of these identical to the last bit; {s['flags']} verdict(s) checked")
        sig = [r for r in num if SIGNALS.fullmatch(r["field"])]
        if sig:
            w = max(sig, key=lambda r: float(r["max_abs_diff"]))
            L.append(f"- Largest signal difference: {w['field']}, {float(w['max_abs_diff']):.2e} (N m or N; bound {w['bound']}, archived peak {float(w['peak']):.4g})")
        for r in num:
            if r["rule"] == "own" or r["field"].endswith("NOISY_RESOLVER.coverage.CovFricPct_q3"):
                L.append(f"- {r['field']}: {'largest value' if r['rule'] == 'own' else 'change'} {float(r['max_abs_diff']):.2e} (bound {r['bound']})")
        by = {}
        for r in sig:
            m = re.fullmatch(r"R\.results\.E[01]\.(N[0-5])\.Fy[BK]", r["field"])
            if m:
                by[m[1]] = max(by.get(m[1], 0.0), float(r["max_abs_diff"]))
        if by:
            L.append("- Largest signal difference by condition [N]: " + ", ".join(f"{k} {v:.1e}" for k, v in sorted(by.items())))
        L += ["- C2, printed numbers:"] + [f"  - {'ok' if ok else 'FAIL'} `{f}` printed {p}, new {v:.6f}" for f, p, v, ok, _ in s["c2"]]
        if s["logs"] is not None:
            L += ["- Log lines whose verdict words differ: " + ("none" if not s["logs"] else "")] + [f"  - {m}" for m in s["logs"]]
    return "\n".join(L) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(HERE / "out"))
    ap.add_argument("--report", default=str(HERE / "comparison"))
    ap.add_argument("--self-test", action="store_true", help="use the archived files as the new files")
    a = ap.parse_args()
    cfg = json.loads((HERE / "experiments.json").read_text(encoding="utf-8"))
    out, rep = Path(a.out), Path(a.report)
    man = {}
    if (out / "MANIFEST.csv").exists() and not a.self_test:
        with open(out / "MANIFEST.csv", encoding="utf-8") as fh:
            man = {(r["exp_id"], r["file"]): r for r in csv.DictReader(fh)}
    tmp, res = Path(tempfile.mkdtemp(prefix="r0cmp_")), []
    for exp in cfg["experiments"]:
        arch = {}
        for o in exp["outputs"]:
            p = tmp / exp["id"] / o["kind"] / Path(o["archive"]).name
            p.parent.mkdir(parents=True)
            p.write_bytes(git("show", f"{exp['results_commit']}:{o['archive']}"))
            arch[o["kind"]] = p
        new, c0 = (arch, []) if a.self_test else locate(exp, out, man)
        if "mat" not in new:
            res.append(dict(id=exp["id"], gates=dict.fromkeys(["C0", "C1", "C2", "C3", "C4"], False), ok=False, rows=[], c0=c0,
                            c1=["no results file"], c2=[], c3=[], c4=[], flags=0, logs=None, matlab=""))
            continue
        res.append(evaluate(exp, {k: (arch[k], new[k]) for k in new}, c0))
    rep.mkdir(parents=True, exist_ok=True)
    with open(rep / "fields.csv", "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, ["exp_id", "field", "rule", "shape", "exact", "max_abs_diff", "peak", "bound", "ok"])
        w.writeheader()
        for s in res:
            w.writerows(dict(r, exp_id=s["id"]) for r in s["rows"])
    txt = report(res, " (self-test: archive against itself)" if a.self_test else "")
    (rep / "summary.md").write_text(txt, encoding="utf-8")
    print(txt)
    return 0 if all(s["ok"] for s in res) else 1


if __name__ == "__main__":
    sys.exit(main())
