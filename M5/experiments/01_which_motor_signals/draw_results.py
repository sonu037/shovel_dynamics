# The three figures of the results. Figures 1 and 2 are drawn from the random shovels, figure 3 from the four Simulink runs.
#   python draw_results.py <folder with the saved runs of the first test>       writes to results/
import json, os, sys
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, 'results'); sys.path.insert(0, HERE)
import compare_with_predictions as cp                                  # noqa: E402
from compare_with_predictions import CASES, NEED, SHOVELS, START, WAYS, fr   # noqa: E402

BLUE, ORANGE, INK, SOFT, GRID = '#257de0', '#f47230', '#191919', '#666666', '#e4e4e4'
plt.rcParams.update({'font.size': 10, 'font.family': 'DejaVu Sans', 'text.color': INK, 'axes.labelcolor': SOFT, 'xtick.color': SOFT, 'ytick.color': SOFT, 'axes.edgecolor': GRID,
                     'axes.spines.top': False, 'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.7, 'axes.axisbelow': True})
WORDS = dict(zip(WAYS, ('One motor cable', 'One motor cable, push or pull known', 'Torque value of the drive', 'Torque value, corrected\nafterwards for heat',
                        'Currents and voltages', 'Torque value of a drive\nthat corrects for heat')))


def finish(fig, name, title, note, rect):
    fig.suptitle(title, x=0.01, ha='left', fontsize=11.5); fig.text(0.01, 0.012, note, color=SOFT, fontsize=8.5); fig.tight_layout(rect=rect); fig.savefig(os.path.join(OUT, name), dpi=200); plt.close(fig)


def limit_line(ax, top):
    ax.axvline(NEED, color=INK, lw=1, ls=(0, (4, 3))); ax.text(NEED - 4, top, f'needed: {NEED}', ha='right', va='center', color=INK, fontsize=9)
    ax.set_xlim(0, SHOVELS); ax.set_xticks(range(0, SHOVELS + 1, 100)); ax.grid(axis='y', visible=False); ax.tick_params(axis='y', length=0, labelcolor=INK)


def ways(J, verdict):
    fig, ax = plt.subplots(figsize=(9.6, 4.4)); y = np.arange(len(WAYS))[::-1]; top = len(WAYS) - .35
    for k, w in enumerate(WAYS):
        a, b = (J['ways'][w][c]['passed'] for c in CASES[:2])
        ax.barh(y[k] + .16, a, height=.3, color=BLUE); ax.barh(y[k] - .17, b, height=.3, color=ORANGE)
        for n, dy in ((a, .16), (b, -.17)):
            ax.text(5 if n > 60 else n + 5, y[k] + dy, str(n), va='center', color='white' if n > 60 else INK, fontsize=9)
        ax.text(SHOVELS + 8, y[k], verdict[w].lower(), va='center', color=INK, fontsize=10, clip_on=False)
    limit_line(ax, top); ax.set_ylim(-.6, len(WAYS) - .1); ax.set_yticks(y, [WORDS[w] for w in WAYS]); ax.set_xlabel('shovels with a load error of at most 10 % of the largest digging force, of 400')
    fig.legend(ax.containers[:2], ['error of the motor signals only (this is judged)', 'with small errors of the shovel model added'], loc='upper left', bbox_to_anchor=(0.0, 0.94), ncol=2, frameon=False)
    finish(fig, 'figure_1_which_signals_are_enough.png', 'Which motor signals are enough to read the digging force?', f'Python, 400 random shovels, start number {START}. The answer on the right also needs the four Simulink runs.', (0, 0.035, .99, .95))


def missing(J, verdict):
    names = list(J['missing'])[1:]; fig, ax = plt.subplots(figsize=(9.6, 4.9)); y = np.arange(len(names))[::-1]
    say = {'MUST': 'must be known', 'useful, repaired by the empty dipper': 'empty dipper repairs it', 'not needed for this limit': 'not needed'}
    say2 = {'MUST': 'not good enough', 'not needed for this limit': 'good enough'}      # for clocks and reading rates
    for k, m in enumerate(names):
        a, b = (J['missing'][m][c]['passed'] for c in ('without it', 'after the empty dipper'))
        ax.plot([a, b], [y[k]]*2, color='#bdbdbd', lw=2, zorder=1); ax.scatter([a], [y[k]], s=62, color=ORANGE, marker='s', zorder=3, edgecolor='white', clip_on=False); ax.scatter([b], [y[k]], s=62, color=BLUE, zorder=4 if abs(a - b) > 4 else 2.5, edgecolor='white', clip_on=False)
        ax.text(SHOVELS + 12, y[k], (say2 if m.startswith(('clocks', 'only')) else say)[verdict[m]], va='center', color=INK, fontsize=10, clip_on=False)
    limit_line(ax, len(names) - .35); ax.set_ylim(-.6, len(names) - .1); ax.set_yticks(y, [n[0].upper() + n[1:] for n in names]); ax.set_xlabel('shovels with a load error of at most 10 % of the largest digging force, of 400')
    h = [plt.Line2D([], [], color=ORANGE, marker='s', lw=0, ms=7), plt.Line2D([], [], color=BLUE, marker='o', lw=0, ms=7)]
    fig.legend(h, ['this one thing is missing or wrong', 'the same, after a calibration with the empty dipper'], loc='upper left', bbox_to_anchor=(0.0, 0.945), ncol=2, frameon=False); ax.tick_params(axis='y', pad=10)
    finish(fig, 'figure_2_what_a_missing_piece_of_data_costs.png', 'What must be known besides a right torque value?', 'Python, the same 400 random shovels. One thing at a time is missing. Where the two marks lie on each other, the empty dipper changes nothing.', (0, 0.03, .99, .955))


def digging(saved, S):
    peak = np.hypot(saved['digging']['Fx'], saved['digging']['Fy']).max(); show = (0, 2, 5); o = {k: u[::30][:int(fr.T_END*fr.FS)] for k, u in saved['digging'].items()}; on = (o['t'] >= 24) & (o['t'] <= 48)
    fig, ax = plt.subplots(1, 3, figsize=(9.6, 3.7), sharey=True)
    d = {r: {k: fr.measured(S[r, k, False], S[r, k, True], fr.MOTORS[k], fr.RUNS[r][1], [j, c]) for c, k in enumerate(fr.MOTORS)} for j, r in enumerate(fr.RUNS) if r.startswith('digging')}
    for a, i in zip(ax, show):
        for r, col, text in (('digging_cold', BLUE, 'read, cold motor'), ('digging_hot', ORANGE, 'read, hot motor')):
            x, y = fr.as_load(dict(o, Fh=o['Fh'] + d[r]['hoist'][WAYS[i]], Fm=o['Fm'] + d[r]['crowd'][WAYS[i]]), fr.g.L2); a.plot(o['t'][on] - 24, np.hypot(x, y)[on]/1e3, color=col, lw=1.4, label=text)
        a.plot(o['t'][on] - 24, np.hypot(o['Fx'], o['Fy'])[on]/1e3, color=INK, lw=1.6, ls=(0, (4, 2)), label='true digging force'); a.set_title(('One motor cable', 'Torque value of the drive', 'The same, drive corrects for heat')[show.index(i)], loc='left', fontsize=9.5); a.set_xlabel('time [s]'); a.set_xlim(0, 24); a.set_xticks(range(0, 25, 6))
    ax[0].set_ylabel('size of the digging force [kN]'); ax[0].set_ylim(0); fig.legend(*ax[0].get_legend_handles_labels(), loc='lower left', bbox_to_anchor=(0.0, 0.045), ncol=3, frameon=False)
    finish(fig, 'figure_3_digging_force_read_from_the_motor.png', f'The digging force read from three motor signals (largest true force {peak/1e3:.0f} kN)', 'Simulink, runs 1 and 2. Every value we know about the motor is wrong by one standard deviation.', (0, 0.12, 1, 1))


if __name__ == '__main__':
    J = json.load(open(os.path.join(OUT, f'random_shovels_start{START}.json'))); P = json.load(open(os.path.join(HERE, 'design', 'predictions.json')))
    saved = fr.shovel_runs(sys.argv[1]); S = fr.python_runs(saved) if '--trial' in sys.argv else cp.read_simulink(OUT)[0]    # --trial: Python signals, to test the drawing
    A = cp.answers(fr.load_errors(saved, S), J, P['four runs']); ways(J, A[0]); missing(J, A[1]); digging(saved, S)
