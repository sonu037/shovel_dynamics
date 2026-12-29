# Audit, part 2: how firm are the answers? Only the saved tables of the 1,000 shovels and of the 250 trial shovels are read. No shovel digs here.
#   python margins.py
import os
import numpy as np
from scipy.stats import beta, binom, spearmanr
HERE = os.path.dirname(os.path.abspath(__file__)); T = os.path.join(HERE, '..', '..', 'experiments', '03_motors_drive_the_shovel'); CASES = ['smooth', 'hard', 'smooth_october', 'hard_october', 'stuck']
Z = {c: dict(np.load(os.path.join(T, 'results', f'shovels_{c}.npz'))) for c in CASES}; V = {c: dict(np.load(os.path.join(T, 'design', 'trial', f'{c}.npz'))) for c in CASES}
W = {2: 'drive corrects for heat', 3: 'torque value and power', 0: 'electric power', 1: 'plain torque value'}; e = {c: Z[c]['errors'][:, :, 1:, 0] for c in CASES}; v = {c: V[c]['errors'][:, :, 1:, 0] for c in CASES}
ci = lambda k, n: '{:.1f} ({:.1f} to {:.1f})'.format(100*k/n, *(100*np.array([beta.ppf(.025, k, n - k + 1) if k else 0, beta.ppf(.975, k + 1, n - k) if k < n else 1])))
J = [(c, j) for c in ('smooth', 'hard') for j in range(2)]; worst = lambda E, i, lim=10: min(((E[c][:, i, j] <= lim).sum(), c, ('quiet', 'rough')[j]) for c, j in J)

print('1. Share of shovels that pass in the worst case [%], exact 95 % range: test, trial (start number 89), both')
for i, w in W.items():
    k, c, n = worst(e, i); j = ('quiet', 'rough').index(n); a = int((v[c][:, i, j] <= 10).sum()); m = len(v[c]); print(f'   {w:24s} {c}, {n}: test {ci(k, 1000)} | trial {ci(a, m)} | both {ci(k + a, 1000 + m)}   chance that 1,000 new shovels reach 919: {binom.sf(918, 1000, (k + a)/(1000 + m)):.4f}')
print('2. All four cases together: share of shovels that pass in every one of them'); [print(f'   {w:24s} {ci(int(np.all([e[c][:, i, j] <= 10 for c, j in J], 0).sum()), 1000)}') for i, w in W.items()]
print('3. Another limit instead of 10 %: worst count of the four cases'); [print(f'   {w:24s} ' + '   '.join(f'{L:g} %: {worst(e, i, L)[0]}' for L in (6, 7, 8, 9, 9.5, 10, 11, 12, 15))) for i, w in W.items()]
print('4. Shovels whose motion was drawn again (slack rope, handle out of its travel). If all of them had failed with the first motion:')
for c in ('smooth', 'hard', 'stuck'):
    d = Z[c]['shovels'][:, -1] > 1; print(f'   {c:7s} {d.sum()} shovels, up to {int(Z[c]["shovels"][:, -1].max())} motions. ' + '; '.join(f'{w} {((e[c][:, i] <= 10) & ~d[:, None]).sum(0).min()} instead of {(e[c][:, i] <= 10).sum(0).min()}' for i, w in W.items()))
print('5. Hard spots: does the answer hang on how hard the ground is? (shovels that pass with quiet and with rough signals)')
n = [str(x) for x in Z['hard']['work_names']]; w_ = Z['hard']['work']; g = lambda s: w_[:, n.index(s)]; hl, cl, hs, cs = (g(s) for s in ('share of the time at the limit, hoist', 'share of the time at the limit, crowd', 'loaded and below 1 Hz, hoist', 'loaded and below 1 Hz, crowd'))
both = {i: (e['hard'][:, i] <= 10).all(1) for i in range(6)}
def group(name, k): print(f'   {name:92s}{k.sum():5d} shovels: ' + ', '.join(f'{w} {100*both[i][k].mean():.0f} %' for i, w in W.items()) if k.any() else f'   {name:92s}    0 shovels')
group('all', cl > -1); [group(f'crowd motor below 1 Hz for {a*100:g} to {b*100:g} % of its loaded time', (cs >= a) & (cs < b)) for a, b in ((0, .02), (.02, .05), (.05, .1), (.1, .2), (.2, .3), (.3, .5), (.5, .7), (.7, 1.01))]
group('at the limit like the record or more (hoist 14 %, crowd 27 % of the time)', (hl >= .14) & (cl >= .27)); group('at the limit within half to double of the record, both motors', (hl >= .07) & (hl <= .28) & (cl >= .135) & (cl <= .54)); group('the same, and the crowd motor slow for less than 10 % of its loaded time', (hl >= .07) & (hl <= .28) & (cl >= .135) & (cl <= .54) & (cs < .1))
group('the same, slow for less than 20 %', (hl >= .07) & (hl <= .28) & (cl >= .135) & (cl <= .54) & (cs < .2)); print('   rank correlation with the error of the electric power (rough): ' + ', '.join(f'{a} {spearmanr(x, e["hard"][:, 0, 1])[0]:+.2f}' for a, x in (('hoist at the limit', hl), ('crowd at the limit', cl), ('hoist slow', hs), ('crowd slow', cs))))
q = lambda x: '/'.join(f'{100*a:.0f}' for a in np.quantile(x, (.1, .5, .9))); print(f'   10/50/90 % of the shovels: hoist at the limit {q(hl)} %, crowd at the limit {q(cl)} %, hoist below 1 Hz {q(hs)} %, crowd below 1 Hz {q(cs)} % of the loaded time (record: 14, 27, 6, 2 %, the last two below 40 rpm)')
print('6. How well must a drive know the rotor resistance? The plain torque value, by the larger error of the two motors (both errors are drawn between -20 and +20 %)')
s = [str(x) for x in Z['hard']['size_names']]
for c in ('smooth', 'hard'):
    H = np.abs(Z[c]['shovels'][:, [s.index('heat, hoist'), s.index('heat, crowd')]] - 1); L = H.max(1); print(f'   {c:7s}' + ' | '.join(f'{100*a:g} to {100*b:g} %: {(e[c][(L >= a) & (L < b)][:, 1, 1] <= 10).sum()} of {((L >= a) & (L < b)).sum()}' for a, b in ((0, .04), (.04, .07), (.07, .1), (.1, .13), (.13, .16), (.16, .2))) + '   (rough signals)')
    a, b = H.T; print('          by motor: ' + ', '.join(f'{t} {100*(e[c][k][:, 1, 1] <= 10).mean():.0f} % of {k.sum()}' for t, k in (('hoist and crowd within 5 %', (a < .05) & (b < .05)), ('hoist within 5 %, crowd beyond 10 %', (a < .05) & (b > .1)), ('hoist beyond 10 %, crowd within 5 %', (a > .1) & (b < .05)), ('both beyond 10 %', (a > .1) & (b > .1)))))
print('7. The heat that is worked out from torque value and power / the true one, hard spots, rough signals'); h = Z['hard']['heat'][:, 1]
for k, d in enumerate(('hoist', 'crowd')): print(f'   {d}: 5, 50, 95 % ' + ', '.join(f'{x:.3f}' for x in np.quantile(h[:, k], (.05, .5, .95))) + f'; more than 10 % wrong in {(np.abs(h[:, k] - 1) > .1).sum()} shovels, of these pass {(e["hard"][np.abs(h[:, k] - 1) > .1][:, 3, 1] <= 10).sum()}; largest {np.abs(h[:, k] - 1).max()*100:.0f} %')
print('8. In pairs, hard spots, rough signals: shovels that pass only with the first way / only with the second'); [print(f'   {W[a]} against {W[b]}: {((e["hard"][:, a, 1] <= 10) & (e["hard"][:, b, 1] > 10)).sum()} / {((e["hard"][:, a, 1] > 10) & (e["hard"][:, b, 1] <= 10)).sum()}') for a, b in ((2, 3), (2, 0), (3, 0), (0, 1))]
print('9. The rule: chance of the answer "enough" when a way really passes this share of shovels in every one of the four cases (cases independent / always the same shovels)'); [print(f'   {100*p:g} %: {binom.sf(918, 1000, p)**4:.3f} / {binom.sf(918, 1000, p):.3f}; "not enough" {1 - (1 - binom.cdf(880, 1000, p))**4:.3f} / {binom.cdf(880, 1000, p):.3f}') for p in (.88, .9, .92, .94, .96)]
