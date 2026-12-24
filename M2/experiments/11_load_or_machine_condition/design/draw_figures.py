# The two figures of the plan. DESIGN CALCULATION, not a result. Needs _runs.npy (predict_simscape_runs.py) and shares_start1.json.
import json
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
from random_shovels import IN_WORDS

BLUE, ORANGE, INK, SOFT, GRID = '#257de0', '#f47230', '#191919', '#666666', '#e4e4e4'
plt.rcParams.update({'font.size': 10, 'font.family': 'DejaVu Sans', 'text.color': INK, 'axes.labelcolor': SOFT, 'xtick.color': SOFT, 'ytick.color': SOFT,
                     'axes.edgecolor': GRID, 'axes.spines.top': False, 'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.7, 'axes.axisbelow': True})


def same_signals():
    R = np.load('_runs.npy', allow_pickle=True)[0]; w, t = R['hoist loss', 'digging'], R['twin', 'digging']
    fig, ax = plt.subplots(1, 2, figsize=(9.6, 3.9))
    for a, get, name in ((ax[0], lambda o: o['Fh']/1e3, 'What the hoist drive measures [kN]'), (ax[1], lambda o: np.hypot(o['Fx'], o['Fy'])/1e3, 'The true load at the tooth tip [kN]')):
        a.plot(w['t'] - 24, get(w), color=ORANGE, lw=4.5, solid_capstyle='round', label='worn hoist drive (13 % loss) and a load')
        a.plot(t['t'] - 24, get(t), color=BLUE, lw=1.7, label='healthy shovel (7 % loss) and another load')
        a.set_title(name, loc='left', fontsize=10.5); a.set_xlim(0, 24); a.set_xticks(range(0, 25, 6)); a.set_ylim(0); a.set_xlabel('time [s]')
    ax[1].annotate('Nothing touches the dipper here,\nso the load must be zero.\nThis gives the worn drive away.', (12, 20), (12, 150), ha='center', color=INK, fontsize=9,
                   arrowprops=dict(arrowstyle='-', color=SOFT, lw=1))
    fig.legend(*ax[0].get_legend_handles_labels(), loc='lower left', bbox_to_anchor=(0.0, 0.05), ncol=2, frameon=False)
    fig.suptitle('Two different shovels, two different loads, the same drive signal', x=0.01, ha='left', fontsize=11.5)
    fig.text(0.01, 0.008, 'Predicted in Python for the digging run with +6 points of hoist loss and for its twin. The crowd drive agrees in the same way. Not a result.', color=SOFT, fontsize=8.5)
    fig.tight_layout(rect=(0, 0.13, 1, 1)); fig.savefig('figure1_same_signals_different_loads.png', dpi=200); plt.close(fig)


def found_in_time():
    J = json.load(open('shares_start1.json')); M, V = J['main case'], J['friction varies 20 %']
    names = {'hoist loss': 'loss in the hoist drive', 'crowd loss': 'loss in the crowd drive', 'saddle friction': 'friction in the saddle bearing', 'slide friction': 'friction where the handle slides', 'dead weight': 'rock stuck in the dipper'}
    fig, ax = plt.subplots(figsize=(9.6, 3.9)); y = np.arange(5)[::-1]
    for k, (n, words) in enumerate(names.items()):
        a, unit = IN_WORDS[n]
        for J1, col, dy, mark in ((M, BLUE, .15, 'o'), (V, ORANGE, -.17, 's')):
            c = J1[n]
            if c['smallest'] is None:
                ax.text(0.15, y[k] + dy, f"not found, up to {c['rows'][-1]['size']*a:g} {unit}", color=INK, va='center', fontsize=9.5); continue
            ax.plot([0, c['cost']], [y[k] + dy]*2, color=col, lw=2); ax.scatter([c['cost']], [y[k] + dy], s=56, color=col, marker=mark, zorder=3, edgecolor='white')
            ax.text(10.15 if 8.7 < c['cost'] < 10 else c['cost'] + 0.25, y[k] + dy, f"+{c['smallest']*a:g} {unit}", va='center', fontsize=9.5)
    ax.axvline(10, color=SOFT, lw=1, ls=(0, (4, 3))); ax.text(9.9, 4.62, 'limit: 10 %', ha='right', color=SOFT, fontsize=9)
    ax.set_yticks(y, names.values()); ax.tick_params(axis='y', length=0, labelcolor=INK); ax.set_ylim(-.6, 4.8); ax.set_xlim(0, 13); ax.grid(axis='y', visible=False)
    ax.set_xlabel('load error that the smallest found change causes, in % of the largest digging force')
    h = [plt.Line2D([], [], color=BLUE, marker='o', lw=2), plt.Line2D([], [], color=ORANGE, marker='s', lw=2)]
    ax.legend(h, ['friction of a healthy shovel varies by 10 % from day to day', 'it varies by 20 %'], loc='lower left', bbox_to_anchor=(-0.01, 1.0), ncol=2, frameon=False, borderpad=0)
    fig.suptitle('Smallest change that is named rightly in at least 90 % of the shovels', x=0.01, ha='left', fontsize=11.5)
    fig.text(0.01, 0.008, 'Trial in Python with 400 random shovels for each colour. Used to choose the plan, so not a result.', color=SOFT, fontsize=8.5)
    fig.tight_layout(rect=(0, 0.03, 1, 1)); fig.savefig('figure2_smallest_change_found.png', dpi=200); plt.close(fig)


if __name__ == '__main__':
    same_signals(); found_in_time()
