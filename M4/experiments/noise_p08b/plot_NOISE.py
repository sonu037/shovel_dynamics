"""MS04-NOISE: figure for RESULTS.md. Tables from results/MS04_NOISE.json; the pulse response is recomputed noise-free with noise_lib.py
from the same Simscape data and compared with the saved overshoot.

Top left: estimate of one fast 50 kN pulse. Top right: noise against noise-free error at four bandwidths. Bottom: total error with
true and with wrong parameters. Usage: python -I plot_NOISE.py > plot_NOISE_output.txt     writes MS04_NOISE_figure.png and .pdf
"""
import json
import sys
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import run_MS04_NOISE as X  # noqa: E402

R = json.loads((HERE / "results/MS04_NOISE.json").read_text())
NAME = dict(B="B  momentum observer", BW="BW  2nd-order low-pass", KE="KE  Kalman, same bandwidth", K3="K3  Kalman of M3")
COL = dict(B="#257de0", BW="#f47230", KE="#00b894", K3="#666666")
INK, INK2, GRID = "#191919", "#666666", "#e4e4e4"
plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 8.5, "text.color": INK, "axes.labelcolor": INK, "xtick.color": INK2,
                     "ytick.color": INK2, "pdf.fonttype": 42})
fig = plt.figure(figsize=(7.4, 6.2))
gs = fig.add_gridspec(2, 2, height_ratios=(1.35, 1), hspace=0.42, wspace=0.24, left=0.09, right=0.985, top=0.95, bottom=0.075)

# ---- a: one fast pulse, noise-free, motion E0
a = fig.add_subplot(gs[0, 0]); D = X.read_simscape(); s0, s1 = D["E0", "sine"], D["E0", "impact"]; t = s0["t"]; w = (t > 9.7) & (t < 13.6)
a.plot(t[w], (s1["F"] - s0["F"])[w] / 1e3, color=INK, lw=1.4, zorder=2)
for m in ("B", "BW", "KE", "K3"):
    k = dict(lam=R["design"]["lam"]) if m == "KE" else {}
    y = (X.fy(m, s1, X.L.TRUE, **k) - X.fy(m, s0, X.L.TRUE, **k)) / 1e3
    a.plot(t[w], y[w], color=COL[m], lw=2, ls=(0, (4, 1.5)) if m == "K3" else "-", zorder=3)
    over = (y[(t >= 9.5) & (t <= 12.05)].max() / 50 - 1) * 100
    assert abs(over - R["pulses"][f"E0/{m}"]["overshoot_pct"][0]) < 1e-6
    print(f"a  {m:<3} first pulse, E0: overshoot {over:5.1f} %, 50 % crossing {R['pulses'][f'E0/{m}']['delay_ms'][0]:6.1f} ms late")
a.annotate("true load", (11.75, 50), xytext=(11.55, 30), ha="center", fontsize=8, arrowprops=dict(arrowstyle="-", color=INK2, lw=0.7))
a.set_xlim(9.7, 13.6); a.set_ylim(-28, 80)
a.set_xlabel("Time, s"); a.set_ylabel("Pulse part of the estimate, kN"); a.set_title("a  A 50 kN pulse, no noise", fontsize=9.5, loc="left")

# ---- b: trade-off, impact load, level C2, motion E0
b = fig.add_subplot(gs[0, 1])
for m in ("B", "BW", "KE"):
    P = np.array([[R["sweep"][f"E0/{m}/{wb:g}"][k] for k in ("clean_rms_kN", "noise_kN")] for wb in X.BANDWIDTHS])
    b.plot(*P.T, color=COL[m], lw=2, zorder=2); b.plot(*P[2], "o", ms=10, color=COL[m], mec=INK, mew=1.1, zorder=3); b.plot(*np.delete(P, 2, 0).T, "o", ms=6, color=COL[m], mec="white", mew=1, zorder=4)
    for wb, p in zip(X.BANDWIDTHS, P):
        print(f"b  {m:<3} {wb:4.0f} rad/s: noise-free error {p[0]:6.2f}, noise {p[1]:6.2f} kN")
        if m == "B":
            b.annotate(f"{wb:g} rad/s", p, xytext=(7, 3), textcoords="offset points", fontsize=7.5, color=INK2)
k3 = (R["clean"]["E0/impact/true/K3"]["rms_kN"], R["noise"]["E0/impact/true/K3/C2"]["noise_kN"]["median"])
b.plot(*k3, "D", ms=7, color=COL["K3"], mec="white", mew=1, zorder=4); print(f"b  K3  M3 setting: noise-free error {k3[0]:6.2f}, noise {k3[1]:6.2f} kN")
b.set_xlim(0, 19); b.set_ylim(0, 50)
b.set_xlabel("Error without noise, kN rms (delay and overshoot)"); b.set_ylabel("Error from noise, kN rms")
b.set_title("b  The price of a quieter filter (level C2)", fontsize=9.5, loc="left")

# ---- c: total error, sine load, motion E0
g2 = gs[1, :].subgridspec(1, 2, wspace=0.08); axc = []
for j, (lv, txt) in enumerate((("C1", "C1: 1 mrad/s, 10 kN m"), ("C2", "C2: 3 mrad/s, 30 kN m"))):
    c = fig.add_subplot(g2[0, j]); axc.append(c)
    for i, m in enumerate(("B", "BW", "KE", "K3")):
        u, v = (R["noise"][f"E0/sine/{p}/{m}/{lv}"]["total_kN"]["median"] for p in ("true", "wrong"))
        c.plot([u, v], [i, i], color=COL[m], lw=2, alpha=0.45, zorder=2)
        c.plot(u, i, "o", ms=7, color="white", mec=COL[m], mew=1.8, zorder=3); c.plot(v, i, "o", ms=8, color=COL[m], mec="white", mew=1, zorder=3)
        c.annotate(f"{u:.1f}", (u, i), xytext=(-7, 0), textcoords="offset points", ha="right", va="center", fontsize=7.5, color=INK2)
        c.annotate(f"{v:.1f}", (v, i), xytext=(7, 0), textcoords="offset points", ha="left", va="center", fontsize=7.5, color=INK2)
        print(f"c  {lv} {m:<3} total error, sine, E0: true parameters {u:6.2f}, wrong parameters {v:6.2f} kN")
    c.set_yticks(range(4), ["B", "BW", "KE", "K3"] if j == 0 else [""] * 4); c.tick_params(axis="y", labelcolor=INK)
    c.set_ylim(3.6, -0.6); c.set_xlim(-2, 42); c.set_xlabel("Total load error, kN rms")
    c.set_title(("c  Hollow: true parameters. Filled: wrong parameters.\n    " if j == 0 else "\n") + "Noise " + txt, fontsize=9.5 if j == 0 else 9.5, loc="left")
for x in (a, b, *axc):
    x.grid(axis="both" if x in (a, b) else "x", color=GRID, lw=0.7); x.set_axisbelow(True); x.tick_params(length=0)
    for s in ("top", "right", "left"):
        x.spines[s].set_visible(False)
    x.spines["bottom"].set_color(GRID)
h = [plt.Line2D([], [], color=COL[m], lw=2.5, ls=(0, (3, 1)) if m == "K3" else "-", label=NAME[m]) for m in NAME]
fig.legend(handles=h, loc="upper center", ncol=4, frameon=False, fontsize=8, bbox_to_anchor=(0.53, 1.03), handlelength=1.8, columnspacing=1.4)
for ext in ("png", "pdf"):
    fig.savefig(HERE / f"MS04_NOISE_figure.{ext}", dpi=300, bbox_inches="tight", metadata={"CreationDate": None} if ext == "pdf" else None)
