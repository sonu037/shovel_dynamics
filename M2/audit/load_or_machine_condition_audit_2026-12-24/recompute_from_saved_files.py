# Audit of the wear test (load or machine condition): files, lock and every counted number, worked out again from the saved files.
# Imports nothing from the project. The rules are typed from test_plan.md, the printed numbers from results.md.
# Usage, from the repository root: python -I M2/audit/load_or_machine_condition_audit_2026-12-24/recompute_from_saved_files.py FOLDER_WITH_THE_RAW_FILES
import hashlib
import json
import os
import subprocess
import sys
import numpy as np
from scipy.io import loadmat
from scipy.stats import beta, binom
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
TEST = os.path.join(ROOT, 'M2', 'experiments', '11_load_or_machine_condition'); RAW = sys.argv[1]; START = 202612240502; bad = []


def md5(path):
    return hashlib.md5(open(path, 'rb').read()).hexdigest()


def check(text, ok):
    print(f"  {'equal    ' if ok else 'NOT EQUAL'}  {text}"); bad.extend([] if ok else [text])


def wilson(k, n, z=1.96):
    p = k/n; m = (p + z*z/2/n)/(1 + z*z/n); h = z*np.sqrt(p*(1 - p)/n + z*z/4/n/n)/(1 + z*z/n); return 100*(m - h), 100*(m + h)


# ------------------------------------------------------------------ 1. files and lock
print('1. FILES AND LOCK')
rows = [r.split(None, 1) for r in open(os.path.join(TEST, 'locked_files_md5.txt')).read().split('\n') if r and r[0] != '#']
rows = [(a, b.strip()) for a, b in rows if len(a) == 32]; wrong = [b for a, b in rows if md5(os.path.join(ROOT, b)) != a]
check(f'{len(rows)} locked files, changed since: {wrong or "none"}', not wrong)
git = subprocess.run(['git', '-C', ROOT, 'diff', '--stat', 'c00d1bb', 'HEAD', '--', *[b for _, b in rows]], capture_output=True, text=True).stdout
check('git: no locked file differs from commit c00d1bb', git == '')
rows = [r.split(None, 1) for r in open(os.path.join(TEST, 'results', 'raw_files_md5.txt')).read().split('\n') if len(r) > 32]
wrong = [b for a, b in rows if md5(os.path.join(RAW, b.strip())) != a]; check(f'{len(rows)} raw files against raw_files_md5.txt, different: {wrong or "none"}', not wrong)

# ------------------------------------------------------------------ 2. the twin
print('2. THE TWIN (runs 9 and 14, last 48 s)')


def run(name):
    f = next(x for x in os.listdir(RAW) if x.endswith(name + '.mat')); S = loadmat(os.path.join(RAW, f), simplify_cells=True)['signals']
    t = np.asarray(S['t'], float); k = (t >= 24 - 1e-6) & (t < 72 - 1e-6)
    return t[k], *(np.asarray(S[n], float)[k] for n in ('handle_motion', 'hoist_drive', 'crowd_drive', 'load'))


rms = lambda *v: float(np.sqrt(np.mean(sum(x*x for x in v))))/1e3
t, H9, D9, C9, W9 = run('worn_hoist_drive_digging'); _, H14, D14, C14, W14 = run('healthy_twin_load'); dF = W9[:, :2] - W14[:, :2]
up = np.clip(H9[:, 1]/0.0777, 0, 1); on = up*up*(3 - 2*up) > 0.1                    # the digging load is on: more than a tenth of its peak
v = rms(D9[:, 3] - D14[:, 3]), rms(C9[:, 3] - C14[:, 3]), rms(*dF.T), rms(*dF[on].T)
check(f'hoist {v[0]:.2f}, crowd {v[1]:.2f}, true loads {v[2]:.1f}, while digging {v[3]:.1f} kN apart (0.93, 0.63, 34.5, 48.3)', [round(a, b) for a, b in zip(v, (2, 2, 1, 1))] == [.93, .63, 34.5, 48.3])
free = np.hypot(*W9[:, :2].T) < 1.0; s = np.hypot(*W14[:, :2].T)[free]/1e3
check(f'load of the twin while the dipper of run 9 hangs free: middle {np.median(s):.0f}, RMS {np.sqrt(np.mean(s*s)):.0f}, largest {s.max():.0f} kN (about 18, at most 27)', round(s.max()) == 27)

# ------------------------------------------------------------------ 3. random shovels, counted again
print(f'3. RANDOM SHOVELS, start {START}: counted again from the nine saved tables')
NAMES = ['hoist loss', 'crowd loss', 'saddle friction', 'slide friction', '', '', 'dead weight']; UNIT = [1, 1, 20, 5, 0, 0, 1]
PRINTED = {'main case': (32, 11.1, [(5, 9.5), (8, 5.3), (40, .9), (5, 1.3), (2, 4.2)]), 'point at the centre': (29, 10.2, [(5, 9.5), (10, 6.7), (60, 1.3), (5, 1.3), (2.5, 5.4)]),
           'point as drawn': (19, 7.3, [(5, 9.4), (8, 5.3), (40, .9), (5, 1.3), (2, 4.2)]), 'point at the outer edge': (16, 6.4, [(5, 9.0), (8, 5.2), (40, .8), (5, 1.2), (2, 4.1)]),
           'friction varies 20 %': (27, 9.6, [None, (12, 8.0), (60, 1.3), (7.5, 1.8), (2, 4.1)]), 'friction varies 5 %': (24, 8.8, [(3, 5.7), (8, 5.3), (40, .9), (5, 1.2), (2, 4.2)]),
           'force readings drift 2 %': (22, 8.2, [(6, 11.3), (8, 5.4), (40, .9), (5, 1.2), (2.5, 5.3)]), 'larger slow error, 12 kN': (28, 9.9, [(5, 9.5), (12, 8.0), (80, 1.7), (7.5, 1.8), (2.5, 5.1)]),
           'the same motion every day': (16, 6.4, [(5, 9.5), (8, 5.4), (40, .9), (5, 1.3), (2, 4.4)])}
limits = json.load(open(os.path.join(TEST, 'design', 'alarm_limits.json')))


def named(D, a):
    """The one term that takes most out of D' C^-1 D, written as a loss of fit: score = full - what is left with this term free."""
    Ci = np.linalg.inv(np.array(a['spread'])); full = np.einsum('ij,jk,ik->i', D, Ci, D); left = np.empty((len(D), 7))
    for i in range(7):
        rest = [j for j in range(7) if j != i]; Cr = np.linalg.inv(np.array(a['spread'])[np.ix_(rest, rest)]); left[:, i] = np.einsum('ij,jk,ik->i', D[:, rest], Cr, D[:, rest])
    s = full[:, None] - left; return np.where(s.max(1) > a['limit'], s.argmax(1), -1), s.max(1)


tables, everyone = {}, []
for j, (case, (n_false, upper, found)) in enumerate(PRINTED.items()):
    z = np.load(os.path.join(RAW, f'shovels_start{START}_{j + 1}.npz')); A, R = z['healthy'], z['changed']; everyone.append(z['shovels'][:, :11]); tables[case] = A, R
    f = int((named(A, limits[case])[0] >= 0).sum()); who = named(R[:, 2:9], limits[case])[0]; ok = f == n_false and round(wilson(f, 400)[1], 1) == upper; text = []
    for i, want in zip((0, 1, 2, 3, 6), found):
        best = None
        for q in np.unique(R[R[:, 0] == i, 1])[::-1]:
            k = (R[:, 0] == i) & (R[:, 1] == q)
            if wilson(int((who[k] == i).sum()), int(k.sum()))[0] < 90:
                break
            best = q*UNIT[i], round(float(np.median(100*R[k, 9]/R[k, 11])), 1)
        ok &= best == (None if want is None else tuple(map(float, want))); text.append(f"{NAMES[i]} {best[0]:g} ({best[1]} %)" if best else f'{NAMES[i]} not found')
    check(f'{case}: {f} false alarms, upper end {wilson(f, 400)[1]:.1f} %; {", ".join(text)}', ok)
everyone = np.vstack(everyone); check(f'{len(everyone)} shovels, {len(np.unique(everyone, axis=0))} different ones', len(np.unique(everyone, axis=0)) == 3600)

# ------------------------------------------------------------------ 4. more counts from the same tables, not in results.md
print('4. MORE FROM THE SAME TABLES (main case unless named; not planned, so diagnostic)')
A, R = tables['main case']; a = limits['main case']; who = named(R[:, 2:9], a)[0]; r = np.random.default_rng(1)
print(f"  false alarms: exact interval {100*beta.ppf(.025, 32, 369):.1f} to {100*beta.ppf(.975, 33, 368):.1f} %; most the rule allows: {max(k for k in range(400) if wilson(k, 400)[1] <= 10)}")
print('  hoist loss: cost in % of the largest digging force, by shovel')
for q in (3, 4, 5, 6):
    k = (R[:, 0] == 0) & (R[:, 1] == q); c = 100*R[k, 9]/R[k, 11]; b = [np.median(r.choice(c, 400)) for _ in range(4000)]
    print(f'    +{q} points: middle {np.median(c):.1f} (95 % {np.quantile(b, .025):.1f} to {np.quantile(b, .975):.1f}), one in ten above {np.quantile(c, .9):.1f}; more than 10 % in {100*np.mean(c > 10):.0f} % of the shovels; named rightly {100*np.mean(who[k] == 0):.0f} %')
muh = np.load(os.path.join(RAW, f'shovels_start{START}_1.npz'))['shovels'][:, 9]; k = (R[:, 0] == 0) & (R[:, 1] == 5); c = 100*R[k, 9]/R[k, 11]*(1 - muh)/(1 - muh - .05)
b = [np.median(r.choice(c, 400)) for _ in range(4000)]
print(f'  hoist loss +5 points with the force that the worn drive really needs (the test took the force of the healthy drive, which is too small by (1 - loss - 0.05)/(1 - loss)):')
print(f'    middle {np.median(c):.1f} (95 % {np.quantile(b, .025):.1f} to {np.quantile(b, .975):.1f}), more than 10 % in {100*np.mean(c > 10):.0f} % of the shovels; estimated from the saved rows, for a rope that is pulled in while digging')
print('  chance that the main case breaks its own rule (29 or more of 400) if the true rate of false alarms is 5, 6, 6.5, 7 %: ' + ', '.join(f'{100*binom.sf(28, 400, q):.0f} %' for q in (.05, .06, .065, .07)))
print('  for each change at the smallest size found: middle cost, nine of ten shovels stay below')
for i, q in ((0, 5), (1, 8), (2, 2), (3, 1), (6, 2)):
    k = (R[:, 0] == i) & (R[:, 1] == q); c = 100*R[k, 9]/R[k, 11]; print(f'    {NAMES[i]:16s} {np.median(c):4.1f} %, {np.quantile(c, .9):4.1f} %')
print('  hoist loss named rightly when healthy friction varies by 20 %:')
B, S = tables['friction varies 20 %']; w = named(S[:, 2:9], limits['friction varies 20 %'])[0]
for q in (5, 6, 8, 10):
    k = (S[:, 0] == 0) & (S[:, 1] == q); n = int((w[k] == 0).sum()); print(f'    +{q} points: {100*n/400:.0f} % ({wilson(n, 400)[0]:.0f} to {wilson(n, 400)[1]:.0f})')
k = R[:, 0] >= 0; y = R[k, 10]; print(f'  error left after the correction: middle of all 14,400 rows {np.median(y):.1f} kN, the same for every change and size (smallest and largest middle {min(np.median(R[(R[:, 0] == i) & (R[:, 1] == q), 10]) for i, q in {(x[0], x[1]) for x in R}):.1f}, {max(np.median(R[(R[:, 0] == i) & (R[:, 1] == q), 10]) for i, q in {(x[0], x[1]) for x in R}):.1f})')
print('\nALL EQUAL' if not bad else f'\nNOT EQUAL: {bad}'); sys.exit(bool(bad))
