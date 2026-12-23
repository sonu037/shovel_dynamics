# Known-weight test: the numbers of the random-shovel study. Usage: python summarise_random_shovels.py FILE.csv
import csv
import sys
import numpy as np
from scipy.stats import beta, spearmanr
W, KNOWN = 8420*9.80665/1e3, 8420.0
RIGHT, WRONG = 0.02*KNOWN, 0.10*W          # weight right: within 2 % loaded and empty; force wrong: more than 10 % of the known weight
R = list(csv.DictReader(open(sys.argv[1])))
print(f'{sys.argv[1]}: {len(R)} rows, not usable {sum(r["usable"] != "1" for r in R)}')
q = lambda x: ' / '.join(f'{v:.1f}' for v in np.percentile(x, [5, 50, 95]))
share = lambda k, n: f'{k} of {n} = {100*k/n:.0f} % (95 % interval {100*beta.ppf(.025, k, n-k+1) if k else 0:.0f} to {100*beta.ppf(.975, k+1, n-k) if k < n else 100:.0f} %)' if n else '0 of 0'
for drives, name in (('0', 'geometry only'), ('1', 'with drives')):
    S = [r for r in R if r['drives'] == drives and r['usable'] == '1']
    for tag, txt in (('rasuli', "Rasuli's own form"), ('point', 'better sheave point'), ('balanced', 'balanced equations')):
        a = lambda n: np.array([float(r[f'{tag}_{n}']) for r in S])
        off, empty, F, F6, F3 = a('kg_4') - KNOWN, a('kg_3'), a('force_7'), a('force_6'), a('force_3')
        ok = (np.abs(off) <= RIGHT) & (np.abs(empty) <= RIGHT)
        print(f'\n{name}, {txt}')
        print(f'  weight right: {share(int(ok.sum()), len(S))};  known weight read, off by [kg], 5/50/95 %: {q(off)}; empty: {q(empty)}')
        if ok.any():
            print(f'  of these, force wrong: {share(int((F[ok] > WRONG).sum()), int(ok.sum()))}; more than 20 %: {share(int((F[ok] > 2*WRONG).sum()), int(ok.sum()))}')
            print(f'  of these, force error [kN]: {q(F[ok])}; in % of the known weight: {q(100*F[ok]/W)}')
        print(f'  all: force error [kN] {q(F)}. Does the check rank the shovels by their force error? rank correlation')
        print(f'       weight error, loaded {spearmanr(np.abs(off), F)[0]:+.2f}, empty {spearmanr(np.abs(empty), F)[0]:+.2f}; force left over with the empty dipper {spearmanr(F3, F)[0]:+.2f}')
        print(f'       force left over, work motion / check motion, both empty: {q(F6/F3)}; within a factor of 2: {100*np.mean((F6/F3 < 2) & (F6/F3 > .5)):.0f} %')
        if tag != 'balanced':
            print(f'       exact rule on the calibration data, largest miss: {max(np.abs(a("kg_2")/KNOWN - 1 + a("unexplained"))):.1e}')
