# Audit, part 1: every number of the test "the motors drive the shovel" again from the saved files. Imports nothing from the project.
#   python recompute_from_saved_files.py [matlab_shovels_60_per_second.mat]      (from any folder of the repository; needs git)
# The .mat file (23 MB, not in git) is optional: with it the work of the motors and the machine numbers of the 69 MATLAB runs are counted again too.
import hashlib, json, os, re, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); TOP = os.path.abspath(os.path.join(HERE, '..', '..', '..')); T = os.path.join(TOP, 'M5', 'experiments', '03_motors_drive_the_shovel'); LOCK = 'f9cc21901c02f18e8fffcf35b94abe04b3413f4b'
git = lambda *a: subprocess.run(['git', '-C', TOP, *a], capture_output=True, check=True).stdout; read = lambda *p: open(os.path.join(T, *p)).read(); text, answers = read('results.md'), read('results', 'answers.txt'); count = [0, 0]


def check(name, ok, note=''):
    count[not ok] += 1; print(f"  {'PASS' if ok else 'FAIL'}  {name}" + (f'   {note}' if note else ''))


def typed(name, *parts):
    missing = [p for p in parts if p not in text]; check(name, not missing, f'{len(parts)} pieces of text of results.md' if not missing else f'not found: {missing}')


W = ['electric power', 'plain torque value', 'torque value, drive corrects for heat', 'torque value and power together', 'exact motor forces', 'together, field curve not known']; ORDER = [2, 3, 0, 1]
NAME = {2: 'Torque value of a drive that corrects for heat', 3: 'Torque value and power together', 0: 'Electric power', 1: 'Plain torque value', 4: 'Exact motor forces, for comparison'}
CASES = ['smooth', 'hard', 'smooth_october', 'hard_october', 'stuck']; Z = {c: dict(np.load(os.path.join(T, 'results', f'shovels_{c}.npz'))) for c in CASES}; X = dict(np.load(os.path.join(T, 'results', 'matlab_against_python.npz')))

print('1. Files and time')
rows = [l.split(None, 1) for l in read('locked_files_md5.txt').splitlines() if l.strip()]; path = lambda f: f if os.path.exists(os.path.join(TOP, f)) else os.path.join('M5/experiments/03_motors_drive_the_shovel', f)
check('48 locked files unchanged by checksum', len(rows) == 48 and all(hashlib.md5(open(os.path.join(TOP, path(f.strip().lstrip('*'))), 'rb').read()).hexdigest() == h for h, f in rows))
tree = {l.split('\t')[1]: l.split()[2] for l in git('ls-tree', '-r', LOCK).decode().splitlines()}; now = {l.split('\t')[1]: l.split()[2] for l in git('ls-tree', '-r', 'HEAD').decode().splitlines()}; own = [path(f.strip().lstrip('*')) for _, f in rows]
check('the same files in the lock commit and today', all(tree.get(f) == now.get(f) and f in tree for f in own)); check('no result in the lock commit', not any('03_motors_drive_the_shovel/results' in f for f in tree))
imported = [f for f in tree if f.startswith(('M4/experiments/sensor_and_filter_choice/design/', 'M4/experiments/sensor_comparison_test/design/', 'M5/experiments/02_which_calibration/design/', 'M5/experiments/01_which_motor_signals/design/', 'M2/model/rope_rack_shovel')) and f.endswith(('.py', '.slx', '.m'))]
check('the imported scripts and the Simscape model are the same as in the lock commit', all(tree[f] == now.get(f) for f in imported), f'{len(imported)} files; {sum(f in own for f in imported)} of them are also in the list of locked files')
print('     lock commit', git('show', '-s', '--format=%cI', LOCK).decode().strip(), '| first start in the log of the Python run', re.findall(r'\d\d:\d\d:\d\d', read('results', 'random_shovels_log.txt'))[0])

print('2. The 1,000 shovels')
for c in CASES:
    z = Z[c]; check(f'{c}: 1,000 different shovels, none failed, all errors are numbers', list(z['number']) == list(range(1000)) and len(np.unique(z['shovels'], axis=0)) == 1000 and len(z['failed']) == 0 and np.isfinite(z['errors']).all() and z['errors'].shape == (1000, 6, 3, 2) and int(z['start']) == 202612281626)
names = [str(n) for n in Z['smooth']['size_names']]; same = [i for i, n in enumerate(names) if n not in ('yield_speed', 'motions drawn')]; check('the same shovels in all five cases (all sizes, heat and limits)', all(np.array_equal(Z[c]['shovels'][:, same], Z['smooth']['shovels'][:, same]) for c in CASES))
K = {c: (Z[c]['errors'][:, :, 1:, 0] <= 10).sum(0) for c in CASES}; tries = {c: int((Z[c]['shovels'][:, -1] > 1).sum()) for c in CASES}; check('motions drawn again 1, 46, 2, 44, 150', list(tries.values()) == [1, 46, 2, 44, 150], str(tries))
got = {(a, b.strip()): (int(x), int(y)) for a, b, x, y in re.findall(r'^  holds   (\S+) +(.+?)  +quiet +(\d+) \(.*?rough +(\d+) \(', answers, re.M)}; check('all 60 counts of answers.txt', len(got) == 30 and all(tuple(K[c][i]) == got[c, w] for c in CASES for i, w in enumerate(W)))
P = json.loads(read('design', 'predictions.json'))['shovels that pass, of 1000']; check('all 60 counts inside the predicted ranges', all(P[c][w][n]['low'] <= K[c][i, j] <= P[c][w][n]['high'] for c in CASES for i, w in enumerate(W) for j, n in enumerate(('quiet', 'rough'))))

print('3. The rule')
from scipy.stats import binomtest                                      # noqa: E402
ex = lambda k: binomtest(k, 1000).proportion_ci(.95, 'exact'); check('919 is the first count whose exact 95 % range lies above 90 %, 880 the last one below', ex(919)[0] > .9 > ex(918)[0] and ex(880)[1] < .9 < ex(881)[1])
worst = {i: min(K[c][i, j] for c in ('smooth', 'hard') for j in range(2)) for i in range(4)}; verdict = {i: 'enough' if k >= 919 else 'not enough' if k <= 880 else 'undecided' for i, k in worst.items()}; check('worst of the four cases and answers', worst == {0: 791, 1: 422, 2: 992, 3: 986}, str({W[i]: (int(worst[i]), verdict[i]) for i in ORDER}))
typed('first table', *[f"| {NAME[i]} | {K['smooth'][i, 0]} / {K['smooth'][i, 1]} | {K['hard'][i, 0]} / {K['hard'][i, 1]} | {worst[i]} | **{verdict[i]}** |" for i in ORDER])
weak = lambda c, i: int(K[c][i].min()); typed('table of the three extra cases', *[f"| {n} | {weak('smooth_october', i)} | {weak('hard_october', i)} | {weak('stuck', i)} |" for i, n in ((2, NAME[2]), (3, NAME[3] + ', field curve known'), (0, NAME[0]), (1, NAME[1]))], f"field curve wrong | {weak('smooth_october', 5)} | {weak('hard_october', 5)} |")

print('4. Middle shovels, work of the motors, why')
f = lambda c, i: (np.median(Z[c]['errors'][:, i, 2, 0]), np.median(Z[c]['errors'][:, i, 2, 1]), np.quantile(Z[c]['errors'][:, i, 2, 0], .9)); typed('middle errors, rough signals', *['| ' + NAME[i] + ''.join(' | {:.1f} %, {:.0f} kN ({:.1f} %)'.format(*f(c, i)) for c in ('smooth', 'hard')) + ' |' for i in (2, 3, 0, 1, 4)])
w, wn = Z['hard']['work'], [str(n) for n in Z['hard']['work_names']]; m = np.median(w, 0); typed('work of the motors', f'{100*m[0]:.1f} % | {100*m[1]:.1f} %', f'{m[2]:.1f} s | {m[3]:.1f} s', f'{100*m[5]:.0f} % (below 1 Hz)'); print('     middle largest digging force', round(m[8]), 'kN')
both = lambda k, i: 100*(Z['hard']['errors'][k][:, i, 1:, 0] <= 10).all(1).mean(); heat = np.abs(Z['hard']['shovels'][:, names.index('heat, hoist')] - 1); slow = w[:, wn.index('loaded and below 1 Hz, crowd')]
typed('why the two ways fail', f'{both(heat < .03, 1):.0f} % of the shovels pass when the rotor resistance is less than 3 %', f'{both(heat >= .15, 1):.0f} % when it is 15 % away', f'time pass in {both(slow < .1, 0):.0f} % of the cases ({(slow < .1).sum()} shovels)', f'above 70 % of the time in {both(slow >= .7, 0):.0f} % ({(slow >= .7).sum()} shovels)')
h = Z['hard']['heat'] - 1; print('     heat worked out / true - 1, 5 to 95 % of the shovels:', [[np.round(100*np.quantile(h[:, j, k], (.05, .95)), 1).tolist() for k in range(2)] for j in range(2)], '[quiet, rough][hoist, crowd] %; largest', np.round(100*np.abs(h).max(0), 1).tolist())

print('5. MATLAB against Python')
D = np.abs(X['matlab'] - X['python'])[:, :, 1:, 0]; far = {i: D[X['corrected'] == (i == 2), i].max(0) for i in range(6)}; check('59 plain runs (0 to 58) and 10 with heat correction (0 to 9)', list(X['number'][X['corrected'] == 0]) == list(range(59)) and list(X['number'][X['corrected'] == 1]) == list(range(10)))
check('the Python errors are those of the 1,000 shovels', np.abs(X['python'] - Z['hard']['errors'][X['number']]).max() < 1e-9); check('largest difference at most 1 % for every way', all(v.max() <= 1 for v in far.values()), str({W[i]: float(v.max().round(4)) for i, v in far.items()}))
p = lambda a, i: (a[X['corrected'] == (i == 2)][:, i, 1:, 0] <= 10).sum(0); typed('table of the MATLAB runs', *[f'| {NAME[i]} | {(X["corrected"] == (i == 2)).sum()} | {far[i][0]:.3f} / {far[i][1]:.3f} % | {p(X["matlab"], i)[0]} / {p(X["matlab"], i)[1]} of' for i in ORDER]); check('the same shovels pass in both programs', all(np.array_equal(X['python'][:, i, 1:, 0] <= 10, X['matlab'][:, i, 1:, 0] <= 10) for i in range(6)))
if len(sys.argv) > 1:
    from scipy.io import loadmat
    M = loadmat(sys.argv[1], simplify_cells=True); S, n = M['signals'].astype(float), [str(x) for x in M['names']]; t = S[:, n.index('t'), 0]; on = (t >= 24 - 1e-6) & (t < 72 - 1e-6); check('69 raw files, checksums as in the comparison and in the list', [str(x) for x in M['raw_md5']] == [str(x) for x in X['raw_md5']] and all(str(x) in read('results', 'matlab_logs', 'raw_files_md5.txt') for x in M['raw_md5']))
    big = np.hypot(S[on][:, n.index('Fx')], S[on][:, n.index('Fy')]).max(0)/1e3; py = Z['hard']['work'][M['number'], 8]; plain = M['corrected'] == 0; check('largest digging force of the plain runs as in Python', np.abs(big - py)[plain].max() < 1, f'at most {np.abs(big - py)[plain].max():.2f} kN apart'); print('     smallest rope pull after 10 s', round(S[t > 10][:, n.index('T')].min()/1e3, 1), 'kN')
print(f'\n{count[0]} of {sum(count)} checks pass'); sys.exit(count[1] > 0)
