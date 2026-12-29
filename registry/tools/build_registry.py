#!/usr/bin/env python3
"""Build registry/ARTEFACTS.csv and registry/FIGURES.csv from the committed tree.

Source of truth:
  * git HEAD (paths, sizes, blob hashes, the commit that first added each path);
  * registry/EXPERIMENTS.csv (hand-kept: which path prefixes belong to which experiment).

Nothing here runs an experiment or opens MATLAB. The script only reads git and the
first 128 bytes of each .mat file to record its format (v5/v7 or v7.3/HDF5).

Usage (from the repository root, on a clean tree):
    python3 registry/tools/build_registry.py

Re-run it in the 'record' step of every experiment, after the results commit, and
commit the regenerated CSVs in the same commit as the RESULTS.json entry.
"""
import csv
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REG = ROOT / "registry"

FIG_EXT = {"png", "pdf", "fig", "svg", "jpg", "jpeg", "eps"}
FIG_AREAS = ("M1/", "M2/", "M3/", "M4/", "M5/", "M6/", "deck/", "papers/", "verification/")

# Who draws each figure folder, and what is known about it. Longest prefix wins.
# provenance values:
#   from-data          drawn by a committed script from committed .mat files, with a log of plotted values
#   run-script         written by the committed run script during the run (check the script before quoting)
#   unverified         a script exists but nobody has checked that it reads only committed data
#   not-from-data      known not to be drawn from archived data (kept as evidence only)
#   schematic          a drawing or an equation image; holds no data
FIG_RULES = [
    ("M1/comms/", "", "unverified", "Communication material; check before reuse."),
    ("M1/comms/equations/", "", "schematic", "Equation image."),
    ("M1/thesis/figures/", "", "unverified", ""),
    ("M1/thesis_figures/", "", "schematic", "Architecture drawing."),
    ("M1/experiments/2026-07-07_stage1_final/figures/", "M1/scripts/make_stage1_figures.m", "unverified", "Superseded record (M1-S1)."),
    ("M1/experiments/2026-07-15_trim_ablation/", "", "unverified", "No plotting script committed."),
    ("M1/experiments/coulomb_friction_verification.png", "", "unverified", "No script, log or README."),
    ("M2/figures/", "M2/scripts/plot_m2.m", "unverified", "Legacy M2 figures; provenance per figure to be checked."),
    ("M2/figures/working/", "", "unverified", "Working figures (README in folder)."),
    ("M2/figures/P03_P04/", "M2/scripts/plot_MS02P03_P04.m", "from-data", "FIGURES.md and plot_MS02P03_P04_log.txt in folder."),
    ("M2/audit/MS02P03_P04_audit_2026-12-03/old_deck_figures/", "", "not-from-data",
     "Old deck figures drawn by uncommitted matplotlib scripts; kept as audit evidence."),
    ("M2/experiments/05_configuration_sweep/rev2/", "M2/scripts/run_MS02P05_configuration.m", "run-script", "Maps written by the run."),
    ("M2/experiments/06_identifiability/rev2/", "M2/scripts/plot_MS02P06_rev2.m", "from-data", "MS02P06_rev2_figures_log.txt in folder."),
    ("M2/experiments/07_model_perturbation/rev2/", "M2/scripts/plot_MS02P07_rev2.m", "from-data", "MS02P07_rev2_figures_log.txt in folder."),
    ("M2/experiments/09_rope_rack_plant/design/", "M2/experiments/09_rope_rack_plant/design/draw_figures.py", "unverified",
     "Machine geometry and predictions of the Python model, drawn before the run; not results."),
    ("M2/experiments/09_rope_rack_plant/rev1/results/", "M2/experiments/09_rope_rack_plant/rev1/draw_results.py", "unverified",
     "Drawn from the committed .mat files of the run; no log of plotted values."),
    ("M2/experiments/10_known_weight_test/design/", "M2/experiments/10_known_weight_test/design/draw_figures.py", "unverified",
     "Predictions and trial of the Python model, drawn before the run; not results."),
    ("M2/experiments/10_known_weight_test/results/", "M2/experiments/10_known_weight_test/draw_results.py", "unverified",
     "Drawn from the committed .mat files and the table of random shovels; no log of plotted values."),
    ("M2/experiments/11_load_or_machine_condition/design/", "M2/experiments/11_load_or_machine_condition/design/draw_figures.py", "unverified",
     "Predictions and trial of the Python model, drawn before the run; not results."),
    ("M2/experiments/11_load_or_machine_condition/results/", "M2/experiments/11_load_or_machine_condition/draw_results.py", "unverified",
     "Drawn from the run files (not in git, checksums in the folder) and the shares of the random shovels; no log of plotted values."),
    ("M2/figures/rope_rack_shovel/", "M2/scripts/rope_rack_shovel/convert_model_pictures.js", "schematic",
     "Pictures of the Simulink model, exported from MATLAB Online (README in folder)."),
    ("M3/experiments/ind1_p08b/", "M3/scripts/run_MS03_IND1_on_P08B.m", "run-script", ""),
    ("M3/reports/", "", "unverified", "Report PDF."),
    ("M3/m2_audit_archive/", "", "unverified", "Report PDF from before the audit round."),
    ("M3/audit_registers/", "", "unverified", ""),
    ("M4/experiments/ind1_p08b_noise/", "M4/scripts/run_MS04_IND1_noise_on_P08B.m", "run-script",
     "164446 is the official run; 182422 and 182450 are DIRTY reruns kept as a record."),
    ("M4/experiments/eiv_p08b/", "M4/experiments/eiv_p08b/plot_EIV.py", "from-data",
     "Drawn from results/MS04_EIV.json only; plotted values in plot_EIV_output.txt."),
    ("M4/experiments/noise_p08b/", "M4/experiments/noise_p08b/plot_NOISE.py", "from-data",
     "Panels b and c from results/MS04_NOISE.json; panel a recomputed noise-free from the Simscape data; plotted values in plot_NOISE_output.txt."),
    ("M4/experiments/sensor_comparison_test/design/", "M4/experiments/sensor_comparison_test/design/draw_figures.py", "unverified",
     "Design calculations of the plan, drawn before the test; not results."),
    ("M4/experiments/sensor_comparison_test/results/", "M4/experiments/sensor_comparison_test/draw_result_figures.py", "from-data",
     "Drawn from the result files in the folder only; plotted values in results/figures_output.txt."),
    ("M4/experiments/sensor_and_filter_choice/results/", "M4/experiments/sensor_and_filter_choice/draw_results.py", "from-data",
     "Drawn from random_shovels.npz and matlab_against_python.npz in the same folder; figure 3 calculates one shovel again."),
    ("M4/00_design/", "", "unverified", "Design document PDF."),
    ("M4/reports/", "", "unverified", "Report PDF."),
    ("M6/reports/figures/", "M6/scripts/generate_paper3_figures.m", "unverified", "M6 is a frozen draft model."),
    ("deck/figures/", "deck/make_deck_figures.m", "from-data", "Numbers checked against register.json before each deck build."),
    ("deck/figures/equations/", "deck/build_deck.py", "schematic", "Equation image."),
    ("papers/paper1_identifiability_gmo/figures/", "papers/paper1_identifiability_gmo/generate_figures.py (also generate_paper1_figures.m)",
     "unverified", "Audit of 3 Dec: paper 1 figures 1 and 4 are not drawn from data. Rebuild from RESULTS.json."),
    ("papers/paper1_identifiability_gmo/figures/fig1", "", "schematic", "Machine and abstraction drawings."),
    ("papers/paper1_identifiability_gmo/figures/fig_skeleton", "", "schematic", "Skeleton drawing."),
    ("M5/experiments/01_which_motor_signals/results/figure_4", "", "schematic",
     "Picture of the Simulink model, printed from MATLAB."),
    ("M5/experiments/01_which_motor_signals/results/", "M5/experiments/01_which_motor_signals/draw_results.py", "unverified",
     "Drawn from the run files (not in git, checksums in the folder) and the table of random shovels; no log of plotted values."),
    ("M5/experiments/02_which_calibration/results/", "M5/experiments/02_which_calibration/draw_results.py", "from-data",
     "Drawn from random_shovels_start202612271441.json and simscape_shovel.json in the same folder."),
    ("M5/experiments/03_motors_drive_the_shovel/results/figure_5", "M5/experiments/03_motors_drive_the_shovel/look_at_why.py", "from-data",
     "Written after the lock, explains the result. Drawn from shovels_hard.npz in the same folder; tables in why_output.txt."),
    ("M5/experiments/03_motors_drive_the_shovel/results/", "M5/experiments/03_motors_drive_the_shovel/draw_results.py", "from-data",
     "Drawn from the shovels_*.npz files and matlab_against_python.npz in the same folder; figure 2 calculates one shovel again."),
    ("papers/paper2_electromechanical_drive/figures/", "M5/scripts/generate_paper2_figures.m", "unverified", "M5 is a frozen draft model."),
]


def git(*args):
    return subprocess.run(["git", "-C", str(ROOT), "-c", "core.quotepath=off", *args],
                          check=True, capture_output=True, text=True).stdout


def tree():
    """Yield (path, blob, size) for every file at HEAD."""
    out = subprocess.run(["git", "-C", str(ROOT), "ls-tree", "-r", "-l", "-z", "HEAD"],
                         check=True, capture_output=True).stdout.decode("utf-8")
    for rec in out.split("\0"):
        if not rec:
            continue
        meta, path = rec.split("\t", 1)
        mode, typ, blob, size = meta.split()
        if typ == "blob":
            yield path, blob, int(size)


def first_added():
    """Map path -> (short hash, date) of the oldest commit on HEAD's history that added it."""
    out = git("log", "--diff-filter=A", "--format=@@%h %ad", "--date=short", "--name-only", "HEAD")
    first, cur = {}, None
    for line in out.splitlines():
        if line.startswith("@@"):
            cur = tuple(line[2:].split(" ", 1))
        elif line.strip():
            first[line] = cur  # log is newest first, so the last write is the oldest add
    return first


def mat_format(path):
    try:
        head = (ROOT / path).read_bytes()[:128]
    except OSError:
        return "unreadable"
    if head.startswith(b"MATLAB 7.3 MAT-file"):
        return "v7.3-hdf5"
    if head.startswith(b"MATLAB 5.0 MAT-file"):
        return "v5/v7"
    if head.startswith(b"version https://git-lfs"):
        return "lfs-pointer"
    return "unknown"


def role(path):
    name = path.rsplit("/", 1)[-1]
    low = name.lower()
    ext = low.rsplit(".", 1)[-1] if "." in low else ""
    if low == "spec.md" or low.endswith("_spec.md"):
        return "spec"
    if low == "results.md":
        return "results-md"
    if low in ("audit.md",) or "audit" in low and ext in ("md", "txt"):
        return "audit-record"
    if ext == "txt" and ("log" in low or "output" in low):
        return "log"
    if ext == "mat":
        return "summary-mat" if "summary" in low else "result-mat"
    if ext in ("m", "py", "ps1", "sh", "bat"):
        return "script"
    if ext in ("slx", "mdl") or ".slx." in low:
        return "model"
    if ext in FIG_EXT and path.startswith(FIG_AREAS) and "/reports/" not in path and "m2_audit_archive" not in path \
            and "/00_design/" not in path:
        return "figure"
    if ext in ("pdf", "html", "docx", "pptx", "tex"):
        return "document"
    if ext in ("sldprt", "sldasm", "slddrw", "step", "stp", "buildinfo"):
        return "cad"
    if ext in ("csv", "json", "xlsx", "xls", "dat"):
        return "data"
    if ext == "md":
        return "document"
    return "other"


def load_experiments():
    rows = list(csv.DictReader(open(REG / "EXPERIMENTS.csv", newline="", encoding="utf-8")))
    prefixes = []
    for r in rows:
        for p in filter(None, (x.strip() for x in r["paths"].split(";"))):
            prefixes.append((p, r["exp_id"]))
    prefixes.sort(key=lambda t: len(t[0]), reverse=True)
    return rows, prefixes


def match(path, rules):
    for pre, val in rules:
        if path.startswith(pre):
            return val
    return ""


def main():
    dirty = [l for l in git("status", "--porcelain").splitlines() if not l[3:].startswith("registry/")]
    if dirty:
        sys.exit("Working tree has changes outside registry/; commit or stash them first:\n" + "\n".join(dirty[:20]))
    head = git("rev-parse", "--short", "HEAD").strip()
    _, prefixes = load_experiments()
    added = first_added()
    fig_rules = sorted(FIG_RULES, key=lambda t: len(t[0]), reverse=True)

    art, figs = [], []
    for path, blob, size in tree():
        if path.startswith("registry/") or path.endswith(".gitkeep"):
            continue
        r = role(path)
        exp = match(path, prefixes)
        c, d = added.get(path, ("", ""))
        rec = {"path": path, "area": path.split("/", 1)[0] if "/" in path else "(root)", "exp_id": exp, "role": r,
               "bytes": size, "git_blob": blob, "mat_format": mat_format(path) if path.lower().endswith(".mat") else "",
               "first_commit": c, "first_date": d}
        art.append(rec)
        if r == "figure":
            rule = next(((s, p, n) for pre, s, p, n in fig_rules if path.startswith(pre)), ("", "unverified", ""))
            figs.append({"path": path, "exp_id": exp, "format": path.rsplit(".", 1)[-1].lower(), "bytes": size,
                         "git_blob": blob, "first_commit": c, "made_by": rule[0], "provenance": rule[1],
                         "paper_use": "", "notes": rule[2]})

    with open(REG / "ARTEFACTS.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(art[0]), lineterminator="\n")
        w.writeheader()
        w.writerows(sorted(art, key=lambda x: x["path"]))
    with open(REG / "FIGURES.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(figs[0]), lineterminator="\n")
        w.writeheader()
        w.writerows(sorted(figs, key=lambda x: x["path"]))
    n_exp = sum(1 for a in art if a["exp_id"])
    print(f"HEAD {head}: {len(art)} files ({n_exp} assigned to an experiment), {len(figs)} figures")


if __name__ == "__main__":
    main()
