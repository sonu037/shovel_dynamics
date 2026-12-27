# Audit, part 2 (diagnostic, not planned): how firm are the answers that were decided by a few shovels? Uses saved numbers only, no shovel is drawn.
#   python margins.py
# The test drew 400 shovels. Before the lock a trial had drawn 400 others with the same code (start number 42, counts in design/trial_random_shovels_start42.txt).
import os, re
import numpy as np
from scipy.stats import binom, binomtest
T = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'experiments', '02_which_calibration'); E = np.load(os.path.join(T, 'results', 'random_shovels_start202612271441.npz'))['results'][..., 0]
CASE = ['good', 'rough'] + [f'{d}, {t}' for t in ('tilt 1 degree', 'friction 20 %', 'distances twice as bad') for d in ('good', 'rough')]; CAL = ['1 none', '2 empty, simple', '3 empty, full', '4 steel weight', '5 full dipper', '6 full + daily', '5 with textbook model']
trial = np.array([[int(u) for u in re.findall(r'(\d+) of 400', x)] for x in open(os.path.join(T, 'design', 'trial_random_shovels_start42.txt')) if re.search(r'\d+ of 400 .* of 400', x)]).reshape(8, 7, 2)
test = (E <= 10).sum(0).transpose(0, 2, 1)


def wilson(k, n, s=1.96):
    p = k/n; m = (p + s*s/2/n)/(1 + s*s/n); h = s*np.sqrt(p*(1 - p)/n + s*s/4/n/n)/(1 + s*s/n); return 100*(m - h), 100*(m + h)


print('1. Test and earlier trial side by side. Shovels that pass with electric power / torque value; both draws together, weaker signal; chance that a new draw of 400 reaches 372 with the weaker signal, if the share of both draws together were the true one')
for a in range(8):
    print('  ' + CASE[a])
    for j, k in enumerate(CAL):
        both = (test[a, j] + trial[a, j]); w = both.min(); lo, hi = wilson(w, 800); print(f'     {k:24s} test {test[a, j, 0]:3d} / {test[a, j, 1]:3d}   trial {trial[a, j, 0]:3d} / {trial[a, j, 1]:3d}   together {w} of 800 = {100*w/800:4.1f} % ({lo:.1f} to {hi:.1f})   chance of 372: {100*binom.sf(371, 400, w/800):3.0f} %'
                                  + ('   <- the two draws give different answers' if (test[a, j].min() >= 372) != (trial[a, j].min() >= 372) else ''))
print('\n2. How the count moves with the limit (test, weaker signal)\n     limit [%]                ' + ''.join(f'{x:7.1f}' for x in (8, 9, 9.5, 10, 10.5, 11, 12)))
for a in (0, 1):
    for j, k in enumerate(CAL): print(f'     {CASE[a]:6s}{k:24s}' + ''.join(f'{int((E[:, a, :, j] <= x).sum(0).min()):7d}' for x in (8, 9, 9.5, 10, 10.5, 11, 12)))
print('\n3. The same shovels compared in pairs (test): how many pass only with the first, only with the second; p = chance of such a split if both were equally good')
for a, i, j in ((0, 3, 2), (0, 2, 1), (1, 3, 2), (1, 3, 4), (1, 5, 3), (0, 4, 6), (1, 4, 6)):
    for b, s in enumerate(('electric power', 'torque value')):
        x, y = E[:, a, b, i] <= 10, E[:, a, b, j] <= 10; p, q = int((x & ~y).sum()), int((y & ~x).sum()); print(f'     {CASE[a]:6s}{CAL[i]:18s} against {CAL[j]:24s}{s:16s}{p:4d} {q:4d}   p = {binomtest(p, p + q).pvalue if p + q else 1:.3f}')
print('\n4. Shovels close to the limit with number 4, rough data: errors between 9 and 11 %')
for b, s in enumerate(('electric power', 'torque value')): print(f'     {s}: ' + ', '.join(f'{x:.2f}' for x in np.sort(E[:, 1, b, 3]) if 9 < x < 11))
print('\n5. What the rule "at least 372 of 400" does: chance to be called enough, for a given true share of shovels that pass')
for p in (.88, .90, .91, .92, .93, .94, .95, .96, .97): print(f'     true share {100*p:.0f} %: {100*binom.sf(371, 400, p):5.1f} %')
print('\n6. Why shovels fail with electric power (number 4, rough data; hoist speeds from diagnostics.py): time below 1 Hz while digging, shovels, how many fail with electric power, with the torque value')
z = np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'diagnostics.npz')); share = z['hoist'][:, 2]; bad = z['errors'][:, 0, :, 0] > 10
for lo, hi in ((-1, .1), (.1, 1)): k = (share > lo) & (share <= hi); print(f"     {'up to a tenth' if hi == .1 else 'more than a tenth':18s}{k.sum():4d} shovels, {int(bad[k, 0].sum())} fail with electric power, {int(bad[k, 1].sum())} with the torque value")
