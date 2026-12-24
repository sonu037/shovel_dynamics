# The three figures of the results. Figure 1 is read from the Simscape runs 9 and 14, figures 2 and 3 from the random shovels.
# Same look as design/draw_figures.py. Usage, from any folder:  draw_results.py [FOLDER WITH THE RESULTS]
import json
import os
import sys
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
from scipy.io import loadmat
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'results')
sys.path.insert(0, os.path.join(HERE, 'design'))
from random_shovels import IN_WORDS   # noqa: E402

BLUE, ORANGE, INK, SOFT, GRID = '#257de0', '#f47230', '#191919', '#666666', '#e4e4e4'
plt.rcParams.update({'font.size': 10, 'font.family': 'DejaVu Sans', 'text.color': INK, 'axes.labelcolor': SOFT, 'xtick.color': SOFT, 'ytick.color': SOFT,
                     'axes.edgecolor': GRID, 'axes.spines.top': False, 'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.7, 'axes.axisbelow': True})
WORDS = {'hoist loss': 'loss in the hoist drive', 'crowd loss': 'loss in the crowd drive', 'saddle friction': 'friction in the saddle bearing', 'slide friction': 'friction where the handle slides', 'dead weight': 'rock stuck in the dipper'}
CASES = {'main case': 'main case', 'point at the centre': 'rope wheel as a point at its centre', 'point as drawn': 'rope wheel as a point, as drawn in the thesis', 'point at the outer edge': 'rope wheel as a point at its outer edge',
         'friction varies 20 %': 'healthy friction varies by 20 %', 'friction varies 5 %': 'healthy friction varies by 5 %', 'force readings drift 2 %': 'force readings drift by 2 %',
         'larger slow error, 12 kN': 'larger slow error, 12 kN', 'the same motion every day': 'the same motion every day'}


def finish(fig, name, title, note, rect):
    fig.suptitle(title, x=0.01, ha='left', fontsize=11.5); fig.text(0.01, 0.008, note, color=SOFT, fontsize=8.5); fig.tight_layout(rect=rect); fig.savefig(os.path.join(OUT, name), dpi=200); plt.close(fig)


def same_signals():
    def run(name):
        S = loadmat(os.path.join(OUT, name), simplify_cells=True)['signals']; k = S['t'] > 24 - 1e-6; return S['t'][k] - 24, S['hoist_drive'][k, 3]/1e3, np.hypot(*S['load'][k, :2].T)/1e3
    w, t = run('run_09_worn_hoist_drive_digging.mat'), run('run_14_healthy_twin_load.mat'); fig, ax = plt.subplots(1, 2, figsize=(9.6, 3.9))
    for a, i, name in ((ax[0], 1, 'What the hoist drive measures [kN]'), (ax[1], 2, 'The true load at the tooth tip [kN]')):
        a.plot(w[0], w[i], color=ORANGE, lw=4.5, solid_capstyle='round', label='worn hoist drive (13 % loss) and a load'); a.plot(t[0], t[i], color=BLUE, lw=1.7, label='healthy shovel (7 % loss) and another load')
        a.set_title(name, loc='left', fontsize=10.5); a.set_xlim(0, 24); a.set_xticks(range(0, 25, 6)); a.set_ylim(0); a.set_xlabel('time [s]')
    ax[1].annotate('Nothing touches the dipper here,\nso the load must be zero.\nThis gives the worn drive away.', (12, 20), (12, 150), ha='center', color=INK, fontsize=9, arrowprops=dict(arrowstyle='-', color=SOFT, lw=1))
    fig.legend(*ax[0].get_legend_handles_labels(), loc='lower left', bbox_to_anchor=(0.0, 0.05), ncol=2, frameon=False)
    finish(fig, 'figure_1_same_signals_different_loads.png', 'Two different shovels, two different loads, the same drive signal', 'Simscape, digging runs 9 and 14. The crowd drive agrees in the same way.', (0, 0.13, 1, 1))


def found(J):
    M, V = J['main case'], J['friction varies 20 %']; fig, ax = plt.subplots(figsize=(9.6, 3.9)); y = np.arange(5)[::-1]
    for k, n in enumerate(WORDS):
        a, unit = IN_WORDS[n]
        for J1, col, dy, mark in ((M, BLUE, .15, 'o'), (V, ORANGE, -.17, 's')):
            c = J1[n]
            if c['smallest'] is None:
                ax.text(0.15, y[k] + dy, f"not found, up to {c['rows'][-1]['size']*a:g} {unit}", color=INK, va='center', fontsize=9.5); continue
            ax.plot([0, c['cost']], [y[k] + dy]*2, color=col, lw=2); ax.scatter([c['cost']], [y[k] + dy], s=56, color=col, marker=mark, zorder=3, edgecolor='white')
            ax.text(10.15 if 8.7 < c['cost'] < 10 else c['cost'] + 0.25, y[k] + dy, f"+{c['smallest']*a:g} {unit}", va='center', fontsize=9.5)
    ax.axvline(10, color=SOFT, lw=1, ls=(0, (4, 3))); ax.text(9.9, 4.62, 'limit: 10 %', ha='right', color=SOFT, fontsize=9)
    ax.set_yticks(y, WORDS.values()); ax.tick_params(axis='y', length=0, labelcolor=INK); ax.set_ylim(-.6, 4.8); ax.set_xlim(0, 13); ax.grid(axis='y', visible=False)
    ax.set_xlabel('load error that the smallest found change causes, in % of the largest digging force')
    h = [plt.Line2D([], [], color=BLUE, marker='o', lw=2), plt.Line2D([], [], color=ORANGE, marker='s', lw=2)]
    ax.legend(h, ['friction of a healthy shovel varies by 10 % from day to day', 'it varies by 20 %'], loc='lower left', bbox_to_anchor=(-0.01, 1.0), ncol=2, frameon=False, borderpad=0)
    finish(fig, 'figure_2_smallest_change_found.png', 'Smallest change that is named rightly in at least 90 % of the shovels',
           'Python, 400 random shovels for each colour. The main case (blue) has too many false alarms, see figure 3, so this does not count as an answer.', (0, 0.03, 1, 1))


def false_alarms(J):
    fig, ax = plt.subplots(figsize=(9.6, 4.2)); y = np.arange(len(CASES))[::-1]
    for k, (case, words) in enumerate(CASES.items()):
        n, m, lo, hi = J[case]['false alarms']; col = BLUE if case == 'main case' else '#8a8a8a'
        ax.plot([100*lo, 100*hi], [y[k]]*2, color=col, lw=2, solid_capstyle='round'); ax.scatter([100*n/m], [y[k]], s=56, color=col, zorder=3, edgecolor='white'); ax.text(13.2, y[k], f'{n} of {m}', va='center', ha='right', fontsize=9.5)
    ax.axvline(10, color=SOFT, lw=1, ls=(0, (4, 3))); ax.text(9.9, len(CASES) - .45, 'limit for the upper end: 10 %', ha='right', color=SOFT, fontsize=9)
    ax.set_yticks(y, CASES.values()); ax.tick_params(axis='y', length=0, labelcolor=INK); ax.set_ylim(-.6, len(CASES) - .1); ax.set_xlim(0, 13.3); ax.grid(axis='y', visible=False); ax.set_xlabel('healthy shovels that raise an alarm, in % (dot) and 95 % interval (line)')
    finish(fig, 'figure_3_false_alarms.png', 'False alarms: the main case is over the limit that was fixed before the test', 'Python, 400 new random shovels in every case. The alarm limits were set before the lock, on 1,000 other healthy shovels each, to give 5 %.', (0, 0.03, 1, 1))


if __name__ == '__main__':
    J_ = json.load(open(os.path.join(OUT, 'shares_start202612240502.json'))); found(J_); false_alarms(J_)
    if os.path.exists(os.path.join(OUT, 'run_14_healthy_twin_load.mat')):
        same_signals()
