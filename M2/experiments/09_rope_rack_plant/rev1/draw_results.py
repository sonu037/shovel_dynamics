# Figures of the 13 Simscape runs of the rope- and rack-driven shovel. Presentation only: written after the
# lock, computes no gate and no verdict (compare_simscape_with_python.py does that).
# Usage, from the repository root: python -I M2/experiments/09_rope_rack_plant/rev1/draw_results.py
#   [--python-signals <folder>]  draws the Python model's own signals into <folder>, to test this script
# Writes results/figure1_load_errors.png and results/figure2_load_over_time.png.
import os
import sys
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt   # noqa: E402
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import compare_simscape_with_python as c   # noqa: E402
g, p = c.g, c.p
BLUE, ORANGE, INK, MUTE, GRID = '#257de0', '#f47230', '#191919', '#666666', '#dddddd'
plt.rcParams.update({'font.size': 10, 'text.color': INK, 'axes.edgecolor': MUTE, 'axes.labelcolor': INK,
                     'xtick.color': MUTE, 'ytick.color': INK, 'font.family': 'DejaVu Sans'})


def rms(e):
    return g.stats(e[0])[1], g.stats(e[1])[1]


def rows(O):
    """Group, label, errors of the Simscape run, prediction of SPEC section 9 [kN]."""
    told = lambda k, pt, dp: (rms(g.estimate(O[k], O[k]['P'], pt, dpoint=dp)), c.P2[(k, pt, dp)])
    out = lambda k, term: (rms(g.estimate(O[k], {**O[k]['P'], **g.TERMS[term]}, 'tip')), c.P3[(k, term)][1::2])
    enc = rms(g.estimate(O['A5'], O['A5']['P'], 'tip', sensors='drive')), c.P6['A5'][:2]
    return [('Where the load acts', [
                ('load at the lip, estimator assumes the bail', *told('A5', 'bail', (0, 0))),
                ('contact point moves 1 m, estimator assumes the tip', *told('A6', 'tip', (0, 0))),
                ('contact point 0.3 m wrong along the handle', *told('A5', 'tip', (0.3, 0)))]),
            ('Rope and rack term left out', [
                ('sheave radius', *out('A5', 'sheave radius')),
                ('offsets of bail and mass from the handle line', *out('A5', 'normal offsets')),
                ('rack moment', *out('A5', 'rack moment')),
                ('rope stretch (motor encoders only)', *enc)]),
            ('Drive term left out (sizes are placeholders)', [
                ('losses in the drives', *out('B5', 'drive losses')),
                ('inertia of the crowd drive', *out('B5', 'crowd drive inertia')),
                ('inertia of the hoist drive', *out('B5', 'hoist drive inertia'))])]


def errors(O, folder):
    fig, ax = plt.subplots(figsize=(10.4, 7.0), dpi=200); y = 0.0; ticks = []
    for title, group in rows(O):
        ax.text(-0.6, y - 0.15, title, ha='right', va='center', fontweight='bold'); y += 0.8
        for name, got, want in group:
            for dy, v, w, col in ((-0.17, got[0], want[0], BLUE), (0.17, got[1], want[1], ORANGE)):
                ax.barh(y + dy, v, height=0.29, color=col, zorder=3)
                ax.plot([w, w], [y + dy - 0.17, y + dy + 0.17], color=INK, lw=1.8, zorder=4)
                ax.text(max(v, w) + 0.6, y + dy, f'{v:.1f}', va='center', fontsize=8.5)
            ticks.append((y, name)); y += 0.95
        y += 0.35
    ax.set_yticks([t[0] for t in ticks], [t[1] for t in ticks]); ax.invert_yaxis(); ax.tick_params(length=0)
    ax.set_xlim(0, 50); ax.xaxis.grid(True, color=GRID, lw=0.7); ax.set_axisbelow(True)
    for k in ('top', 'right', 'left'):
        ax.spines[k].set_visible(False)
    ax.set_xlabel('error of the load estimate, RMS over 48 s, kN (load: 100 kN sine in x and in y)')
    ax.legend([plt.Rectangle((0, 0), 1, 1, color=BLUE), plt.Rectangle((0, 0), 1, 1, color=ORANGE), plt.Line2D([], [], color=INK, lw=1.8)],
              ['horizontal force F$_x$, Simscape run', 'vertical force F$_y$, Simscape run', 'prediction fixed before the run'],
              loc='lower right', frameon=False)
    ax.set_title('What each missing piece costs, on the rope- and rack-driven Simscape shovel', loc='left', fontsize=12, x=-0.62, pad=22)
    fig.savefig(os.path.join(folder, 'figure1_load_errors.png'), bbox_inches='tight', facecolor='white'); plt.close(fig)


def over_time(O, folder):
    o = O['A5']; tip, bail = (g.estimate(o, o['P'], pt) for pt in ('tip', 'bail'))
    fig, axes = plt.subplots(2, 1, figsize=(10.4, 6.6), dpi=200, sharex=True)
    for ax, k, load, name in ((axes[0], 0, o['Fx'], 'horizontal force F$_x$, kN'), (axes[1], 1, o['Fy'], 'vertical force F$_y$, kN')):
        ax.plot(o['t'], load/1e3, color='#c4c4c4', lw=5, solid_capstyle='round', label='true load at the lip')
        ax.plot(o['t'], (load + tip[k])/1e3, color=BLUE, lw=1.6, label='estimate, told the lip')
        ax.plot(o['t'], (load + bail[k])/1e3, color=ORANGE, lw=1.6, label='estimate, told the bail')
        ax.set_ylabel(name); ax.grid(True, color=GRID, lw=0.7); ax.set_xlim(c.T_FROM, c.T_END)
        for s in ('top', 'right'):
            ax.spines[s].set_visible(False)
    axes[1].set_xlabel('time, s')
    axes[0].legend(loc='lower center', bbox_to_anchor=(0.5, 1.0), ncol=3, frameon=False)
    axes[0].set_title('The same measurements, read with the right and the wrong load point (run A5)', loc='left', fontsize=12, pad=30)
    fig.savefig(os.path.join(folder, 'figure2_load_over_time.png'), bbox_inches='tight', facecolor='white'); plt.close(fig)


if __name__ == '__main__':
    if '--python-signals' in sys.argv:
        folder = sys.argv[sys.argv.index('--python-signals') + 1]
        runs = {k: c.as_groups(c.python_run(k, True)) for k in ('A5', 'A6', 'B5')}
    else:
        folder = os.path.join(HERE, 'results'); runs = c.read_runs(folder)
    signals = {k: c.as_model(k, runs[k]) for k in ('A5', 'A6', 'B5')}
    errors(signals, folder); over_time(signals, folder)
