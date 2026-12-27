# Audit of the calibration test, part 1: every number again from the saved files. Imports nothing from the project; the rule is typed from the plan.
#   python recompute_from_saved_files.py
import hashlib, json, math, os, re, subprocess
import numpy as np
TOP = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..')); T = os.path.join(TOP, 'M5', 'experiments', '02_which_calibration'); LOCK, RESULTS = '5e2a893', '70da3dc'
CASE = ['good', 'rough'] + [f'{d}, {t}' for t in ('tilt 1 degree', 'friction 20 %', 'distances twice as bad') for d in ('good', 'rough')]
SIG = ['electric power', 'torque value, drive corrects for heat']; CAL = ['1. none', '2. empty dipper, simple', '3. empty dipper, full', '4. steel weight', '5. full dipper', '6. full dipper and a daily check', 'number 5 with the simple textbook model']
text = lambda f: open(os.path.join(T, f), encoding='utf-8').read(); git = lambda *a: subprocess.run(['git', '-C', TOP, *a], capture_output=True, check=True).stdout
bad = []


def check(name, ok, note=''):
    bad.extend([] if ok else [name]); print(f"  {'PASS' if ok else 'FAIL'}  {name}  {note}")


print('A. Lock and files')
L = [x.split(None, 1) for x in text('locked_files_md5.txt').splitlines() if x.strip()]
check('locked files unchanged', all(hashlib.md5(open(os.path.join(TOP, f), 'rb').read()).hexdigest() == m for m, f in L), f'{len(L)} files, today')
check('the same files in the lock commit', all(hashlib.md5(git('show', f'{LOCK}:{f}')).hexdigest() == m for m, f in L), LOCK)
print('  lock commit', git('show', '-s', '--format=%ci', LOCK).decode().strip(), '| result commit', git('show', '-s', '--format=%ci', RESULTS).decode().strip())
check('results unchanged since their commit', not git('diff', '--stat', RESULTS, '--', os.path.join(T, 'results')))
for f in ('results/random_shovels_log.txt', 'results/simscape_shovel_log.txt'):
    s = text(f); check(f, LOCK in s and 'changed files: 0' in s, '; '.join(re.findall(r'(?:Started|Finished) [\d\- :]+UTC', s)))

print('B. Random shovels')
z = np.load(os.path.join(T, 'results', 'random_shovels_start202612271441.npz')); E = z['results'][..., 0]; J = json.loads(text('results/random_shovels_start202612271441.json'))
check('size of the table', E.shape == (400, 8, 2, 7) and len({tuple(r) for r in z['shovels']}) == 400 and np.isfinite(E).all(), str(E.shape))


def wilson(k, n, s=1.96):
    p = k/n; m = (p + s*s/2/n)/(1 + s*s/n); h = s*math.sqrt(p*(1 - p)/n + s*s/4/n/n)/(1 + s*s/n); return m - h, m + h


worst = 0.; same = True; N = {}
for a, c in enumerate(CASE):
    for b, s in enumerate(SIG):
        for j, k in enumerate(CAL):
            e = np.sort(E[:, a, b, j]); n = int((e <= 10).sum()); r = J[c][s][k]; N[c, s, k] = n; lo, hi = wilson(n, 400)
            same &= n == r['passed'] and r['enough'] == (lo >= .9); worst = max(worst, abs(lo - r['low']), abs(hi - r['high']), abs((e[199] + e[200])/2 - r['middle']), abs(e[360] - r['ninety']))
# The test takes for "90 % stay below" the value on place 361 of 400 (numpy, method 'higher'); place 360 would also be right and is up to 0.8 % lower. It decides nothing.
check('112 counts, intervals, middles, 90 % values', same and worst < 1e-9, f'largest difference {worst:.1e}'); check('372 is the smallest count whose interval starts at 90 %', wilson(372, 400)[0] >= .9 > wilson(371, 400)[0], f'{100*wilson(372, 400)[0]:.2f} and {100*wilson(371, 400)[0]:.2f} %')

print('C. Answers by the rule'); S = json.loads(text('results/simscape_shovel.json'))['judged']
for d in ('good', 'rough'):
    row = [(min(N[d, s, k] for s in SIG), max(max(S[d][s][k].values()) for s in SIG)) for k in CAL]; ok = [n >= 372 and x <= 10 for n, x in row]; first = next(CAL[i] for i in range(6) if ok[i])
    print(f'  {d:6s}', '; '.join(f'{k[0]}: {n}, {x:.2f} %' for k, (n, x) in zip(CAL, row))); check(f'answer for {d} data', first == '4. steel weight' and not any(n >= 372 and x > 10 for n, x in row), first)
    for t in ('tilt 1 degree', 'friction 20 %', 'distances twice as bad'): print(f'         {t}: ' + ', '.join(f"{k[0]}: {min(N[f'{d}, {t}', s, k] for s in SIG)}" for k in CAL))

print('D. Predictions'); P = json.loads(text('design/predictions.json')); m1 = [(c, s, k, N[c, s, k], q['low'], q['high']) for c, x in P['random shovels'].items() for s, y in x.items() for k, q in y.items() if not q['low'] <= N[c, s, k] <= q['high']]
diff = [abs(S[d][s][k][h] - v) for d, x in P['simscape shovel'].items() for s, y in x.items() for k, w in y.items() for h, v in w.items()]; print('  missed:', m1); check('two missed, both without influence on an answer', len(m1) == 2 and all(k.startswith('6') for _, _, k, *_ in m1))
print(f'  Simscape against its prediction: largest difference {max(diff):.4f} % (allowed 1 %). Prediction and result come from the same runs, solved twice: no test of a prediction')

print('E. Numbers typed in results.md'); md = text('results.md'); rows = [x for x in md.splitlines() if re.match(r'\| \**[1-6]\. ', x)]; ok = True
for k, x in zip(CAL, rows):
    v = re.findall(r'(\d+) and (\d+)', x); p = [float(u) for u in re.findall(r'([\d.]+) %', x)]; want = [tuple(str(N[d, s, k]) for s in SIG) for d in ('rough', 'good')]; top = [max(max(S[d][s][k].values()) for s in SIG) for d in ('rough', 'good')]
    ok &= v == want and all(abs(a - b) < .0501 for a, b in zip(p, top))
check('first table', ok and len(rows) == 6)
for t, c in (('Nothing', ''), ('House tilted', ', tilt 1 degree'), ('Friction changes', ', friction 20 %'), ('Distances measured', ', distances twice as bad')):
    x = next(y for y in md.splitlines() if y.startswith('| ' + t)); got = [int(u) for u in re.findall(r'\| \**(\d{3})\** (?=\|)', x)]; want = [min(N[d + c, s, k] for s in SIG) for d in ('rough', 'good') for k in (CAL[3], CAL[5])]; check('third section: ' + t, got == want, str(got))
print('F. The other numbers in results.md'); from scipy.stats import spearmanr
R = z['results'][:, 1]; e4, e3 = E[:, 1, 0, 3], E[:, 1, 0, 2]; rank = lambda q, j=3: spearmanr(np.abs(R[:, :, j, q]).ravel(), R[:, :, j, 0].ravel())[0]; right = np.abs(R[:, :, 3, 3]) <= 3
say = lambda n, x, want: check(n, np.allclose(x, want), str(np.round(x, 3)))
say('middle error without a calibration, rough data: 33 %', round(float(np.median(R[:, :, 0, 0]))), 33); say('steel weight against empty dipper, electric power: 178 and 0', [int(((e4 <= 10) & (e3 > 10)).sum()), int(((e3 <= 10) & (e4 > 10)).sum())], [178, 0])
say('force left over: 8 kN after number 4, 73 kN without', [round(float(np.median(R[:, :, j, 1]))) for j in (3, 0)], [8, 73]); say('second weight 4.8 % wrong', round(float(np.median(np.abs(R[:, :, 3, 3]))), 1), 4.8)
say('rank correlations 0.39 and 0.07', [round(float(rank(q)), 2) for q in (1, 3)], [.39, .07]); say('weight right within 3 %, force wrong: 6 of 257', [int((right & (R[:, :, 3, 0] > 10)).sum()), int(right.sum())], [6, 257])
W = json.loads(text('results/simscape_shovel.json'))['other_patterns']; top = max(v for w in W for d in w.values() for s in d.values() for k in CAL[3:6] for v in s[k].values()); check('16 other patterns: numbers 4 to 6 below 6.3 %', len(W) == 16 and top < 6.3, f'{len(W)} patterns, at most {top:.2f} %')
t = text('look_at_failing_shovels_output.txt'); check('perfect shovel model 380 and 394, 20 of 26', all(x in t for x in ('380 of 400', '394 of 400')) and bool(re.search(r'rough +4\. steel weight +26 fail, +20 of them', t)))
t = text('separate_check_output.txt'); c = [(int(a), int(b)) for a, b in re.findall(r'pass +(\d+), here +(\d+)', t)]; check('separate code: 28 counts, 26 equal, 2 differ by one', len(c) == 28 and sum(a == b for a, b in c) == 26 and max(abs(a - b) for a, b in c) == 1 and 'FAIL' not in t)
C = [r for r in open(os.path.join(TOP, 'claims.md'), encoding='utf-8') if r.startswith('| Which calibration does')][0]; check('claims.md: twelve counts', all(re.search(rf'\b{n}\b', C) for n in (22, 120, 196, 374, 380, 343, 368, 371, 376, 375, 382, 348, 349)))
print('ALL PASS' if not bad else f'FAILED: {bad}')
