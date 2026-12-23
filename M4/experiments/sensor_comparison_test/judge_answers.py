# Sensor comparison test: applies the fixed limits of test_plan.md, sections 6 and 7, to the results.
# Usage: python -I judge_answers.py COMPARISON.json [MORE.json ...] RANDOM_SHOVELS.csv
# Written and locked before any result was computed. Tried on the predictions and the design trial only.
import csv
import json
import sys
from pathlib import Path
import numpy as np
from scipy.stats import beta

HERE = Path(__file__).resolve().parent
SHOVELS = ('geometry only', 'with drives')
SUDDEN = 'slow load and sudden changes'
MAIN = 'the same with 4096 steps (main case)'


def interval(k, n):
    """Exact binomial 95 % interval."""
    return (beta.ppf(.025, k, n - k + 1) if k else 0.0), (beta.ppf(.975, k + 1, n - k) if k < n else 1.0)


def better(main):
    """Which sensor case is better on one shovel: lower in 97.5 % of the records and 1.25 times smaller in the middle record."""
    q = main['ratio'][0]; share = main['motors_better']
    if share >= 0.975 and q >= 1.25:
        return 'encoders'
    if share <= 0.025 and 1/q >= 1.25:
        return 'handle'
    return 'no clear winner'


def question1(runs, shovels, tag, column):
    print(f'\nQuestion 1, {tag}')
    winners, shares = [], []
    for name in SHOVELS:
        a = runs[name, SUDDEN]['main'][tag]; w = better(a); winners.append(w)
        print(f"  {name:14s} handle {a['handle'][0]:.2f} kN, motors {a['motors'][0]:.2f} kN, {a['ratio'][0]:.2f} times, motors lower in {100*a['motors_better']:.1f} % of records: {w}")
    for d, name in enumerate(SHOVELS):
        R = [r for r in shovels if int(r['drives']) == d and int(r['usable'])]
        k = sum(float(r[f'motors_{column}']) < float(r[f'handle_{column}']) for r in R); lo, hi = interval(k, len(R)); shares.append((lo, 1 - hi))
        print(f'  random shovels, {name:14s} motors lower on {k} of {len(R)} ({100*lo:.1f} to {100*hi:.1f} %)')
    if all(w == 'encoders' for w in winners) and all(s[0] >= 0.9 for s in shares):
        return 'ENCODERS'
    if all(w == 'handle' for w in winners) and all(s[1] >= 0.9 for s in shares):
        return 'SENSORS ON THE HANDLE'
    return 'IT DEPENDS'


def question2(runs):
    print('\nQuestion 2, filters exchanged'); rise = []
    for name in SHOVELS:
        a = runs[name, SUDDEN]
        for k in ('handle', 'motors'):
            own, other = a['main']['whole window'][k][0], a['swapped'][k][0]; rise.append(other/own - 1)
            print(f'  {name:14s} {k:7s} {own:.2f} -> {other:.2f} kN ({100*rise[-1]:+.0f} %)')
    return 'YES' if min(rise) > 0.25 else 'NO' if max(rise) <= 0.25 else 'PARTLY'


def question3(runs):
    print('\nQuestion 3, rope stretch corrected'); gain = []
    for name in SHOVELS:
        a = runs[name, SUDDEN]['motor_parts']
        for k in ('main case, stretch corrected', 'corrected, stiffness 30 % too low', 'corrected, stiffness 30 % too high'):
            gain.append(1 - a[k][0]/a[MAIN][0]); print(f'  {name:14s} {k:36s} {a[MAIN][0]:.2f} -> {a[k][0]:.2f} kN ({100*gain[-1]:.1f} % lower)')
    return 'YES' if min(gain) >= 0.10 else 'NO'


def compare_with_predictions(runs):
    """3 % or 0.15 kN, whichever is larger; 10 % for the rows with an angle error of 2 deg."""
    P = {(r['name'], r['load']): r for r in json.loads((HERE/'design/predict_sensor_comparison.json').read_text())}
    print('\nAgainst the predictions of section 7'); total = bad = 0
    for key, r in runs.items():
        p = P[key]; pairs = []
        for tag in r['main']:
            pairs += [(f'{tag}, {k}', r['main'][tag][k][0], p['main'][tag][k][0]) for k in ('handle', 'motors')]
        pairs += [(f'filters exchanged, {k}', r['swapped'][k][0], p['swapped'][k][0]) for k in ('handle', 'motors')]
        for part in ('handle_parts', 'motor_parts'):
            pairs += [(k, r[part][k][0], p[part][k][0]) for k in r[part]]
        for what, x, y in pairs:
            limit = max(0.15, (0.10 if '2 deg' in what else 0.03)*y); total += 1
            if abs(x - y) > limit:
                bad += 1; print(f'  OUTSIDE  {key[0]}, {key[1]}: {what}: {x:.2f} kN, predicted {y:.2f} kN, allowed {limit:.2f}')
    print(f'  {total - bad} of {total} numbers inside the allowed difference')


if __name__ == '__main__':
    runs = {(r['name'], r['load']): r for p in sys.argv[1:-1] for r in json.loads(Path(p).read_text())}
    with open(sys.argv[-1], newline='') as f:
        shovels = list(csv.DictReader(f))
    bad = [r for r in shovels if not int(r['usable'])]
    print(f'Random shovels: {len(shovels)}, not usable {len(bad)} ({100*len(bad)/len(shovels):.1f} %, limit 5 %)')
    for r in bad:
        print('  not usable: shovel', r['shovel'], SHOVELS[int(r['drives'])], r['why'] or 'rope goes slack')
    compare_with_predictions(runs)
    if (SHOVELS[0], SUDDEN) in runs:
        for tag, column in (('whole window', 'window'), ('first second after a change', 'after_change')):
            print('  ANSWER:', question1(runs, shovels, tag, column))
        print('  ANSWER:', question2(runs)); print('  ANSWER:', question3(runs))
    if len(bad) > 0.05*len(shovels):
        print('\nMore than 5 % of the random shovels are not usable: Part C is not claimed.')
