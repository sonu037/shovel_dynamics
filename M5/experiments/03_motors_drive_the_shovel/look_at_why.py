# Why do the electric power and the plain torque value fail? Looked at after the run; written after the lock; changes no answer.
#   python look_at_why.py      reads results/shovels_hard.npz and shovels_smooth.npz, prints two tables, draws results/figure_5_why.png
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, 'design')]
import numpy as np                                                     # noqa: E402
import draw_results as d                                               # noqa: E402
from judge_answers import LIMIT                                        # noqa: E402
d.OUT = os.path.join(HERE, 'results'); Z = {f: dict(np.load(os.path.join(d.OUT, f'shovels_{f}.npz'))) for f in ('smooth', 'hard')}
SLOW, OFF = ((0, .1), (.1, .3), (.3, .5), (.5, .7), (.7, 1.01)), ((0, .03), (.03, .06), (.06, .1), (.1, .15), (.15, .21))
share = {}
for f, z in Z.items():
    ok = (z['errors'][:, :4, 1:, 0] <= LIMIT).all(2); slow = z['work'][:, list(z['work_names']).index('loaded and below 1 Hz, crowd')]; off = np.abs(z['shovels'][:, list(z['size_names']).index('heat, hoist')] - 1)
    for name, x, groups in (('crowd motor below 1 Hz, share of its loaded time', slow, SLOW), ('hoist motor: rotor resistance away from the value that the drive uses', off, OFF)):
        print(f'{f}: {name}. Shovels that pass with quiet and with rough signals [%]: ' + ', '.join(d.WAYS))
        for a, b in groups:
            k = (x >= a) & (x < b); share[f, name[:5], a] = p = 100*ok[k].mean(0) if k.any() else np.full(4, np.nan); print(f'   {100*a:3.0f} to {min(100*b, 100):3.0f} %: {k.sum():4d} shovels   ' + '  '.join(f'{v:5.1f}' for v in p))
fig, axes = d.plt.subplots(1, 2, figsize=(10.4, 3.9), sharey=True)
for ax, (key, groups, w, title, label) in zip(axes, (('crowd', SLOW, 0, 'Electric power: fails when the crowd motor is slow for long', 'loaded time in which the crowd motor turns below 1 Hz [%]'), ('hoist', OFF, 1, 'Plain torque value: fails when the heat is far off', 'rotor resistance of the hoist motor, away from the drive value [%]'))):
    v = [share['hard', key, a][w] for a, _ in groups]; ax.bar(range(5), v, width=.62, color=d.BLUE); ax.set_title(title, loc='left', fontsize=10.5, color=d.INK); ax.set_xlabel(label); ax.set_xticks(range(5), [f'{100*a:.0f} to {min(100*b, 100 if key == "crowd" else 20):.0f}' for a, b in groups]); ax.grid(axis='x', visible=False)
    for x, h in enumerate(v): ax.text(x, h + 1.5, f'{h:.0f}', ha='center', fontsize=9.5, color=d.INK)
axes[0].set_ylim(0, 112); axes[0].set_yticks(range(0, 101, 20)); axes[0].set_ylabel('shovels that pass [%]')
d.finish(fig, 'figure_5_why.png', 'Why two ways fail on ground with hard spots', 'Python, the 1,000 shovels of the test in groups. Looked at after the run, not part of the rule. Quiet and rough signals must both pass.', (0, .05, .99, .97))
