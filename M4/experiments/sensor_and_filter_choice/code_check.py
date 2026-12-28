# Checks of the code before the run, on shovels of an old trial start (51). No result of the test. Output: code_check_output.txt.
#   python code_check.py
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'design'))
import digging_shovels as D                                            # noqa: E402
import numpy as np                                                     # noqa: E402
SETTING = json.load(open(os.path.join(HERE, 'design', 'filter_settings.json'))); good = True


def check(name, ok, text):
    global good; good &= bool(ok); print(f"{'PASS' if ok else 'FAIL'}  {name}: {text}")


# 1. the setting means the same for every filter: a load that swings with that speed is shown with 0.7071 of its size. For the low-pass and the average this
#    holds for the smoothing itself; the difference between two readings takes away a little more (x: half a reading; at most 4 % at 30 rad/s)
worst = 0.; t = np.arange(12000)/D.FS
for name, band in {(f, w) for c in SETTING.values() for s in c.values() for f, w in s.items()}:
    y = D.smoothed(name, band, (np.sin(band*t)/band)[:, None], np.zeros((len(t), 1)))[6000:-600, 0]; a = np.stack([np.sin(band*t), np.cos(band*t)], 1)[6000:-600]
    x = band*D.TS/2; part = {D.FILTERS[1]: np.sin(x)/x, D.FILTERS[4]: np.sin(x)/x*np.cos(x)}.get(name, 1.); worst = max(worst, abs(np.hypot(*np.linalg.lstsq(a, y, rcond=None)[0]) - np.sqrt(.5)*part))
check('settings of the filters', worst < 2e-3, f'share shown of a load at the setting is 0.7071, largest difference {worst:.1e}')
# 2. a constant load is read right by every filter
worst = max(abs(D.smoothed(f, w, (5.*t)[:, None], np.full((len(t), 1), 2.))[9000, 0] - 3.) for f, w in SETTING['rough']['motors only'].items()); check('constant load', worst < 1e-6, f'largest difference {worst:.1e} of 3')
for i in range(3):
    s = D.shovel(51, i); o = s['o']; z = D.m.exact({k: (v[:, None] if isinstance(v, np.ndarray) else v) for k, v in o.items()})
    # 3. exact signals and the true shovel: what is left comes only from 30 readings per second and the smoothing
    e = D.force_error(s, z, D.balances(z, o['Fh'][:, None], o['Fm'][:, None], s['P']), D.FILTERS[4], 50.)[0]; check(f'shovel {i}, exact signals and exact model', e < 2., f'error {e:.2f} %')
    # 4. six hits of the drawn size: the largest force is the drawn one, and the fastest change lies at the edge of a hit
    size = np.hypot(o['Fx'], o['Fy']); on = (o['t'] >= D.FROM) & (o['t'] < D.TO); jump = o['t'][on][np.abs(np.diff(size[on], append=size[on][-1])).argmax()]; near = min(abs(jump - a) for a in s['edges'])
    check(f'shovel {i}, hits', len(s['edges']) == 2*D.HITS and abs(size[on].max()/s['largest'] - 1) < .02 and near < .5, f'largest force {size[on].max()/1e3:.0f} kN (drawn {s["largest"]/1e3:.0f}), fastest change {near:.2f} s from the start or end of a hit')
print('CODE CHECK:', 'PASS' if good else 'FAIL'); sys.exit(0 if good else 1)
