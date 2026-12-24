# Predictions for Part A: 14 runs in Simscape. Six states of the shovel, check motion and digging, plus the twin. DESIGN CALCULATION.
#   python predict_simscape_runs.py            prints the predictions; keeps the signals in _runs.npy for draw_figures.py (not committed)
#   python predict_simscape_runs.py tables     the same, and writes the two load tables of the Simscape runs, load_tables.mat (done once, before the lock)
import json, sys, time
from scipy.io import savemat
from condition_model import *
g.MOTIONS.update({'check 1': (-20.0, 20.0, 1, 7.75, 0.75, 3), 'check 2': (-17.0, 15.0, 3, 7.85, 0.65, 2), 'digging': (-22.0, 17.0, 2, 7.65, 0.60, 5)})
P = g.L2; PEAK = 400e3; STATES = ['healthy', *CHANGES]
MODELS = {'model with the true values': P, **{f'point at the {w}' if w != 'as drawn' else 'point as drawn': standard_model(P, w) for w in ('centre', 'as drawn', 'outer edge')}}


def digging_table(n=4800):
    """The load of the digging runs over one period of 48 s, from the commanded motion: two strokes, 400 kN at the most."""
    qm, qa, kq, dm, da, kd = g.MOTIONS['digging']; z = motion((qm, qa, kq, 0.0, dm, da, kd, 0.0), n/48.0)
    return digging_load(z['q'], z['qd'], z['d'], z['dd'], PEAK, np.abs(z['qd']).max())


def twin_table(worn):
    """The load that the model of the healthy shovel reads in the digging run with the worn hoist drive, over one period of 48 s."""
    Fx, Fy = as_load(worn, P); k = np.argsort(worn['t'] % 48.0); return Fx[k], Fy[k]


def all_runs():
    table = digging_table(); runs = {('healthy', 'check 1'): solve(P, 'check 1')}
    for s in STATES:
        Q = changed(P, vector(s)); runs[s, 'check 2'] = solve(Q, 'check 2'); runs[s, 'digging'] = solve(Q, 'digging', table)
    runs['twin', 'digging'] = solve(P, 'digging', twin_table(runs['hoist loss', 'digging']))
    return runs


def on(o):
    return np.hypot(*digging_load(o['q'], o['qd'], o['d'], o['dd'], 1.0, 0.0777)) > 0.1


if __name__ == '__main__':
    t0 = time.time(); runs = all_runs(); np.save('_runs.npy', np.array([runs], dtype=object), allow_pickle=True)
    if 'tables' in sys.argv:
        savemat('load_tables.mat', dict(digging=np.column_stack(digging_table()), twin=np.column_stack(twin_table(runs['hoist loss', 'digging']))))
    a = json.load(open('alarm_limits.json'))['main case']; C, limit = np.array(a['spread']), a['limit']
    for s in STATES:
        o = runs[s, 'digging']; print(f"{s:16s} hoist {o['Fh'].min()/1e3:.0f} to {o['Fh'].max()/1e3:.0f} kN, crowd {o['Fm'].min()/1e3:.0f} to {o['Fm'].max()/1e3:.0f} kN, rope at least {min(runs[s, 'check 2']['T'].min(), o['T'].min())/1e3:.0f} kN, digging {100*np.mean(on(o)):.0f} % of the time")
    for label, E in MODELS.items():
        x0 = read_terms([runs['healthy', 'check 1']], E, 1); h = runs['healthy', 'digging']; k = on(h); f = as_load(h, E)
        print(f"\n{label}: load error of the healthy shovel {length((f[0]-h['Fx'])[k], (f[1]-h['Fy'])[k]):.1f} kN")
        for s in STATES:
            x = read_terms([runs[s, 'check 2']], E, 1) - x0; S = score(x, C)[0]; o = runs[s, 'digging']; k = on(o)
            e = [as_load(o, E, y) for y in (None, x)]; e = [length((v[0]-o['Fx'])[k], (v[1]-o['Fy'])[k]) for v in e]
            print(f"  {s:16s} named: {TERMS[S.argmax()] if S.max() > limit else 'healthy':20s} score {S.max():6.1f} (limit {limit:.1f}) read {np.round(x, 2)}  load error {e[0]:5.1f} -> {e[1]:5.1f} kN")
    w, t, h = runs['hoist loss', 'digging'], runs['twin', 'digging'], runs['healthy', 'digging']; rms = lambda v: np.sqrt(np.mean(v**2))/1e3
    print(f"\ntwin: hoist forces differ by {rms(w['Fh']-t['Fh']):.2f} kN RMS, crowd forces {rms(w['Fm']-t['Fm']):.2f}; the true loads differ by {length(w['Fx']-t['Fx'], w['Fy']-t['Fy']):.1f} (while digging {length((w['Fx']-t['Fx'])[on(w)], (w['Fy']-t['Fy'])[on(w)]):.1f})")
    print(f"      same load, worn against healthy: hoist forces differ by {rms(w['Fh']-h['Fh']):.1f} kN RMS; {time.time() - t0:.0f} s")
