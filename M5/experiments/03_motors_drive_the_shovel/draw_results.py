# The figures of the results, drawn from the saved files in results/. It changes no answer.
#   python draw_results.py                  figures 1 to 3 (Python part)
#   python draw_results.py with matlab      also figure 4, once the MATLAB runs are compared
#   python draw_results.py trial <folder>   the same three figures from the trial files, to test this script; written into <folder>
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, 'design')]
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt                                        # noqa: E402
import numpy as np                                                     # noqa: E402
import shovels_and_readings as R                                       # noqa: E402
from judge_answers import ALL_WAYS, AT_LIMIT, ENOUGH, JUDGED, MATLAB_LIMIT, NOISE, NOT_ENOUGH, WAYS, WHAT_IF, passed, verdict      # noqa: E402

BLUE, ORANGE, GRAY, INK, SOFT, GRID = '#257de0', '#f47230', '#9a9a9a', '#191919', '#666666', '#e4e4e4'
COLOR = {'enough': BLUE, 'undecided': GRAY, 'not enough': ORANGE}
NAMES = ['Electric power', 'Plain torque value', 'Torque value of a drive\nthat corrects for heat', 'Torque value and\npower together']
plt.rcParams.update({'font.size': 10, 'font.family': 'DejaVu Sans', 'text.color': INK, 'axes.labelcolor': SOFT, 'xtick.color': SOFT, 'ytick.color': SOFT, 'axes.edgecolor': GRID,
                     'axes.spines.top': False, 'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.7, 'axes.axisbelow': True})


def finish(fig, name, title, note, rect):
    fig.suptitle(title, x=0.01, ha='left', fontsize=11.5); fig.text(0.01, 0.012, note, color=SOFT, fontsize=8.5); fig.tight_layout(rect=rect); fig.savefig(os.path.join(OUT, name), dpi=200); plt.close(fig)


def bars(ax, y, k, n):
    k = np.asarray(k)*1000/n; ax.barh(y, k, height=.6, color=[COLOR[verdict(v)] for v in k])
    for v, h in zip(k, y): ax.text(16, h, f'{v:.0f}', va='center', color='white' if verdict(v) == 'enough' else INK, fontsize=9.5)
    ax.axvline(ENOUGH, color=INK, lw=1, ls=(0, (4, 3))); ax.set_xlim(0, 1000); ax.set_xticks(range(0, 1001, 200)); ax.grid(axis='y', visible=False); ax.tick_params(axis='y', length=0, labelcolor=INK)


def legend(fig, y):
    fig.legend([plt.Rectangle((0, 0), 1, 1, color=COLOR[v]) for v in COLOR], [f'enough ({ENOUGH} or more)', f'undecided ({NOT_ENOUGH + 1} to {ENOUGH - 1})', f'not enough ({NOT_ENOUGH} or fewer)'], loc='upper left', bbox_to_anchor=(0, y), ncol=3, frameon=False)


def four_ways(Z):
    y = np.array([4, 3, 2, 1]); fig, axes = plt.subplots(2, 2, figsize=(10.4, 6.2), sharex=True, sharey=True)
    for a, (f, (ground, _)) in enumerate(JUDGED.items()):
        for j, c in enumerate(NOISE):
            ax = axes[a, j]; bars(ax, y, passed(Z[f])[:4, j], int(Z[f]['drawn'])); ax.set_ylim(.4, 4.6); ax.set_title(f'{ground[0].upper() + ground[1:]}, {c} signals', loc='left', fontsize=10.5, color=INK)
            if a: ax.set_xlabel('shovels read within 10 %, of 1,000')
        axes[a, 0].set_yticks(y, NAMES)
    legend(fig, .955); finish(fig, 'figure_1_which_motor_signals.png', 'Which motor signals still give the digging force when the motors drive the shovel?', f'Python, {TEXT}. The worst of the four cases counts. Dashed line: {ENOUGH} shovels are needed.', (0, .03, .99, .945))


def what_if(Z):
    names = NAMES + ['Torque value and power,\nwrong field curve']; y = np.array([5, 4, 3, 2, 1]); rows = [0, 1, 2, 3, 5]; titles = {'smooth_october': 'October field curve,\nsmooth ground', 'hard_october': 'October field curve,\nhard spots', 'stuck': 'Dipper stuck for\nup to 10 seconds'}
    fig, axes = plt.subplots(1, 3, figsize=(10.4, 4.4), sharex=True, sharey=True)
    for ax, f in zip(axes, WHAT_IF):
        k = passed(Z[f]).min(1)[rows]; u = y if f != 'stuck' else y[:4]; bars(ax, u, k[:len(u)], int(Z[f]['drawn'])); ax.set_ylim(.4, 5.6); ax.set_title(titles[f], loc='left', fontsize=10.5, color=INK); ax.set_xlabel('shovels within 10 %, of 1,000')
    axes[2].text(16, 1, 'does not apply', va='center', color=SOFT, fontsize=9); axes[0].set_yticks(y, names); legend(fig, .94)
    finish(fig, 'figure_3_what_if.png', 'What if? Reported, but not part of the answer', f'Python, {TEXT}. For each bar, the weaker of quiet and rough signals.', (0, .03, .99, .925))


def force_read(s, way, case):
    """The digging force that one way reads with the signals of one noise case, as in errors() of the test. Returns the force [kN] and its error [%]."""
    c = way == WAYS[2]; o = R.thinned(s['o'][c]); t = o['t']; on = (t >= R.FROM - 1e-9) & (t < R.TO - 1e-9); big = np.hypot(o['Fx'], o['Fy'])[on].max(); S = dict(o=o, largest=big, edges=[]); j = 1 + NOISE.index(case); noise = R.NOISE[case]
    rn = np.random.default_rng([*s['seed'], 8, j]); draw = rn.standard_normal((2, 3, len(t))); seed = int(rn.integers(1 << 62)); F = {}
    for (k, (u, id_, power, f)), n in zip(R.digging_records(s, c).items(), draw):
        K = s['K'][k]; sd = np.hypot(.005, noise['force']/K['FN'] if noise['force'] >= 1 else 0.); a, b, p = u + sd*n[0], id_ + sd*n[1], power + sd*n[2]
        F[k] = (p if way == WAYS[0] else a if way != WAYS[3] else R.together(a, b, K, R.work_out_heat([(a, b, p, f)], K, s['share'], R.D.TS, False), s['share'], R.D.TS, False))*K['FN']
    E = s['Q'][way]; Fh, Fm = (F[k][:, None]*s['wrong'][k]*E[g] for k, g in (('hoist', 'kh'), ('crowd', 'kc'))); z = R.D.motion_read(S, 'motors only', noise, np.random.default_rng(seed), E, Fh); both = R.D.balances(z, Fh, Fm, E, s['tilt'])
    x, y = R.D.g.joint_to_load(*(R.D.smoothed(R.FILTER, R.BAND, *b) for b in both), z['d'] + 1.5 + R.D.cm.TIP[0], R.D.cm.TIP[1], z['q']); return t, np.hypot(o['Fx'], o['Fy'])/1e3, np.hypot(x, y)[:, 0]/1e3, R.D.force_error(S, z, both, R.FILTER, R.BAND)[0]


def one_shovel(Z):
    """The shovel whose error with the electric power (hard spots, rough signals) is the middle one of those that work at the limit with both motors."""
    z = Z['hard']; j = 1 + NOISE.index('rough'); w = z['work']; k = np.flatnonzero((w[:, 0] > AT_LIMIT['hoist'][0]) & (w[:, 1] > AT_LIMIT['crowd'][0])); e = z['errors'][k, 0, j, 0]; i = int(z['number'][k[np.argsort(e)[len(e)//2]]]); s = R.shovel(int(z['start']), i, 'hard spots')
    fig, axes = plt.subplots(4, 1, figsize=(10.4, 9), sharex=True, gridspec_kw=dict(height_ratios=[1, 1, 1, .8]))
    for ax, way in zip(axes, (WAYS[0], WAYS[1], WAYS[3])):
        t, true, got, error = force_read(s, way, 'rough'); ax.plot(t, true, color=INK, lw=2, label='true digging force'); ax.plot(t, got, color=BLUE, lw=1.4, label='digging force that is read'); ax.set_ylim(0, true.max()*1.25); ax.set_ylabel('digging force [kN]')
        ax.set_title(f'{way[0].upper() + way[1:]}: error {error:.1f} % of the largest force', loc='left', fontsize=10.5, color=INK)
    o = s['o'][False]; ax = axes[3]
    for n, h, c, name in (('hoist', 'Fh', BLUE, 'hoist motor'), ('crowd', 'Fm', ORANGE, 'crowd motor')): ax.plot(o['t'], 100*o[h]/s['M'][n]['FN']/s['limit'][n], color=c, lw=1.4, label=name)
    ax.axhline(100, color=INK, lw=1, ls=(0, (4, 3))); ax.set_ylabel('torque\n[% of the limit]'); ax.set_ylim(-110, 125); ax.set_yticks([-100, 0, 100]); ax.set_xlabel('time [s]'); ax.set_xlim(R.FROM, R.TO); ax.legend(loc='lower left', ncol=2, frameon=False, fontsize=9); ax.set_title('How hard the motors work', loc='left', fontsize=10.5, color=INK)
    axes[0].legend(loc='upper right', ncol=2, frameon=False, fontsize=9, bbox_to_anchor=(1, 1.2)); finish(fig, 'figure_2_one_shovel.png', f'One shovel on ground with hard spots (number {i}), rough signals', 'Python. The force is read half a second late; it is drawn at the time it belongs to.\nDashed line: torque limit of the drive. The true torque can be a little above it, because the drive believes in a wrong heat.', (0, .035, .99, .975))


def matlab_figure(X):
    d = np.abs(X['matlab'] - X['python'])[:, :4, 1:, 0].max(2); fig, ax = plt.subplots(figsize=(10.4, 3.4))
    for i, y in zip(range(4), (4, 3, 2, 1)):
        x = np.maximum(d[X['corrected'] == (i == 2), i], 1e-5); r = np.random.default_rng(0); ax.scatter(x, y + r.uniform(-.18, .18, len(x)), s=22, color=BLUE, alpha=.7, lw=0); ax.text(3.2, y, f'at most {x.max():.3f} %', va='center', fontsize=9.5, color=INK)
    ax.set_xscale('log'); ax.set_xlim(1e-5, 30); ax.axvline(MATLAB_LIMIT, color=INK, lw=1, ls=(0, (4, 3))); ax.set_yticks([4, 3, 2, 1], NAMES); ax.tick_params(axis='y', length=0, labelcolor=INK); ax.set_ylim(.4, 4.6); ax.grid(axis='y', visible=False); ax.set_xlabel('difference of the error between MATLAB and Python [% of the largest digging force]')
    finish(fig, 'figure_4_matlab_against_python.png', 'MATLAB Simscape and Python read the same shovels', f'One dot for each run: {int((X["corrected"] == 0).sum())} with plain drives, {int((X["corrected"] == 1).sum())} with drives that correct for heat. Dashed line: 1 % is allowed.', (0, .04, .99, .97))


if __name__ == '__main__':
    trial = 'trial' in sys.argv; OUT = sys.argv[-1] if trial else os.path.join(HERE, 'results'); Z = {f: dict(np.load(os.path.join(HERE, 'design', 'trial', f'{f}.npz') if trial else os.path.join(HERE, 'results', f'shovels_{f}.npz'))) for f in {**JUDGED, **WHAT_IF}}
    TEXT = f'{int(Z["hard"]["drawn"]):,} random shovels, start number {int(Z["hard"]["start"])}'; four_ways(Z); one_shovel(Z); what_if(Z)
    if 'matlab' in sys.argv: matlab_figure(dict(np.load(os.path.join(HERE, 'results', 'matlab_against_python.npz'))))
