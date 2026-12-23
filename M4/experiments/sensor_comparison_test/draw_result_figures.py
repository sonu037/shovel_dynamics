# Sensor comparison test: the three result figures, drawn only from the result files.
# Usage: python -I draw_result_figures.py SLOW_LOAD.json SUDDEN_CHANGES.json RANDOM_SHOVELS.csv OUTPUT_FOLDER
# Prints every plotted number, so that the figures can be checked against the result files.
import csv
import json
import sys
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
BLUE, ORANGE, INK, SOFT, GRID = '#257de0', '#f47230', '#191919', '#666666', '#e4e4e4'
NAME = {'handle': 'sensors on the handle', 'motors': 'encoders on the motors'}; COLOR = {'handle': ORANGE, 'motors': BLUE}
MARK = {'handle': 's', 'motors': 'o'}
plt.rcParams.update({'font.size': 10, 'font.family': 'DejaVu Sans', 'text.color': INK, 'axes.labelcolor': SOFT, 'xtick.color': SOFT, 'ytick.color': INK,
                     'axes.edgecolor': GRID, 'axes.spines.top': False, 'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.7, 'axes.axisbelow': True})


def pairs(ax, rows, limit):
    """One line per row: (label, handle, motors) in kN."""
    for i, (label, h, m) in enumerate(rows):
        y = len(rows) - 1 - i
        ax.plot([m, h], [y, y], color='#c9c9c9', lw=2, zorder=2, solid_capstyle='round')
        for k, v, side in (('handle', h, 1 if h >= m else -1), ('motors', m, 1 if m > h else -1)):
            ax.plot(v, y, MARK[k], ms=9, color=COLOR[k], mec='white', mew=1.2, zorder=3)
            ax.annotate(f'{v:.1f}', (v, y), textcoords='offset points', xytext=(9*side, 0), ha='left' if side > 0 else 'right', va='center')
        print(f'   {label.replace(chr(10), ", "):46s} handle {h:7.2f}   motors {m:7.2f}')
    ax.set_yticks(range(len(rows))[::-1], [r[0] for r in rows]); ax.set_ylim(-0.6, len(rows) - 0.4); ax.set_xlim(-0.1*limit, limit)
    ax.set_xticks([v for v in ax.get_xticks() if 0 <= v <= limit]); ax.spines['left'].set_visible(False)
    ax.grid(axis='y', visible=False); ax.tick_params(length=0); ax.set_xlabel('force error [kN]')


def legend(fig, y=0.045):
    h = [plt.Line2D([], [], marker=MARK[k], ls='', ms=8, color=COLOR[k], label=NAME[k]) for k in ('handle', 'motors')]
    fig.legend(handles=h, loc='lower left', bbox_to_anchor=(0.0, y), ncol=2, frameon=False, handletextpad=0.3)


def finish(fig, title, note, file, bottom=0.11):
    fig.suptitle(title, x=0.01, ha='left', fontsize=11.5); fig.text(0.01, 0.012, note, color=SOFT, fontsize=8.5)
    fig.tight_layout(rect=(0, bottom, 1, 0.97)); fig.savefig(file, dpi=200); plt.close(fig); print('   ->', file.name)


def main_figure(R, out):
    print('Figure 1')
    whole = [(f"{r['name'].capitalize()}\n{'slow load' if r['load'] == 'slow load' else 'sudden changes'}", r['main']['whole window']['handle'][0], r['main']['whole window']['motors'][0]) for r in R]
    first = [(r['name'].capitalize(), *(r['main']['first second after a change'][k][0] for k in ('handle', 'motors'))) for r in R if r['load'] != 'slow load']
    top = 1.18*max(max(a[1:]) for a in whole + first)
    fig, ax = plt.subplots(1, 2, figsize=(9.6, 3.9), gridspec_kw=dict(width_ratios=(1.25, 1)))
    pairs(ax[0], whole, top); pairs(ax[1], first, top)
    ax[0].set_title('Whole record (48 s)', loc='left', fontsize=10.5); ax[1].set_title('First second after a sudden change', loc='left', fontsize=10.5)
    legend(fig); finish(fig, 'Error of the digging force with each sensor case and its own filter', 'Simscape shovels, middle of 200 records of random sensor errors. The estimator knows the shovel exactly.', out/'figure_1_force_error.png')


def exchange_figure(R, out):
    print('Figure 2')
    fig, ax = plt.subplots(1, 2, figsize=(9.6, 3.3))
    for a, r in zip(ax, [r for r in R if r['load'] != 'slow load']):
        w = r['main']['whole window']; rows = [('own filter', w['handle'][0], w['motors'][0]), ('filter of the\nother sensor', r['swapped']['handle'][0], r['swapped']['motors'][0])]
        pairs(a, rows, 1.18*max(max(x[1:]) for x in rows)); a.set_title('Shovel: ' + r['name'], loc='left', fontsize=10.5)
    legend(fig, 0.05); finish(fig, 'What it costs to use the filter that belongs to the other sensor', 'Simscape shovels, sudden load changes, middle of 200 records. The two panels have different scales.', out/'figure_2_filter_exchanged.png', 0.13)


def random_figure(path, out):
    print('Figure 3')
    with open(path, newline='') as f:
        rows = [r for r in csv.DictReader(f) if r['usable'] == '1']
    fig, ax = plt.subplots(1, 2, figsize=(9.6, 4.7))
    for a, (d, name) in zip(ax, (('0', 'geometry only'), ('1', 'with drives'))):
        h, m = (np.array([float(r[k]) for r in rows if r['drives'] == d]) for k in ('handle_window', 'motors_window'))
        lo, hi = 0.7*min(h.min(), m.min()), 1.12*max(h.max(), m.max())
        a.plot([lo, hi], [lo, hi], color=INK, lw=1.2, zorder=2); a.plot(h, m, 'o', ms=5, color=BLUE, mec='white', mew=0.5, alpha=0.75, zorder=3)
        a.set_xscale('log'); a.set_yscale('log'); a.set_xlim(lo, hi); a.set_ylim(lo, hi); a.set_aspect('equal')
        t = [v for v in (3, 5, 10, 20, 30, 50, 100, 200) if lo < v < hi]; a.set_xticks(t, [str(v) for v in t]); a.set_yticks(t, [str(v) for v in t]); a.minorticks_off()
        a.text(0.05, 0.93, 'above the line: handle better', transform=a.transAxes, color=SOFT, fontsize=9); a.text(0.95, 0.05, 'below the line: encoders better', transform=a.transAxes, ha='right', color=SOFT, fontsize=9)
        a.set_title(f'{name.capitalize()}: encoders better on {int((m < h).sum())} of {len(h)}', loc='left', fontsize=10.5); a.set_xlabel('force error, sensors on the handle [kN]')
        r = h/m; print(f'   {name:14s} {len(h)} shovels, encoders better on {int((m < h).sum())}, times better: middle {np.median(r):.2f}, smallest {r.min():.2f}, largest {r.max():.2f}')
    ax[0].set_ylabel('force error, encoders on the motors [kN]')
    finish(fig, 'Random shovels: one dot is one shovel with its own sizes, motion, load and sensor quality', 'Python shovels, sudden load changes, middle of 20 records each. The black line marks equal errors.', out/'figure_3_random_shovels.png', 0.04)


if __name__ == '__main__':
    R = json.loads(Path(sys.argv[1]).read_text()) + json.loads(Path(sys.argv[2]).read_text()); out = Path(sys.argv[4]); out.mkdir(exist_ok=True)
    R = [r for n in ('geometry only', 'with drives') for r in R if r['name'] == n]
    main_figure(R, out); exchange_figure(R, out); random_figure(sys.argv[3], out)
