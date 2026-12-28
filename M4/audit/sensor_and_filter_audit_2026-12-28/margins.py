# Audit, part 2 (diagnostic, not planned): how firm are the close answers? Uses saved numbers only, no shovel is drawn.
#   python margins.py
# The test drew 1,000 shovels. Before the lock a trial had drawn 500 others with the same code; its shares are in design/trial_500_shovels.txt.
# The filter settings were chosen with the trial, so the trial flatters its own best setting a little. The test does not.
import json, os, re
import numpy as np
from scipy.stats import binom, binomtest
T = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'experiments', 'sensor_and_filter_choice'); E = np.load(os.path.join(T, 'results', 'random_shovels.npz'))['errors']
SETS = ['motors only', 'motors and a gyro on the handle', 'gyro and laser on the handle']; NOISE = ['quiet', 'rough']; BANDS = [2, 3, 4, 5, 6, 7.5, 10, 12.5, 15, 20, 25, 30, 40, 50]
FILTERS = ['observer', 'low-pass', 'Kalman, steady load', 'Kalman, steady slope', 'average that waits']; S = json.load(open(os.path.join(T, 'design', 'filter_settings.json'))); trial = {}
for l in open(os.path.join(T, 'design', 'trial_500_shovels.txt')):
    m = re.match(r'(quiet|rough) +(.+?)  +(\S.*?)  +([\d. ]+)$', l)
    if m and len(m.group(4).split()) == 15: trial[m.group(1), m.group(2), m.group(3)] = [round(5*float(x)) for x in m.group(4).split()[:14]]
e = lambda j, k, f: E[:, :, j, k, f, BANDS.index(S[NOISE[j]][SETS[k]][FILTERS[f]])]; share = lambda k, n: tuple(100*x for x in binomtest(k, n).proportion_ci(.95, 'exact'))
print('1. Test and earlier trial side by side, weaker motor signal. Both draws together with the 95 % range; chance that a new draw of 1,000 reaches 919, if the share of both draws together were the true one')
for j, k, f in ((0, 0, 0), (0, 0, 1), (0, 0, 4), (1, 0, 0), (1, 0, 1), (1, 0, 2), (1, 0, 4), (1, 1, 1), (1, 1, 2), (1, 1, 3), (1, 1, 4), (0, 2, 3), (1, 2, 2), (0, 2, 4), (1, 2, 4)):
    a = int((e(j, k, f) <= 10).sum(0).min()); b = trial[NOISE[j], SETS[k], FILTERS[f]][BANDS.index(S[NOISE[j]][SETS[k]][FILTERS[f]])]; lo, hi = share(a + b, 1500); word = 'enough' if a >= 919 else 'not enough' if a <= 880 else 'undecided'
    print(f'     {NOISE[j]} {SETS[k]:32s}{FILTERS[f]:21s} test {a/10:5.1f} %   trial {b/5:5.1f} %   together {(a + b)/15:5.1f} % ({lo:.1f} to {hi:.1f})   chance of 919: {100*binom.sf(918, 1000, (a + b)/1500):3.0f} %   chance of 880 or fewer: {100*binom.cdf(880, 1000, (a + b)/1500):3.0f} %   test says {word}')
print('\n2. How the count moves with the limit (test, weaker signal)\n     limit [%]' + ' '*47 + ''.join(f'{x:7.1f}' for x in (8, 9, 9.5, 10, 10.5, 11, 12)))
for j, k, f in ((0, 0, 0), (0, 0, 1), (0, 0, 4), (1, 0, 0), (1, 0, 1), (1, 0, 2), (1, 0, 4), (1, 1, 1), (1, 1, 2), (1, 1, 4)): print(f'     {NOISE[j]} {SETS[k]:32s}{FILTERS[f]:21s}' + ''.join(f'{int((e(j, k, f) <= x).sum(0).min()):7d}' for x in (8, 9, 9.5, 10, 10.5, 11, 12)))
print('\n3. The same shovels in pairs, rough signals: how many pass only with the first, only with the second; p = chance of such a split if both were equally good')
for x, y in (((1, 1, 2), (1, 0, 2)), ((1, 1, 2), (1, 0, 1)), ((1, 1, 2), (1, 1, 1)), ((1, 0, 2), (1, 0, 1)), ((1, 0, 1), (1, 0, 0)), ((1, 0, 4), (1, 0, 2)), ((1, 0, 4), (1, 1, 2)), ((1, 1, 4), (1, 0, 4))):
    for i, s in enumerate(('electric power', 'torque value')):
        a, b = e(*x)[:, i] <= 10, e(*y)[:, i] <= 10; p, q = int((a & ~b).sum()), int((b & ~a).sum()); print(f'     {SETS[x[1]]:32s}{FILTERS[x[2]]:21s} against {SETS[y[1]]:32s}{FILTERS[y[2]]:21s}{s:15s}{p:4d} {q:4d}   p = {binomtest(p, p + q).pvalue if p + q else 1:.1e}')
print('\n4. Was a filter treated badly by its fixed setting? Shovels that pass in the test (weaker signal) at the fixed setting and at the best one, seen afterwards')
for j in (0, 1):
    for k in (0, 1):
        for f in range(5):
            c = (E[:, :, j, k, f] <= 10).sum(0).min(0); w = S[NOISE[j]][SETS[k]][FILTERS[f]]; print(f'     {NOISE[j]} {SETS[k]:32s}{FILTERS[f]:21s} fixed {w:4g} rad/s: {c[BANDS.index(w)]:4d}   best {BANDS[int(c.argmax())]:4g} rad/s: {c.max():4d}')
print('\n5. One setting for both noise cases, motors only: smallest count of quiet and rough at the best common setting')
for f in range(5): c = np.min([(E[:, :, j, 0, f] <= 10).sum(0).min(0) for j in (0, 1)], 0); print(f'     {FILTERS[f]:21s}{BANDS[int(c.argmax())]:5g} rad/s: quiet {(E[:, :, 0, 0, f, int(c.argmax())] <= 10).sum(0).min()}, rough {(E[:, :, 1, 0, f, int(c.argmax())] <= 10).sum(0).min()}')
print('\n6. The rule asks for "at least one of four filters". Does that make a wrong yes likely? Every filter gets the limit at which exactly 90 % of the 1,000 shovels pass; then 1,000 are drawn from them again, 20,000 times')
r = np.random.default_rng(1)
for j, k in ((1, 0), (1, 1)):
    P = np.stack([e(j, k, f)[:, 0] <= np.sort(e(j, k, f)[:, 0])[899] for f in range(4)], 1).astype(float); W = r.multinomial(1000, [1e-3]*1000, 20000); C = W @ P; print(f'     {NOISE[j]} {SETS[k]:32s} one filter reaches 919: {100*(C[:, 2] >= 919).mean():.1f} %   at least one of the four: {100*(C.max(1) >= 919).mean():.1f} %')
print('\n7. 59 MATLAB runs that all agree speak for a share of at least', f'{100*.05**(1/59):.1f} % with 95 % certainty; 58 runs for {100*.05**(1/58):.1f} %')
