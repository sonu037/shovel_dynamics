# Audit of the sensor comparison test: files, locks, every number of the comparison and all 400 random shovels, with own code (own_shovel.py).
# Usage: python recompute_from_signals.py > recompute_from_signals_output.txt        (about 3 minutes on 4 cores)
# Rows without random errors must agree within 0.02 kN; rows with random errors within 3 % or 0.15 kN (own random numbers).
import csv
import hashlib
import json
import math
import re
import subprocess
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
import own_shovel as o

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
TEST = ROOT/'M4/experiments/sensor_comparison_test'
OLD = ROOT/'M2/experiments/09_rope_rack_plant/rev1/results'
RUNS = {('geometry only', 'slow load'): OLD/'run_A5_load_in_x_and_y_at_the_tooth_tip.mat', ('with drives', 'slow load'): OLD/'run_B5_load_in_x_and_y_at_the_tooth_tip.mat',
        ('geometry only', 'slow load and sudden changes'): TEST/'results/run_geometry_only_sudden_changes.mat', ('with drives', 'slow load and sudden changes'): TEST/'results/run_with_drives_sudden_changes.mat'}
git = lambda *a: subprocess.run(['git', '-C', str(ROOT), *a], capture_output=True, text=True, check=True).stdout.strip()
md5 = lambda p: hashlib.md5(Path(p).read_bytes()).hexdigest()
bad = []


def note(ok, text):
    print(f"  {'ok    ' if ok else 'DIFFERS'} {text}")
    if not ok:
        bad.append(text)


def files():
    print('1. Files, locks, order')
    for name, commit in (('locked_files_md5.txt', '15be66b'), ('locked_files_md5_part_b.txt', '596ecdb')):
        rows = [x.split(maxsplit=1) for x in (TEST/name).read_text().splitlines() if re.match(r'[0-9a-f]{32} ', x)]
        note(all(md5(ROOT/f.strip('* ')) == m for m, f in rows), f'{name}: {len(rows)} files unchanged')
        note(not git('diff', '--name-only', commit, 'HEAD', '--', *[f.strip('* ') for _, f in rows]), f'the same files are identical to commit {commit}')
    log = (TEST/'results/run_sudden_changes_log.txt').read_text()
    for n in ('geometry_only', 'with_drives'):
        note(md5(TEST/f'results/run_{n}_sudden_changes.mat') in log.lower(), f'MD5 of run_{n}_sudden_changes.mat stands in the log of MATLAB Online')
    for c in ('4006b99', '15be66b', '596ecdb', 'ccae748', '6d0ed70', 'a8a3e1d', '48d8a7c'):
        print('        ', git('log', '-1', '--format=%h %cI %s', c))


def compare(job):
    (name, load), path = job; S = o.SHOVEL[name]; s = o.read(path, S); H, M = o.OWN[name]['handle'], o.OWN[name]['motors']; C = s['C']
    R = next(r for f in ('slow_load', 'sudden_changes') for r in json.loads((TEST/f'results/{f}.json').read_text()) if (r['name'], r['load']) == (name, load)); k = 0; out = []

    def rng():
        nonlocal k
        k += 1; return np.random.default_rng([777, k, len(name), len(load)])

    def add(text, mine, saved, exact=False):
        mine = float(np.median(mine)); lim = 0.02 if exact else max(0.15, (0.10 if '2 deg' in text else 0.03)*saved); out.append((text, mine, saved, abs(mine - saved) <= lim))
    h, m, z = o.on_handle(s, rng()), o.on_motors(s, rng()), o.perfect(s)
    x, w = o.simulate(S, pulse=50e3 if 'sudden' in load else 0.0), o.window(s); far = lambda n: float(np.abs(x[n] - s[n])[w].max())
    dT, dd, dq = far('T'), 1e3*far('d'), math.degrees(far('q')); out.append((f'own simulation against Simscape: rope {dT:.1f} N, crowd position {dd:.4f} mm, handle angle {dq:.1e} deg', 0, 0, dT < 50 and dd < .1 and dq < 1e-3))
    for tag, first in (('whole window', False), ('first second after a change', True)):
        a, b, y = o.error(s, h, H, first_second=first), o.error(s, m, M, first_second=first), R['main'][tag]
        add(f'handle, {tag}', a, y['handle'][0]); add(f'motors, {tag}', b, y['motors'][0])
        out.append((f'share of records with motors better, {tag} [%]', 100*np.mean(b < a), 100*y['motors_better'], abs(np.mean(b < a) - y['motors_better']) < .025))
    add('handle, filters exchanged', o.error(s, h, M), R['swapped']['handle'][0]); add('motors, filters exchanged', o.error(s, m, H), R['swapped']['motors'][0])
    for f in ('observer', 'low-pass', 'Kalman'):
        add(f'handle, {f} at 20 rad/s', o.error(s, h, (f, 20.0)), R['same_filter'][f]['handle'][0]); add(f'motors, {f} at 20 rad/s', o.error(s, m, (f, 20.0)), R['same_filter'][f]['motors'][0])
    def exact_speeds(z):                                                         # rows of the plan in which the laser speed is taken as exact
        _, Jq, Jd = o.rope(z['q'], z['d'], S); v = s['v'] + 0*z['w']; return {**z, 'v': v, 'V': Jq*z['w'] + Jd*v, 'U': v - S['Rp']*z['w']}
    q = {'perfect sensors': z, 'speed noise 5.5 mrad/s only': exact_speeds(o.on_handle(s, rng(), tilt=0, laser=0)), 'laser steps of 1 mm only': o.on_handle(s, rng(), gyro=0, tilt=0),
         'angle error 0.5 deg only': exact_speeds(o.on_handle(s, rng(), gyro=0, laser=0)), 'all three (main case)': h, 'all, speed noise 3.4 mrad/s': o.on_handle(s, rng(), gyro=3.4e-3),
         'all, speed noise 6.9 mrad/s': o.on_handle(s, rng(), gyro=6.9e-3), 'all, but no speed noise': o.on_handle(s, rng(), gyro=0), 'all, angle error 2 deg': o.on_handle(s, rng(), tilt=math.radians(2))}
    for t, x in q.items():
        add('handle: ' + t, o.error(s, x, H), R['handle_parts'][t][0], t == 'perfect sensors')
    K = C['K']
    def simple(f):                                                               # stretch from the hoist force less its losses, nothing else
        return lambda s, X, V: (s['Fh'] - S['lh']*np.abs(s['Fh'])*np.tanh(V/S['eps']))/(f*K)
    q = {'perfect sensors': z, 'rope stretch only, zero set with the empty dipper': o.on_motors(s, rng(), 1, counts=0, zero=-C['T0']/K), 'rope stretch only, zero set on a slack rope': o.on_motors(s, rng(), 1, counts=0),
         'the same with 4096 steps (main case)': m, 'main case with 1024 steps': o.on_motors(s, rng(), counts=1024), 'main case with 256 steps': o.on_motors(s, rng(), counts=256),
         'main case, zero 100 mm further off': o.on_motors(s, rng(), zero=.1), 'main case, zero 300 mm further off': o.on_motors(s, rng(), zero=.3), 'main case, stretch corrected': o.on_motors(s, rng(), correct=simple(1)),
         'corrected, stiffness 30 % too low': o.on_motors(s, rng(), correct=simple(.7)), 'corrected, stiffness 30 % too high': o.on_motors(s, rng(), correct=simple(1.3))}
    for t, x in q.items():
        add('motors: ' + t, o.error(s, x, M), R['motor_parts'][t][0], t[:4] in ('perf', 'rope'))
    r = rng(); f1, f2 = 1e3*r.normal(size=(2, len(s['t']), 200)); w = o.window(s)
    for tag, how in (('handle', H), ('motors', M)):
        A, B = (np.array(o.to_force(*(o.filtered(p, k + 0*f1, how) for p, k in o.balances(z, s['Fh'] + x, s['Fm'] + y, S)), z)) for x, y in ((0, 0), (f1, f2)))
        add(f'1 kN of noise in both drive forces, {tag}', np.sqrt(np.mean(((B - A)[:, w]**2).sum(0), axis=0))/1e3, R['force_noise'][tag][0], True)
    return name, load, out


def shovel(row):
    S = {**o.BASE, 'Rs': 0, **{a: float(row[b]) for a, b in dict(Rs='Rs', Rp='Rp', hb='hb', h='hM', M='Md', c='c', I='Izz', Mh='Mh', Mc='Mc', lh='muh', lc='muc', EA='EA').items()}}
    name = ('geometry only', 'with drives')[int(row['drives'])]; mo = [float(x) for x in re.findall(r'-?[\d.]+(?:e-?\d+)?', row['motion'])]
    s = o.simulate(S, mo, pulse=float(row['pulse']))
    r = np.random.default_rng([4242, int(row['shovel']), int(row['drives'])]); H, M = o.OWN[name]['handle'], o.OWN[name]['motors']
    h, m = o.on_handle(s, r, 60, gyro=float(row['gyro'])), o.on_motors(s, r, 20, counts=int(row['counts']), zero=float(row['zero_error'])); med = lambda *a, **k: float(np.median(o.error(s, *a, **k)))
    return dict(handle_window=med(h, H), motors_window=med(m, M), handle_after_change=med(h, H, first_second=True), motors_after_change=med(m, M, first_second=True),
                handle_swapped=med(h, M), motors_swapped=med(m, H), stiffness=s['C']['K'], slack=float(s['T'].min()))


def read_table():
    with open(TEST/'results/random_shovels.csv', newline='') as f:
        return list(csv.DictReader(f))


def random_shovels():
    from scipy.stats import beta, kstest
    T = read_table(); print(f'\n3. Random shovels: {len(T)} in the saved table; every one simulated and read again with own code')
    with ProcessPoolExecutor(4) as pool:
        mine = list(pool.map(shovel, T, chunksize=4))
    for d, name in enumerate(('geometry only', 'with drives')):
        k = [i for i, r in enumerate(T) if int(r['drives']) == d]; n = len(k); old = {a: np.array([float(T[i][a]) for i in k]) for a in mine[0] if a != 'slack'}; new = {a: np.array([mine[i][a] for i in k]) for a in old}
        print(f'  {name}'); note(np.abs(new['stiffness']/old['stiffness'] - 1).max() < 1e-9 and min(mine[i]['slack'] for i in k) > 0, f'rope stiffness equal; smallest rope force {min(mine[i]["slack"] for i in k)/1e3:.0f} kN')
        for a in ('handle_window', 'motors_window', 'handle_after_change', 'motors_after_change', 'handle_swapped', 'motors_swapped'):
            q = new[a]/old[a] - 1; lim = .16 if 'handle' in a else .05         # the table has 20 records per shovel, so its middle record is itself uncertain
            note(np.abs(q).max() < lim and abs(np.median(q)) < .015, f'{a:20s} middle {np.median(new[a]):6.2f} (table {np.median(old[a]):6.2f}) kN; differences per shovel: middle {100*np.median(q):+.2f} %, largest {100*np.abs(q).max():.1f} %')
        for tag in ('window', 'after_change'):
            q, p = (x[f'handle_{tag}']/x[f'motors_{tag}'] for x in (new, old)); w = int((q > 1).sum()); lo = beta.ppf(.025, w, n - w + 1)
            note(w == int((p > 1).sum()), f'{tag}: motors lower on {w} of {n} (from {100*lo:.1f} %), handle/motors middle {np.median(q):.2f} (table {np.median(p):.2f}), smallest {q.min():.2f} ({p.min():.2f})')
        own = [int(((x['handle_swapped'] > x['handle_window']) & (x['motors_swapped'] > x['motors_window'])).sum()) for x in (new, old)]; note(abs(own[0] - own[1]) <= 6, f'each sensor best with its own filter: {own[0]} (table {own[1]})')
    R = dict(Rs=(.7, 1.2, 0), Rp=(.25, .45, 0), hb=(.3, .9, 0), hM=(0, .5, 0), Md=(46e3, 62e3, 0), c=(-1.8, -.9, 0), Izz=(150e3, 600e3, 1), EA=(1.4e8, 5.4e8, 1), gyro=(3.4e-3, 6.9e-3, 0), pulse=(25e3, 1e5, 1), zero_error=(-.1, .1, 0))
    T0, T1 = ([r for r in T if r['drives'] == d] for d in '01'); same = sum(all(x[a] == y[a] for a in (*R, 'counts', 'motion')) for x, y in zip(T0, T1)); p, inside = {}, True
    print(f'  NOTE    {same} of {len(T0)} shovels with drives have the same sizes, motion, load and sensors as the shovel of the same number without drives: {len(T) - same} different shovels, not {len(T)}')
    for a, (lo, hi, lg) in R.items():
        f = np.log if lg else (lambda x: np.asarray(x, float)); x = np.array([float(r[a]) for r in T0]); inside &= lo <= x.min() and x.max() <= hi
        p[a] = kstest((f(x) - f(lo))/(f(hi) - f(lo)), 'uniform').pvalue
    note(inside and min(p.values())*len(p) > .05, f'drawn values lie inside and follow the ranges of the plan (smallest p-value of 11 tests {min(p.values()):.3f}, times 11 = {11*min(p.values()):.2f})')
    (HERE/'random_shovels_own_code.csv').write_text('shovel,drives,' + ','.join(mine[0]) + '\n' + '\n'.join(f"{r['shovel']},{r['drives']}," + ','.join(f'{x:.6g}' for x in m.values()) for r, m in zip(T, mine)) + '\n')


if __name__ == '__main__':
    files()
    print('\n2. Every number of the comparison, from the saved Simscape signals (kN, middle of 200 records)')
    with ProcessPoolExecutor(4) as pool:
        for name, load, out in pool.map(compare, RUNS.items()):
            sim, *out = out; print(f'  {name}, {load}'); note(sim[3], sim[0])
            for t, a, b, ok in out:
                print(f"    {'agrees ' if ok else 'DIFFERS'} {t:62s} own {a:7.2f}   saved {b:7.2f}")
                if not ok:
                    bad.append(f'{name}, {load}: {t}')
            print(f'    {sum(x[3] for x in out)} of {len(out)} agree')
    random_shovels()
    print('\nRESULT:', 'everything agrees' if not bad else f'{len(bad)} differences: {bad}')
