# Audit, part 1: every number of the sensor and filter test again from the saved files. Imports nothing from the project.
#   python recompute_from_saved_files.py            (from any folder of the repository; needs git)
import hashlib, io, json, os, re, subprocess, sys, zipfile
import numpy as np
from scipy.io import loadmat
from scipy.stats import binomtest
HERE = os.path.dirname(os.path.abspath(__file__)); TOP = os.path.abspath(os.path.join(HERE, '..', '..', '..')); T = os.path.join(TOP, 'M4', 'experiments', 'sensor_and_filter_choice'); LOCK = '5e3e638359dd08c6316300b32e9f2f3f55bc302c'
git = lambda *a: subprocess.run(['git', '-C', TOP, *a], capture_output=True, check=True).stdout
text = open(os.path.join(T, 'results.md')).read(); answers = open(os.path.join(T, 'results', 'answers.txt')).read(); count = [0, 0]


def check(name, ok, note=''):
    count[not ok] += 1; print(f"  {'PASS' if ok else 'FAIL'}  {name}" + (f'   {note}' if note else ''))


def typed(name, *parts, where=text):
    missing = [p for p in parts if p not in where]; check(name, not missing, f'{len(parts)} pieces of text' if not missing else f'not found: {missing}')


SETS = ['motors only', 'motors and a gyro on the handle', 'gyro and laser on the handle', 'motors only, rope stretch corrected']; NOISE = ['quiet', 'rough']; SIGNALS = ['electric power', 'torque value, drive corrects for heat']
FILTERS = ['observer', 'low-pass', 'Kalman, steady load', 'Kalman, steady slope', 'average that waits']; BANDS = [2, 3, 4, 5, 6, 7.5, 10, 12.5, 15, 20, 25, 30, 40, 50]
print('1. Files and time')
rows = [l.split() for l in open(os.path.join(T, 'locked_files_md5.txt')) if l.strip()]
check('39 locked files unchanged by checksum', len(rows) == 39 and all(hashlib.md5(open(os.path.join(TOP, f.lstrip('*')), 'rb').read()).hexdigest() == h for h, f in rows))
own = [f.lstrip('*') for h, f in rows]; tree = {l.split('\t')[1]: l.split()[2] for l in git('ls-tree', '-r', LOCK).decode().splitlines()}; now = {l.split('\t')[1]: l.split()[2] for l in git('ls-tree', '-r', 'HEAD').decode().splitlines()}
check('the same files in the lock commit and today', all(tree.get(f) == now.get(f) and f in tree for f in own))
check('no result in the lock commit', not any('sensor_and_filter_choice/results' in f for f in tree))
locked = git('show', '-s', '--format=%cI', LOCK).decode().strip(); log = open(os.path.join(T, 'results', 'random_shovels_log.txt')).read(); starts = re.findall(r'2026-12-28T(\d\d:\d\d:\d\d)Z', log); print('     lock commit made', locked, '  times in the log of the Python run', starts)

print('2. The 1,000 shovels'); R = np.load(os.path.join(T, 'results', 'random_shovels.npz')); E, FIX = R['errors'], R['fixed']; setting = json.load(open(os.path.join(T, 'design', 'filter_settings.json')))
check('1,000 different shovels, none failed, all errors are numbers', list(R['number']) == list(range(1000)) and len(np.unique(R['shovels'], axis=0)) == 1000 and len(R['failed']) == 0 and np.isfinite(E).all() and E.size == 1120000)
e = np.stack([[[E[:, :, j, k, f, BANDS.index(setting[n][s][x])] for f, x in enumerate(FILTERS)] for k, s in enumerate(SETS)] for j, n in enumerate(NOISE)])            # noise, set, filter, shovel, signal
check('the fixed settings give the saved list of errors', np.allclose(e, FIX[..., 0].transpose(2, 3, 4, 0, 1), atol=1e-6)); K = (e <= 10).sum(3)
lines = re.findall(r'^  holds   (quiet|rough) (.+?)  +(\S.*?)  +(\d+) \((\d+) to (\d+)\) +(\d+) \((\d+) to (\d+)\)', answers, re.M); pred = json.load(open(os.path.join(T, 'design', 'predictions.json')))['shovels that pass, of 1000']
good = [list(K[NOISE.index(n), SETS.index(s), FILTERS.index(f)]) == [int(a), int(b)] for n, s, f, a, _, _, b, _, _ in lines]; check('all 80 counts of answers.txt', len(good) == 40 and all(good))
inside = [pred[n][s][f][q]['low'] <= K[j, k, m, i] <= pred[n][s][f][q]['high'] for j, n in enumerate(NOISE) for k, s in enumerate(SETS) for m, f in enumerate(FILTERS) for i, q in enumerate(SIGNALS)]; check('all 80 counts inside the predicted ranges', all(inside))
check('largest force between 200 and 600 kN, no slack rope', 200e3 <= R['shovels'][:, list(R['columns']).index('largest force [N]')].min() and R['shovels'][:, list(R['columns']).index('largest force [N]')].max() <= 600e3 and R['shovels'][:, list(R['columns']).index('smallest rope force [N]')].min() > 0)

print('3. The rule')
exact = lambda k: binomtest(k, 1000).proportion_ci(.95, 'exact')
check('919 is the first count whose exact 95 % range lies above 90 %, 880 the last one below', exact(919)[0] > .9 > exact(918)[0] and exact(880)[1] < .9 < exact(881)[1], f'ends {exact(918)[0]:.4f}, {exact(919)[0]:.4f} and {exact(880)[1]:.4f}, {exact(881)[1]:.4f}')
verdict = lambda k: 'enough' if min(k) >= 919 else 'not enough' if min(k) <= 880 else 'undecided'; order = {'enough': 2, 'undecided': 1, 'not enough': 0}
for j, n in enumerate(NOISE):
    for when, m in (('at once', range(4)), ('half a second later', [4])):
        v = [max((verdict(K[j, k, f]) for f in m), key=order.get) for k in range(3)]; line = re.search(rf'^   {n} signals, force {when}: .*$', answers, re.M).group(0); check(f'{n} signals, force {when}: {v}', all(f'{s}: {x}' in line for s, x in zip(SETS, v)))


def pairs(a, b):                                                       # more shovels that pass with b than with a, with the 95 % range of a difference in pairs
    p, q = int((b & ~a).sum()), int((a & ~b).sum()); d = p - q; h = 1.96*np.sqrt(p + q - d*d/1000); return d, d - h, d + h


worse, printed = {}, dict(((n, a, b), (x, y)) for n, a, b, x, y in re.findall(r'^        (quiet|rough) (.+?) +to (.+?) +: +([+-]\d+) of 1,000.*?\| +([+-]\d+) of 1,000', answers, re.M)); same = []
for j, n in enumerate(NOISE):
    for a in range(4):
        for b in range(a + 1, 4):
            D = [pairs(e[j, 0, a, :, i] <= 10, e[j, 0, b, :, i] <= 10) for i in range(2)]; x = printed[n, FILTERS[a], FILTERS[b]]; same.append([d[0] for d in D] == [int(v) for v in x])
            if all(d[1] > 50 for d in D): worse.setdefault((n, FILTERS[a]), []).append(FILTERS[b])
            if n == 'rough': print(f'     rough {FILTERS[a]:21s} to {FILTERS[b]:21s}' + ' | '.join(f'{d:+4.0f} ({l:+.0f} to {h:+.0f})' for d, l, h in D))
check('the twelve differences between the filters', len(same) == 12 and all(same)); check('only the observer is clearly worse, only with rough signals', worse == {('rough', 'observer'): ['low-pass', 'Kalman, steady load']}, str(worse))

print('4. MATLAB'); M = np.load(os.path.join(T, 'results', 'matlab_against_python.npz')); Z = zipfile.ZipFile(os.path.join(T, 'results', 'matlab_shovels_results.zip')); mat = Z.read('matlab_shovels_30_per_second.mat'); W = loadmat(io.BytesIO(mat), simplify_cells=True)
check('shovels 0 to 58, start number of the approval', list(M['number']) == list(range(59)) and list(np.atleast_1d(W['number'])) == list(range(59)) and int(W['start']) == 202612280707 == int(M['start']))
md5 = {b: a for a, b in (l.split() for l in Z.read('raw_files_md5.txt').decode().splitlines())}; check('checksums of the 59 raw files', [md5[f'shovel_{i + 1:03d}.mat'] for i in range(59)] == list(M['raw_md5']))
logs = Z.read('run_log.txt').decode(errors='replace') + Z.read('run_log_after_the_crash.txt').decode(); check('five machine checks in each of 59 runs, no FAIL', all(len(re.findall(rf'^   {k} .*-> PASS', logs, re.M)) == 59 for k in ('rope', 'rack', 'energy', 'range', 'load')) and 'FAIL' not in logs and M['machine_checks_pass'].all())
P, S = M['python'], M['matlab']; check('the Python side is the same as in the test', np.abs(P[..., 0] - FIX[:59, ..., 0]).max() < 1e-4); d = np.abs(S - P)[..., 0]
CHOSEN = [(0, 0, 0), (0, 0, 1), (0, 0, 4), (1, 0, 1), (1, 1, 2), (1, 0, 4)]; worst = {c: d[:, :, c[0], c[1], c[2]].max() for c in CHOSEN}
for (j, k, f), x in worst.items(): print(f'     {NOISE[j]} {SETS[k]:32s}{FILTERS[f]:21s} largest difference {x:.3f} %')
check('largest difference 0.052 % for the chosen ones, 0.07 % for all, no pass changes', round(max(worst.values()), 3) == .052 and round(d.max(), 2) == .07 and ((P[..., 0] <= 10) == (S[..., 0] <= 10)).all() and P[..., 0].size == 4720)
check('MATLAB is a calculation of its own: no signal is equal', (M['signals'] > 0).all(), 'smallest of the largest differences ' + ', '.join(f'{x:.1e}' for x in M['signals'].min(0)))
x = np.asarray(W['signals'], float); names = [str(n) for n in W['names']]; print('     signals in the file:', names, x.shape)

print('5. Numbers typed in results.md'); two = lambda j, k, f: f'{K[j, k, f, 0]} and {K[j, k, f, 1]}'
typed('first table', *(two(*c) for c in ((0, 0, 0), (0, 0, 1), (1, 0, 1), (1, 0, 2), (1, 1, 2), (0, 0, 4), (1, 0, 4))))
gain = K[:, 3] - K[:, 0]; typed('section 2', two(1, 1, 1), '852 and 900', '821 and 843', f'by {gain.min()} to +{gain.max()} shovels'); check('852/900 and 821/843 are the best of the four filters', [list(max(K[j, 2, :4], key=min)) for j in (0, 1)] == [[852, 900], [821, 843]])
o = (E[:, :, 1, 0, 0, BANDS.index(20)] <= 10).sum(0); typed('section 3, observer at 20 rad/s', f'{o[0]} and {o[1]} shovels pass')
F = FIX.transpose(2, 3, 4, 1, 5, 0); mid = lambda j, f, c: np.median(F[j, 0, f, 0, c]); peak = lambda j, f: f"{abs(round(mid(j, f, 2)))} % too {'high' if mid(j, f, 2) > 0 else 'low'}"
for f, name in enumerate(['Observer', 'Low-pass', 'Kalman, steady load', 'Kalman, steady slope', 'Average that waits']):
    typed(f'section 4, {name}', f'| {name} | ' + ' | '.join(f'{mid(j, f, 0):.1f} | {np.nanmedian(F[j, 0, f, 0, 1]):.1f} | {peak(j, f)}' for j in (0, 1)) + ' |')
b = np.median(R['best_possible'][..., 0], axis=0); typed('section 4, without noise', f'{b[0]:.1f} % (torque value {b[1]:.1f} %)')
O = np.load(os.path.join(T, 'results', 'other_noise.npz')); Q = (O['fixed'][..., 0] <= 10).sum(0).min(0)[:, 0]; typed('section 6, other noise, digits cut off', *('| ' + ' | '.join(f'{100*v//300:.0f}' for v in q) + ' |' for q in Q))
print('     DIFFERS (finding 10): the shares are cut off, not rounded. Rounded:', ' ; '.join(' '.join(f'{100*v/300:.0f}' for v in q) for q in Q), '  shovels of 300:', Q.tolist())
check('the other noise was added to the same shovels', np.array_equal(O['shovels'], R['shovels'][:300])); s = json.load(open(os.path.join(T, 'results', 'simscape_digging_run.json')))['judged']
top = lambda key: {(n, f): max(max(h[key]) for h in s[n]['motors only'][f].values()) for n in NOISE for f in FILTERS}; a, b = top('middle'), top('largest')
typed('section 5, saved digging run, middle of 20 noise draws', f"{a['quiet', FILTERS[4]]:.1f} % (quiet) and {a['rough', FILTERS[4]]:.1f} % (rough), low-pass {a['quiet', FILTERS[1]]:.1f} and {a['rough', FILTERS[1]]:.1f} %, observer {a['quiet', FILTERS[0]]:.1f} and {a['rough', FILTERS[0]]:.1f} %")
print('     DIFFERS (finding 11): "at most" is the middle of 20 noise draws. Largest single draw, quiet and rough:', ', '.join(f"{f} {b['quiet', f]:.1f} and {b['rough', f]:.1f} %" for f in (FILTERS[4], FILTERS[1], FILTERS[0])))
check('also the largest single draw stays within 10 %', max(b[n, f] for n in NOISE for f in (FILTERS[0], FILTERS[1], FILTERS[4])) <= 10)
print(f'\n{count[0]} of {sum(count)} checks pass'); sys.exit(count[1] > 0)
