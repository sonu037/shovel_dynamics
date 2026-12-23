# Known-weight test, random shovels. DESIGN and STUDY code.
# Usage:  python random_shovels.py SEED NUMBER_OF_SHOVELS OUT.csv
# Every shovel gets its own sizes, drives, payload place and three motions, drawn from the ranges below. The standard
# model is calibrated on it with an empty dipper and the known weight. Then two questions: how well does it weigh the
# known load on a motion it has not seen, and how wrong are its forces on a third motion?
import csv
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
import known_weight_model as k
from known_weight_model import g

RANGES = dict(  # low, high, how drawn. See the plan, section 10
    Rs=(0.7, 1.2, 'even'), Rp=(0.25, 0.45, 'even'), hb=(0.3, 0.9, 'even'), hM=(0.0, 0.5, 'even'),
    Md=(46000, 62000, 'even'), c=(-1.8, -0.9, 'even'), Izz=(150e3, 600e3, 'log'),
    Mh=(5.7e3, 570e3, 'log'), Mc=(100e3, 450e3, 'log'), muh=(0.03, 0.12, 'even'), muc=(0.03, 0.12, 'even'),
    EA=(1.4e8, 5.4e8, 'log'))
AHEAD, BELOW = (0.0, 0.5), (0.0, 1.0)          # payload centre from the bail, along and normal to the handle [m]
MAX_ROPE, MAX_CROWD = 1.0, 0.7                 # [m/s], Rasuli's limits


def draw_motion(r):
    """Sine motions inside q3 -40 to 0 deg and bail 8.5 to 10.0 m, within the speed limits."""
    while True:
        kq, kd = r.integers(1, 4), r.integers(1, 6)
        qa, da = r.uniform(8, 20), r.uniform(0.3, 0.75)
        qm, dm = r.uniform(-40 + qa, -qa), r.uniform(7.0 + da, 8.5 - da)
        if kq == kd:
            continue
        t = np.linspace(0, g.TP, 400); w = g.W0
        q, d = np.radians(qm + qa*np.sin(kq*w*t)), dm + da*np.sin(kd*w*t)
        qd, dd = np.radians(qa)*kq*w*np.cos(kq*w*t), da*kd*w*np.cos(kd*w*t)
        _, _, _, _, Jq, Jd = g.rope(q, d, g.P0)
        if np.abs(Jq*qd + Jd*dd).max() <= MAX_ROPE and np.abs(dd).max() <= MAX_CROWD:
            return float(qm), float(qa), int(kq), float(dm), float(da), int(kd)


def one(job):
    seed, n, drives = job
    r = np.random.default_rng([seed, n])
    P = dict(g.P0)
    for name, (a, b, how) in RANGES.items():
        P[name] = float(np.exp(r.uniform(np.log(a), np.log(b))) if how == 'log' else r.uniform(a, b))
    if not drives:
        P.update(Mh=1000.0, Mc=1000.0, muh=0.0, muc=0.0)
    ahead, below = float(r.uniform(*AHEAD)), float(r.uniform(*BELOW))
    m = []
    while len(m) < 3:                              # three motions with different rhythms
        x = draw_motion(r)
        if (x[2], x[5]) not in [(y[2], y[5]) for y in m]:
            m.append(x)
    g.MOTIONS.update(zip(('calibration', 'check', 'work'), m))
    L = k.with_payload(P, k.KNOWN, ahead, P['hb'] - below)
    row = dict(shovel=n, drives=int(drives), usable=0, why='', **{a: P[a] for a in RANGES}, ahead=ahead, below=below, motions=str(m))
    try:
        o = {n2: k.simulate_quickly(Q, mo, ln) for n2, Q, mo, ln in (
            ('1', P, 'calibration', 'none'), ('2', L, 'calibration', 'none'), ('3', P, 'check', 'none'),
            ('4', L, 'check', 'none'), ('6', P, 'work', 'none'), ('7', P, 'work', 'XY'))}
    except Exception as e:                                                   # counted and reported, never hidden
        return dict(row, why=repr(e))
    row['usable'] = int(min(x['T'].min() for x in o.values()) > 0)           # the rope must always pull
    for tag, E, bal in (('rasuli', k.FIELD, False), ('point', k.better_sheave_point(P), False), ('balanced', k.FIELD, True)):
        c = k.fit(o['1'], o['2'], E, bal)
        row.update({f'{tag}_kg_{a}': k.weigh(o[a], c) for a in '1234'})
        row.update({f'{tag}_unexplained': c['rho2'], f'{tag}_mean_vertical_kg_4': k.mean_vertical(o['4'], c),
                    f'{tag}_force_3': k.length(k.force_error(o['3'], c)), f'{tag}_force_4': k.length(k.force_error(o['4'], c, k.KNOWN)),
                    f'{tag}_force_6': k.length(k.force_error(o['6'], c)), f'{tag}_force_7': k.length(k.force_error(o['7'], c)),
                    f'{tag}_KH': c['p'][7], f'{tag}_KC': c['p'][8]})
    return row


if __name__ == '__main__':
    seed, N, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
    with ProcessPoolExecutor() as ex:
        rows = list(ex.map(one, [(seed, n, d) for d in (False, True) for n in range(N)], chunksize=4))
    keys = list(dict.fromkeys(a for r in rows for a in r))
    with open(out, 'w', newline='') as f:
        w = csv.DictWriter(f, keys); w.writeheader(); w.writerows(rows)
    print(f'seed {seed}: {len(rows)} rows, not usable {sum(1 - r["usable"] for r in rows)}, written to {out}')
