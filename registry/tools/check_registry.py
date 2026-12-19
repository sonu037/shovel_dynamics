#!/usr/bin/env python3
"""Check the registry against the repository. Read-only; exit code 1 on any failure.

    python3 -I registry/tools/check_registry.py          # all checks
    python3 -I registry/tools/check_registry.py --quick  # skip the .mat number checks

Checks:
  E  EXPERIMENTS.csv: unique IDs, known status, paths present at HEAD, spec and log files
     present, commits exist, claims keys present in claims.md, superseded_by points to a row.
  U  RUNS.csv: unique run IDs, known experiment, commit exists, log present at HEAD.
  A  ARTEFACTS.csv and FIGURES.csv: same files and blobs as HEAD (else: re-run build_registry.py).
  R  RESULTS.json: every number and flag read from its archived .mat matches.
Needs numpy, scipy and h5py for the R checks (cloud venv: /tmp/regenv/bin/python).
"""
import csv
import json
import subprocess
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

ROOT = Path(__file__).resolve().parents[2]
REG = ROOT / "registry"
# Plan statuses (master plan, section "One organised structure") plus three for non-run rows.
STATUS = {"Draft spec", "Frozen", "Smoke passed", "Run", "Recorded", "Audited", "Superseded", "Withdrawn",
          "Model draft", "Planned", "Not committed", "Record", "Input"}
SKIP_PATH_CHECK = {"Planned", "Not committed"}  # their paths are not committed yet


def git(*args, ok=False):
    p = subprocess.run(["git", "-C", str(ROOT), "-c", "core.quotepath=off", *args], capture_output=True, text=True)
    if ok:
        return p.returncode == 0
    p.check_returncode()
    return p.stdout


def head_tree():
    out = subprocess.run(["git", "-C", str(ROOT), "ls-tree", "-r", "-z", "HEAD"], check=True,
                         capture_output=True).stdout.decode("utf-8")
    t = {}
    for rec in filter(None, out.split("\0")):
        meta, path = rec.split("\t", 1)
        _, typ, blob = meta.split()
        if typ == "blob":
            t[path] = blob
    return t


def claims_keys():
    keys = []
    for line in (ROOT / "claims.md").read_text(encoding="utf-8").splitlines():
        if line.startswith("|"):
            cells = line.split("|")
            if len(cells) > 2:
                keys.append(cells[1].strip())
    return keys


def check_experiments(tree, bad):
    rows = list(csv.DictReader(open(REG / "EXPERIMENTS.csv", newline="", encoding="utf-8")))
    ids = [r["exp_id"] for r in rows]
    for d in {i for i in ids if ids.count(i) > 1}:
        bad.append(f"E duplicate exp_id {d}")
    keys = claims_keys()
    files = list(tree)
    for r in rows:
        e = r["exp_id"]
        if r["status"] not in STATUS:
            bad.append(f"E {e}: unknown status '{r['status']}'")
        for p in filter(None, (x.strip() for x in r["paths"].split(";"))):
            if not any(f.startswith(p) for f in files) and r["status"] not in SKIP_PATH_CHECK:
                bad.append(f"E {e}: no committed file matches path '{p}'")
        for col in ("spec", "log"):
            p = r[col].strip()
            if p and not p.startswith("(") and p not in tree:
                bad.append(f"E {e}: {col} file not at HEAD: {p}")
        for col in ("spec_commit", "run_commit", "results_commit"):
            for h in filter(None, (x.strip().split(" ")[0] for x in r[col].split(";"))):
                if not git("cat-file", "-e", h + "^{commit}", ok=True):
                    bad.append(f"E {e}: {col} {h} is not a commit in this clone")
        for k in filter(None, (x.strip() for x in r["claims_keys"].split(";"))):
            if not any(c.startswith(k) for c in keys):
                bad.append(f"E {e}: no claims.md row starts with '{k}'")
        if r["superseded_by"] and r["superseded_by"] not in ids:
            bad.append(f"E {e}: superseded_by {r['superseded_by']} is not a row")
        if r["status"] == "Superseded" and not r["superseded_by"]:
            bad.append(f"E {e}: superseded but superseded_by is empty")
    return rows


def check_runs(tree, ids, bad):
    rows = list(csv.DictReader(open(REG / "RUNS.csv", newline="", encoding="utf-8")))
    seen = set()
    for r in rows:
        rid = r["run_id"]
        if rid in seen:
            bad.append(f"U duplicate run_id {rid}")
        seen.add(rid)
        if r["exp_id"] not in ids:
            bad.append(f"U {rid}: exp_id {r['exp_id']} not in EXPERIMENTS.csv")
        if r["commit"] and not git("cat-file", "-e", r["commit"] + "^{commit}", ok=True):
            bad.append(f"U {rid}: commit {r['commit']} is not a commit in this clone")
        log = r["log"].strip()
        if log and not log.startswith("(") and log not in tree:
            bad.append(f"U {rid}: log not at HEAD: {log}")
    return rows


def check_artefacts(tree, ids, bad):
    want = {p: b for p, b in tree.items() if not p.startswith("registry/") and not p.endswith(".gitkeep")}
    art = {r["path"]: r for r in csv.DictReader(open(REG / "ARTEFACTS.csv", newline="", encoding="utf-8"))}
    stale = [p for p in want if p not in art] + [p for p in art if p not in want] + \
            [p for p in art if p in want and art[p]["git_blob"] != want[p]]
    if stale:
        bad.append(f"A ARTEFACTS.csv is out of date for {len(stale)} files (first: {stale[0]}); run registry/tools/build_registry.py")
    for p, r in art.items():
        if r["exp_id"] and r["exp_id"] not in ids:
            bad.append(f"A {p}: exp_id {r['exp_id']} not in EXPERIMENTS.csv")
    for r in csv.DictReader(open(REG / "FIGURES.csv", newline="", encoding="utf-8")):
        if r["path"] not in art:
            bad.append(f"A FIGURES.csv lists {r['path']}, which is not in ARTEFACTS.csv")
    return art


def as_float(v):
    a = np.asarray(v)
    if a.size != 1:
        raise ValueError(f"field holds {a.size} elements, expected one")
    return float(a.reshape(-1)[0])


def check_results(art, ids, bad, quick):
    import matflat
    reg = json.load(open(REG / "RESULTS.json", encoding="utf-8"))
    keys = claims_keys()
    cache, n = {}, 0
    seen = set()
    for e in reg["entries"]:
        rid, c = e["id"], e["check"]
        if rid in seen:
            bad.append(f"R duplicate id {rid}")
        seen.add(rid)
        if e["exp_id"] not in ids:
            bad.append(f"R {rid}: exp_id {e['exp_id']} not in EXPERIMENTS.csv")
        if e["claims_key"] and not any(k.startswith(e["claims_key"]) for k in keys):
            bad.append(f"R {rid}: no claims.md row starts with '{e['claims_key']}'")
        if c["file"] not in art:
            bad.append(f"R {rid}: {c['file']} is not a committed file")
            continue
        if quick:
            continue
        if c["file"] not in cache:
            cache[c["file"]] = matflat.load(str(ROOT / c["file"]))
        flat = cache[c["file"]]
        n += 1
        try:
            if c["type"] == "value":
                got = as_float(matflat.value_at(flat, c["field"]))
                if "den" in c:
                    got /= as_float(matflat.value_at(flat, c["den"]))
                tol = c.get("atol", 0.0) + c.get("rtol", 0.0) * abs(c["value"])
                ok, shown = abs(got - c["value"]) <= tol, repr(got)
            elif c["type"] in ("all_true", "all_false"):
                vals = [np.asarray(v).astype(bool).all() if c["type"] == "all_true" else not np.asarray(v).astype(bool).any()
                        for k, v in flat.items() if (k == c["field"] or k.startswith(c["field"] + ".") or
                                                     k.startswith(c["field"] + "(")) and not isinstance(v, str)]
                ok, shown = bool(vals) and all(vals), f"{sum(vals)}/{len(vals)} fields as required"
            elif c["type"] == "startswith":
                got = matflat.value_at(flat, c["field"])
                ok, shown = isinstance(got, str) and got.startswith(c["value"]), repr(got)
            else:
                ok, shown = False, f"unknown check type {c['type']}"
        except (KeyError, ValueError, IndexError) as err:
            ok, shown = False, f"cannot read field: {err}"
        if not ok:
            bad.append(f"R {rid} {e['exp_id']} {c['field']}: got {shown}, registry says {c.get('value', c['type'])}")
    return len(reg["entries"]), n


def main():
    quick = "--quick" in sys.argv
    bad = []
    tree = head_tree()
    rows = check_experiments(tree, bad)
    ids = {r["exp_id"] for r in rows}
    runs = check_runs(tree, ids, bad)
    art = check_artefacts(tree, ids, bad)
    n_res, n_read = check_results(art, ids, bad, quick)
    head = git("rev-parse", "--short", "HEAD").strip()
    print(f"HEAD {head}: {len(rows)} experiments, {len(runs)} runs, {len(art)} artefacts, {n_res} results entries"
          + ("" if quick else f" ({n_read} read from .mat files)"))
    if git("status", "--porcelain").strip():
        print("note: the working tree has uncommitted changes; checks read HEAD for files and the disk for .mat values")
    for b in bad:
        print("FAIL", b)
    print("PASS" if not bad else f"{len(bad)} failure(s)")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
