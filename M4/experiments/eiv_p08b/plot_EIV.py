"""MS04-EIV: figure for RESULTS.md, drawn from results/MS04_EIV.json only.

Left: error of the inertia Izz (mean of 1,000 calibrations, bar = plus/minus the sd of ONE calibration).
Right: Fy error that the parameter errors alone cause on motion E0 (median, line to the 97.5 % value).
Usage: python -I plot_EIV.py        writes MS04_EIV_figure.png and .pdf and prints the plotted values
"""
import json
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = Path(__file__).resolve().parent
R = json.loads((HERE / "results" / "MS04_EIV.json").read_text())["results"]
ARMS = [("LS", "LS\nraw speeds"), ("LSF", "LSF\nlow-pass 1.5 Hz"), ("LSP", "LSP\nencoder positions"),
        ("IV", "IV\ninstrument, P08B\nwrong parameters"), ("IVX", "IVX\ninstrument, badly\nknown machine")]
LEVELS = [("C1", "C1: 1 mrad/s, 1 mm/s, 10 kN m, 1 kN", "#84b9f3"), ("C2", "C2: 3 mrad/s, 3 mm/s, 30 kN m, 3 kN", "#2370cd"),
          ("C3", "C3: 10 mrad/s, 10 mm/s, 100 kN m, 10 kN", "#0f4a96")]
INK, INK2, GRID = "#191919", "#666666", "#e4e4e4"

plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 8.5, "text.color": INK, "axes.labelcolor": INK,
                     "xtick.color": INK2, "ytick.color": INK, "pdf.fonttype": 42})
fig, (a, b) = plt.subplots(1, 2, figsize=(7.4, 4.3), sharey=True, gridspec_kw={"wspace": 0.10})
for j, (lev, name, col) in enumerate(LEVELS):
    for i, (arm, _) in enumerate(ARMS):
        y = i + 0.24 * (j - 1)
        d = R[f"E0+E1/{lev}/{arm}"]
        m, s = d["Izz"]["mean"], d["Izz"]["sd"]
        a.plot([m - s, m + s], [y, y], color=col, lw=2, solid_capstyle="round", zorder=2)
        a.plot(m, y, "o", ms=6.5, color=col, mec="white", mew=1, zorder=3, label=name if i == 0 else None)
        f = d["Fy_E0_kN"]
        b.plot([f["median"], f["p975"]], [y, y], color=col, lw=2, solid_capstyle="round", zorder=2)
        b.plot(f["median"], y, "o", ms=6.5, color=col, mec="white", mew=1, zorder=3)
        print(f"{lev} {arm:4s} Izz mean {m:9.2f} %, sd {s:6.2f} % | load error on E0, median {f['median']:5.2f}, 97.5 % {f['p975']:5.2f} kN")
        if arm in ("LS", "LSF"):
            a.annotate(f"{m:.0f} %".replace("-", "\u2212"), (m + s, y), xytext=(5, 0), textcoords="offset points",
                       va="center", fontsize=7.5, color=INK2)
        if lev == "C3":
            b.annotate(f"{f['p975']:.2f} kN", (f["p975"], y), xytext=(5, 0), textcoords="offset points",
                       va="center", fontsize=7.5, color=INK2)
a.set_yticks(range(len(ARMS)), [t for _, t in ARMS])
a.set_ylim(len(ARMS) - 0.5, -0.5)
a.set_xlim(-1010, 190)
a.axvline(0, color=INK2, lw=0.8, zorder=1)
a.set_xlabel("Error of the inertia $I_{zz}$, % of the true value")
a.set_title("Bias and scatter of one calibration", fontsize=9.5, loc="left")
b.set_xscale("log")
b.set_xlim(0.03, 25)
b.set_xticks([0.1, 1, 10], ["0.1", "1", "10"])
b.minorticks_off()
b.set_xlabel("Load error, kN rms (log scale; line to 97.5 %)")
b.set_title("What it does to the load estimate (motion E0)", fontsize=9.5, loc="left")
for x in (a, b):
    x.grid(axis="x", color=GRID, lw=0.7)
    x.set_axisbelow(True)
    x.tick_params(length=0)
    for s in ("top", "right", "left"):
        x.spines[s].set_visible(False)
    x.spines["bottom"].set_color(GRID)
h, l = a.get_legend_handles_labels()
fig.legend(h, l, loc="lower center", ncol=3, frameon=False, fontsize=7.5, title="Noise level (speeds, saddle torque, crowd force)",
           title_fontsize=8, bbox_to_anchor=(0.5, -0.06))
fig.subplots_adjust(left=0.17, right=0.985, top=0.93, bottom=0.17)
for ext in ("png", "pdf"):
    fig.savefig(HERE / f"MS04_EIV_figure.{ext}", dpi=300, bbox_inches="tight",
                metadata={"CreationDate": None} if ext == "pdf" else None)
