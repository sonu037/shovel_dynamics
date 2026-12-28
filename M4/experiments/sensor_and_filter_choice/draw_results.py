# The figures of the results, drawn from the saved files in results/. Written after the lock; it changes no answer.
#   python draw_results.py                  figures 1 to 3 (Python part)
#   python draw_results.py with matlab      also figure 4, once the 59 MATLAB runs are compared
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, 'design')]
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
from judge_answers import ALL_SETS, AT_ONCE, ENOUGH, FILTERS, LIMIT, NOISE, NOT_ENOUGH, SETS, SHOVELS, SIGNALS, WAITS, verdict, which_pass   # noqa: E402

OUT = os.path.join(HERE, 'results'); START = 202612280707
BLUE, ORANGE, GRAY, INK, SOFT, GRID = '#257de0', '#f47230', '#9a9a9a', '#191919', '#666666', '#e4e4e4'
COLOR = {'enough': BLUE, 'undecided': GRAY, 'not enough': ORANGE}
TITLES = {'quiet': 'Quiet signals (data sheets)', 'rough': 'Rough signals (scatter of a real shovel record)'}
plt.rcParams.update({'font.size': 10, 'font.family': 'DejaVu Sans', 'text.color': INK, 'axes.labelcolor': SOFT, 'xtick.color': SOFT, 'ytick.color': SOFT, 'axes.edgecolor': GRID,
                     'axes.spines.top': False, 'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.7, 'axes.axisbelow': True})


def finish(fig, name, title, note, rect):
    fig.suptitle(title, x=0.01, ha='left', fontsize=11.5); fig.text(0.01, 0.012, note, color=SOFT, fontsize=8.5); fig.tight_layout(rect=rect); fig.savefig(os.path.join(OUT, name), dpi=200); plt.close(fig)


def bars(ax, y, k):
    ax.barh(y, k, height=.6, color=[COLOR[verdict(n)] for n in k])
    for n, h in zip(k, y): ax.text(16, h, str(n), va='center', color='white', fontsize=9.5)
    ax.axvline(ENOUGH, color=INK, lw=1, ls=(0, (4, 3))); ax.set_xlim(0, SHOVELS); ax.set_xticks(range(0, SHOVELS + 1, 200)); ax.grid(axis='y', visible=False); ax.tick_params(axis='y', length=0, labelcolor=INK)


def legend(fig, y):
    fig.legend([plt.Rectangle((0, 0), 1, 1, color=COLOR[v]) for v in COLOR], [f'enough ({ENOUGH} or more)', f'undecided ({NOT_ENOUGH + 1} to {ENOUGH - 1})', f'not enough ({NOT_ENOUGH} or fewer)'], loc='upper left', bbox_to_anchor=(0, y), ncol=3, frameon=False)


def filters(k):
    names = [f[0].upper() + f[1:] for f in AT_ONCE] + ['Average that waits\n(half a second late)']; y = np.array([5, 4, 3, 2, .7]); fig, axes = plt.subplots(1, 2, figsize=(10.4, 4.2), sharey=True)
    for ax, j in zip(axes, range(2)):
        bars(ax, y, k[j, 0]); ax.set_ylim(.1, 5.9); ax.set_title(TITLES[NOISE[j]], loc='left', fontsize=10.5, color=INK); ax.set_xlabel('shovels read within 10 %, of 1,000')
    axes[0].set_yticks(y, names); legend(fig, .94)
    finish(fig, 'figure_1_which_filter.png', 'Which filter reads the digging force with the motors alone?', f'Python, 1,000 random shovels, start number {START}. For each bar, the weaker of the two motor signals. Dashed line: {ENOUGH} shovels are needed.', (0, .035, .99, .93))


def sensors(k):
    names = ['Motors only', 'Motors and a gyro\non the handle', 'Gyro and laser\non the handle']; y = np.array([3, 2, 1]); fig, axes = plt.subplots(2, 2, figsize=(10.4, 5.6), sharey=True, sharex=True)
    for a, j in np.ndindex(2, 2):
        ax = axes[a, j]; v = k[j, :3, :4].max(1) if a == 0 else k[j, :3, 4]; bars(ax, y, v); ax.set_ylim(.4, 3.6); ax.set_title(f"{TITLES[NOISE[j]].split(' (')[0]}, force " + ('at once (the best of four filters)' if a == 0 else 'half a second late'), loc='left', fontsize=10.5, color=INK)
        if a: ax.set_xlabel('shovels read within 10 %, of 1,000')
    for a in range(2): axes[a, 0].set_yticks(y, names)
    legend(fig, .955); finish(fig, 'figure_2_which_sensors.png', 'Which sensors read the digging force?', f'Python, the same 1,000 random shovels. For each bar, the weaker of the two motor signals. Dashed line: {ENOUGH} shovels are needed.', (0, .03, .99, .945))


def one_shovel(z, setting):
    """The shovel whose error with the low-pass (motors only, rough signals, electric power) is the middle one of all: what the filters make of the same readings."""
    import digging_shovels as D
    e = z['fixed'][:, 0, 1, 0, 1, 0]; i = int(z['number'][np.argsort(e)[len(e)//2]]); s = D.shovel(START, i); D.motor_forces([s]); o = s['o']; name, noise = D.SIGNALS[0] if not isinstance(D.SIGNALS, dict) else next(iter(D.SIGNALS)), D.NOISE['rough']
    r = np.random.default_rng([*s['noise'], 1]); F = D.drive_forces(s, name, noise, r); E = s['Q'][name]; Fh, Fm = F['hoist'][:, None]*E['kh'], F['crowd'][:, None]*E['kc']; seed = int(r.integers(1 << 62))
    m = D.motion_read(s, D.SETS[0], noise, np.random.default_rng(seed), E, Fh); both = D.balances(m, Fh, Fm, E, s['P']['tilt']); t = o['t']; true = np.hypot(o['Fx'], o['Fy'])/1e3; top = t[np.argmax(true*((t >= 34) & (t < 62)))]; a, b = top - 10, top + 10; on = (t >= a) & (t <= b)
    show = [('observer', 'Observer'), ('low-pass', 'Low-pass'), (WAITS, 'Average that waits (half a second late)')]; fig, axes = plt.subplots(3, 1, figsize=(10.4, 6.6), sharex=True, sharey=True)
    for ax, (f, label) in zip(axes, show):
        x, y = D.g.joint_to_load(*(D.smoothed(f, setting['rough'][D.SETS[0]][f], *c) for c in both), m['d'] + 1.5 + D.cm.TIP[0], D.cm.TIP[1], m['q']); got = D.force_error(s, m, both, f, setting['rough'][D.SETS[0]][f])[0]
        ax.plot(t[on], true[on], color=INK, lw=2, label='true force'); ax.plot(t[on], np.hypot(x, y)[on, 0]/1e3, color=BLUE, lw=1.4, label='force read by the filter'); ax.set_title(f'{label}: error {got:.1f} %', loc='left', fontsize=10.5, color=INK); ax.set_ylabel('digging force [kN]')
    axes[-1].set_xlabel('time [s]'); axes[0].set_xlim(a, b); axes[0].set_ylim(0); fig.legend(*axes[0].get_legend_handles_labels(), loc='upper left', bbox_to_anchor=(0, .96), ncol=2, frameon=False)
    finish(fig, 'figure_3_one_shovel.png', 'The same readings, three filters: one of the 1,000 shovels', f'Shovel number {i}, the middle one by its error with the low-pass. Motors only, rough signals, electric power. The average is drawn at the time it belongs to.', (0, .03, .99, .945)); print(f'figure 3: shovel {i}, {a:.0f} to {b:.0f} s')


def matlab(X):
    fig, axes = plt.subplots(1, 2, figsize=(10.4, 4.9)); top = 0
    for ax, j in zip(axes, range(2)):
        for f, col, mark in ((WAITS, BLUE, 'o'), ('low-pass', ORANGE, 's')):
            a, b = (X[p][:, 0, j, 0, FILTERS.index(f), 0] for p in ('python', 'matlab')); ax.scatter(a, b, s=30, color=col, marker=mark, edgecolor='white', linewidth=.6, label=f[0].upper() + f[1:], zorder=3); top = max(top, a.max(), b.max())
        ax.set_title(TITLES[NOISE[j]], loc='left', fontsize=10.5, color=INK); ax.set_xlabel('error in Python [% of the largest force]'); ax.set_ylabel('error in MATLAB [% of the largest force]')
    top = np.ceil(top + .5)
    for ax in axes: ax.plot([0, top], [0, top], color=INK, lw=1, zorder=2); ax.fill_between([0, top], [-1, top - 1], [1, top + 1], color=GRID, lw=0, zorder=0, label='allowed: 1 % apart'); ax.set_xlim(0, top); ax.set_ylim(0, top); ax.set_aspect('equal')
    fig.legend(*axes[0].get_legend_handles_labels(), loc='upper left', bbox_to_anchor=(0, .94), ncol=3, frameon=False)
    finish(fig, 'figure_4_matlab_against_python.png', f'The same {len(X["number"])} shovels in MATLAB and in Python', 'Motors only, electric power. Each mark is one shovel. On the line both programs give the same error.', (0, .035, .99, .92))


if __name__ == '__main__':
    z = np.load(os.path.join(OUT, 'random_shovels.npz')); setting = json.load(open(os.path.join(HERE, 'design', 'filter_settings.json'))); k = which_pass(z['number'], z['errors'], setting).sum(0).min(0)
    filters(k); sensors(k); one_shovel(z, setting)
    if 'matlab' in sys.argv: matlab(np.load(os.path.join(OUT, 'matlab_against_python.npz')))
