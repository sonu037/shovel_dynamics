# Known-weight test: the two figures of results.md, drawn from the saved Simscape signals and results/random_shovels.csv.
# Written after the lock, for presentation only. The readings come from the locked fit code (design/known_weight_model.py).
# Usage, from the repository root:  python M2/experiments/10_known_weight_test/draw_results.py [FOLDER WITH RUNS]
import csv
import os
import sys
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
import compare_with_predictions as c
from compare_with_predictions import audited, k

HERE = os.path.dirname(os.path.abspath(__file__)); RUNS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'results')
BLUE, ORANGE, INK, SOFT, GRID = '#257de0', '#f47230', '#191919', '#666666', '#e4e4e4'
W = c.W
plt.rcParams.update({'font.size': 10, 'font.family': 'DejaVu Sans', 'text.color': INK, 'axes.labelcolor': SOFT, 'xtick.color': SOFT, 'ytick.color': SOFT,
                     'axes.edgecolor': GRID, 'axes.spines.top': False, 'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.7, 'axes.axisbelow': True})


def forces(O):
    f = c.fits(O, 'geometry_only')['own']; r = O['geometry_only_7']; e = k.as_force(r, f); w, F = c.readings(O, 'geometry_only', f)
    fig, ax = plt.subplots(1, 2, figsize=(9.6, 3.7), sharey=True, sharex=True)
    for a, true, est, name in zip(ax, (r['Fx'], r['Fy']), e, ('Horizontal force $F_x$', 'Vertical force $F_y$')):
        a.plot(r['t'] - 24, true/1e3, color=INK, lw=2, label='applied at the bail')
        a.plot(r['t'] - 24, est/1e3, color=BLUE, lw=2, label='read by the calibrated standard model')
        a.set_title(name, loc='left', fontsize=10.5); a.set_xlabel('time [s]'); a.set_xlim(0, 48); a.set_xticks(range(0, 49, 12))
    ax[0].set_ylabel('force [kN]')
    fig.legend(*ax[0].get_legend_handles_labels(), loc='lower left', bbox_to_anchor=(0.0, 0.055), ncol=2, frameon=False)
    fig.suptitle(f'The model that reads the known weight {100*(1 - w[1]/k.KNOWN):.1f} % low reads the force {100*F[1]/W:.0f} % of that weight wrong', x=0.01, ha='left', fontsize=11.5)
    fig.text(0.01, 0.005, 'Simscape runs 1, 2, 4 and 7, geometry only (no motor inertia, no losses). Fit in Rasuli\'s own form.', color=SOFT, fontsize=8.5)
    fig.tight_layout(rect=(0, 0.13, 1, 1)); fig.savefig(os.path.join(HERE, 'results', 'figure_1_force_reading_after_calibration.png'), dpi=200); plt.close(fig)


def random_shovels(O):
    R = [r for r in csv.DictReader(open(os.path.join(HERE, 'results', 'random_shovels.csv'))) if r['drives'] == '0' and r['usable'] == '1']
    fig, ax = plt.subplots(1, 2, figsize=(9.6, 4.9), sharey=True); out = [0, 0]; LIM = (10, 120, 130)
    ax[0].axvspan(-2, 2, color='#efefef', lw=0, zorder=0)
    for a in ax:
        a.axhline(10, color=SOFT, lw=1, ls=(0, (4, 3)))
    ax[1].axvline(10, color=SOFT, lw=1, ls=(0, (4, 3)))
    for tag, key, col, mark, name in (('rasuli', 'own', BLUE, 'o', 'sheave as a point at its centre'), ('point', 'edge', ORANGE, '^', 'sheave as a point at its outer edge')):
        get = lambda n: np.array([float(r[f'{tag}_{n}']) for r in R])
        x, y, z = 100*(get('kg_4')/k.KNOWN - 1), 100*get('force_7')/W, 100*get('force_3')/W
        out[0] += int(((abs(x) > LIM[0]) | (y > LIM[2])).sum()); out[1] += int(((z > LIM[1]) | (y > LIM[2])).sum())
        f = c.fits(O, 'geometry_only')[key]; w, F = c.readings(O, 'geometry_only', f); empty = k.length(k.force_error(O['geometry_only_3'], f))
        for a, u, v in ((ax[0], x, 100*(w[1]/k.KNOWN - 1)), (ax[1], z, 100*empty/W)):
            a.scatter(u, y, s=22, color=col, marker=mark, edgecolor='white', linewidth=0.6, label=name)
            a.scatter([v], [100*F[1]/W], s=110, color=col, marker=mark, edgecolor=INK, linewidth=1.6, zorder=5, label='Simscape shovel' if key == 'own' else None)
    ax[0].set_xlim(-LIM[0], LIM[0]); ax[0].set_ylim(0, LIM[2]); ax[0].set_xticks(range(-10, 11, 2)); ax[1].set_xlim(0, LIM[1]); ax[1].set_xticks(range(0, 121, 20))
    ax[0].text(0, LIM[2] - 2, 'weight counted\nas right', ha='center', va='top', color=SOFT, fontsize=9); ax[1].text(119, 3, 'force counted as wrong above this line', ha='right', color=SOFT, fontsize=9)
    ax[1].text(11.5, LIM[2] - 2, 'force check\nraises the flag', va='top', color=SOFT, fontsize=9)
    ax[0].set_title('The weight check does not show the force error', loc='left', fontsize=10.5); ax[1].set_title('The force left over with the empty dipper follows it', loc='left', fontsize=10.5)
    ax[0].set_xlabel('error of the known weight [%]'); ax[1].set_xlabel('force read with the empty dipper [% of the known weight]'); ax[0].set_ylabel('force error on another motion [% of the known weight]')
    h, l = ax[0].get_legend_handles_labels(); order = [l.index(n) for n in ('sheave as a point at its centre', 'sheave as a point at its outer edge', 'Simscape shovel')]
    fig.legend([h[i] for i in order], [l[i] for i in order], loc='lower left', bbox_to_anchor=(0.0, 0.045), ncol=3, frameon=False)
    fig.text(0.01, 0.008, f'400 random shovels in Python, geometry only. Large marks with a dark edge: the Simscape shovel. Points outside the axes: {out[0]} left, {out[1]} right.', color=SOFT, fontsize=8.5)
    fig.tight_layout(rect=(0, 0.1, 1, 1)); fig.savefig(os.path.join(HERE, 'results', 'figure_2_random_shovels.png'), dpi=200); plt.close(fig); print('outside the axes', out)


if __name__ == '__main__':
    raw = audited.read_runs(RUNS); O = {r: audited.as_model(r, raw[r]) for r in c.RUNS}
    forces(O); random_shovels(O)
