# The three figures of the results. Figures 1 and 2 are drawn from the random shovels, figure 3 from the Simscape shovel.
#   python draw_results.py [random_shovels....json simscape....json output folder]       without arguments: the saved results
import json, os, sys
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from compare_with_predictions import DATA, LIMIT, NEED, ORDER, SHOVELS, SIGNALS, START, TEXTBOOK, TROUBLE, passed   # noqa: E402

BLUE, ORANGE, INK, SOFT, GRID = '#257de0', '#f47230', '#191919', '#666666', '#e4e4e4'
plt.rcParams.update({'font.size': 10, 'font.family': 'DejaVu Sans', 'text.color': INK, 'axes.labelcolor': SOFT, 'xtick.color': SOFT, 'ytick.color': SOFT, 'axes.edgecolor': GRID,
                     'axes.spines.top': False, 'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.7, 'axes.axisbelow': True})
WORDS = {**{c: c[0] + '. ' + c[3].upper() + c[4:] for c in ORDER}, TEXTBOOK: 'Number 5 with the\nsimple textbook model'}
TITLES = {'good': 'Good machine data', 'rough': 'Rough machine data (the case of our WK-20 today)'}


def finish(fig, folder, name, title, note, rect):
    fig.suptitle(title, x=0.01, ha='left', fontsize=11.5); fig.text(0.01, 0.012, note, color=SOFT, fontsize=8.5); fig.tight_layout(rect=rect); fig.savefig(os.path.join(folder, name), dpi=200); plt.close(fig)


def need_line(ax, top):
    ax.axvline(NEED, color=INK, lw=1, ls=(0, (4, 3))); ax.text(NEED - 4, top, f'needed: {NEED}', ha='right', va='center', color=INK, fontsize=9)
    ax.set_xlim(0, SHOVELS); ax.set_xticks(range(0, SHOVELS + 1, 100)); ax.grid(axis='y', visible=False); ax.tick_params(axis='y', length=0, labelcolor=INK)


def calibrations(J, folder):
    rows = ORDER + [TEXTBOOK]; y = np.array([7, 6, 5, 4, 3, 2, .7]); fig, axes = plt.subplots(1, 2, figsize=(10.4, 4.6), sharey=True)
    for ax, data in zip(axes, DATA):
        k = [passed(J, data, c) for c in rows]; ax.barh(y, k, height=.62, color=[BLUE if n >= NEED else ORANGE for n in k])
        for n, h in zip(k, y): ax.text(8 if n > 60 else n + 6, h, str(n), va='center', color='white' if n > 60 else INK, fontsize=9.5)
        need_line(ax, 7.75); ax.set_ylim(.1, 8.1); ax.set_title(TITLES[data], loc='left', fontsize=10.5, color=INK); ax.set_xlabel('shovels read within 10 %, of 400')
    axes[0].set_yticks(y, [WORDS[c] for c in rows]); fig.legend([plt.Rectangle((0, 0), 1, 1, color=c) for c in (BLUE, ORANGE)], [f'at least {NEED} shovels', 'fewer'], loc='upper left', bbox_to_anchor=(0, .94), ncol=2, frameon=False)
    finish(fig, folder, 'figure_1_which_calibration_is_enough.png', 'After which calibration is the digging force read within 10 %?', f'Python, 400 random shovels, start number {START}. For each bar, the weaker of the two motor signals.', (0, .035, 1, .93))


def trouble(J, folder):
    say = {'tilt 1 degree': 'House tilted by about 1 degree,\nnobody measures it', 'friction 20 %': 'Friction changes by 20 %\nfrom day to day', 'distances twice as bad': 'Distances measured\ntwice as badly'}; show = ORDER[3:]; marks = dict(zip(show, (('o', BLUE), ('s', ORANGE), ('D', INK))))
    fig, axes = plt.subplots(1, 2, figsize=(10.4, 4.9), sharey=True); y = np.arange(4)[::-1]
    for ax, data in zip(axes, DATA):
        for i, c in enumerate(show):
            k = [passed(J, data, c)] + [passed(J, f'{data}, {t}', c) for t in TROUBLE]; ax.scatter(k, y + (1 - i)*.25, s=48, marker=marks[c][0], color=marks[c][1], label=WORDS[c], zorder=3, clip_on=False)
            for n, h in zip(k, y + (1 - i)*.25): ax.text(n - 3.2, h, str(n), ha='right', va='center', fontsize=8.5, color=INK, zorder=4, bbox=dict(facecolor='white', edgecolor='none', pad=.8))
        need_line(ax, 3.62); ax.set_xlim(300, 400); ax.set_xticks(range(300, 401, 25)); ax.set_ylim(-.5, 3.85); ax.set_title(TITLES[data], loc='left', fontsize=10.5, color=INK); ax.set_xlabel('shovels read within 10 %, of 400 (axis starts at 300)')
    axes[0].set_yticks(y, ['Nothing goes wrong'] + [say[t] for t in TROUBLE]); fig.legend(*axes[0].get_legend_handles_labels(), loc='upper left', bbox_to_anchor=(0, .93), ncol=3, frameon=False)
    finish(fig, folder, 'figure_2_what_can_spoil_a_calibration.png', 'What can spoil a calibration?', 'Python, the same 400 random shovels, one thing changed at a time. For each mark, the weaker of the two motor signals.', (0, .035, .99, .925))


def simscape(S, folder):
    rows = ORDER + [TEXTBOOK]; y = np.array([7, 6, 5, 4, 3, 2, .7]); fig, axes = plt.subplots(1, 2, figsize=(10.4, 4.2), sharey=True)
    for ax, data in zip(axes, DATA):
        for s, col, m, dy in zip(SIGNALS, (BLUE, ORANGE), 'os', (.13, -.13)):
            v = np.array([list(S[data][s][c].values()) for c in rows]); ax.hlines(y + dy, v.min(1), v.max(1), color=col, lw=2.5, alpha=.45); [ax.scatter(v[:, h], y + dy, s=26, color=col, marker=m, zorder=3, label=s[0].upper() + s[1:] if h == 0 else None) for h in range(4)]
        ax.axvline(LIMIT, color=INK, lw=1, ls=(0, (4, 3))); ax.text(LIMIT + .3, 7.75, 'limit: 10 %', va='center', fontsize=9); ax.set_xlim(0, max(22, np.ceil(max(max(e.values()) for d in S.values() for t in d.values() for e in t.values())))); ax.set_ylim(.1, 8.1); ax.xaxis.set_major_locator(plt.MultipleLocator(5))
        ax.grid(axis='y', visible=False); ax.tick_params(axis='y', length=0, labelcolor=INK); ax.set_title(TITLES[data], loc='left', fontsize=10.5, color=INK); ax.set_xlabel('error of the digging force, % of the largest one')
    axes[0].set_yticks(y, [WORDS[c] for c in rows]); fig.legend(*axes[0].get_legend_handles_labels(), loc='upper left', bbox_to_anchor=(0, .94), ncol=2, frameon=False)
    finish(fig, folder, 'figure_3_the_simscape_shovel.png', 'The Simscape shovel: error of the digging force after each calibration', 'Saved Simscape runs, motors added in Python. Everything we know is wrong by one standard deviation upwards. Four marks: motors cold or hot on the two days.', (0, .035, 1, .93))


if __name__ == '__main__':
    out = os.path.join(HERE, 'results'); a, b, folder = sys.argv[1:] if len(sys.argv) > 1 else (os.path.join(out, f'random_shovels_start{START}.json'), os.path.join(out, 'simscape_shovel.json'), out)
    J, S = json.load(open(a)), json.load(open(b))['judged']; calibrations(J, folder); trouble(J, folder); simscape(S, folder)
