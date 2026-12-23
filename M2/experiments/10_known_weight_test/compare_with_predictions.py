# Known-weight test: compare the 16 Simscape runs with the predictions, and give the answer by the fixed rule.
# Plan: test_plan.md in this folder (checks in section 7, limits in section 5, predictions in section 6). The
# numbers and limits below are typed from the plan and must not be edited after results have been seen.
# Usage, from the repository root (python -I, with numpy and scipy):
#   compare_with_predictions.py               reads results/run_*.mat and results/random_shovels.csv
#   compare_with_predictions.py --self-test   the same on the Python model's own signals (must pass), then with
#                                             planted mistakes (each must be caught)
# Writes nothing. Exit code 0 only if every check of section 7 passes. A missed prediction is printed, not hidden.
import csv
import os
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.stats import beta, rankdata
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, 'design')); sys.path.insert(0, os.path.join(HERE, '..', '09_rope_rack_plant', 'rev1'))
import known_weight_model as k                    # noqa: E402
import predict_known_weight_test as plan          # noqa: E402
import compare_simscape_with_python as audited    # noqa: E402  the machine checks of the audited experiment, not edited
from known_weight_model import g                  # noqa: E402

SETS = {'geometry_only': g.L1, 'with_drives': g.L2}
RUNS = [f'{s}_{n}' for s in SETS for n in range(1, 9)]
for s_, P_ in SETS.items():                       # tell the audited checks about the new runs: motion, force, point, machine
    for row in plan.RUNS:
        motion_, kg_, load_, point_ = plan.RUNS[row]
        audited.p.RUNS[f'{s_}_{row[0]}'] = (motion_, load_, point_, k.with_payload(P_, kg_))
W = k.KNOWN*k.G/1e3                                # the known weight [kN]
WEIGHT_RIGHT, FORCE_WRONG = 0.02*k.KNOWN, 0.10*W   # kg, kN (section 5)
SEED = 202612230850                                # UTC date and minute of the approval
TOL_KG, TOL_KN, TRUTH_KN, RULE_KG = 10.0, 0.2, 0.05, 1.0
METHODS = {'own': ("Rasuli's own form", False), 'edge': ('better sheave point', False), 'balanced': ('balanced equations', True)}
# weight read [kg] in runs 3, 4, 5; force error [kN] in run 6, run 7, run 8 told the bail, run 8 told the tip
PREDICTED = {
    ('geometry_only', 'own'): (12, 8264, 34315, 35.29, 38.28, 43.88, 38.33), ('geometry_only', 'edge'): (15, 8415, 34931, 7.56, 8.20, 19.26, 8.37),
    ('geometry_only', 'balanced'): (349, 7523, 30168, 12.26, 21.86, 25.96, 23.27), ('with_drives', 'own'): (27, 8013, 33230, 72.78, 72.90, 74.26, 73.79),
    ('with_drives', 'edge'): (64, 8119, 33554, 60.89, 65.75, 66.66, 66.63), ('with_drives', 'balanced'): (1466, 6481, 22316, 50.31, 68.34, 65.81, 70.52)}
TIP = (g.P0['tip_ahead'], g.P0['ht'])


def fits(O, s):
    """The three versions of the simple model, fitted to runs 1 and 2 of one set."""
    P = SETS[s]
    return {m: k.fit(O[f'{s}_1'], O[f'{s}_2'], k.better_sheave_point(P) if m == 'edge' else k.FIELD, bal) for m, (_, bal) in METHODS.items()}


def readings(O, s, c):
    w = [k.weigh(O[f'{s}_{n}'], c) for n in '345']
    f = [k.length(k.force_error(O[f'{s}_{n}'], c, 0.0, *pt)) for n, pt in (('6', (0, 0)), ('7', (0, 0)), ('8', (0, 0)), ('8', TIP))]
    return w, f


def checks(O, out):
    """Section 7, points 4 and 5."""
    for r, o in O.items():
        e = g.estimate(o, o['P'], 'tip' if r[-1] == '8' else 'bail'); v = k.length(e[:2])
        out.check(f'{r} truth', v < TRUTH_KN, f'a model that knows every true value is wrong by {v:.4f} kN ({TRUTH_KN})')
    for s in SETS:
        for m, c in fits(O, s).items():
            if METHODS[m][1]:
                continue                                   # the rule holds in the units of the fit, so for the undivided forms
            a = {n: np.sum(np.concatenate(k.weight_column(O[f'{s}_{n}']))**2) for n in '12'}
            v = max(abs(k.weigh(O[f'{s}_2'], c) - k.KNOWN*(1 - c['rho2'])), abs(k.weigh(O[f'{s}_1'], c) - k.KNOWN*c['rho2']*a['2']/a['1']))
            out.check(f'{s} rule', v <= RULE_KG, f'exact rule, {METHODS[m][0]}: largest miss {v:.1e} kg ({RULE_KG:g})')


def predictions(O, out):
    for (s, m), row in PREDICTED.items():
        c = fits(O, s)[m]; w, f = readings(O, s, c)
        ok = all(abs(a - b) <= TOL_KG for a, b in zip(w, row[:3])) and all(abs(a - b) <= TOL_KN for a, b in zip(f, row[3:]))
        out.check(f'{s} {m}', ok, f"{METHODS[m][0]}\n        weight, runs 3, 4, 5: " + ', '.join(f'{a:.1f} ({b})' for a, b in zip(w, row[:3])) + ' kg;  mean vertical force instead: '
                  + ', '.join(f"{k.mean_vertical(O[f'{s}_{n}'], c):.0f}" for n in '345') + '\n        force error, run 6, run 7, run 8 told the bail, run 8 told the tip: '
                  + ', '.join(f'{a:.2f} ({b:.2f})' for a, b in zip(f, row[3:])) + f' kN;  run 7 = {100*f[1]/W:.1f} % of the known weight')


def answer_simscape(O):
    c = fits(O, 'geometry_only')['own']; w, f = readings(O, 'geometry_only', c)
    right = abs(w[1] - k.KNOWN) <= WEIGHT_RIGHT and abs(w[0]) <= WEIGHT_RIGHT; wrong = f[1] > FORCE_WRONG
    print(f'  known weight read {w[1]:.1f} kg ({100*(w[1]/k.KNOWN - 1):+.2f} %), empty {w[0]:.1f} kg: weight {"RIGHT" if right else "NOT RIGHT"} (limit {WEIGHT_RIGHT:.1f} kg)')
    print(f'  force error {f[1]:.2f} kN = {100*f[1]/W:.1f} % of the known weight: force {"WRONG" if wrong else "RIGHT"} (limit {FORCE_WRONG:.2f} kN)')
    return right, wrong


def interval(n, N):
    return (beta.ppf(.025, n, N - n + 1) if n else 0.0), (beta.ppf(.975, n + 1, N - n) if n < N else 1.0)


def correlation(x, y, rng, draws=10000):
    """Spearman rank correlation with a 95 % interval from resampled shovels."""
    r = lambda a, b: np.corrcoef(rankdata(a), rankdata(b))[0, 1]
    i = rng.integers(0, len(x), (draws, len(x)))
    return r(x, y), *np.percentile([r(x[j], y[j]) for j in i], [2.5, 97.5])


def answer_random_shovels(rows):
    """Section 5 for Part B. Returns the interval of the share, or None if Part B is not claimed."""
    N, bad = len(rows), [r for r in rows if r['usable'] != '1']
    print(f'  {N} rows, not usable {len(bad)}: ' + (', '.join(f"{r['shovel']}/{r['drives']} {r['why']}" for r in bad) or 'none'))
    result = None
    for drives, name in (('0', 'geometry only'), ('1', 'with drives')):
        every = [r for r in rows if r['drives'] == drives]; S = [r for r in every if r['usable'] == '1']
        if len(every) - len(S) > 0.05*len(every):
            print(f'  {name}: more than 5 % not usable, not claimed'); continue
        for tag, txt in (('rasuli', "Rasuli's own form"), ('point', 'better sheave point'), ('balanced', 'balanced equations')):
            a = lambda n: np.array([float(r[f'{tag}_{n}']) for r in S])
            off, empty, F, F3 = np.abs(a('kg_4') - k.KNOWN), np.abs(a('kg_3')), a('force_7'), a('force_3')
            right, wrong, flag = (off <= WEIGHT_RIGHT) & (empty <= WEIGHT_RIGHT), F > FORCE_WRONG, F3 > FORCE_WRONG
            n, m = int(right.sum()), int((right & wrong).sum()); lo, hi = interval(m, n) if n else (0.0, 1.0); l2, h2 = interval(n, len(S))
            print(f'  {name}, {txt}: weight right in {n} of {len(S)} ({100*l2:.0f} to {100*h2:.0f} %); of these the force is wrong in {m}'
                  + (f' = {100*m/n:.1f} % ({100*lo:.1f} to {100*hi:.1f} %), above 20 % in {int((right & (F > 2*FORCE_WRONG)).sum())}; middle force error {np.median(F[right]):.1f} kN = {100*np.median(F[right])/W:.0f} %' if n else ''))
            print(f'      caught of {int(wrong.sum())} wrong forces: force check {int((flag & wrong).sum())}, weight check {int((~right & wrong).sum())};  '
                  f'false alarms of {int((~wrong).sum())} right forces: force check {int((flag & ~wrong).sum())}, weight check {int((~right & ~wrong).sum())}')
            if drives == '0' and tag == 'rasuli':
                result = (lo, hi); rng = np.random.default_rng(SEED)
                for what, x in (('force left over with the empty dipper', F3), ('weight error with the known weight', off), ('weight error with the empty dipper', empty)):
                    c = correlation(x, F, rng); print(f'      rank correlation with the force error, {what}: {c[0]:+.2f} ({c[1]:+.2f} to {c[2]:+.2f})')
                    if x is F3:
                        caught = (flag & wrong).sum()/max(wrong.sum(), 1)
                        print(f'      force check: finds {100*caught:.1f} % of the wrong forces -> {"USEFUL" if c[1] >= 0.5 and caught >= 0.9 else "NOT USEFUL"} by the rule of the plan')
    return result


def answer(right, wrong, share):
    if not wrong or (share and share[1] < 0.5):
        return 'NO'
    if right and share and share[0] >= 0.9:
        return 'YES'
    return 'SOMETIMES' + ('' if right else ' (a right weight was not shown in Simscape)') + ('' if share else ' (Part B is not claimed)')


def python_run(name):
    m, ln, where, P = audited.p.RUNS[name]
    return g.simulate(P, m, ln, where, tw=0.0)


def judge(raw, reference, out):
    print('A. Machine checks and agreement with Python (section 7, points 2 and 3)')
    for r in RUNS:
        audited.gates(r, raw[r], reference[r], out)
    O = {r: audited.as_model(r, raw[r]) for r in RUNS}
    print('B. Payload and fit code (section 7, points 4 and 5)'); checks(O, out)
    return O


def self_test(whole, reference):
    raw = {r: audited.as_groups(o) for r, o in whole.items()}
    out = audited.Report(); O = judge(raw, reference, out); print('C. Predictions'); predictions(O, out)
    right, wrong = answer_simscape(O); ok = not out.failed and right and wrong
    print(f'  -> {out.count} checks, failed: {out.failed}\nPlanted mistakes, each must be caught by the named check')
    a = 'geometry_only_'
    for text, change, test, expect in (
            ('payload forgotten in run 4', {a + '4': {**O[a + '3'], 'P': O[a + '4']['P']}}, checks, a + '4 truth'),
            ('payload 1 % too heavy in run 5', {a + '5': {**O[a + '5'], 'P': k.with_payload(SETS['geometry_only'], 1.01*k.FULL)}}, checks, a + '5 truth'),
            ('hoist force 0.5 % high in run 4', {a + '4': {**O[a + '4'], 'Fh': 1.005*O[a + '4']['Fh']}}, predictions, 'geometry_only own'),
            ('crowd force 2 kN high in run 7', {'with_drives_7': {**O['with_drives_7'], 'Fm': O['with_drives_7']['Fm'] + 2e3}}, predictions, 'with_drives own'),
            ('runs 1 and 2 swapped', {a + '1': O[a + '2'], a + '2': O[a + '1']}, predictions, 'geometry_only edge')):
        r = audited.Report(quiet=True); test({**O, **change}, r); hit = expect in r.failed; ok &= hit
        print(f"  {'PASS' if hit else 'FAIL'}  {text}: caught by {r.failed}")
    rule = [answer(*x) for x in ((True, True, (.95, 1)), (True, True, (.85, .97)), (False, True, (.95, 1)), (True, False, (.95, 1)), (True, True, (.2, .4)), (True, True, None))]
    good = [x.split()[0] for x in rule] == ['YES', 'SOMETIMES', 'SOMETIMES', 'NO', 'NO', 'SOMETIMES']; ok &= good
    print(f"  {'PASS' if good else 'FAIL'}  the decision rule on six made-up outcomes: {rule}")
    print('  trial file, only to test the reading of the table:'); answer_random_shovels(list(csv.DictReader(open(os.path.join(HERE, 'design', 'trial_100_random_shovels.csv')))))
    return ok


if __name__ == '__main__':
    with ProcessPoolExecutor(4) as pool:
        whole = dict(zip(RUNS, pool.map(python_run, RUNS)))
    late = whole[RUNS[0]]['t'] >= audited.T_FROM - 1e-9
    reference = {r: {n: o[n][late] for n in ('q', 'd', 'T')} for r, o in whole.items()}
    if '--self-test' in sys.argv:
        good = self_test(whole, reference); print('SELF-TEST:', 'PASS' if good else 'FAIL'); sys.exit(0 if good else 1)
    raw = audited.read_runs(os.path.join(HERE, 'results')); missing = [r for r in RUNS if r not in raw]
    if missing:
        sys.exit(f'Missing runs: {missing}')
    out = audited.Report(); O = judge(raw, reference, out); good = not out.failed
    print(f'  -> {out.count} checks, failed: {out.failed}')
    if not good:
        sys.exit('A check of section 7 failed. No result is read.')
    print('C. Predictions of section 6, value (prediction)'); pred = audited.Report(); predictions(O, pred)
    print(f'  -> {pred.count} rows, missed: {pred.failed}\nD. Simscape by the rule of section 5'); right, wrong = answer_simscape(O)
    print(f'E. Random shovels, seed {SEED}'); f = os.path.join(HERE, 'results', 'random_shovels.csv')
    share = answer_random_shovels(list(csv.DictReader(open(f)))) if os.path.exists(f) else None
    print('\nCan a right weight hide wrong digging forces?  ANSWER BY THE RULE:', answer(right, wrong, share) if os.path.exists(f) else 'waits for the random shovels')
