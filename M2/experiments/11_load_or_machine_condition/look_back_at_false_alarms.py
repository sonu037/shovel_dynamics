# Written AFTER the random shovels were seen: why did the main case raise too many false alarms? It draws no new random numbers and
# changes no answer. It only counts the saved shovels again with other alarm limits. A limit chosen here is tuned on the data it is
# judged with, so none of these lines may be used as a result. Usage:  look_back_at_false_alarms.py [FOLDER WITH THE RESULTS]
import json
import os
import sys
import numpy as np
from scipy.stats import binom
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'design'))
import random_shovels as locked   # noqa: E402

folder = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'results')
a = json.load(open(os.path.join(HERE, 'design', 'alarm_limits.json'))); J = json.load(open(os.path.join(folder, 'shares_start202612240502.json')))
z = np.load(os.path.join(folder, 'shovels_start202612240502_1.npz')); H, R = z['healthy'], z['changed']; C, limit = np.array(a['main case']['spread']), a['main case']['limit']
most = max(k for k in range(400) if locked.interval(k, 400)[1] <= 0.10); S = locked.score(H, C); top = S.max(1)
print(f'Main case: alarm limit {limit:.2f}, set before the lock on {a["main case"]["shovels"]} healthy shovels. The new healthy shovels would need {np.quantile(top, .95):.2f} for 5 %.')
print('Terms that raised the 32 false alarms:', {n: int(np.sum(S.argmax(1)[top > limit] == i)) for i, n in enumerate(locked.TERMS)})
n = [J[c]['false alarms'][0] for c in J]; lo, hi = locked.interval(sum(n), 400*len(n)); print(f'All nine cases together: {sum(n)} of {400*len(n)} false alarms, {100*sum(n)/400/len(n):.1f} % ({100*lo:.1f} to {100*hi:.1f})')
print(f'The rule of the plan passes with at most {most} of 400. Chance to fail it if the true rate is ' + ', '.join(f'{100*p:.0f} %: {100*(1 - binom.cdf(most, 400, p)):.0f} %' for p in (.05, .06, .07, .08)))
print('The same 400 shovels with other alarm limits (smallest size found and its cost in % of the largest digging force):')
for l in (limit, 8.5, 9.0, 10.0, 12.0):
    j = locked.judge(H, R, C, l); f = j['false alarms']
    print(f"  limit {l:5.2f}: false alarms {f[0]:2d}, upper end {100*f[3]:4.1f} %; " + '; '.join(f"{k} {j[k]['smallest']*locked.IN_WORDS[k][0]:g} {locked.IN_WORDS[k][1]}, {j[k]['cost']:.1f} %" if j[k]['smallest'] else f'{k} not found' for k in locked.SIZES))
