# Chooses the setting of every filter with the trial shovels and writes the predictions. Used once, before the lock.
#   python choose_settings.py <trial .npz> [<trial .npz> ...]       writes filter_settings.json and predictions.json next to this file
# Setting: the one with which most trial shovels pass, with the weaker of the two motor signals. If several are equal, the one with the lowest 90 % point
# of the error. The average that waits is not chosen: it always waits half a second (-3 dB point at 5 rad/s, 0.47 s).
# Range of a count: share of the trial shovels that pass, plus and minus three standard deviations of the difference between 1,000 new shovels and the trial.
import json, os, sys
import numpy as np
import digging_shovels as D
HERE, LIMIT, SHOVELS, WAIT = os.path.dirname(os.path.abspath(__file__)), 10., 1000, 5.


def chosen(e, name):
    """e: errors [shovel, signal, setting]."""
    ok = (e <= LIMIT).sum(0).min(0); top = np.flatnonzero(ok == ok.max()); return WAIT if name == D.FILTERS[4] else D.SETTINGS[min(top, key=lambda w: np.quantile(e[:, :, w], .9, axis=0).max())]


if __name__ == '__main__':
    E = np.concatenate([np.load(f)['errors'][..., 0] for f in sys.argv[1:]]); n = len(E); setting, P = {}, {}
    print(f'{n} trial shovels, motors calibrated with a steel weight. Shovels that pass, in % (weaker motor signal), for every setting [rad/s]\n{"":60s}' + ''.join(f'{w:6g}' for w in D.SETTINGS) + '   chosen')
    for j, case in enumerate(D.NOISE):
        setting[case], P[case] = {}, {}
        for k, which in enumerate(D.SETS):
            setting[case][which], P[case][which] = {}, {}
            for f, name in enumerate(D.FILTERS):
                e = E[:, :, j, k, f]; w = setting[case][which][name] = chosen(e, name); e1 = e[:, :, D.SETTINGS.index(w)]; row = P[case][which][name] = {}
                print(f'{case:7s}{which:37s}{name:22s}' + ''.join(f'{100*x:6.1f}' for x in (e <= LIMIT).mean(0).min(0)) + f'{w:8g}')
                for i, signal in enumerate(D.SIGNALS):
                    p = (np.sum(e1[:, i] <= LIMIT) + 1)/(n + 2); d = 3*np.sqrt(p*(1 - p)*(1/SHOVELS + 1/n))
                    row[signal] = dict(low=max(0, int(np.floor(SHOVELS*(p - d)))), high=min(SHOVELS, int(np.ceil(SHOVELS*(p + d)))), middle=round(float(np.median(e1[:, i])), 2))
    json.dump(setting, open(os.path.join(HERE, 'filter_settings.json'), 'w'), indent=1); json.dump({'trial shovels': n, 'shovels that pass, of 1000': P}, open(os.path.join(HERE, 'predictions.json'), 'w'), indent=1)
    print('\nPredicted shovels that pass, of 1,000, and the error of the middle shovel [%]: electric power | torque value, drive corrects for heat')
    for case, a in P.items():
        for which, b in a.items():
            for name, c in b.items():
                print(f'{case:7s}{which:37s}{name:22s}{setting[case][which][name]:6g} rad/s  ' + '  | '.join(f"{v['low']:5d} to {v['high']:4d}, {v['middle']:5.2f}" for v in c.values()))
