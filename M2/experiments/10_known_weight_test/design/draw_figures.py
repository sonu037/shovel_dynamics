# Known-weight test: the two figures of the plan. DESIGN CALCULATION, not a result.
# Usage, from the repository root:  python M2/experiments/10_known_weight_test/design/draw_figures.py
import csv
import os
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
import known_weight_model as k
from known_weight_model import g

HERE = os.path.dirname(os.path.abspath(__file__))
BLUE, ORANGE, INK, SOFT, GRID = '#257de0', '#f47230', '#191919', '#666666', '#e4e4e4'
W = k.KNOWN*k.G/1e3
plt.rcParams.update({'font.size': 10, 'font.family': 'DejaVu Sans', 'text.color': INK, 'axes.labelcolor': SOFT, 'xtick.color': SOFT, 'ytick.color': SOFT,
                     'axes.edgecolor': GRID, 'axes.spines.top': False, 'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.7, 'axes.axisbelow': True})


def forces():
    P = g.L1
    o = {n: k.simulate_quickly(k.with_payload(P, m), mo, ln) for n, m, mo, ln in (('1', 0, 'calibration', 'none'), ('2', k.KNOWN, 'calibration', 'none'), ('4', k.KNOWN, 'check', 'none'), ('7', 0, 'work', 'XY'))}
    c = k.fit(o['1'], o['2'], k.FIELD); r = o['7']; e = k.as_force(r, c)
    fig, ax = plt.subplots(1, 2, figsize=(9.6, 3.7), sharey=True, sharex=True)
    for a, true, est, name in zip(ax, (r['Fx'], r['Fy']), e, ('Horizontal force $F_x$', 'Vertical force $F_y$')):
        a.plot(r['t'] - 24, true/1e3, color=INK, lw=2, label='applied at the bail')
        a.plot(r['t'] - 24, est/1e3, color=BLUE, lw=2, label='read by the calibrated standard model')
        a.set_title(name, loc='left', fontsize=10.5); a.set_xlabel('time [s]'); a.set_xlim(0, 48); a.set_xticks(range(0, 49, 12))
    ax[0].set_ylabel('force [kN]')
    fig.legend(*ax[0].get_legend_handles_labels(), loc='lower left', bbox_to_anchor=(0.0, 0.055), ncol=2, frameon=False)
    fig.suptitle(f'The same model that reads the known weight {100*(1 - k.weigh(o["4"], c)/k.KNOWN):.1f} % low reads the force {100*k.length(k.force_error(r, c))/W:.0f} % of that weight wrong',
                 x=0.01, ha='left', fontsize=11.5)
    fig.text(0.01, 0.005, 'Predicted in Python for runs 1, 2, 4 and 7, geometry only. Not a result.', color=SOFT, fontsize=8.5)
    fig.tight_layout(rect=(0, 0.13, 1, 1)); fig.savefig(os.path.join(HERE, 'figure1_predicted_force_reading.png'), dpi=200); plt.close(fig)


def scatter():
    R = [r for r in csv.DictReader(open(os.path.join(HERE, 'trial_100_random_shovels.csv'))) if r['drives'] == '0' and r['usable'] == '1']
    fig, ax = plt.subplots(figsize=(9.6, 4.6))
    ax.axvspan(-2, 2, color='#efefef', lw=0, zorder=0); ax.axhline(10, color=SOFT, lw=1, ls=(0, (4, 3)))
    for tag, col, mark, name in (('rasuli', BLUE, 'o', 'sheave as a point at its centre'), ('point', ORANGE, '^', 'sheave as a point at its outer edge')):
        x = [100*(float(r[f'{tag}_kg_4'])/k.KNOWN - 1) for r in R]; y = [100*float(r[f'{tag}_force_7'])/W for r in R]
        ax.scatter(x, y, s=46, color=col, marker=mark, edgecolor='white', linewidth=1, label=name)
    ax.set_xlim(-10, 10); ax.set_ylim(0, 140); ax.set_xticks(range(-10, 11, 2))
    ax.text(0, 138, 'weight counted\nas right', ha='center', va='top', color=SOFT, fontsize=9)
    ax.text(9.95, 11.5, 'force counted as wrong above this line', ha='right', color=SOFT, fontsize=9)
    ax.set_xlabel('error of the known weight on a motion the fit has not seen [%]'); ax.set_ylabel('force error [% of the known weight]')
    ax.legend(loc='lower left', bbox_to_anchor=(-0.01, 1.0), ncol=2, frameon=False, borderpad=0)
    fig.suptitle('A right weight does not tell whether the force is right: 100 random shovels', x=0.01, ha='left', fontsize=11.5)
    fig.text(0.01, 0.008, 'Trial in Python with seed 1, geometry only. Used to choose the plan, so not a result.', color=SOFT, fontsize=8.5)
    fig.tight_layout(rect=(0, 0.03, 1, 1)); fig.savefig(os.path.join(HERE, 'figure2_trial_random_shovels.png'), dpi=200); plt.close(fig)
    out = sum(abs(100*(float(r[f'{t}_kg_4'])/k.KNOWN - 1)) > 10 for r in R for t in ('rasuli', 'point')); print('points outside the weight axis:', out)


if __name__ == '__main__':
    forces(); scatter()
