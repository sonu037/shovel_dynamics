# Sensor comparison test, random shovels: does the answer hold for other machines, motions, loads and sensor qualities?
# Usage: python -I random_shovels.py SEED NUMBER_OF_SHOVELS OUT.csv       (about 5 s per shovel on 4 cores)
# Machine ranges and motion rules are those of the known-weight test. The filters keep the settings of compare_sensors.py.
import csv
import math
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import sensor_models_and_filters as m   # noqa: E402
from compare_sensors import SETTING     # noqa: E402
g = m.g

RANGES = dict(  # low, high, how drawn
    Rs=(0.7, 1.2, 'even'), Rp=(0.25, 0.45, 'even'), hb=(0.3, 0.9, 'even'), hM=(0.0, 0.5, 'even'),
    Md=(46000, 62000, 'even'), c=(-1.8, -0.9, 'even'), Izz=(150e3, 600e3, 'log'),
    Mh=(5.7e3, 570e3, 'log'), Mc=(100e3, 450e3, 'log'), muh=(0.03, 0.12, 'even'), muc=(0.03, 0.12, 'even'), EA=(1.4e8, 5.4e8, 'log'))
SENSORS = dict(gyro=(3.4e-3, 6.9e-3, 'even'), pulse=(25e3, 100e3, 'log'), zero_error=(-0.1, 0.1, 'even'))
COUNTS = (1024, 2048, 4096, 8192)
RECORDS = 20


def draw(r, a, b, how):
    return float(np.exp(r.uniform(np.log(a), np.log(b))) if how == 'log' else r.uniform(a, b))


def draw_motion(r):
    """Sine motions inside q3 -40 to 0 deg and bail 8.5 to 10.0 m, rope below 1.0 m/s and crowd below 0.7 m/s."""
    while True:
        kq, kd = r.integers(1, 4), r.integers(1, 6); qa, da = r.uniform(8, 20), r.uniform(0.3, 0.75)
        qm, dm = r.uniform(-40 + qa, -qa), r.uniform(7.0 + da, 8.5 - da)
        t = np.linspace(0, g.TP, 400); w = g.W0
        _, _, _, _, Jq, Jd = g.rope(np.radians(qm + qa*np.sin(kq*w*t)), dm + da*np.sin(kd*w*t), g.P0)
        qd, dd = np.radians(qa)*kq*w*np.cos(kq*w*t), da*kd*w*np.cos(kd*w*t)
        if kq != kd and np.abs(Jq*qd + Jd*dd).max() <= 1.0 and np.abs(dd).max() <= 0.7:
            return float(qm), float(qa), int(kq), float(dm), float(da), int(kd)


def quick(P):
    keep = g.solve_ivp; g.solve_ivp = lambda *a, **k: keep(*a, **{**k, 'max_step': 0.02})
    try:
        return g.simulate(P, 'random', 'XY and pulses', 'tip', tw=0.0, rtol=1e-7, atol=1e-7)     # within 2 N of the strict setting
    finally:
        g.solve_ivp = keep


def one(job):
    seed, n, drives = job
    r = np.random.default_rng([seed, n]); name = 'with drives' if drives else 'geometry only'
    P = {**g.P0, **{k: draw(r, *v) for k, v in RANGES.items()}}
    if not drives:
        P.update(Mh=1000.0, Mc=1000.0, muh=0.0, muc=0.0)
    x = {k: draw(r, *v) for k, v in SENSORS.items()}; counts = int(r.choice(COUNTS)); motion = draw_motion(r)
    g.MOTIONS['random'] = motion; m.PULSE_SIZE = x['pulse']
    row = dict(shovel=n, drives=int(drives), usable=0, why='', **{k: P[k] for k in RANGES}, **x, counts=counts, motion=str(motion))
    try:
        o = quick(P)
        s = m.at_30Hz(o); S = o['setup']; row['usable'] = int(o['T'].min() > 0)
        zh = m.sensors_on_the_handle(s, P, r, RECORDS, gyro=x['gyro'])
        zm = m.sensors_on_the_motors(s, P, S, r, RECORDS, counts=counts, zero_error=x['zero_error'])
        H, M = SETTING[name]['handle'], SETTING[name]['motors']
        row['stiffness'] = S['K']
        for tag, only in (('window', None), ('after_change', m.edge_seconds)):
            row[f'handle_{tag}'] = float(np.median(m.force_error(s, zh, P, *H, only=only)))
            row[f'motors_{tag}'] = float(np.median(m.force_error(s, zm, P, *M, only=only)))
        row['handle_swapped'] = float(np.median(m.force_error(s, zh, P, *M))); row['motors_swapped'] = float(np.median(m.force_error(s, zm, P, *H)))
    except Exception as e:                                                       # counted and reported, never hidden
        return dict(row, usable=0, why=repr(e))
    return row


def interval(k, n):
    """Exact binomial 95 % interval."""
    from scipy.stats import beta
    return (beta.ppf(.025, k, n - k + 1) if k else 0.0), (beta.ppf(.975, k + 1, n - k) if k < n else 1.0)


if __name__ == '__main__':
    seed, N, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
    with ProcessPoolExecutor(4) as ex:
        rows = list(ex.map(one, [(seed, n, d) for d in (False, True) for n in range(N)]))
    keys = list(dict.fromkeys(a for r in rows for a in r))
    with open(out, 'w', newline='') as f:
        w = csv.DictWriter(f, keys); w.writeheader(); w.writerows(rows)
    print(f'seed {seed}: {len(rows)} shovels, not usable {sum(1 - r["usable"] for r in rows)}')
    for d, name in enumerate(('geometry only', 'with drives')):
        R = [r for r in rows if r['drives'] == d and r['usable']]; n = len(R)
        for tag in ('window', 'after_change'):
            q = np.array([r[f'handle_{tag}']/r[f'motors_{tag}'] for r in R]); k = int((q > 1).sum()); a, b = interval(k, n)
            print(f'  {name}, {tag}: motors better in {k} of {n} ({100*a:.0f} to {100*b:.0f} %), handle/motors {np.median(q):.2f} (middle), {q.min():.2f} (smallest), '
                  f'errors {np.median([r[f"handle_{tag}"] for r in R]):.1f} and {np.median([r[f"motors_{tag}"] for r in R]):.1f} kN')
        k = sum(r['handle_swapped'] > r['handle_window'] and r['motors_swapped'] > r['motors_window'] for r in R); a, b = interval(k, n)
        print(f'  {name}: each sensor better with its own filter in {k} of {n} ({100*a:.0f} to {100*b:.0f} %)')
