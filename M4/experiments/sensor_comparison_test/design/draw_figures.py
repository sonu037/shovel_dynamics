# Sensor comparison test: the two figures of the plan. DESIGN CALCULATION, not a result.
# Usage: python -I draw_figures.py      (needs choose_filter_settings_output.txt; about 15 s)
import re
import sys
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import sensor_models_and_filters as m   # noqa: E402
from compare_sensors import SETTING     # noqa: E402
BLUE, ORANGE, INK, SOFT, GRID = '#257de0', '#f47230', '#191919', '#666666', '#e4e4e4'
NAME = {'handle': 'sensors on the handle', 'motors': 'encoders on the motors'}; COLOR = {'handle': ORANGE, 'motors': BLUE}
plt.rcParams.update({'font.size': 10, 'font.family': 'DejaVu Sans', 'text.color': INK, 'axes.labelcolor': SOFT, 'xtick.color': SOFT, 'ytick.color': SOFT,
                     'axes.edgecolor': GRID, 'axes.spines.top': False, 'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.7, 'axes.axisbelow': True})


def filter_figure():
    text = (HERE/'choose_filter_settings_output.txt').read_text()
    bands = [float(x) for x in re.search(r'filter setting \[rad/s\]\s+(.*)', text).group(1).split()]
    fig, ax = plt.subplots(1, 2, figsize=(9.6, 4.2), sharey=True)
    for a, name in zip(ax, m.SHOVELS):
        part = text.split(f'Shovel: {name}')[1].split('Shovel:')[0]
        for k in ('motors', 'handle'):
            f, band = SETTING[name][k]
            y = [float(x) for x in re.search(rf'{NAME[k]}\s+{f}\s+(.*)', part).group(1).split()]
            a.plot(bands, y, color=COLOR[k], lw=2, marker='o', ms=4, label=f'{NAME[k]}, {f} filter')
            i = bands.index(band); a.plot(bands[i], y[i], 'o', ms=10, mfc='white', mec=COLOR[k], mew=2.2)
            a.annotate(f'{y[i]:.1f} kN', (bands[i], y[i]), textcoords='offset points', xytext=(0, -15) if k == 'motors' else (0, 12), ha='center', color=INK)
        a.set_xscale('log'); a.set_xticks(bands, [f'{b:g}' for b in bands]); a.minorticks_off(); a.set_ylim(0, 72)
        a.set_title('Shovel: ' + name, loc='left', fontsize=10.5); a.set_xlabel('filter setting [rad/s]: slow and quiet to fast and noisy')
    ax[0].set_ylabel('force error [kN]')
    h, l = ax[0].get_legend_handles_labels(); fig.legend(h, l, loc='lower left', bbox_to_anchor=(0.0, 0.035), ncol=2, frameon=False)
    fig.suptitle('Each sensor needs its own filter setting (circles: the settings fixed for the test)', x=0.01, ha='left', fontsize=11.5)
    fig.text(0.01, 0.005, 'Python shovel, calibration motion, slow load with sudden changes, middle of 200 noise records. Design calculation, not a result.', color=SOFT, fontsize=8.5)
    fig.tight_layout(rect=(0, 0.1, 1, 0.97)); fig.savefig(HERE/'figure1_filter_settings.png', dpi=200); plt.close(fig)


def trace_figure():
    name = 'geometry only'; o = m.simulate(m.SHOVELS[name], 'XY and pulses'); P, S = o['P'], o['setup']; s = m.at_30Hz(o); r = np.random.default_rng(1)
    z = {'handle': m.sensors_on_the_handle(s, P, r, 1), 'motors': m.sensors_on_the_motors(s, P, S, r, 1)}
    fig, ax = plt.subplots(1, 2, figsize=(9.6, 3.9), sharex=True)
    for j, (a, title) in enumerate(zip(ax, ('Horizontal force $F_x$', 'Vertical force $F_y$'))):
        k = (o['t'] >= 40.5) & (o['t'] <= 47); k3 = (s['t'][:, 0] >= 40.5) & (s['t'][:, 0] <= 47)
        for c in ('handle', 'motors'):
            e = m.estimate(z[c], s['Fh'], s['Fm'], P, *SETTING[name][c])[j]
            a.plot(s['t'][k3, 0], e[k3, 0]/1e3, color=COLOR[c], lw=1.8, label='read by the ' + NAME[c])
        a.plot(o['t'][k], o[('Fx', 'Fy')[j]][k]/1e3, color=INK, lw=1.8, label='applied at the tooth tip')
        a.set_title(title, loc='left', fontsize=10.5); a.set_xlabel('time [s]'); a.set_xlim(40.5, 47)
    ax[0].set_ylabel('force [kN]')
    h, l = ax[0].get_legend_handles_labels(); fig.legend([h[2], h[1], h[0]], [l[2], l[1], l[0]], loc='lower left', bbox_to_anchor=(0.0, 0.035), ncol=3, frameon=False)
    fig.suptitle('One sudden change of 50 kN in each direction, read with both sensor cases', x=0.01, ha='left', fontsize=11.5)
    fig.text(0.01, 0.005, 'Python shovel, geometry only, one noise record. Design calculation, not a result.', color=SOFT, fontsize=8.5)
    fig.tight_layout(rect=(0, 0.1, 1, 0.97)); fig.savefig(HERE/'figure2_sudden_change.png', dpi=200); plt.close(fig)


if __name__ == '__main__':
    filter_figure(); trace_figure()
